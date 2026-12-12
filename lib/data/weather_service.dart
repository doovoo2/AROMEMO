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

  @override
  WeatherSnapshot build() {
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

  /// 날씨를 다시 받습니다. 성공하면 true(버튼이 결과를 알려 줄 수 있게).
  Future<bool> refresh() async {
    final seq = ++_seq;
    try {
      final city = ref.read(weatherCityProvider);
      final next = await fetcher.fetchCurrentLocationWeather(manualCity: city, isEnglish: L.isEn);
      if (!ref.mounted || seq != _seq || next == null) return false;
      latest = next;
      state = next;
      return true;
    } catch (_) {
      return false;
    }
  }
}

final weatherProvider = NotifierProvider<WeatherController, WeatherSnapshot>(WeatherController.new);
