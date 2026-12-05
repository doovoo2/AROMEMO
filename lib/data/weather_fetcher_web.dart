import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'weather_cities.dart';
import 'weather_recommender.dart';

@JS('fetch')
external JSPromise<JSObject> _jsFetch(JSString url);

/// 웹 브라우저용 위치(GPS) + 수동 도시 선택 + Open-Meteo 실시간 날씨 조회.
Future<WeatherSnapshot> fetchCurrentLocationWeather({
  WeatherCity? manualCity,
  bool isEnglish = false,
}) async {
  final now = DateTime.now();
  var lat = manualCity?.lat ?? WeatherCity.seoul.lat;
  var lon = manualCity?.lon ?? WeatherCity.seoul.lon;
  var gotGps = false;

  if (manualCity == null) {
    try {
      final pos = await _getBrowserPosition().timeout(const Duration(seconds: 4));
      if (pos != null) {
        lat = pos.$1;
        lon = pos.$2;
        gotGps = true;
      }
    } catch (_) {}
  }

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

    var locationName = manualCity != null
        ? (isEnglish ? manualCity.nameEn : manualCity.nameKo)
        : (gotGps ? (isEnglish ? 'My location' : '내 위치') : (isEnglish ? 'Seoul' : '서울'));

    if (gotGps) {
      try {
        final geoUrl =
            'https://api.bigdatacloud.net/data/reverse-geocode-client'
            '?latitude=${lat.toStringAsFixed(2)}&longitude=${lon.toStringAsFixed(2)}'
            '&localityLanguage=${isEnglish ? 'en' : 'ko'}';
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
