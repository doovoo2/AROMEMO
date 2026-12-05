import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'weather_cities.dart';
import 'weather_recommender.dart';

const _nativeChannel = MethodChannel('com.fragrancediary/native');

/// 모바일/데스크톱(IO)용 실시간 위치(GPS) + Open-Meteo 날씨 조회.
/// - [manualCity]가 지정되면 해당 도시 좌표로 바로 조회합니다.
/// - [manualCity]가 null이면 Android 네이티브 GPS(`ACCESS_COARSE_LOCATION`)를 조회하고,
///   권한 거부·미지원 시 서울 기본 좌표로 안전하게 폴백합니다.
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
      final raw = await _nativeChannel
          .invokeMethod<Map<Object?, Object?>>('getCoarseLocation')
          // 처음 실행 때는 위치 권한 창이 떠서 사람이 누를 때까지 기다립니다(6초면 허용해도 서울로
          // 굳었음). 그동안 화면에는 계절 기본 날씨가 먼저 보이므로 길게 기다려도 막히지 않습니다.
          .timeout(const Duration(seconds: 30));
      final gpsLat = (raw?['lat'] as num?)?.toDouble();
      final gpsLon = (raw?['lon'] as num?)?.toDouble();
      if (gpsLat != null && gpsLon != null) {
        lat = gpsLat;
        lon = gpsLon;
        gotGps = true;
      }
    } catch (_) {
      // 테스트 환경·데스크톱·권한 거부 시 조용히 기본 도시 폴백
    }
  }

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
  try {
    // 개인정보 보호: 좌표를 소수 둘째 자리(약 1km)로 반올림해 전송
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': lat.toStringAsFixed(2),
      'longitude': lon.toStringAsFixed(2),
      'current': 'temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m',
      'timezone': 'auto',
    });
    final req = await client.getUrl(uri).timeout(const Duration(seconds: 4));
    final res = await req.close().timeout(const Duration(seconds: 4));
    if (res.statusCode != 200) return WeatherSnapshot.seasonalFallback(now);
    final body = await res
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 5));
    final json = jsonDecode(body) as Map<String, dynamic>;
    final cur = (json['current'] as Map?)?.cast<String, dynamic>();
    if (cur == null) return WeatherSnapshot.seasonalFallback(now);

    var locationName = manualCity != null
        ? (isEnglish ? manualCity.nameEn : manualCity.nameKo)
        : (gotGps ? (isEnglish ? 'My location' : '내 위치') : (isEnglish ? 'Seoul' : '서울'));

    if (gotGps) {
      try {
        final geoUri = Uri.https('api.bigdatacloud.net', '/data/reverse-geocode-client', {
          'latitude': lat.toStringAsFixed(2),
          'longitude': lon.toStringAsFixed(2),
          'localityLanguage': isEnglish ? 'en' : 'ko',
        });
        final gReq = await client.getUrl(geoUri).timeout(const Duration(seconds: 4));
        final gRes = await gReq.close().timeout(const Duration(seconds: 4));
        if (gRes.statusCode == 200) {
          final gBody = await gRes
              .transform(utf8.decoder)
              .join()
              .timeout(const Duration(seconds: 4));
          final g = jsonDecode(gBody) as Map<String, dynamic>;
          final locality = (g['locality'] as String?)?.trim() ?? '';
          final city = (g['city'] as String?)?.trim() ?? '';
          final sub = (g['principalSubdivision'] as String?)?.trim() ?? '';
          if (city.isNotEmpty) {
            locationName = city;
          } else if (locality.isNotEmpty) {
            locationName = locality;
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
  } finally {
    client.close(force: true);
  }
}
