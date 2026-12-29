import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/remote_settings.dart';
import 'package:fragrance_diary/data/weather_cities.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/record_weather_row.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/screen_boot.dart';

/// 휴대폰의 위치 허용 창은 사용자가 눌렀을 때만 뜹니다(12-28).
const _native = MethodChannel('com.fragrancediary/native');
const _askedKey = 'weather_location_asked_v1';

class _Key implements WeatherKeySource {
  const _Key(this.key);
  final String? key;
  @override
  Future<String?> openWeatherKey() async => key;
}

const _goodKey = _Key('abcdef0123456789abcdef0123456789');

/// 휴대폰 흉내: 위치를 허용했는지와, 물었을 때의 대답.
class _Phone {
  bool allowed = false;
  bool answer = true;
  int asked = 0;
  final places = <String>[];

  Future<Object?> call(MethodCall call) async {
    switch (call.method) {
      case 'hasLocationAccess':
        return allowed;
      case 'getCoarseLocation':
        if (!allowed) {
          asked++;
          allowed = answer;
        }
        return allowed ? {'lat': 35.18, 'lon': 129.08, 'stale': false} : null;
      case 'reverseGeocode':
        return '부산';
    }
    return null;
  }
}

class _Http extends HttpOverrides {
  _Http(this.phone);
  final _Phone phone;
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client(phone);
}

class _Client extends Fake implements HttpClient {
  _Client(this.phone);
  final _Phone phone;
  @override
  set connectionTimeout(Duration? value) {}
  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    phone.places.add(url.queryParameters['lat']!);
    return _Request();
  }

  @override
  void close({bool force = false}) {}
}

class _Request extends Fake implements HttpClientRequest {
  @override
  bool followRedirects = true;
  @override
  Future<HttpClientResponse> close() async => _Response();
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  @override
  int get statusCode => 200;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(
    utf8.encode('{"main":{"temp":19.0,"humidity":55},"wind":{"speed":2.0},"weather":[{"id":800}]}')
        as List<int>,
  ).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadKoreanFont);
  late _Phone phone;

  setUp(() {
    phone = _Phone();
    WeatherController.latest = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_native, phone.call);
    final before = HttpOverrides.current;
    HttpOverrides.global = _Http(phone);
    addTearDown(() {
      HttpOverrides.global = before;
      messenger.setMockMethodCallHandler(_native, null);
      WeatherController.latest = null;
      L.current = AppLang.ko;
    });
  });

  Future<(ProviderContainer, SharedPreferences)> container({
    WeatherKeySource key = _goodKey,
    Map<String, Object> saved = const {},
  }) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        weatherKeySourceProvider.overrideWithValue(key),
      ],
    );
    addTearDown(c.dispose);
    return (c, prefs);
  }

  group('조회', () {
    test('물어본 적이 없으면 저절로는 묻지도 조회하지도 않고 안내를 기다린다', () async {
      final (c, prefs) = await container();
      expect(await c.read(weatherProvider.notifier).refresh(ask: false), isNull);
      expect(c.read(weatherStatusProvider), WeatherFetchStatus.needsLocation);
      expect(phone.asked, 0);
      expect(phone.places, isEmpty, reason: '모르는 위치를 서울로 넘겨짚지 않는다');
      expect(prefs.containsKey(_askedKey), isFalse);
    });

    test('눌러서 허용하면 그 위치의 날씨를 받고, 다음부터는 저절로 받는다', () async {
      final (c, prefs) = await container();
      expect(await c.read(weatherProvider.notifier).refresh(), isTrue);
      expect(phone.asked, 1);
      expect(c.read(weatherProvider).isLiveLocation, isTrue);
      expect(await c.read(weatherProvider.notifier).refresh(ask: false), isTrue);
      expect(phone.asked, 1);
      expect(phone.places, ['35.18', '35.18']);

      // '이번만 허용'이 끝나면 다시 안내한다.
      phone.allowed = false;
      expect(prefs.containsKey(_askedKey), isFalse);
      await c.read(weatherProvider.notifier).refresh(ask: false);
      expect(c.read(weatherStatusProvider), WeatherFetchStatus.needsLocation);
      expect(phone.asked, 1);
    });

    test('거절했으면 저절로는 다시 묻지 않고 기본 도시로 받으며, 누르면 다시 묻는다', () async {
      phone.answer = false;
      final (c, prefs) = await container();
      expect(await c.read(weatherProvider.notifier).refresh(), isTrue);
      expect(phone.asked, 1);
      expect(prefs.getBool(_askedKey), isTrue);
      expect(await c.read(weatherProvider.notifier).refresh(ask: false), isTrue);
      expect(phone.asked, 1);
      expect(c.read(weatherStatusProvider), WeatherFetchStatus.ready);
      expect(c.read(weatherProvider).isLiveLocation, isFalse);
      expect(phone.places, ['37.57', '37.57']);
      await c.read(weatherProvider.notifier).refresh();
      expect(phone.asked, 2);
    });

    test('도시를 골랐으면 위치를 묻지 않고, 날씨 키가 없으면 물어본 것으로 치지 않는다', () async {
      final (city, _) = await container(saved: {'weather_city_v1': WeatherCity.seoul.id});
      expect(await city.read(weatherProvider.notifier).refresh(ask: false), isTrue);
      expect(phone.asked, 0);

      final (noKey, prefs) = await container(key: const _Key(null));
      expect(await noKey.read(weatherProvider.notifier).refresh(), isFalse);
      expect(phone.asked, 0);
      expect(prefs.containsKey(_askedKey), isFalse);
    });
  });

  group('화면', () {
    Future<ProviderContainer> open(
      WidgetTester tester,
      Widget home, {
      AppLang lang = AppLang.ko,
      Size size = const Size(390, 844),
      double text = 1,
    }) async {
      WeatherController.autoFetch = true;
      final c = await bootScreen(
        tester,
        home,
        lang: lang,
        size: size,
        text: text,
        overrides: [weatherKeySourceProvider.overrideWithValue(_goodKey)],
      );
      await settle(tester, 3);
      return c;
    }

    testWidgets('홈: 까닭과 단추를 보여 주고, 누르면 한 번 묻고 그 위치의 날씨로 바뀐다', (tester) async {
      final c = await open(tester, const HomeScreen());
      expect(phone.asked, 0);
      expect(shownText('위치 정하기'), findsOneWidget);
      expect(find.byTooltip('날씨 새로고침'), findsNothing);
      final use = find.byKey(const Key('weather_use_location'));
      await tester.ensureVisible(use);
      await settle(tester, 2);
      await tester.tap(use);
      await settle(tester, 4);
      expect(phone.asked, 1);
      expect(phone.places, ['35.18']);
      expect(use, findsNothing);
      expect(shownText('19° 맑음 · 부산'), findsOneWidget);
      expect(shownText('부산 날씨로 새로 고쳤어요'), findsOneWidget);
      expect(c.read(weatherProvider).kind, WeatherKind.clear);
      await closeScreen(tester);
    });

    testWidgets('홈: 거절하면 서울 날씨를 기본이라고 밝히고, 안내를 되풀이하지 않는다', (tester) async {
      phone.answer = false;
      await open(tester, const HomeScreen());
      final use = find.byKey(const Key('weather_use_location'));
      await tester.ensureVisible(use);
      await settle(tester, 2);
      await tester.tap(use);
      await settle(tester, 4);
      expect(shownText('서울(기본)'), findsOneWidget);
      expect(shownText('위치를 찾지 못해 서울 날씨로'), findsOneWidget);
      expect(use, findsNothing);
      await closeScreen(tester);
    });

    testWidgets('기록 창의 날씨 줄: 열기만 해서는 묻지 않고, 위치 정하기에서 고르면 한 번만 조회한다', (tester) async {
      await open(tester, const Scaffold(body: RecordWeatherRow()));
      expect(phone.asked, 0);
      expect(shownText('위치를 정하면 날씨도 함께 저장돼요'), findsOneWidget);
      await tester.tap(find.text('위치 정하기'));
      await settle(tester, 4);
      await tester.tap(shownText('현재 위치 자동 (GPS)'));
      await settle(tester, 4);
      expect(phone.asked, 1);
      expect(phone.places, ['35.18']);
      expect(shownText('19° 맑음 · 부산'), findsOneWidget);

      // 도시로 바꿨다가 현재 위치로 돌아와도 한 번씩만 조회한다.
      for (final (label, lat) in [('부산', null), ('현재 위치 자동 (GPS)', '35.18')]) {
        phone.places.clear();
        await tester.tap(find.text('변경'));
        await settle(tester, 4);
        await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: shownText(label)));
        await settle(tester, 4);
        expect(phone.places, hasLength(1), reason: label);
        if (lat != null) expect(phone.places.single, lat);
      }
      expect(phone.asked, 1);
      await closeScreen(tester);
    });

    for (final lang in AppLang.values) {
      for (final (size, text) in const [
        (Size(320, 568), 1.0),
        (Size(320, 568), 1.6),
        (Size(390, 844), 1.0),
      ]) {
        testWidgets('안내가 넘치지 않는다 (${lang.name} ${size.width.toInt()} ×$text)', (tester) async {
          await open(tester, const HomeScreen(), lang: lang, size: size, text: text);
          final use = find.byKey(const Key('weather_use_location'));
          // 좁은 화면에서 글자를 크게 쓰면 첫 카드가 길어져, 날씨 안내는 조금 내려야 보인다.
          if (use.evaluate().isEmpty) {
            await tester.scrollUntilVisible(use, 120, scrollable: find.byType(Scrollable).first);
          }
          expect(use, findsOneWidget);
          await tester.ensureVisible(use);
          await settle(tester, 2);
          expect(tester.takeException(), isNull);
          expect(tester.getRect(use).right, lessThanOrEqualTo(size.width - 20));
          await closeScreen(tester);
          await open(
            tester,
            const Scaffold(body: RecordWeatherRow()),
            lang: lang,
            size: size,
            text: text,
          );
          expect(tester.takeException(), isNull);
          await closeScreen(tester);
        });
      }
    }
  });
}
