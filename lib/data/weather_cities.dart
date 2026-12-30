import '../core/i18n.dart';

/// 날씨 조회에 사용하는 주요 도시 프리셋(GPS 자동 조회 불가 시 또는 사용자가 직접 고를 때 사용).
class WeatherCity {
  const WeatherCity({
    required this.id,
    required this.nameKo,
    required this.nameEn,
    required this.lat,
    required this.lon,
    this.isKorea = false,
  });

  final String id;
  final String nameKo;
  final String nameEn;
  final double lat;
  final double lon;
  final bool isKorea;

  String get label => tr(nameKo, nameEn);

  static const seoul = WeatherCity(
    id: 'seoul',
    nameKo: '서울',
    nameEn: 'Seoul',
    lat: 37.5665,
    lon: 126.9780,
    isKorea: true,
  );

  static const List<WeatherCity> all = [
    // 국내 주요 도시
    seoul,
    WeatherCity(
      id: 'busan',
      nameKo: '부산',
      nameEn: 'Busan',
      lat: 35.1796,
      lon: 129.0756,
      isKorea: true,
    ),
    WeatherCity(
      id: 'incheon',
      nameKo: '인천',
      nameEn: 'Incheon',
      lat: 37.4563,
      lon: 126.7052,
      isKorea: true,
    ),
    WeatherCity(
      id: 'daegu',
      nameKo: '대구',
      nameEn: 'Daegu',
      lat: 35.8714,
      lon: 128.6014,
      isKorea: true,
    ),
    WeatherCity(
      id: 'daejeon',
      nameKo: '대전',
      nameEn: 'Daejeon',
      lat: 36.3504,
      lon: 127.3845,
      isKorea: true,
    ),
    WeatherCity(
      id: 'gwangju',
      nameKo: '광주',
      nameEn: 'Gwangju',
      lat: 35.1595,
      lon: 126.8526,
      isKorea: true,
    ),
    WeatherCity(
      id: 'jeju',
      nameKo: '제주',
      nameEn: 'Jeju',
      lat: 33.4996,
      lon: 126.5312,
      isKorea: true,
    ),
    // 해외 주요 도시
    WeatherCity(id: 'tokyo', nameKo: '도쿄', nameEn: 'Tokyo', lat: 35.6762, lon: 139.6503),
    WeatherCity(id: 'osaka', nameKo: '오사카', nameEn: 'Osaka', lat: 34.6937, lon: 135.5023),
    WeatherCity(id: 'taipei', nameKo: '타이베이', nameEn: 'Taipei', lat: 25.0330, lon: 121.5654),
    WeatherCity(id: 'hongkong', nameKo: '홍콩', nameEn: 'Hong Kong', lat: 22.3193, lon: 114.1694),
    WeatherCity(id: 'singapore', nameKo: '싱가포르', nameEn: 'Singapore', lat: 1.3521, lon: 103.8198),
    WeatherCity(id: 'bangkok', nameKo: '방콕', nameEn: 'Bangkok', lat: 13.7563, lon: 100.5018),
    WeatherCity(id: 'sydney', nameKo: '시드니', nameEn: 'Sydney', lat: -33.8688, lon: 151.2093),
    WeatherCity(id: 'newyork', nameKo: '뉴욕', nameEn: 'New York', lat: 40.7128, lon: -74.0060),
    WeatherCity(id: 'la', nameKo: '로스앤젤레스', nameEn: 'Los Angeles', lat: 34.0522, lon: -118.2437),
    WeatherCity(id: 'sf', nameKo: '샌프란시스코', nameEn: 'San Francisco', lat: 37.7749, lon: -122.4194),
    WeatherCity(id: 'toronto', nameKo: '토론토', nameEn: 'Toronto', lat: 43.6532, lon: -79.3832),
    WeatherCity(id: 'london', nameKo: '런던', nameEn: 'London', lat: 51.5072, lon: -0.1276),
    WeatherCity(id: 'paris', nameKo: '파리', nameEn: 'Paris', lat: 48.8566, lon: 2.3522),
    WeatherCity(id: 'milan', nameKo: '밀라노', nameEn: 'Milan', lat: 45.4642, lon: 9.1900),
    WeatherCity(id: 'berlin', nameKo: '베를린', nameEn: 'Berlin', lat: 52.5200, lon: 13.4050),
    WeatherCity(id: 'dubai', nameKo: '두바이', nameEn: 'Dubai', lat: 25.2048, lon: 55.2708),
  ];

  static WeatherCity? byId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }
}
