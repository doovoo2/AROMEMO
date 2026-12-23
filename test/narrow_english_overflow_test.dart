import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 18, 9));
}

void main() {
  tearDown(() => L.current = AppLang.ko);

  const narrowWidths = <Size>[
    Size(320, 568),
    Size(320, 1000),
    Size(330, 700),
    Size(335, 700),
    Size(340, 700),
  ];

  group('좁은 화면 향수 상세 평점·리뷰 제목 넘침 회귀', () {
    for (final size in narrowWidths) {
      testWidgets('영어 ${size.width.toInt()}×${size.height.toInt()}에서 향수 상세 끝까지 스크롤해도 넘치지 않는다', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({AppLangController.storageKey: AppLang.en.name});
        final prefs = await SharedPreferences.getInstance();
        await seedDiarySamplesOnce(prefs, now: DateTime(2026, 12, 18, 9));
        L.current = AppLang.en;

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = size;
        tester.view.padding = const FakeViewPadding(top: 20, bottom: 0);
        tester.view.viewPadding = const FakeViewPadding(top: 20, bottom: 0);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              weatherProvider.overrideWith(_StaticWeather.new),
            ],
            child: MaterialApp(
              theme: AppTheme.light(AppPreset.woody),
              home: PerfumeDetailScreen(perfume: sampleCatalog.first),
            ),
          ),
        );
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        for (var i = 0; i < 5; i++) {
          await tester.drag(find.byType(PerfumeDetailScreen), const Offset(0, -500));
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(find.text('Ratings · Reviews'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      }, variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android}));
    }
  });

  group('좁은 화면 기록 카드 상단 날짜·문구·버튼 넘침 회귀', () {
    for (final size in narrowWidths) {
      testWidgets('영어 ${size.width.toInt()}×${size.height.toInt()}에서 기록 카드 상단이 넘치지 않는다', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({AppLangController.storageKey: AppLang.en.name});
        final prefs = await SharedPreferences.getInstance();
        final now = DateTime.now();
        final store = PrefsDiaryStore(prefs);
        store.writeLogs([
          SprayLog(
            id: 'narrow_log_1',
            perfumeId: sampleCatalog.first.id,
            sprayedAt: DateTime(now.year, now.month, now.day - 5, 9, 30),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.neckL: 1, BodyPart.wristR: 2},
            tags: const ['상쾌함'],
            memo: 'Crisp morning test memo',
          ),
        ]);
        L.current = AppLang.en;

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = size;
        tester.view.padding = const FakeViewPadding(top: 20, bottom: 0);
        tester.view.viewPadding = const FakeViewPadding(top: 20, bottom: 0);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              diaryStoreProvider.overrideWithValue(store),
              weatherProvider.overrideWith(_StaticWeather.new),
            ],
            child: MaterialApp(
              theme: AppTheme.light(AppPreset.woody),
              home: const Scaffold(body: HistoryScreen()),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(find.byIcon(Icons.ios_share_rounded), findsOneWidget);
        expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      }, variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android}));
    }

    for (final lang in AppLang.values) {
      testWidgets('320×568 ${lang.name}에서도 향수 상세와 기록 화면이 넘치지 않는다', (tester) async {
        SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
        final prefs = await SharedPreferences.getInstance();
        await seedDiarySamplesOnce(prefs, now: DateTime.now());
        L.current = lang;

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 568);
        tester.view.padding = const FakeViewPadding(top: 20, bottom: 0);
        tester.view.viewPadding = const FakeViewPadding(top: 20, bottom: 0);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              weatherProvider.overrideWith(_StaticWeather.new),
            ],
            child: MaterialApp(
              theme: AppTheme.light(AppPreset.woody),
              home: PerfumeDetailScreen(perfume: sampleCatalog.first),
            ),
          ),
        );
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        for (var i = 0; i < 5; i++) {
          await tester.drag(find.byType(PerfumeDetailScreen), const Offset(0, -500));
          await tester.pump(const Duration(milliseconds: 200));
        }

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              weatherProvider.overrideWith(_StaticWeather.new),
            ],
            child: MaterialApp(
              theme: AppTheme.light(AppPreset.woody),
              home: const Scaffold(body: HistoryScreen()),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  });
}
