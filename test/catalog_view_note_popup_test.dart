import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/data/note_descriptions.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 6, 9));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Finder _byType(String name) => find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

void main() {
  testWidgets('향수 탭: 목록 보기 버튼으로 카드 ↔ 목록을 바꾸고, 고른 형태를 기억한다', (tester) async {
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        weatherProvider.overrideWith(_StaticWeather.new),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const FragranceDiaryApp()),
    );
    await _settle(tester);
    await tester.tap(find.text('향수').last);
    await _settle(tester);
    expect(_byType('_PerfumeCard'), findsWidgets);
    expect(_byType('_PerfumeRow'), findsNothing);

    await tester.tap(find.bySemanticsLabel('목록으로 보기'));
    await _settle(tester);
    expect(_byType('_PerfumeRow'), findsWidgets);
    expect(_byType('_PerfumeCard'), findsNothing);
    expect(prefs.getBool('catalog_list_view_v1'), isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('노트를 누르면 한 줄 설명 팝업이 뜨고, 아무 데나 누르면 닫힌다', (tester) async {
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    await tester.binding.setSurfaceSize(const Size(360, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(home: PerfumeDetailScreen(perfume: perfumeById('lelabo_santal33')!)),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text('샌달우드'));
    await _settle(tester);
    expect(find.text(noteDescription('샌달우드')), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await _settle(tester);
    expect(find.text(noteDescription('샌달우드')), findsNothing);
    // 사전에 없는 노트도 계열 설명이 나온다.
    expect(noteDescription('없는 노트 이름').isNotEmpty, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
