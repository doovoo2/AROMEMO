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
enum WeatherFetchStatus { loading, ready, failed }

class WeatherStatusController extends Notifier<WeatherFetchStatus> {
  @override
  WeatherFetchStatus build() => WeatherFetchStatus.loading;

  void set(WeatherFetchStatus value) => state = value;
}

final weatherStatusProvider = NotifierProvider<WeatherStatusController, WeatherFetchStatus>(
  WeatherStatusController.new,
);

/// 처음 시작한 사람에게 첫 기록 창이나 백업 설정이 이어서 열리는 동안 위치를 묻지 않게 미룹니다.
/// 위치 허용 창이 그 위에 겹치면 왜 묻는지 알 수 없습니다. 창이 모두 닫히면 `AppShell`이 풉니다.
class WeatherHoldController extends Notifier<bool> {
  @override
  bool build() => false;

  void hold() => state = true;

  void release() => state = false;
}

final weatherHoldProvider = NotifierProvider<WeatherHoldController, bool>(
  WeatherHoldController.new,
);

/// 위치 기반 오늘의 날씨 상태 관리 (GPS 자동 조회 + 수동 도시 선택 + 새로고침).
class WeatherController extends Notifier<WeatherSnapshot> {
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
    ref.listen(weatherHoldProvider, (_, held) {
      if (!held) ensureFresh();
    });
    final city = ref.watch(weatherCityProvider);
    final lang = ref.watch(appLangProvider);
    final key = '${city?.id ?? 'auto'}|${lang.name}';
    final fallback = WeatherSnapshot.seasonalFallback(DateTime.now());
    if (_lastQueryKey != key) {
      _lastQueryKey = key;
      if (autoFetch) {
        _scheduled = true;
        Future.microtask(() {
          _scheduled = false;
          if (ref.mounted && !_held) unawaited(refresh());
        });
      }
    }
    return fallback;
  }

  /// 도시를 직접 골랐으면 위치를 묻지 않으므로 미루지 않습니다.
  bool get _held => ref.read(weatherHoldProvider) && ref.read(weatherCityProvider) == null;

  /// 지금 고른 도시의 새 날씨가 없을 때만 다시 받습니다(앱으로 돌아왔을 때·기록 화면을 열 때).
  /// 처음 조회가 실패했던 경우도 여기서 다시 시도합니다. 이미 받는 중이면 그대로 기다립니다.
  void ensureFresh() {
    if (!autoFetch || !ref.mounted || _scheduled || _inFlight > 0 || _held) return;
    final snapshot = latest;
    if (snapshot == null ||
        snapshot.cityId != ref.read(weatherCityProvider)?.id ||
        DateTime.now().difference(snapshot.fetchedAt) > _maxRecordWeatherAge) {
      unawaited(refresh());
    }
  }

  /// 날씨를 다시 받습니다. 받았으면 true, 못 받았으면 false(버튼이 결과를 알려 줄 수 있게).
  /// 그사이 새 조회가 시작돼 이 조회의 결과를 쓰지 않으면 null입니다(성공도 실패도 아님).
  Future<bool?> refresh() async {
    final seq = ++_seq;
    _inFlight++;
    final status = ref.read(weatherStatusProvider.notifier);
    status.set(WeatherFetchStatus.loading);
    try {
      final city = ref.read(weatherCityProvider);
      final cityId = city?.id;
      final apiKey = await ref.read(openWeatherApiKeyProvider.future);
      if (!ref.mounted || seq != _seq) return null;
      if (apiKey == null) {
        // 키를 못 받았으면 다음 새로고침(앱 복귀·버튼) 때 다시 받아 봅니다.
        ref.invalidate(openWeatherApiKeyProvider);
        status.set(WeatherFetchStatus.failed);
        return false;
      }
      final next = await fetcher.fetchCurrentLocationWeather(
        apiKey: apiKey,
        manualCity: city,
        onLateLocation: () {
          if (ref.mounted && ref.read(weatherCityProvider) == null) unawaited(refresh());
        },
      );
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
