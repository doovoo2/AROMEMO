import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/open_link.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/record_weather_row.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/openweather_attribution.dart';
import 'package:fragrance_diary/widgets/weather_location_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot(
    locationName: '서울',
    tempC: 18,
    humidity: 55,
    windKmh: 7.2,
    kind: WeatherKind.clear,
    isLiveLocation: true,
    fetchedAt: DateTime(2026, 12, 15, 9),
  );
}

const _sizes = {
  'phone': Size(360, 740),
  'fold_cover': Size(372, 900),
  'fold_inner': Size(714, 832),
  'fold_ultra_inner': Size(757, 840),
  'fold_inner_landscape': Size(832, 714),
  'flip_main': Size(412, 1000),
  'flip_cover': Size(340, 330),
};

void main() {
  tearDown(() {
    L.current = AppLang.ko;
    openExternalOverride = null;
    WeatherController.latest = null;
  });

  Future<ProviderContainer> makeContainer({AppLang lang = AppLang.ko}) async {
    L.current = lang;
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
    final prefs = await SharedPreferences.getInstance();
    return ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        weatherProvider.overrideWith(_StaticWeather.new),
      ],
    );
  }

  testWidgets('OpenWeather 로고는 원본 비율을 유지하고 실제 보이는 높이가 14 논리 픽셀 이상이다', (tester) async {
    final container = await makeContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.values.first),
          home: const Scaffold(body: OpenWeatherAttribution()),
        ),
      ),
    );
    await tester.pump();
    final logoFinder = find.descendant(
      of: find.byType(OpenWeatherAttribution),
      matching: find.byType(Image),
    );
    final clipFinder = find.descendant(
      of: find.byType(OpenWeatherAttribution),
      matching: find.byType(ClipRect),
    );
    final imageSize = tester.getSize(logoFinder);
    final clipSize = tester.getSize(clipFinder);
    expect(
      imageSize.width / imageSize.height,
      closeTo(
        OpenWeatherAttribution.logoSourceWidth / OpenWeatherAttribution.logoSourceHeight,
        0.01,
      ),
    );
    final visibleHeight =
        imageSize.height *
        (OpenWeatherAttribution.logoVisibleHeightPx / OpenWeatherAttribution.logoSourceHeight);
    expect(visibleHeight, greaterThanOrEqualTo(14.0));
    expect(clipSize.height, greaterThanOrEqualTo(visibleHeight));
    expect(clipSize.width, greaterThanOrEqualTo(imageSize.width * (431 / 600)));
  });

  testWidgets('홈 날씨 카드·기록 날씨 줄·날씨 위치 시트에 출처 문구와 공식 로고가 있고 누르면 OpenWeather를 연다', (tester) async {
    final launched = <Uri>[];
    openExternalOverride = (uri) async {
      launched.add(uri);
      return true;
    };

    // 1) 홈 날씨 카드
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final c1 = await makeContainer();
    addTearDown(c1.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c1,
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.values.first),
          home: const Scaffold(body: HomeScreen()),
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final homeAttr = find.text(OpenWeatherAttribution.label);
    expect(homeAttr, findsOneWidget);
    final lightLogo = tester.widget<Image>(
      find.descendant(of: find.byType(OpenWeatherAttribution), matching: find.byType(Image)),
    );
    expect((lightLogo.image as AssetImage).assetName, OpenWeatherAttribution.lightLogoAsset);

    await tester.ensureVisible(homeAttr);
    await tester.tap(homeAttr);
    await tester.pump();
    expect(launched, [Uri.parse('https://openweathermap.org/')]);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));

    // 2) 기록 화면 날씨 줄 (다크 모드 로고도 함께 확인)
    launched.clear();
    final c2 = await makeContainer();
    addTearDown(c2.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c2,
        child: MaterialApp(
          theme: AppTheme.dark(AppPreset.values.first),
          home: const Scaffold(
            body: Padding(padding: EdgeInsets.all(16), child: RecordWeatherRow()),
          ),
        ),
      ),
    );
    await tester.pump();
    final rowAttr = find.text(OpenWeatherAttribution.label);
    expect(rowAttr, findsOneWidget);
    final darkLogo = tester.widget<Image>(
      find.descendant(of: find.byType(OpenWeatherAttribution), matching: find.byType(Image)),
    );
    expect((darkLogo.image as AssetImage).assetName, OpenWeatherAttribution.darkLogoAsset);

    await tester.tap(rowAttr);
    await tester.pump();
    expect(launched, [Uri.parse('https://openweathermap.org/')]);

    // 3) 날씨 위치 시트
    launched.clear();
    final c3 = await makeContainer();
    addTearDown(c3.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c3,
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.values.first),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => showWeatherLocationSheet(context, ref),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final sheetAttr = find.text(OpenWeatherAttribution.label);
    expect(sheetAttr, findsOneWidget);
    await tester.ensureVisible(sheetAttr);
    await tester.tap(sheetAttr);
    await tester.pump();
    expect(launched, [Uri.parse('https://openweathermap.org/')]);
    expect(tester.takeException(), isNull);
  });

  for (final sizeEntry in _sizes.entries) {
    for (final lang in AppLang.values) {
      for (final dark in [false, true]) {
        testWidgets('출처 표기 3곳 넘침 없음: ${sizeEntry.key} (${lang.name}, ${dark ? 'dark' : 'light'})', (
          tester,
        ) async {
          await tester.binding.setSurfaceSize(sizeEntry.value);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final theme = dark
              ? AppTheme.dark(AppPreset.values.first)
              : AppTheme.light(AppPreset.values.first);

          // 1) 홈 날씨 카드
          final homeContainer = await makeContainer(lang: lang);
          addTearDown(homeContainer.dispose);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: homeContainer,
              child: MaterialApp(
                theme: theme,
                home: const Scaffold(body: HomeScreen()),
              ),
            ),
          );
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
          final homeAttr = find.text(OpenWeatherAttribution.label);
          if (homeAttr.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              homeAttr,
              120,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pump();
          }
          expect(homeAttr, findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));

          // 2) 기록 날씨 줄 + 3) 날씨 위치 시트
          final container = await makeContainer(lang: lang);
          addTearDown(container.dispose);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: theme,
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Padding(padding: EdgeInsets.all(16), child: RecordWeatherRow()),
                        Consumer(
                          builder: (context, ref, _) => TextButton(
                            onPressed: () => showWeatherLocationSheet(context, ref),
                            child: const Text('open_sheet'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text(OpenWeatherAttribution.label), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('open_sheet'));
          await tester.pumpAndSettle();
          expect(find.text(OpenWeatherAttribution.label), findsWidgets);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
