import 'dart:convert';
import 'dart:io';

import 'weather_recommender.dart';

/// 모바일/데스크톱(IO)용 실시간 날씨 조회 (Open-Meteo, 서울 기본 좌표 폴백).
Future<WeatherSnapshot> fetchCurrentLocationWeather() async {
  final now = DateTime.now();
  const lat = 37.5665;
  const lon = 126.9780;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
  try {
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
    return WeatherSnapshot(
      locationName: '서울',
      tempC: (cur['temperature_2m'] as num?)?.toDouble() ?? 14.0,
      humidity: (cur['relative_humidity_2m'] as num?)?.round() ?? 50,
      windKmh: (cur['wind_speed_10m'] as num?)?.toDouble() ?? 6.0,
      kind: WeatherKind.fromWmoCode((cur['weather_code'] as num?)?.toInt() ?? 0),
      isLiveLocation: false,
      fetchedAt: now,
    );
  } catch (_) {
    return WeatherSnapshot.seasonalFallback(now);
  } finally {
    client.close(force: true);
  }
}
