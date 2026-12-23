import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/auth/login_screen.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

/// 로그인 · PRO 안내 · 설정 · 통계 화면을 작은 폰·폴드·플립 크기에서 한국어·영어·일본어로 열어
/// 예외·넘침(overflow)이 없는지 봅니다. 앱 전체 스모크 테스트는 로그인 화면을 건너뛰기 때문에
/// 이 화면들은 여기서 따로 지킵니다.
void main() {
  tearDown(() => L.current = AppLang.ko);

  const sizes = {
    'phone': Size(360, 740),
    'fold_cover': Size(372, 900),
    'fold_inner': Size(714, 832),
    'fold_ultra_inner': Size(757, 840),
    'fold_inner_landscape': Size(832, 714),
    'flip_main': Size(412, 1000),
    'flip_cover': Size(340, 330),
  };

  for (final entry in sizes.entries) {
    for (final lang in AppLang.values) {
      testWidgets('${entry.key} ${lang.name}: 로그인 · PRO 안내 · 설정 · 통계가 넘치지 않는다', (tester) async {
        SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
        final prefs = await SharedPreferences.getInstance();
        await seedDiarySamplesOnce(prefs, now: DateTime.now());
        L.current = lang;
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = entry.value;
        addTearDown(tester.view.reset);

        Future<void> settle() async {
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 250));
          }
          expect(tester.takeException(), isNull);
        }

        Future<void> closeTop() async {
          await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
          await settle();
        }

        final backend = FakeAuthBackend();
        addTearDown(backend.close);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              ...authTestOverrides(backend),
              weatherProvider.overrideWith(_StaticWeather.new),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              builder: (context, child) => Material(type: MaterialType.transparency, child: child!),
              home: Builder(
                builder: (context) => Scaffold(
                  body: ListView(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).push(LoginScreen.route()),
                        child: const Text('login'),
                      ),
                      TextButton(
                        onPressed: () => showPaywallSheet(context),
                        child: const Text('paywall'),
                      ),
                      TextButton(
                        onPressed: () => showSettingsSheet(context),
                        child: const Text('settings'),
                      ),
                      TextButton(
                        onPressed: () => showScentStatsSheet(context),
                        child: const Text('stats'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await settle();

        for (final name in const ['login', 'paywall', 'settings', 'stats']) {
          await tester.tap(find.text(name));
          await settle();
          if (kIsWeb && (name == 'login' || name == 'settings')) {
            expect(find.text(loginInAppMessage), findsOneWidget);
          } else if (name == 'login') {
            expect(find.byKey(const Key('login_btn_google')), findsOneWidget);
          } else if (name == 'settings') {
            expect(find.text(tr('로그인', 'Sign in', 'ログイン')), findsOneWidget);
          }
          // 화면을 끝까지 내려 아래쪽 위젯도 그려 봅니다.
          final scrollables = find.byType(Scrollable);
          if (scrollables.evaluate().length > 1) {
            await tester.drag(scrollables.last, const Offset(0, -600), warnIfMissed: false);
            await settle();
          }
          await closeTop();
        }

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
