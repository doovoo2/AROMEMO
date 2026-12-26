import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/remote_settings.dart';
import 'package:fragrance_diary/data/weather_cities.dart';
import 'package:fragrance_diary/data/weather_fetcher_stub.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _validKey = 'abcdef0123456789abcdef0123456789';
const _nativeChannel = MethodChannel('com.fragrancediary/native');

class _FakeKeySource implements WeatherKeySource {
  _FakeKeySource(this.key);
  final String? key;
  int calls = 0;

  @override
  Future<String?> openWeatherKey() async {
    calls++;
    return key;
  }
}

class _MutableKeySource implements WeatherKeySource {
  String? key;
  int calls = 0;

  @override
  Future<String?> openWeatherKey() async {
    calls++;
    return key;
  }
}

class _FakeRemoteConfig extends Fake implements FirebaseRemoteConfig {
  _FakeRemoteConfig({this.activatedValue, this.fetchedValue, this.failFetch = false});

  String? activatedValue;
  String? fetchedValue;
  bool failFetch;

  RemoteConfigSettings? appliedSettings;
  Map<String, dynamic>? appliedDefaults;
  int ensureInitializedCalls = 0;
  int fetchAndActivateCalls = 0;

  @override
  Future<void> ensureInitialized() async {
    ensureInitializedCalls++;
  }

  @override
  Future<void> setConfigSettings(RemoteConfigSettings remoteConfigSettings) async {
    appliedSettings = remoteConfigSettings;
  }

  @override
  Future<void> setDefaults(Map<String, dynamic> defaultParameters) async {
    appliedDefaults = Map<String, dynamic>.from(defaultParameters);
  }

  @override
  Future<bool> fetchAndActivate() async {
    fetchAndActivateCalls++;
    if (failFetch) {
      throw Exception('offline');
    }
    if (fetchedValue != null) {
      activatedValue = fetchedValue;
      return true;
    }
    return false;
  }

  @override
  String getString(String key) {
    if (activatedValue != null) return activatedValue!;
    final def = appliedDefaults?[key];
    return def is String ? def : '';
  }
}

class _HttpClient extends Fake implements HttpClient {
  _HttpClient(this.onGet);
  final Future<HttpClientRequest> Function(Uri uri) onGet;

  @override
  set connectionTimeout(Duration? value) {}

  @override
  Future<HttpClientRequest> getUrl(Uri url) => onGet(url);

  @override
  void close({bool force = false}) {}
}

class _HttpRequest extends Fake implements HttpClientRequest {
  _HttpRequest(this.body);
  final String body;

  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async => _HttpResponse(body);
}

class _HttpResponse extends Stream<List<int>> implements HttpClientResponse {
  _HttpResponse(this.body);
  final String body;

  @override
  int get statusCode => 200;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream.value(utf8.encode(body) as List<int>)
          .listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _sampleBody =
    '{"main":{"temp":19.0,"humidity":55},"wind":{"speed":2.0},"weather":[{"id":800}]}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    WeatherController.latest = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _nativeChannel,
      null,
    );
  });

  group('키 없음·형식 위반 시 위치를 읽지 않는다', () {
    for (final entry in <String, String?>{
      'null': null,
      '빈 문자열': '',
      '공백만': '   ',
      '16자 미만': 'abc123456789012',
      '64자 초과': 'a' * 65,
      '허용되지 않은 기호 포함': 'abcdef0123456789&units=imperial',
    }.entries) {
      test('WeatherController: 키(${entry.key})이면 GPS 조회 0회·네트워크 0회로 실패한다', () async {
        var locationCalls = 0;
        var httpCalls = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          _nativeChannel,
          (call) async {
            if (call.method == 'getCoarseLocation' || call.method == 'reverseGeocode') {
              locationCalls++;
            }
            return {'lat': 35.18, 'lon': 129.08};
          },
        );

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final fakeSource = _FakeKeySource(entry.value);
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            weatherKeySourceProvider.overrideWithValue(fakeSource),
          ],
        );
        addTearDown(container.dispose);

        final ok = await HttpOverrides.runZoned(
          () => container.read(weatherProvider.notifier).refresh(),
          createHttpClient: (_) => _HttpClient((_) async {
            httpCalls++;
            return _HttpRequest(_sampleBody);
          }),
        );

        expect(ok, isFalse);
        expect(container.read(weatherStatusProvider), WeatherFetchStatus.failed);
        expect(locationCalls, 0);
        expect(httpCalls, 0);
        expect(fakeSource.calls, 1);
      });
    }

    test('fetchCurrentLocationWeather 직접 호출도 키가 무효하면 위치를 읽지 않는다', () async {
      var locationCalls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        _nativeChannel,
        (call) async {
          locationCalls++;
          return {'lat': 35.18, 'lon': 129.08};
        },
      );

      for (final bad in [null, '', '   ', 'short', 'bad key with spaces!!']) {
        expect(await fetchCurrentLocationWeather(apiKey: bad), isNull);
      }
      expect(locationCalls, 0);
    });
  });

  test('유효한 키면 날씨를 조회하고, 새로고침을 여러 번 해도 키 공급자는 실행당 한 번만 불린다', () async {
    var locationCalls = 0;
    var httpCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _nativeChannel,
      (call) async {
        if (call.method == 'getCoarseLocation') {
          locationCalls++;
          return {'lat': 35.1796, 'lon': 129.0756};
        }
        if (call.method == 'reverseGeocode') return '부산';
        return null;
      },
    );

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final fakeSource = _FakeKeySource('  $_validKey  ');
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        weatherKeySourceProvider.overrideWithValue(fakeSource),
      ],
    );
    addTearDown(container.dispose);

    await HttpOverrides.runZoned(
      () async {
        final first = await container.read(weatherProvider.notifier).refresh();
        expect(first, isTrue);
        expect(container.read(weatherStatusProvider), WeatherFetchStatus.ready);
        expect(container.read(weatherProvider).kind, WeatherKind.clear);
        expect(container.read(weatherProvider).locationName, '부산');
        expect(container.read(weatherProvider).windKmh, closeTo(7.2, 1e-9));

        container.read(weatherCityProvider.notifier).select(WeatherCity.seoul);
        final second = await container.read(weatherProvider.notifier).refresh();
        expect(second, isTrue);
      },
      createHttpClient: (_) => _HttpClient((_) async {
        httpCalls++;
        return _HttpRequest(_sampleBody);
      }),
    );

    expect(locationCalls, 1);
    expect(httpCalls, 2);
    expect(fakeSource.calls, 1);
  });

  test('키가 없어 실패한 뒤 키가 생기면 다음 새로고침에서 날씨를 받는다', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _nativeChannel,
      (call) async => call.method == 'getCoarseLocation' ? {'lat': 37.57, 'lon': 126.98} : null,
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final source = _MutableKeySource();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        weatherKeySourceProvider.overrideWithValue(source),
      ],
    );
    addTearDown(container.dispose);

    await HttpOverrides.runZoned(() async {
      expect(await container.read(weatherProvider.notifier).refresh(), isFalse);
      source.key = _validKey;
      expect(await container.read(weatherProvider.notifier).refresh(), isTrue);
      expect(container.read(weatherStatusProvider), WeatherFetchStatus.ready);
    }, createHttpClient: (_) => _HttpClient((_) async => _HttpRequest(_sampleBody)));
    expect(source.calls, 2);
  });

  test('지금 위치를 못 찾아 오래된 위치로 받은 날씨는 보여만 주고 기록에는 남기지 않는다', () async {
    for (final stale in [true, false]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        _nativeChannel,
        (call) async => call.method == 'getCoarseLocation'
            ? {'lat': 35.18, 'lon': 129.08, 'stale': stale}
            : '부산',
      );
      final snapshot = await HttpOverrides.runZoned(
        () => fetchCurrentLocationWeather(apiKey: _validKey),
        createHttpClient: (_) => _HttpClient((_) async => _HttpRequest(_sampleBody)),
      );
      expect(snapshot!.locationName, '부산');
      expect(snapshot.isStaleLocation, stale);
      final recorded = weatherForRecording(
        snapshot: snapshot,
        selectedCity: null,
        now: snapshot.fetchedAt.add(const Duration(minutes: 1)),
      );
      expect(recorded, stale ? isNull : same(snapshot));
    }
  });

  testWidgets('권한 창을 30초 넘게 두었다가 허용해도 실제 위치로 다시 받는다', (tester) async {
    final permission = Completer<Object?>();
    var locationCalls = 0;
    final places = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_nativeChannel, (call) {
      if (call.method == 'getCoarseLocation') {
        locationCalls++;
        return permission.future;
      }
      return Future.value('부산');
    });
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        weatherKeySourceProvider.overrideWithValue(_FakeKeySource(_validKey)),
      ],
    );
    addTearDown(container.dispose);

    await HttpOverrides.runZoned(
      () async {
        unawaited(container.read(weatherProvider.notifier).refresh());
        await tester.pump(const Duration(seconds: 31));
        await tester.pump(const Duration(seconds: 1));
        expect(container.read(weatherProvider).isLiveLocation, isFalse);

        permission.complete({'lat': 35.18, 'lon': 129.08, 'stale': false});
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
      },
      createHttpClient: (_) => _HttpClient((uri) async {
        places.add(uri.queryParameters['lat'] ?? '');
        return _HttpRequest(_sampleBody);
      }),
    );
    expect(locationCalls, 2);
    expect(places, hasLength(2));
    expect(double.parse(places.last), closeTo(35.18, 0.01));
    expect(container.read(weatherProvider).locationName, '부산');
    expect(container.read(weatherProvider).isLiveLocation, isTrue);
  });

  group('FirebaseWeatherKeySource', () {
    test('미지원 플랫폼에서는 Firebase에 연결하지 않고 즉시 null을 반환한다', () async {
      var connectCalls = 0;
      final source = FirebaseWeatherKeySource(
        isSupported: () => false,
        connect: () async {
          connectCalls++;
          return _FakeRemoteConfig();
        },
      );
      expect(await source.openWeatherKey(), isNull);
      expect(connectCalls, 0);
    });

    test('5초 제한·1시간 간격·빈 기본값을 설정하고 실행당 한 번만 fetchAndActivate를 부른다', () async {
      final rc = _FakeRemoteConfig(fetchedValue: ' $_validKey\n');
      final source = FirebaseWeatherKeySource(isSupported: () => true, connect: () async => rc);

      expect(await source.openWeatherKey(), _validKey);
      expect(await source.openWeatherKey(), _validKey);

      expect(rc.ensureInitializedCalls, 1);
      expect(rc.fetchAndActivateCalls, 1);
      expect(rc.appliedSettings?.fetchTimeout, const Duration(seconds: 5));
      expect(rc.appliedSettings?.minimumFetchInterval, const Duration(hours: 1));
      expect(rc.appliedDefaults, const {'openweather_api_key': '', 'ads_enabled': false});
    });

    test('오프라인으로 fetchAndActivate가 실패해도 이전에 활성화된 키가 있으면 그대로 쓴다', () async {
      final rc = _FakeRemoteConfig(activatedValue: _validKey, failFetch: true);
      final source = FirebaseWeatherKeySource(isSupported: () => true, connect: () async => rc);

      expect(await source.openWeatherKey(), _validKey);
      expect(rc.fetchAndActivateCalls, 1);
    });

    test('첫 실행 오프라인이면 기본값(빈 문자열)을 읽어 null을 반환한다', () async {
      final rc = _FakeRemoteConfig(failFetch: true);
      final source = FirebaseWeatherKeySource(isSupported: () => true, connect: () async => rc);

      expect(await source.openWeatherKey(), isNull);
    });

    test('키를 받지 못했으면 다음 호출 때 다시 가져오고, 받은 뒤에는 다시 가져오지 않는다', () async {
      final rc = _FakeRemoteConfig(failFetch: true);
      final source = FirebaseWeatherKeySource(isSupported: () => true, connect: () async => rc);

      expect(await source.openWeatherKey(), isNull);
      rc
        ..failFetch = false
        ..fetchedValue = _validKey;
      expect(await source.openWeatherKey(), _validKey);
      expect(await source.openWeatherKey(), _validKey);
      expect(rc.fetchAndActivateCalls, 2);
    });

    test('Firebase 초기화 실패 시 예외를 던지지 않고 null을 반환한다', () async {
      final source = FirebaseWeatherKeySource(
        isSupported: () => true,
        connect: () async => throw StateError('no firebase config'),
      );

      expect(await source.openWeatherKey(), isNull);
    });
  });
}
