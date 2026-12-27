import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../core/i18n.dart';
import '../core/remote_settings.dart';
import 'weather_cities.dart';
import 'weather_recommender.dart';

const _nativeChannel = MethodChannel('com.fragrancediary/native');

const _maxWeatherResponseBytes = 64 * 1024;

Future<String?> _readBoundedUtf8(HttpClientResponse res) async {
  final chunks = <int>[];
  await for (final chunk in res) {
    if (chunks.length + chunk.length > _maxWeatherResponseBytes) return null;
    chunks.addAll(chunk);
  }
  return utf8.decode(chunks);
}

/// 위치를 읽어도 되는지. 허용 창은 띄우지 않습니다. 확인할 수 없는 환경(테스트·데스크톱)은 막지 않습니다.
Future<bool> hasLocationAccess() async {
  try {
    return await _nativeChannel.invokeMethod<bool>('hasLocationAccess') ?? true;
  } catch (_) {
    return true;
  }
}

/// 모바일/데스크톱(IO)용 실시간 위치(GPS) + OpenWeather 날씨 조회.
///
/// **위치 좌표는 기기에서 날씨 API(OpenWeather)로만 직접 보냅니다. 운영자 서버로는 보내지 않습니다.**
/// 위치기반서비스사업 신고 대상에서 빠지는 구조(개인위치정보를 단말기에서만 활용)를 지키기 위한
/// 규칙이며, `test/location_privacy_test.dart`가 지킵니다. 지역 이름은 기기 운영체제의
/// 주소 변환 기능(Android `Geocoder`)으로 얻으며, 이때 운영체제가 제공자 서버를 쓸 수 있습니다
/// (개인정보처리방침에 안내).
/// - [apiKey]가 없거나 형식이 맞지 않으면 위치를 읽지 않고 즉시 null을 반환합니다.
/// - [manualCity]가 지정되면 해당 도시 좌표로 바로 조회합니다.
/// - [manualCity]가 null이면 Android 네이티브 GPS(`ACCESS_COARSE_LOCATION`)를 조회하고,
///   권한 거부·미지원 시 서울 기본 좌표로 안전하게 폴백합니다. 허용 창도 이때 뜨므로,
///   묻지 않아야 하면 [useLocation]을 false로 줘 바로 기본 좌표로 조회합니다.
/// - 권한 창을 오래 두었다가 허용하면 [onLateLocation]으로 알려 다시 받게 합니다.
/// - 오프라인·HTTP 오류·파싱 실패 시 null을 반환해 기존 날씨/선택 도시를 덮어쓰지 않습니다.
Future<WeatherSnapshot?> fetchCurrentLocationWeather({
  required String? apiKey,
  WeatherCity? manualCity,
  bool useLocation = true,
  void Function()? onLateLocation,
}) async {
  final key = FirebaseWeatherKeySource.normalizeKey(apiKey);
  if (key == null) return null;

  final now = DateTime.now();
  var lat = manualCity?.lat ?? WeatherCity.seoul.lat;
  var lon = manualCity?.lon ?? WeatherCity.seoul.lon;
  var gotGps = false;
  var stale = false;

  if (manualCity == null && useLocation) {
    final pending = _nativeChannel.invokeMethod<Map<Object?, Object?>>('getCoarseLocation');
    try {
      final raw = await pending
          // 처음 실행 때는 위치 권한 창이 떠서 사람이 누를 때까지 기다립니다(6초면 허용해도 서울로
          // 굳었음). 그동안 화면에는 계절 기본 날씨가 먼저 보이므로 길게 기다려도 막히지 않습니다.
          .timeout(const Duration(seconds: 30));
      final gpsLat = (raw?['lat'] as num?)?.toDouble();
      final gpsLon = (raw?['lon'] as num?)?.toDouble();
      if (gpsLat != null && gpsLon != null) {
        lat = gpsLat;
        lon = gpsLon;
        gotGps = true;
        stale = raw?['stale'] == true;
      }
    } on TimeoutException {
      // 그 뒤에 허용하면 서울 날씨로 굳지 않게 다시 받습니다.
      unawaited(
        pending.then((raw) {
          if (raw != null) onLateLocation?.call();
        }, onError: (Object _) {}),
      );
    } catch (_) {
      // 테스트 환경·데스크톱·권한 거부 시 조용히 기본 도시 폴백
    }
  }

  // 개인정보 보호: 좌표를 소수 둘째 자리(약 1km)로 반올림해 전송
  final uri = Uri.https('api.openweathermap.org', '/data/2.5/weather', {
    'lat': lat.toStringAsFixed(2),
    'lon': lon.toStringAsFixed(2),
    'appid': key,
    'units': 'metric',
  });
  try {
    final body = await _getWeather(uri);
    if (body == null) return null;
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) return null;

    final fallbackName = manualCity != null
        ? tr(manualCity.nameKo, manualCity.nameEn)
        : (gotGps ? tr('내 위치', 'My location', '現在地') : tr('서울', 'Seoul', 'ソウル'));

    final initial = WeatherSnapshot.fromOpenWeather(
      decoded,
      locationName: fallbackName,
      isLiveLocation: gotGps,
      fetchedAt: now,
    );
    if (initial == null) return null;

    if (gotGps) {
      // 좌표 → 시·구 이름은 기기 운영체제가 바꿉니다(앱이 외부 지명 서비스를 직접 부르지 않음).
      try {
        final name = await _nativeChannel
            .invokeMethod<String>('reverseGeocode', {
              'lat': double.parse(lat.toStringAsFixed(2)),
              'lon': double.parse(lon.toStringAsFixed(2)),
              'lang': L.current.name,
            })
            .timeout(const Duration(seconds: 4));
        if (name != null && name.trim().isNotEmpty) {
          return initial.withLocation(name: name.trim(), stale: stale);
        }
      } catch (_) {}
    }

    return initial.withLocation(stale: stale);
  } catch (_) {
    return null;
  }
}

/// 날씨 응답 본문. 앱을 막 열었을 때나 전파가 약할 때 한 번 끊겼다고 포기하지 않도록,
/// 연결 실패·시간 초과는 한 번 더 시도합니다(401·429 등 서버가 거절한 응답은 다시 묻지 않음).
Future<String?> _getWeather(Uri uri) async {
  for (var attempt = 0; attempt < 2; attempt++) {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 8));
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      return await _readBoundedUtf8(res).timeout(const Duration(seconds: 8));
    } catch (_) {
      // 다음 시도로 넘어갑니다. 키와 주소가 들어간 예외는 남기지 않습니다.
    } finally {
      client.close(force: true);
    }
  }
  return null;
}
