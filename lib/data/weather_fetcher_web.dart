import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'weather_recommender.dart';

@JS('fetch')
external JSPromise<JSObject> _jsFetch(JSString url);

/// 웹 브라우저용 위치(GPS) + Open-Meteo 실시간 날씨 조회.
/// 위치 권한이 허용되면 현재 GPS 좌표와 한글 지명을 사용하고,
/// 거부되거나 시간 초과 시 서울 좌표로 안전하게 폴백합니다.
Future<WeatherSnapshot> fetchCurrentLocationWeather() async {
  final now = DateTime.now();
  var lat = 37.5665;
  var lon = 126.9780;
  var gotGps = false;

  // 1) 브라우저 Geolocation API로 현재 위치 요청 (최대 4초 대기)
  try {
    final pos = await _getBrowserPosition().timeout(const Duration(seconds: 4));
    if (pos != null) {
      lat = pos.$1;
      lon = pos.$2;
      gotGps = true;
    }
  } catch (_) {}

  // 개인정보: 좌표는 소수 둘째 자리(약 1km)로 줄여 외부 날씨·지명 서비스에 보냅니다.
  // 날씨와 동네 이름에는 이 정도면 충분하고, 집 위치처럼 정확한 좌표는 밖으로 나가지 않습니다.
  // 2) Open-Meteo 무료 실시간 날씨 API 호출
  try {
    final weatherUrl =
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${lat.toStringAsFixed(2)}&longitude=${lon.toStringAsFixed(2)}'
        '&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m'
        '&timezone=auto';
    final weatherText = await _fetchText(weatherUrl).timeout(const Duration(seconds: 6));
    if (weatherText == null) return WeatherSnapshot.seasonalFallback(now);
    final json = jsonDecode(weatherText) as Map<String, dynamic>;
    final cur = (json['current'] as Map?)?.cast<String, dynamic>();
    if (cur == null) return WeatherSnapshot.seasonalFallback(now);

    var locationName = gotGps ? '내 위치' : '서울';
    if (gotGps) {
      // 3) 한글 지명 역지오코딩(실패해도 날씨 표시는 그대로 유지)
      try {
        final geoUrl =
            'https://api.bigdatacloud.net/data/reverse-geocode-client'
            '?latitude=${lat.toStringAsFixed(2)}&longitude=${lon.toStringAsFixed(2)}'
            '&localityLanguage=ko';
        final geoText = await _fetchText(geoUrl).timeout(const Duration(seconds: 4));
        if (geoText != null) {
          final g = jsonDecode(geoText) as Map<String, dynamic>;
          final locality = (g['locality'] as String?)?.trim() ?? '';
          final city = (g['city'] as String?)?.trim() ?? '';
          final sub = (g['principalSubdivision'] as String?)?.trim() ?? '';
          if (locality.isNotEmpty) {
            locationName = locality;
          } else if (city.isNotEmpty) {
            locationName = city;
          } else if (sub.isNotEmpty) {
            locationName = sub;
          }
        }
      } catch (_) {}
    }

    return WeatherSnapshot(
      locationName: locationName,
      tempC: (cur['temperature_2m'] as num?)?.toDouble() ?? 14.0,
      humidity: (cur['relative_humidity_2m'] as num?)?.round() ?? 50,
      windKmh: (cur['wind_speed_10m'] as num?)?.toDouble() ?? 6.0,
      kind: WeatherKind.fromWmoCode((cur['weather_code'] as num?)?.toInt() ?? 0),
      isLiveLocation: gotGps,
      fetchedAt: now,
    );
  } catch (_) {
    return WeatherSnapshot.seasonalFallback(now);
  }
}

Future<(double, double)?> _getBrowserPosition() {
  final completer = Completer<(double, double)?>();
  try {
    final nav = globalContext['navigator'] as JSObject?;
    final geo = nav?['geolocation'] as JSObject?;
    if (geo == null) {
      completer.complete(null);
      return completer.future;
    }

    final onSuccess = ((JSObject pos) {
      if (completer.isCompleted) return;
      try {
        final coords = pos['coords'] as JSObject?;
        final lat = (coords?['latitude'] as JSNumber?)?.toDartDouble;
        final lon = (coords?['longitude'] as JSNumber?)?.toDartDouble;
        completer.complete(lat != null && lon != null ? (lat, lon) : null);
      } catch (_) {
        completer.complete(null);
      }
    }).toJS;

    final onError = ((JSAny? _) {
      if (!completer.isCompleted) completer.complete(null);
    }).toJS;

    final opts = JSObject();
    opts['timeout'] = 3500.toJS;
    opts['maximumAge'] = 300000.toJS;
    geo.callMethod('getCurrentPosition'.toJS, onSuccess, onError, opts);
  } catch (_) {
    if (!completer.isCompleted) completer.complete(null);
  }
  return completer.future;
}

Future<String?> _fetchText(String url) async {
  final res = await _jsFetch(url.toJS).toDart;
  final ok = (res['ok'] as JSBoolean?)?.toDart ?? false;
  if (!ok) return null;
  final textPromise = res.callMethod<JSPromise<JSString>>('text'.toJS);
  return (await textPromise.toDart).toDart;
}
