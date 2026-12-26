import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/crash_reporting.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/core/usage/usage.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/settings/usage_consent_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/app_splash_overlay.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/screen_boot.dart';

/// 갤럭시 실기기 점검(12-26)에서 찾은 문제.
class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 26, 11));
}

class _FakeCrash extends CrashReporting {
  @override
  bool get enabled => true;
  @override
  bool get available => true;
}

void main() {
  Future<ProviderContainer> boot(WidgetTester tester, {UsageSession? session}) async {
    SharedPreferences.setMockInitialValues({
      AppLangController.storageKey: 'ko',
      AuthController.onboardingKey: true,
      PrefsDiaryStore.collectionKey: ['lelabo_santal33'],
    });
    final prefs = await SharedPreferences.getInstance();
    final auth = FakeAuthBackend();
    addTearDown(auth.close);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(411, 891);
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(auth),
        weatherProvider.overrideWith(_StaticWeather.new),
        usageSessionProvider.overrideWithValue(session),
        usageCrashProvider.overrideWithValue(_FakeCrash()),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Widget app(ProviderContainer container, Widget home) => UncontrolledProviderScope(
    container: container,
    child: MaterialApp(theme: AppTheme.light(AppPreset.values.first), home: home),
  );

  testWidgets('두 번째 실행의 동의 창은 시작 그림이 사라진 뒤에 뜬다', (tester) async {
    final now = DateTime(2026, 12, 26, 12);
    final container = await boot(
      tester,
      session: UsageSession(
        platform: UsagePlatform.android,
        major: 1,
        saved: jsonEncode({
          'opened': now.subtract(const Duration(days: 1)).millisecondsSinceEpoch,
          'day': calendarDay(now.subtract(const Duration(days: 1))).toIso8601String(),
          'logged': true,
          'searched': false,
          'dismissed': false,
          'consent': 'unknown',
          'sent': <String>[],
          'pending': <String>[],
        }),
        now: () => now,
        elapsed: () => Duration.zero,
        save: (_) async {},
        send: (_, _) async {},
      ),
    );
    expect(container.read(usageConsentAskProvider), isTrue);
    await tester.pumpWidget(
      app(container, const AppSplashOverlay(child: Material(child: AppShell()))),
    );
    for (var ms = 0; ms < 1500; ms += 100) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(UsageConsentSheet), findsNothing, reason: '시작 그림이 보이는 ${ms}ms');
    }
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(UsageConsentSheet), findsOneWidget);
    expect(container.read(usageProvider).consent, UsageConsent.unknown);
    await closeScreen(tester);
  });

  testWidgets('분사 가이드의 농도 표시는 카드 오른쪽 끝에 붙는다', (tester) async {
    final container = await boot(tester);
    final perfume = perfumeById('lelabo_santal33')!;
    await tester.pumpWidget(app(container, PerfumeDetailScreen(perfume: perfume)));
    await settle(tester, 6);
    final tag = shownText('${perfume.concentration.short} 권장');
    await tester.scrollUntilVisible(tag, 200, scrollable: find.byType(Scrollable).first);
    await settle(tester, 3);
    final title = shownText('분사 가이드');
    // 제목의 왼쪽 여백과 표시의 오른쪽 여백이 같아야 합니다(표시 안쪽 여백 12 안팎 포함).
    final left = tester.getTopLeft(title).dx;
    final right = 411 - tester.getTopRight(tag).dx;
    expect(right - left, inInclusiveRange(0, 16));
    await closeScreen(tester);
  });
}
