import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FallbackWeatherController extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime.now());
}

class _CountingWeatherController extends WeatherController {
  int refreshCalls = 0;

  @override
  WeatherSnapshot build() => super.build();

  @override
  Future<bool> refresh({bool ask = true}) async {
    refreshCalls++;
    return true;
  }
}

WeatherSnapshot _snapshot({DateTime? fetchedAt, bool isLiveLocation = true, String? cityId}) =>
    WeatherSnapshot(
      locationName: 'Seoul',
      tempC: 21,
      humidity: 50,
      windKmh: 6,
      kind: WeatherKind.clear,
      isLiveLocation: isLiveLocation,
      cityId: cityId,
      fetchedAt: fetchedAt ?? DateTime.now(),
    );

Future<SprayLog> _saveRecord(
  WidgetTester tester, {
  required String? cityId,
  required WeatherSnapshot? cached,
  bool changeLanguage = false,
}) async {
  final initialPrefs = <String, Object>{AppLangController.storageKey: AppLang.ko.name};
  if (cityId != null) initialPrefs['weather_city_v1'] = cityId;
  SharedPreferences.setMockInitialValues(initialPrefs);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      weatherProvider.overrideWith(_FallbackWeatherController.new),
    ],
  );
  addTearDown(container.dispose);

  await tester.binding.setSurfaceSize(const Size(390, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  container.read(weatherCityProvider);
  container.read(weatherProvider);
  WeatherController.latest = cached;

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 860,
            child: RecordSheet(initial: perfumeById('creed_aventus')),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (changeLanguage) L.current = AppLang.ja;

  final clothes = find.byWidgetPredicate(
    (widget) =>
        widget.runtimeType.toString() == '_ExtraCounter' &&
        (widget as dynamic).part == BodyPart.clothes,
  );
  await tester.ensureVisible(clothes);
  await tester.tap(clothes);
  await tester.pumpAndSettle();
  final saveLabel = L.current == AppLang.ja ? '保存 · 1回' : '저장 · 1회';
  await tester.tap(find.text(saveLabel));
  await tester.pumpAndSettle();

  final saved = container.read(logsProvider).single;
  WeatherController.latest = null;
  await tester.pumpWidget(const SizedBox());
  return saved;
}

void _expectNoRecordedWeather(SprayLog log) {
  expect(log.weatherKind, isNull);
  expect(log.weatherTempC, isNull);
}

void main() {
  setUp(() {
    L.current = AppLang.ko;
    WeatherController.latest = null;
  });

  testWidgets('도시 변경 직후 이전 도시 날씨는 기록하지 않는다', (tester) async {
    final log = await _saveRecord(
      tester,
      cityId: 'busan',
      cached: _snapshot(cityId: 'seoul'),
    );
    _expectNoRecordedWeather(log);
  });

  testWidgets('날씨 조회 실패 뒤 계절 기본 날씨는 기록하지 않는다', (tester) async {
    final log = await _saveRecord(tester, cityId: 'seoul', cached: null);
    _expectNoRecordedWeather(log);
  });

  testWidgets('조회한 지 3시간이 넘은 날씨는 기록하지 않는다', (tester) async {
    final log = await _saveRecord(
      tester,
      cityId: 'seoul',
      cached: _snapshot(
        cityId: 'seoul',
        fetchedAt: DateTime.now().subtract(const Duration(hours: 3, seconds: 1)),
      ),
    );
    _expectNoRecordedWeather(log);
  });

  testWidgets('자동 위치 조회에서 위치 권한을 얻지 못했으면 서울 폴백을 기록하지 않는다', (tester) async {
    final log = await _saveRecord(tester, cityId: null, cached: _snapshot(isLiveLocation: false));
    _expectNoRecordedWeather(log);
  });

  testWidgets('언어만 바뀌고 도시가 같으면 3시간 이내 조회 결과를 기록한다', (tester) async {
    final log = await _saveRecord(
      tester,
      cityId: 'seoul',
      cached: _snapshot(cityId: 'seoul'),
      changeLanguage: true,
    );
    expect(log.weatherKind, WeatherKind.clear.name);
    expect(log.weatherTempC, 21);
    expect(log.weatherPlace, 'Seoul');
  });

  testWidgets('3시간 넘은 상태로 앱에 복귀하면 날씨를 다시 조회한다', (tester) async {
    WeatherController.autoFetch = true;
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: AppLang.ko.name});
    final prefs = await SharedPreferences.getInstance();
    late _CountingWeatherController controller;
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        weatherProvider.overrideWith(() {
          controller = _CountingWeatherController();
          return controller;
        }),
      ],
    );
    addTearDown(container.dispose);
    WeatherController.latest = _snapshot(
      fetchedAt: DateTime.now().subtract(const Duration(hours: 3, seconds: 1)),
    );

    container.read(weatherProvider);
    await tester.pump();
    expect(controller.refreshCalls, 1);
    controller.refreshCalls = 0;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(controller.refreshCalls, 1);
  });
}
