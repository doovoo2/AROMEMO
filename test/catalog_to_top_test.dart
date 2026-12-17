import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

void main() {
  tearDown(() => L.current = AppLang.ko);

  Future<void> settle(WidgetTester tester, [int ms = 1500]) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
  }

  Future<ScrollPosition> openCatalog(WidgetTester tester, Size size, AppLang lang) async {
    SharedPreferences.setMockInitialValues({
      AppLangController.storageKey: lang.name,
      AuthController.onboardingKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        weatherProvider.overrideWith(_StaticWeather.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const FragranceDiaryApp()),
    );
    await settle(tester, 4000);
    await tester.tap(find.text(tr('향수', 'Perfumes')).last, warnIfMissed: false);
    await settle(tester);
    return tester
        .state<ScrollableState>(
          find.descendant(of: find.byType(CatalogScreen), matching: find.byType(Scrollable)).first,
        )
        .position;
  }

  final button = find.byKey(const ValueKey('catalog_to_top'));
  double opacity(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.ancestor(of: button, matching: find.byType(AnimatedOpacity)).first,
      )
      .opacity;

  for (final (size, lang) in const [
    (Size(411, 891), AppLang.ko),
    (Size(340, 330), AppLang.en),
    (Size(757, 840), AppLang.ja),
  ]) {
    testWidgets('맨 위로 버튼: 내리면 나타나고 누르면 한 번에 올라간다($size ${lang.name})', (tester) async {
      final position = await openCatalog(tester, size, lang);
      expect(opacity(tester), 0);

      position.jumpTo(position.maxScrollExtent * 0.8);
      await settle(tester);
      expect(opacity(tester), 1);
      expect(button.hitTestable(), findsOneWidget); // 아래 탭 바에 가리지 않음

      await tester.tap(button);
      await settle(tester, 600);
      expect(position.pixels, 0);
      expect(opacity(tester), 0);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('검색으로 목록이 짧아지면 맨 위로 버튼도 사라진다', (tester) async {
    final position = await openCatalog(tester, const Size(411, 891), AppLang.ko);
    position.jumpTo(position.viewportDimension * 1.2);
    await settle(tester);
    expect(opacity(tester), 1);
    tester.widget<TextField>(find.byType(TextField, skipOffstage: false).first).onChanged!(
      '없는향수zz',
    );
    await settle(tester);
    expect(opacity(tester), 0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('향수 상세: 여닫는 동안 유리 버튼은 흐림 없이 그리고, 다 열리면 표준으로 돌아온다', (tester) async {
    await openCatalog(tester, const Size(411, 891), AppLang.ko);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    Set<GlassQuality?> qualities() => {
      for (final b in tester.widgetList<GlassButton>(
        find.descendant(of: find.byType(PerfumeDetailScreen), matching: find.byType(GlassButton)),
      ))
        b.quality,
    };
    final perfume = ProviderScope.containerOf(nav.context).read(catalogProvider).first;
    nav.push(perfumeDetailRoute(perfume));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(qualities(), {GlassQuality.minimal});
    await settle(tester, 600);
    expect(qualities(), {GlassQuality.standard});
    expect(tester.binding.hasScheduledFrame, isFalse); // 첫 화면은 가만히 있으면 다시 그리지 않음
    nav.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(qualities(), {GlassQuality.minimal});
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
