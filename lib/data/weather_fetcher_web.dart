import 'weather_cities.dart';
import 'weather_recommender.dart';

/// 웹 미리보기(개발용)는 Remote Config 설정이 없어 실시간 위치·날씨 조회를 끕니다.
/// 앱은 계절 기본 날씨로 동작합니다.
Future<WeatherSnapshot?> fetchCurrentLocationWeather({
  required String? apiKey,
  WeatherCity? manualCity,
  bool useLocation = true,
  void Function()? onLateLocation,
}) async => null;

Future<bool> hasLocationAccess() async => true;
