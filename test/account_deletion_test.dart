import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/auth_user.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 계정 삭제(양쪽 스토어 필수 기능): 계정 정보는 지우고, 기기의 기록은 남깁니다.
void main() {
  tearDown(() => L.current = AppLang.ko);

  Future<ProviderContainer> signedIn() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    container
        .read(authProvider.notifier)
        .signInWith(SocialProvider.google, displayName: 'Tester', email: 'tester@example.com');
    return container;
  }

  test('계정 정보가 저장소에서 사라지고 게스트 상태가 된다', () async {
    final container = await signedIn();
    addTearDown(container.dispose);
    final prefs = container.read(sharedPreferencesProvider);
    expect(container.read(authProvider).isSignedIn, isTrue);

    expect(await container.read(authProvider.notifier).deleteAccount(), isTrue);

    final state = container.read(authProvider);
    expect(state.isSignedIn, isFalse);
    expect(state.user, isNull);
    // 다시 켜도 로그인 화면으로 돌아가지 않고(온보딩 완료), 계정 정보는 남아 있지 않습니다.
    expect(state.onboardingDone, isTrue);
    final fresh = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(fresh.dispose);
    expect(fresh.read(authProvider).user, isNull);
    expect(prefs.getString(AuthController.storageKey)!.contains('tester@example.com'), isFalse);
  });

  test('기기의 기록은 지우지 않는다 · 게스트는 삭제할 계정이 없다', () async {
    final container = await signedIn();
    addTearDown(container.dispose);
    container.read(logsProvider.notifier).addDemoData();
    final before = container.read(logsProvider).length;
    expect(before, greaterThan(0));

    await container.read(authProvider.notifier).deleteAccount();
    expect(container.read(logsProvider).length, before);
    expect(await container.read(authProvider.notifier).deleteAccount(), isFalse);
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

      final label = tr('계정 삭제', 'Delete account', 'アカウントを削除');
      await tester.tap(find.text(label));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      // 확인 창에서 취소하면 그대로.
      await tester.tap(find.text(tr('취소', 'Cancel')));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(container.read(authProvider).isSignedIn, isTrue);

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
