import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/settings_harness.dart';

void main() {
  tearDown(() => L.current = AppLang.ko);
  late FakeAuthBackend backend;

  Future<ProviderContainer> signedIn() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    backend = FakeAuthBackend();
    addTearDown(backend.close);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(backend),
      ],
    );
    await container.read(authProvider.notifier).signIn(SocialProvider.google);
    return container;
  }

  test('삭제 후 게스트로 남고 다시 켜도 로그인 화면으로 돌아가지 않는다', () async {
    final container = await signedIn();
    addTearDown(container.dispose);
    final prefs = container.read(sharedPreferencesProvider);
    expect(container.read(authProvider).isSignedIn, isTrue);

    expect(await container.read(authProvider.notifier).deleteAccount(), AuthOutcome.success);
    expect(container.read(authProvider).account, isNull);
    final fresh = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(backend),
      ],
    );
    addTearDown(fresh.dispose);
    expect(fresh.read(authProvider).isGuest, isTrue);
    expect(fresh.read(authProvider).onboardingDone, isTrue);
    expect(prefs.getKeys(), {AuthController.onboardingKey});
  });

  for (final result in [AuthOutcome.canceled, AuthOutcome.network, AuthOutcome.unknown]) {
    test('재인증 취소·삭제 실패 시 계정과 기록이 유지된다 (${result.name})', () async {
      final container = await signedIn();
      addTearDown(container.dispose);
      container.read(logsProvider.notifier).addDemoData();
      final logs = container.read(logsProvider);
      final account = container.read(authProvider).account;
      backend.deleteResult = result;
      expect(await container.read(authProvider.notifier).deleteAccount(), result);
      expect(container.read(authProvider).account, account);
      expect(container.read(authProvider).busyProvider, isNull);
      expect(container.read(logsProvider), logs);
    });
  }

  test('기기의 기록은 지우지 않는다 · 게스트는 삭제할 계정이 없다', () async {
    final container = await signedIn();
    addTearDown(container.dispose);
    container.read(logsProvider.notifier).addDemoData();
    final before = container.read(logsProvider).length;
    expect(before, greaterThan(0));

    await container.read(authProvider.notifier).deleteAccount();
    expect(container.read(logsProvider).length, before);
    expect(await container.read(authProvider.notifier).deleteAccount(), AuthOutcome.unavailable);
    expect(backend.deleteAttempts, 1);
  });

  for (final lang in AppLang.values) {
    testWidgets('설정에서 확인 창을 거쳐 삭제한다 (${lang.name})', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = await signedIn();
      addTearDown(container.dispose);
      L.current = lang;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.values.first),
            builder: (context, child) => Material(type: MaterialType.transparency, child: child!),
            home: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showSettingsSheet(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(
        find.text(tr('Google 계정으로 로그인했어요', 'Signed in with Google', 'Googleでログイン中')),
        findsOneWidget,
      );
      expect(find.textContaining(backend.current!.uid), findsNothing);
      final label = tr('계정 삭제', 'Delete account', 'アカウントを削除');
      expect(find.text(label), findsNothing);
      await openAccountSheet(tester);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      // 확인 창에서 취소하면 그대로.
      await tester.tap(find.text(tr('취소', 'Cancel')));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(container.read(authProvider).isSignedIn, isTrue);
      expect(backend.deleteAttempts, 0);

      // 삭제를 확인했더라도 계정 선택을 취소하면 조용히 설정으로 돌아갑니다.
      backend.deleteResult = AuthOutcome.canceled;
      await openAccountSheet(tester);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, label));
      await tester.pumpAndSettle();
      expect(backend.deleteAttempts, 1);
      expect(container.read(authProvider).isSignedIn, isTrue);
      expect(find.byIcon(Icons.error_outline_rounded), findsNothing);

      backend.deleteResult = AuthOutcome.success;
      await openAccountSheet(tester);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(find.widgetWithText(FilledButton, label));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(container.read(authProvider).isSignedIn, isFalse);
      expect(find.text(label), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    });
  }
}
