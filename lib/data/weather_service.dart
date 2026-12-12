import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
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

/// 위치 기반 오늘의 날씨 상태 관리 (GPS 자동 조회 + 수동 도시 선택 + 새로고침).
class WeatherController extends Notifier<WeatherSnapshot> {
  /// 앱 실행 중 최근 조회된 실시간 날씨 캐시(기록 저장 시 부수 효과 없이 참조).
  static WeatherSnapshot? latest;

  String? _lastQueryKey;
  int _seq = 0;
  AppLifecycleListener? _lifecycleListener;

  @override
  WeatherSnapshot build() {
    _attachLifecycleListener();
    final city = ref.watch(weatherCityProvider);
    final lang = ref.watch(appLangProvider);
    final key = '${city?.id ?? 'auto'}|${lang.name}';
    final fallback = WeatherSnapshot.seasonalFallback(DateTime.now());
    if (_lastQueryKey != key) {
      _lastQueryKey = key;
      Future.microtask(refresh);
    }
    return fallback;
  }

  void _attachLifecycleListener() {
    if (_lifecycleListener != null) return;
    final listener = AppLifecycleListener(onResume: _refreshIfStale);
    _lifecycleListener = listener;
    ref.onDispose(() {
      listener.dispose();
      if (identical(_lifecycleListener, listener)) _lifecycleListener = null;
    });
  }

  void _refreshIfStale() {
    if (!ref.mounted) return;
    final snapshot = latest;
    if (snapshot == null) return;
    if (DateTime.now().difference(snapshot.fetchedAt) > _maxRecordWeatherAge) {
      unawaited(refresh());
    }
  }

  /// 날씨를 다시 받습니다. 성공하면 true(버튼이 결과를 알려 줄 수 있게).
  Future<bool> refresh() async {
    final seq = ++_seq;
    try {
      final city = ref.read(weatherCityProvider);
      final cityId = city?.id;
      final next = await fetcher.fetchCurrentLocationWeather(manualCity: city, isEnglish: L.isEn);
      if (!ref.mounted ||
          seq != _seq ||
          next == null ||
          ref.read(weatherCityProvider)?.id != cityId) {
        return false;
      }
      final attributed = next.withCityId(cityId);
      latest = attributed;
      state = attributed;
      return true;
    } catch (_) {
      return false;
    }
  }
}

const _maxRecordWeatherAge = Duration(hours: 3);

WeatherSnapshot? weatherForRecording({
  required WeatherSnapshot? snapshot,
  required WeatherCity? selectedCity,
  DateTime? now,
}) {
  if (snapshot == null || snapshot.cityId != selectedCity?.id) return null;
  if (selectedCity == null && !snapshot.isLiveLocation) return null;
  final age = (now ?? DateTime.now()).difference(snapshot.fetchedAt);
  if (age.isNegative || age > _maxRecordWeatherAge) return null;
  return snapshot;
}

final weatherProvider = NotifierProvider<WeatherController, WeatherSnapshot>(WeatherController.new);
