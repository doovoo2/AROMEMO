import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/weather_cities.dart';
import 'package:fragrance_diary/data/weather_fetcher_stub.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';

class _Client extends Fake implements HttpClient {
  _Client(this.request);
  final _Request request;
  @override
  set connectionTimeout(Duration? value) {}
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => request;
  @override
  void close({bool force = false}) {}
}

class _Request extends Fake implements HttpClientRequest {
  _Request(this.body);
  final String body;
  @override
  bool followRedirects = true;
  @override
  Future<HttpClientResponse> close() async => _Response(body);
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.body);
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

Future<WeatherSnapshot?> _fetch(_Request request) => HttpOverrides.runZoned(
  () => fetchCurrentLocationWeather(manualCity: WeatherCity.seoul),
  createHttpClient: (_) => _Client(request),
);

void main() {
  const valid = {
    'temperature_2m': 0,
    'relative_humidity_2m': 70,
    'wind_speed_10m': 0,
    'weather_code': 0,
  };

  for (final key in valid.keys) {
    test('실측값이 없는 응답은 날씨로 저장하지 않는다 ($key)', () async {
      final request = _Request(
        jsonEncode({
          'current': {...valid, key: null},
        }),
      );
      expect(await _fetch(request), isNull);
    });
  }

  test('날씨 요청은 리디렉션을 따르지 않고 영하·0도와 무풍을 허용한다', () async {
    for (final temp in [0, -3]) {
      final request = _Request(
        jsonEncode({
          'current': {...valid, 'temperature_2m': temp},
        }),
      );
      final result = await _fetch(request);
      expect(result?.tempC, temp);
      expect(result?.kind, WeatherKind.clear);
      expect(request.followRedirects, isFalse);
    }
  });

  test('수동 도시와 ID가 같은 임시 날씨도 기록에 쓰지 않는다', () {
    final placeholder = WeatherSnapshot.seasonalFallback(DateTime.now()).withCityId('seoul');
    expect(weatherForRecording(snapshot: placeholder, selectedCity: WeatherCity.seoul), isNull);
  });
}
