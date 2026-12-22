import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 12-22 점검 P7: 컬렉션이 비면 첫 화면이 다시 그려질 때마다 전체 향수를 채점하던 문제.
/// 결과는 그대로이고, 컬렉션·날씨·언어·향수 목록이 바뀔 때만 다시 계산하는지 봅니다.
class _SetWeather extends WeatherController {
  @override
  WeatherSnapshot build() => _weather(2, WeatherKind.clear);

  void set(WeatherSnapshot next) => state = next;
}

WeatherSnapshot _weather(double temp, WeatherKind kind, {int humidity = 50}) => WeatherSnapshot(
  locationName: '서울',
  tempC: temp,
  humidity: humidity,
  windKmh: 5,
  kind: kind,
  isLiveLocation: true,
  fetchedAt: DateTime(2026, 12, 22, 9),
);

List<Object> _flat(List<WeatherPerfumePick> picks) => [
  for (final p in picks) (p.perfume.id, p.rank, p.score, p.tag, p.reason),
];

/// 첫 화면의 추천 카드가 받은 추천.
List<WeatherPerfumePick> _shownPicks(WidgetTester tester) =>
    (tester.widget(
          find.byWidgetPredicate((w) => w.runtimeType.toString() == '_WeatherTop3Card'),
        ) as dynamic).picks
        as List<WeatherPerfumePick>;

/// 고치기 전 build 안에 있던 계산 그대로.
List<WeatherPerfumePick> _direct(ProviderContainer c) {
  final byId = c.read(catalogByIdProvider);
  final owned = [for (final id in c.read(collectionProvider)) ?byId[id]];
  return recommendTop3ByWeather(
    owned.isNotEmpty ? owned : byId.values.toList(),
    c.read(weatherProvider),
  );
}

void main() {
  testWidgets('컬렉션이 비었을 때도, 있을 때도 추천은 전체를 바로 채점한 결과와 같다', (tester) async {
    final c = await bootScreen(
      tester,
      const Scaffold(body: HomeScreen()),
      pro: free,
      weather: _SetWeather.new,
    );
    final weather = c.read(weatherProvider.notifier) as _SetWeather;
    final seen = <String>{};
    for (final collection in [
      <String>{},
      {ownedPerfume, 'byredo_blanche', 'mm_lazy_sunday', 'tf_oud_wood'},
    ]) {
      for (final id in collection) {
        c.read(collectionProvider.notifier).toggle(id);
      }
      expect(c.read(collectionProvider), collection);
      for (final w in [
        _weather(-3, WeatherKind.snow),
        _weather(4, WeatherKind.clear, humidity: 30),
        _weather(16, WeatherKind.partlyCloudy),
        _weather(18, WeatherKind.rain, humidity: 90),
        _weather(31, WeatherKind.clear, humidity: 80),
      ]) {
        weather.set(w);
        await tester.pump();
        final picks = _flat(_shownPicks(tester));
        expect(picks, hasLength(3));
        expect(picks, _flat(_direct(c)));
        seen.add(picks.join());
      }
    }
    expect(seen.length, greaterThan(6), reason: '날씨·컬렉션에 따라 실제로 달라지는지');
    await closeScreen(tester);
  });

  testWidgets('화면이 다시 그려지기만 하면 다시 채점하지 않고, 조건이 바뀌면 바로 다시 채점한다', (tester) async {
    final c = await bootScreen(
      tester,
      const Scaffold(body: HomeScreen()),
      pro: free,
      weather: _SetWeather.new,
    );
    final first = _shownPicks(tester);

    // 기록을 더해 첫 화면이 다시 그려져도 추천 조건은 그대로입니다.
    c
        .read(logsProvider.notifier)
        .add(
          SprayLog(
            id: 'a',
            perfumeId: ownedPerfume,
            sprayedAt: DateTime.now(),
            occasion: Occasion.custom,
            points: const {BodyPart.chest: 2},
          ),
        );
    await settle(tester, 3);
    expect(shown('1번 기록 · 총 2회'), findsOneWidget, reason: '첫 화면이 다시 그려짐');
    expect(identical(_shownPicks(tester), first), isTrue);

    (c.read(weatherProvider.notifier) as _SetWeather).set(_weather(31, WeatherKind.clear));
    await tester.pump();
    final hot = _shownPicks(tester);
    expect(_flat(hot), isNot(_flat(first)));
    expect(_flat(hot), _flat(_direct(c)));

    // 앱은 화면을 그릴 때 언어를 정합니다(app.dart). 날씨·컬렉션이 그대로여도 문구는 새 언어여야 합니다.
    L.current = AppLang.en;
    c.read(logsProvider.notifier).remove('a');
    await tester.pump();
    final en = _shownPicks(tester);
    expect(_flat(en), _flat(_direct(c)));
    expect(RegExp('[가-힣]').hasMatch(en.map((p) => '${p.tag}${p.reason}').join()), isFalse);

    c.read(collectionProvider.notifier).toggle('byredo_blanche');
    await tester.pump();
    expect(_shownPicks(tester).map((p) => p.perfume.id), ['byredo_blanche']);
    await closeScreen(tester);
  });
}
