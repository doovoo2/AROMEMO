import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_startup.dart';

Future<FirebaseRemoteConfig> connectRemoteConfig() async {
  await firebaseApp;
  return FirebaseRemoteConfig.instance;
}

/// 오래 기다리지 않고, 받은 값은 1시간 동안 다시 받지 않습니다.
final remoteConfigSettings = RemoteConfigSettings(
  fetchTimeout: const Duration(seconds: 5),
  minimumFetchInterval: const Duration(hours: 1),
);

const _adsParam = 'ads_enabled';
const _defaults = {FirebaseWeatherKeySource.openWeatherApiKeyParam: '', _adsParam: false};

/// 이번 실행에서 원격 조회가 성공한 경우에만 광고를 허용합니다.
/// fetchAndActivate의 반환값은 변경 여부라서, SDK가 이전 실행의 캐시만 썼는지 시각도 확인합니다.
Future<bool> fetchAdsEnabled({
  Future<FirebaseRemoteConfig> Function()? connect,
  bool Function()? isSupported,
}) async {
  if (!(isSupported?.call() ?? supportsNativeFirebase)) return false;
  final started = DateTime.now().millisecondsSinceEpoch;
  try {
    final rc = await (connect ?? connectRemoteConfig)();
    await rc.ensureInitialized();
    await rc.setConfigSettings(remoteConfigSettings);
    await rc.setDefaults(_defaults);
    await rc.fetchAndActivate();
    if (rc.lastFetchTime.millisecondsSinceEpoch < started) return false;
    final flag = rc.getValue(_adsParam);
    return flag.source == ValueSource.valueRemote && flag.asBool();
  } catch (_) {
    return false;
  }
}

final remoteAdsEnabledProvider = FutureProvider<bool>((_) => fetchAdsEnabled());

/// OpenWeather API 키 공급자.
///
/// 운영 환경에서는 Firebase Remote Config에서 읽고, 테스트에서는 가짜 구현으로 교체합니다.
abstract interface class WeatherKeySource {
  Future<String?> openWeatherKey();
}

/// Firebase Remote Config에서 OpenWeather API 키(`openweather_api_key`)를 앱 실행당 한 번 읽습니다.
///
/// 위치 좌표나 개인정보는 다루지 않으며, 키·예외 내용을 남기지 않습니다.
class FirebaseWeatherKeySource implements WeatherKeySource {
  FirebaseWeatherKeySource({
    Future<FirebaseRemoteConfig> Function()? connect,
    bool Function()? isSupported,
  }) : _connect = connect ?? connectRemoteConfig,
       _isSupported = isSupported ?? (() => supportsNativeFirebase);

  static const openWeatherApiKeyParam = 'openweather_api_key';

  static final _keyPattern = RegExp(r'^[A-Za-z0-9]{16,64}$');

  /// 앞뒤 공백을 제거한 뒤 허용된 OpenWeather 키 형식(`^[A-Za-z0-9]{16,64}$`)일 때만 반환합니다.
  static String? normalizeKey(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || !_keyPattern.hasMatch(trimmed)) return null;
    return trimmed;
  }

  final Future<FirebaseRemoteConfig> Function() _connect;
  final bool Function() _isSupported;
  Future<String?>? _cached;

  /// 받은 키는 실행 중 재사용하고, 받지 못했으면(첫 실행 오프라인, 콘솔에 키를 아직 안 넣음)
  /// 다음 새로고침 때 다시 시도합니다. 성공한 가져오기 뒤 1시간 안의 재요청은 SDK가 기기 값으로 답합니다.
  @override
  Future<String?> openWeatherKey() => _cached ??= _load().then((key) {
    if (key == null) _cached = null;
    return key;
  });

  Future<String?> _load() async {
    if (!_isSupported()) return null;
    try {
      final rc = await _connect();
      await rc.ensureInitialized();
      await rc.setConfigSettings(remoteConfigSettings);
      await rc.setDefaults(_defaults);
      try {
        await rc.fetchAndActivate();
      } catch (_) {
        // 오프라인·시간 초과여도 이전에 활성화된 값 또는 기본값('')을 그대로 읽습니다.
      }
      return normalizeKey(rc.getString(openWeatherApiKeyParam));
    } catch (_) {
      return null;
    }
  }
}

/// OpenWeather API 키 공급자(테스트에서 override).
final weatherKeySourceProvider = Provider<WeatherKeySource>((ref) => FirebaseWeatherKeySource());

/// 앱 실행당 한 번만 OpenWeather API 키를 조회·검증해 재사용합니다.
final openWeatherApiKeyProvider = FutureProvider<String?>((ref) async {
  try {
    final raw = await ref.read(weatherKeySourceProvider).openWeatherKey();
    return FirebaseWeatherKeySource.normalizeKey(raw);
  } catch (_) {
    return null;
  }
});
