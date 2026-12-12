import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import '../core/i18n.dart';
import 'weather_cities.dart';
import 'weather_recommender.dart';

const _maxWeatherResponseChars = 64 * 1024;

@JS('fetch')
external JSPromise<JSObject> _jsFetch(JSString url);

/// 웹 브라우저용 위치(GPS) + 수동 도시 선택 + Open-Meteo 실시간 날씨 조회.
///
/// 개인위치정보 보호 원칙에 따라 반올림한 좌표(~1km)는 날씨 API(`api.open-meteo.com`)로만
/// 전송하며, 지명 표시는 외부 역지오코딩 서비스 대신 내장 도시 목록 근접 매칭을 사용합니다.
Future<WeatherSnapshot?> fetchCurrentLocationWeather({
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
    if (weatherText == null) return null;
    final json = jsonDecode(weatherText) as Map<String, dynamic>;
    final cur = (json['current'] as Map?)?.cast<String, dynamic>();
    if (cur == null) return null;

    var locationName = manualCity != null
        ? tr(manualCity.nameKo, manualCity.nameEn)
        : (gotGps ? tr('내 위치', 'My location', '現在地') : tr('서울', 'Seoul', 'ソウル'));

    if (gotGps) {
      final nearest = _nearestKnownCity(lat, lon);
      if (nearest != null) {
        locationName = tr(nearest.nameKo, nearest.nameEn);
      }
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
    return null;
  }
}

/// 외부 역지오코딩 API 호출 없이 반경 ~80km 이내 대표 도시 이름을 단말기 내에서 찾습니다.
WeatherCity? _nearestKnownCity(double lat, double lon) {
  WeatherCity? best;
  var bestDistSq = double.infinity;
  for (final city in WeatherCity.all) {
    final dLat = city.lat - lat;
    final dLon = (city.lon - lon) * math.cos(lat * math.pi / 180.0);
    final distSq = dLat * dLat + dLon * dLon;
    if (distSq < bestDistSq) {
      bestDistSq = distSq;
      best = city;
    }
  }
  // 위도 1도 ≈ 111km → 0.72도 ≈ 80km 이내일 때만 도시명 사용
  return bestDistSq <= 0.72 * 0.72 ? best : null;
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
  final body = (await textPromise.toDart).toDart;
  if (body.length > _maxWeatherResponseChars) return null;
  return body;
}
