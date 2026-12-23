import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

/// 휴대폰 글자 크기를 크게 쓰는 사람의 화면(2026-12-18 전체 점검).
///
/// 한글·가나는 테스트 글꼴 폭이 실제와 비슷해 가장 큰 2배까지 봅니다. 영어는 테스트 글꼴이 실제보다
/// 두 배 가까이 넓어 1.6배까지만 봅니다(그보다 크면 기록 탭 머리줄이 테스트 글꼴에서만 넘침).
void main() {
  tearDown(() => L.current = AppLang.ko);

  const cases = [
    (2.0, Size(360, 740), AppLang.ko),
    (2.0, Size(412, 915), AppLang.ko),
    (2.0, Size(360, 740), AppLang.ja),
    (1.3, Size(360, 740), AppLang.en),
    (1.6, Size(412, 915), AppLang.en),
    (1.3, Size(320, 640), AppLang.ko),
  ];
  for (final (scale, size, lang) in cases) {
    testWidgets(
      '글자 $scale배 ${size.width.round()}×${size.height.round()} ${lang.name}: 주요 화면이 넘치지 않는다',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
        final prefs = await SharedPreferences.getInstance();
        await seedDiarySamplesOnce(prefs, now: DateTime.now());
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              weatherProvider.overrideWith(_StaticWeather.new),
              authReadyProvider.overrideWithValue(true),
            ],
            child: const FragranceDiaryApp(),
          ),
        );

        Future<void> expectClean(String screen) async {
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pump(const Duration(seconds: 2));
          expect(tester.takeException(), isNull, reason: screen);
        }

        NavigatorState nav() => tester.state<NavigatorState>(find.byType(Navigator).first);
        Future<void> close() async {
          nav().pop();
          await tester.pump(const Duration(seconds: 1));
        }

        await expectClean('오늘');
        await tester.tap(find.text(tr('향수', 'Perfumes')).last, warnIfMissed: false);
        await expectClean('향수 목록');
        nav().push(perfumeDetailRoute(perfumeById('creed_aventus')!));
        await expectClean('향수 상세');
        await close();
        await tester.tap(find.text(tr('기록', 'Diary')).last, warnIfMissed: false);
        await expectClean('기록');
        showScentStatsSheet(nav().overlay!.context);
        await expectClean('통계');
        await close();
        showRecordSheet(nav().overlay!.context, initial: perfumeById('creed_aventus'));
        await expectClean('뿌리기');
        await close();
        showSettingsSheet(nav().overlay!.context);
        await expectClean('설정');
        await close();
        showPaywallSheet(nav().overlay!.context);
        await expectClean('PRO 안내');
        await close();

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      },
    );
  }
}
