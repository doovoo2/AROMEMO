import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/weather_cities.dart';
import 'package:fragrance_diary/data/weather_fetcher_stub.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';

const _validApiKey = '0123456789abcdef0123456789abcdef';

class _Client extends Fake implements HttpClient {
  _Client(this.onGetUrl);
  final Future<HttpClientRequest> Function(Uri url) onGetUrl;

  @override
  set connectionTimeout(Duration? value) {}

  @override
  Future<HttpClientRequest> getUrl(Uri url) => onGetUrl(url);

  @override
  void close({bool force = false}) {}
}

class _Request extends Fake implements HttpClientRequest {
  _Request(this.body, {this.statusCode = 200});
  final String body;
  final int statusCode;

  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async => _Response(body, statusCode: statusCode);
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.body, {this.statusCode = 200});
  final String body;

  @override
  final int statusCode;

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

Map<String, dynamic> _openWeatherJson({
  Object? temp = 18.5,
  Object? humidity = 64,
  Object? windSpeed = 2.5,
  Object? conditionId = 800,
}) => {
  'main': {'temp': temp, 'humidity': humidity},
  'wind': {'speed': windSpeed},
  'weather': [
    {'id': conditionId},
  ],
};

Future<WeatherSnapshot?> _fetch(
  _Request request, {
  String? apiKey = _validApiKey,
  List<Uri>? requestedUris,
}) => HttpOverrides.runZoned(
  () => fetchCurrentLocationWeather(apiKey: apiKey, manualCity: WeatherCity.seoul),
  createHttpClient: (_) => _Client((url) async {
    requestedUris?.add(url);
    return request;
  }),
);

void main() {
  test('정상 OpenWeather 응답을 기온·습도·풍속(m/s×3.6)·날씨 종류로 변환한다', () async {
    final uris = <Uri>[];
    final request = _Request(
      jsonEncode(_openWeatherJson(temp: 22.4, humidity: 58, windSpeed: 3.5, conditionId: 801)),
    );
    final result = await _fetch(request, requestedUris: uris);

    expect(result, isNotNull);
    expect(result!.tempC, 22.4);
    expect(result.humidity, 58);
    expect(result.windKmh, closeTo(12.6, 1e-9));
    expect(result.kind, WeatherKind.partlyCloudy);
    expect(request.followRedirects, isFalse);

    expect(uris, hasLength(1));
    final uri = uris.single;
    expect(uri.scheme, 'https');
    expect(uri.host, 'api.openweathermap.org');
    expect(uri.path, '/data/2.5/weather');
    expect(uri.queryParameters['lat'], WeatherCity.seoul.lat.toStringAsFixed(2));
    expect(uri.queryParameters['lon'], WeatherCity.seoul.lon.toStringAsFixed(2));
    expect(uri.queryParameters['appid'], _validApiKey);
    expect(uri.queryParameters['units'], 'metric');
    expect(uri.queryParameters.containsKey('lang'), isFalse);
  });

  test('날씨 요청은 리디렉션을 따르지 않고 영하·0도와 무풍을 허용한다', () async {
    for (final temp in [0, -3.5]) {
      final request = _Request(
        jsonEncode(_openWeatherJson(temp: temp, humidity: 70, windSpeed: 0, conditionId: 800)),
      );
      final result = await _fetch(request);
      expect(result?.tempC, temp.toDouble());
      expect(result?.windKmh, 0.0);
      expect(result?.kind, WeatherKind.clear);
      expect(request.followRedirects, isFalse);
    }
  });

  test('필드 누락·문자열 숫자·NaN·범위 위반·빈 weather 배열은 null로 거부한다', () {
    final now = DateTime(2026, 12, 15, 9);
    WeatherSnapshot? parse(Map<String, dynamic> json) => WeatherSnapshot.fromOpenWeather(
      json,
      locationName: '서울',
      isLiveLocation: false,
      fetchedAt: now,
    );

    final invalidPayloads = <String, Map<String, dynamic>>{
      'main 누락': {
        'wind': {'speed': 1.0},
        'weather': [
          {'id': 800},
        ],
      },
      'wind 누락': {
        'main': {'temp': 10, 'humidity': 50},
        'weather': [
          {'id': 800},
        ],
      },
      'weather 누락': {
        'main': {'temp': 10, 'humidity': 50},
        'wind': {'speed': 1.0},
      },
      'weather 빈 배열': {
        'main': {'temp': 10, 'humidity': 50},
        'wind': {'speed': 1.0},
        'weather': <Object?>[],
      },
      'temp 누락': _openWeatherJson(temp: null),
      'humidity 누락': _openWeatherJson(humidity: null),
      'wind.speed 누락': _openWeatherJson(windSpeed: null),
      'weather[0].id 누락': _openWeatherJson(conditionId: null),
      'temp 문자열 숫자': _openWeatherJson(temp: '15.2'),
      'humidity 문자열 숫자': _openWeatherJson(humidity: '60'),
      'wind.speed 문자열 숫자': _openWeatherJson(windSpeed: '2.0'),
      'weather[0].id 문자열 숫자': _openWeatherJson(conditionId: '800'),
      'temp NaN': _openWeatherJson(temp: double.nan),
      'temp Infinity': _openWeatherJson(temp: double.infinity),
      'humidity NaN': _openWeatherJson(humidity: double.nan),
      'wind.speed NaN': _openWeatherJson(windSpeed: double.nan),
      'humidity 101': _openWeatherJson(humidity: 101),
      'humidity -1': _openWeatherJson(humidity: -1),
      '음수 풍속': _openWeatherJson(windSpeed: -0.1),
      '소수 id': _openWeatherJson(conditionId: 800.5),
    };

    for (final entry in invalidPayloads.entries) {
      expect(parse(entry.value), isNull, reason: entry.key);
    }
  });

  test('OpenWeather condition ID 경계값을 설계 표대로 분류하고 정의되지 않은 값은 거부한다', () {
    final cases = <int, WeatherKind?>{
      199: null,
      200: WeatherKind.storm,
      299: WeatherKind.storm,
      300: WeatherKind.rain,
      399: WeatherKind.rain,
      400: null,
      500: WeatherKind.rain,
      511: WeatherKind.rain,
      599: WeatherKind.rain,
      600: WeatherKind.snow,
      699: WeatherKind.snow,
      700: WeatherKind.fog,
      701: WeatherKind.fog,
      741: WeatherKind.fog,
      771: WeatherKind.storm,
      781: WeatherKind.storm,
      799: WeatherKind.fog,
      800: WeatherKind.clear,
      801: WeatherKind.partlyCloudy,
      802: WeatherKind.partlyCloudy,
      803: WeatherKind.cloudy,
      804: WeatherKind.cloudy,
      805: null,
      900: null,
    };

    final now = DateTime(2026, 12, 15, 9);
    for (final entry in cases.entries) {
      expect(WeatherKind.fromOpenWeatherId(entry.key), entry.value, reason: 'id=${entry.key}');
      final snapshot = WeatherSnapshot.fromOpenWeather(
        _openWeatherJson(conditionId: entry.key),
        locationName: '서울',
        isLiveLocation: false,
        fetchedAt: now,
      );
      if (entry.value == null) {
        expect(snapshot, isNull, reason: 'id=${entry.key}는 응답 거부');
      } else {
        expect(snapshot?.kind, entry.value, reason: 'id=${entry.key}');
      }
    }
  });

  test('HTTP 401·404·429 응답은 재시도 없이 즉시 null을 반환한다', () async {
    for (final status in [401, 404, 429]) {
      var attempts = 0;
      final result = await HttpOverrides.runZoned(
        () => fetchCurrentLocationWeather(apiKey: _validApiKey, manualCity: WeatherCity.seoul),
        createHttpClient: (_) => _Client((_) async {
          attempts++;
          return _Request('{"cod":$status}', statusCode: status);
        }),
      );
      expect(result, isNull, reason: 'HTTP $status');
      expect(attempts, 1, reason: 'HTTP $status는 재시도하지 않음');
    }
  });

  test('기존 기록에 저장된 weatherKind 문자열 7개가 그대로 읽힌다', () {
    const storedNames = ['clear', 'partlyCloudy', 'cloudy', 'fog', 'rain', 'snow', 'storm'];
    expect(WeatherKind.values.map((k) => k.name).toList(), storedNames);
    for (final name in storedNames) {
      final log = SprayLog(
        id: 'log-$name',
        perfumeId: 'creed_aventus',
        sprayedAt: DateTime(2026, 12, 15, 9),
        occasion: Occasion.goingOut,
        points: const {BodyPart.wristL: 1},
        weatherKind: name,
      );
      expect(WeatherKind.ofLog(log)?.name, name);
    }
  });

  test('수동 도시와 ID가 같은 임시 날씨도 기록에 쓰지 않는다', () {
    final placeholder = WeatherSnapshot.seasonalFallback(DateTime.now()).withCityId('seoul');
    expect(weatherForRecording(snapshot: placeholder, selectedCity: WeatherCity.seoul), isNull);
  });
}
