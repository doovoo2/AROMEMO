import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/weather_service.dart';

/// 모든 테스트에 적용: 화면을 여는 것만으로 실제 위치·날씨를 조회하지 않게 합니다.
/// 날씨 조회 자체를 확인하는 테스트는 `WeatherController.autoFetch = true`로 켭니다.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() => WeatherController.autoFetch = false);
  await testMain();
}
