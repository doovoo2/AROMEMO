import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/record_weather_row.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 실제 조회 대신 정해 둔 결과를 돌려주는 날씨 컨트롤러.
class _FakeWeather extends WeatherController {
  int calls = 0;
  WeatherSnapshot? result;

  @override
  Future<bool> refresh({bool ask = true}) async {
    calls++;
    final next = result;
    final status = ref.read(weatherStatusProvider.notifier);
    if (next == null) {
      status.set(WeatherFetchStatus.failed);
      return false;
    }
    WeatherController.latest = next;
    state = next;
    status.set(WeatherFetchStatus.ready);
    return true;
  }
}

WeatherSnapshot _weather({String? cityId, bool live = false, String name = '부산'}) =>
    WeatherSnapshot(
      locationName: name,
      tempC: 5.9,
      humidity: 79,
      windKmh: 6,
      kind: WeatherKind.partlyCloudy,
      isLiveLocation: live,
      cityId: cityId,
      fetchedAt: DateTime.now(),
    );

void main() {
  setUp(() {
    L.current = AppLang.ko;
    WeatherController.autoFetch = true;
    WeatherController.latest = null;
  });
  tearDown(() {
    L.current = AppLang.ko;
    WeatherController.latest = null;
  });

  Future<_FakeWeather> pump(
    WidgetTester tester,
    Widget child, {
    WeatherSnapshot? result,
    String? cityId,
  }) async {
    final fake = _FakeWeather()..result = result;
    SharedPreferences.setMockInitialValues({'weather_city_v1': ?cityId});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          weatherProvider.overrideWith(() => fake),
        ],
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.values.first),
          home: Scaffold(body: child),
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(tester.takeException(), isNull);
    return fake;
  }

  testWidgets('기록 화면: 함께 저장될 날씨를 보여 주고, 열 때 한 번만 조회한다', (tester) async {
    final fake = await pump(tester, const RecordWeatherRow(), result: _weather(live: true));
    expect(find.text('⛅ 6° 구름 조금 · 부산'), findsOneWidget);
    expect(fake.calls, 1);
  });

  testWidgets('기록 화면: 위치를 못 찾으면 이유와 도시 고르기를 보여 준다', (tester) async {
    await pump(tester, const RecordWeatherRow(), result: _weather(name: '서울'));
    expect(find.text('위치를 찾지 못해 날씨 없이 저장돼요'), findsOneWidget);
    await tester.tap(find.text('도시 고르기'));
    await tester.pumpAndSettle();
    expect(find.text('날씨 위치 선택'), findsOneWidget);
  });

  testWidgets('자동 위치를 다시 선택하면 기본 서울 대신 실제 위치를 한 번 더 조회한다', (tester) async {
    final fake = await pump(tester, const RecordWeatherRow(), result: _weather(name: '서울'));
    await tester.tap(find.text('도시 고르기'));
    await tester.pumpAndSettle();
    fake.result = _weather(live: true);
    final before = fake.calls;
    await tester.tap(find.text('현재 위치 자동 (GPS)'));
    await tester.pumpAndSettle();
    expect(fake.calls, before + 1);
    expect(find.text('⛅ 6° 구름 조금 · 부산'), findsOneWidget);
  });

  testWidgets('기록 화면: 조회에 실패하면 다시 시도할 수 있다', (tester) async {
    final fake = await pump(tester, const RecordWeatherRow(), cityId: 'busan');
    expect(find.text('날씨를 받지 못해 날씨 없이 저장돼요'), findsOneWidget);
    fake.result = _weather(cityId: 'busan');
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('⛅ 6° 구름 조금 · 부산'), findsOneWidget);
  });

  testWidgets('첫 조회가 실패했으면 앱으로 돌아올 때 다시 조회한다', (tester) async {
    final fake = await pump(tester, const RecordWeatherRow());
    final before = fake.calls;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(fake.calls, before + 1);
  });

  testWidgets('홈: 받지 못한 날씨를 실제 값처럼 보여 주지 않는다', (tester) async {
    await pump(tester, const HomeScreen());
    expect(find.text('날씨를 받지 못했어요'), findsOneWidget);
    expect(find.textContaining('서울'), findsNothing);
    expect(find.textContaining('습도'), findsNothing);
    // 추천 문장에도 받지 않은 기온을 적지 않는다(계절로 고른 것이라고만 말한다).
    expect(find.textContaining('°'), findsNothing);
    expect(find.text('지금 계절에 어울리는 향이에요'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('홈: 위치를 몰라 서울로 조회했으면 기본 위치라고 표시한다', (tester) async {
    await pump(tester, const HomeScreen(), result: _weather(name: '서울'));
    // 좁은 폰에서는 뒤가 말줄임되므로 기온이 앞에 옵니다.
    expect(find.text('6° 구름 조금 · 서울(기본)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
