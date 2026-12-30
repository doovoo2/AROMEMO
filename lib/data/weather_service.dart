import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/remote_settings.dart';
import '../state/providers.dart';
import 'weather_cities.dart';
import 'weather_fetcher_stub.dart'
    if (dart.library.js_interop) 'weather_fetcher_web.dart'
    as fetcher;
import 'weather_recommender.dart';

/// 사용자가 직접 고른 날씨 도시(null이면 GPS 현재 위치 자동 조회).
class WeatherCityController extends Notifier<WeatherCity?> {
  static const _key = 'weather_city_v1';

  @override
  WeatherCity? build() {
    try {
      final prefs = ref.watch(sharedPreferencesProvider);
      return WeatherCity.byId(prefs.getString(_key));
    } catch (_) {
      return null;
    }
  }

  void select(WeatherCity? city) {
    state = city;
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      if (city == null) {
        prefs.remove(_key);
      } else {
        prefs.setString(_key, city.id);
      }
    } catch (_) {}
  }
}

final weatherCityProvider = NotifierProvider<WeatherCityController, WeatherCity?>(
  WeatherCityController.new,
);

/// 날씨를 받는 중인지, 받았는지, 실패했는지(화면 안내용).
/// [needsLocation]은 아직 위치 허용을 물어본 적이 없어, 왜 필요한지 먼저 알려 주고 누르기를 기다리는 때입니다.
enum WeatherFetchStatus { loading, ready, failed, needsLocation }

class WeatherStatusController extends Notifier<WeatherFetchStatus> {
  @override
  WeatherFetchStatus build() => WeatherFetchStatus.loading;

  void set(WeatherFetchStatus value) => state = value;
}

final weatherStatusProvider = NotifierProvider<WeatherStatusController, WeatherFetchStatus>(
  WeatherStatusController.new,
);

/// 위치 기반 오늘의 날씨 상태 관리 (GPS 자동 조회 + 수동 도시 선택 + 새로고침).
///
/// 휴대폰의 위치 허용 창은 사용자가 위치나 새로고침을 눌렀을 때만 띄웁니다(12-28). 화면을 열거나 앱으로
/// 돌아와 저절로 조회할 때는 이미 허용한 위치만 씁니다.
class WeatherController extends Notifier<WeatherSnapshot> {
  /// 위치 허용을 물어봤는지. '이번만 허용'이 끝나면 다시 안내하도록, 허용된 동안에는 지워 둡니다.
  static const _askedKey = 'weather_location_asked_v1';

  /// 앱 실행 중 최근 조회된 실시간 날씨 캐시(기록 저장 시 부수 효과 없이 참조).
  static WeatherSnapshot? latest;

  /// 테스트에서 화면을 열 때마다 실제 위치·네트워크를 찾지 않게 끕니다(test/flutter_test_config.dart).
  @visibleForTesting
  static bool autoFetch = true;

  String? _lastQueryKey;
  int _seq = 0;
  int _inFlight = 0;
  bool _scheduled = false;

  @override
  WeatherSnapshot build() {
    final resumed = AppLifecycleListener(onResume: ensureFresh);
    ref.onDispose(resumed.dispose);
    final city = ref.watch(weatherCityProvider);
    final lang = ref.watch(appLangProvider);
    final key = '${city?.id ?? 'auto'}|${lang.name}';
    final fallback = WeatherSnapshot.seasonalFallback(DateTime.now());
    if (_lastQueryKey != key) {
      _lastQueryKey = key;
      if (autoFetch) {
        _scheduled = true;
        final seq = _seq;
        Future.microtask(() {
          _scheduled = false;
          // 그사이 사용자가 눌러 새 조회가 시작됐으면 그 조회에 맡깁니다.
          if (ref.mounted && seq == _seq) unawaited(refresh(ask: false));
        });
      }
    }
    return fallback;
  }

  /// 지금 고른 도시의 새 날씨가 없을 때만 다시 받습니다(앱으로 돌아왔을 때·기록 화면을 열 때).
  /// 처음 조회가 실패했던 경우도 여기서 다시 시도합니다. 이미 받는 중이면 그대로 기다립니다.
  void ensureFresh() {
    if (!autoFetch || !ref.mounted || _scheduled || _inFlight > 0) return;
    final snapshot = latest;
    if (snapshot == null ||
        snapshot.cityId != ref.read(weatherCityProvider)?.id ||
        DateTime.now().difference(snapshot.fetchedAt) > _maxRecordWeatherAge) {
      unawaited(refresh(ask: false));
    }
  }

  /// 날씨를 다시 받습니다. 받았으면 true, 못 받았으면 false(버튼이 결과를 알려 줄 수 있게).
  /// 그사이 새 조회가 시작돼 이 조회의 결과를 쓰지 않으면 null입니다(성공도 실패도 아님).
  ///
  /// [ask]면 필요할 때 위치 허용 창을 띄웁니다(사용자가 눌렀을 때만). 아니면 묻지 않고, 아직 물어본 적이 없으면
  /// [WeatherFetchStatus.needsLocation]으로 두고 끝냅니다. 거절한 적이 있으면 기본 도시로 조회합니다.
  Future<bool?> refresh({bool ask = true}) async {
    final seq = ++_seq;
    _inFlight++;
    final status = ref.read(weatherStatusProvider.notifier);
    if (ask) status.set(WeatherFetchStatus.loading);
    try {
      final city = ref.read(weatherCityProvider);
      final cityId = city?.id;
      final prefs = ref.read(sharedPreferencesProvider);
      final granted = city != null || await fetcher.hasLocationAccess();
      if (!ref.mounted || seq != _seq) return null;
      final asked = prefs.containsKey(_askedKey);
      if (city == null && granted && asked) unawaited(prefs.remove(_askedKey));
      if (!granted && !ask && !asked) {
        status.set(WeatherFetchStatus.needsLocation);
        return null;
      }
      status.set(WeatherFetchStatus.loading);
      final apiKey = await ref.read(openWeatherApiKeyProvider.future);
      if (!ref.mounted || seq != _seq) return null;
      if (apiKey == null) {
        // 키를 못 받았으면 다음 새로고침(앱 복귀·버튼) 때 다시 받아 봅니다.
        ref.invalidate(openWeatherApiKeyProvider);
        status.set(WeatherFetchStatus.failed);
        return false;
      }
      if (!granted && ask) unawaited(prefs.setBool(_askedKey, true));
      final next = await fetcher.fetchCurrentLocationWeather(
        apiKey: apiKey,
        manualCity: city,
        useLocation: granted || ask,
        onLateLocation: () {
          if (ref.mounted && ref.read(weatherCityProvider) == null) unawaited(refresh());
        },
      );
      // 방금 허용했으면 거절한 적이 없는 것입니다. '이번만 허용'한 뒤 바로 앱을 끄면 이 표시가 남아,
      // 다음에 켤 때 위치 안내 대신 기본 도시 날씨가 나왔습니다(12-30).
      if (!granted && ask && await fetcher.hasLocationAccess()) {
        unawaited(prefs.remove(_askedKey));
      }
      // 그사이 새 조회가 시작됐으면 그 결과를 따릅니다.
      if (!ref.mounted || seq != _seq) return null;
      final cityChanged = ref.read(weatherCityProvider)?.id != cityId;
      if (next == null || cityChanged) {
        status.set(WeatherFetchStatus.failed);
        // 도시를 바꾸면 그 도시로 새로 조회하므로, 이 조회의 실패로 알리지 않습니다.
        return cityChanged ? null : false;
      }
      final attributed = next.withCityId(cityId);
      latest = attributed;
      state = attributed;
      status.set(WeatherFetchStatus.ready);
      return true;
    } catch (_) {
      if (!ref.mounted || seq != _seq) return null;
      status.set(WeatherFetchStatus.failed);
      return false;
    } finally {
      _inFlight--;
    }
  }
}

const _maxRecordWeatherAge = Duration(hours: 3);

WeatherSnapshot? weatherForRecording({
  required WeatherSnapshot? snapshot,
  required WeatherCity? selectedCity,
  DateTime? now,
}) {
  if (snapshot == null || snapshot.isPlaceholder || snapshot.cityId != selectedCity?.id) {
    return null;
  }
  if (selectedCity == null && (!snapshot.isLiveLocation || snapshot.isStaleLocation)) return null;
  final age = (now ?? DateTime.now()).difference(snapshot.fetchedAt);
  if (age.isNegative || age > _maxRecordWeatherAge) return null;
  return snapshot;
}

final weatherProvider = NotifierProvider<WeatherController, WeatherSnapshot>(WeatherController.new);
