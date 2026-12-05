import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'weather_fetcher_stub.dart'
    if (dart.library.js_interop) 'weather_fetcher_web.dart'
    as fetcher;
import 'weather_recommender.dart';

/// 위치 기반 오늘의 날씨 상태 관리 (자동 조회 + 수동 새로고침).
class WeatherController extends Notifier<WeatherSnapshot> {
  bool _started = false;

  @override
  WeatherSnapshot build() {
    final fallback = WeatherSnapshot.seasonalFallback(DateTime.now());
    if (!_started) {
      _started = true;
      Future.microtask(refresh);
    }
    return fallback;
  }

  Future<void> refresh() async {
    try {
      final next = await fetcher.fetchCurrentLocationWeather();
      state = next;
    } catch (_) {}
  }
}

final weatherProvider = NotifierProvider<WeatherController, WeatherSnapshot>(WeatherController.new);
