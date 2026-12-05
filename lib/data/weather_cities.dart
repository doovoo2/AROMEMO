import '../core/i18n.dart';

/// 날씨 조회에 사용하는 주요 도시 프리셋(GPS 자동 조회 불가 시 또는 사용자가 직접 고를 때 사용).
class WeatherCity {
  const WeatherCity({
    required this.id,
    required this.nameKo,
    required this.nameEn,
    required this.regionKo,
    required this.regionEn,
    required this.lat,
    required this.lon,
    this.isKorea = false,
  });

  final String id;
  final String nameKo;
  final String nameEn;
  final String regionKo;
  final String regionEn;
  final double lat;
  final double lon;
  final bool isKorea;

  String get label => tr(nameKo, nameEn);
  String get region => tr(regionKo, regionEn);

  static const seoul = WeatherCity(
    id: 'seoul',
    nameKo: '서울',
    nameEn: 'Seoul',
    regionKo: '대한민국',
    regionEn: 'South Korea',
    lat: 37.5665,
    lon: 126.9780,
    isKorea: true,
  );

  static const List<WeatherCity> all = [
    // 국내 주요 도시
    seoul,
    WeatherCity(id: 'busan', nameKo: '부산', nameEn: 'Busan', regionKo: '대한민국', regionEn: 'South Korea', lat: 35.1796, lon: 129.0756, isKorea: true),
    WeatherCity(id: 'incheon', nameKo: '인천', nameEn: 'Incheon', regionKo: '대한민국', regionEn: 'South Korea', lat: 37.4563, lon: 126.7052, isKorea: true),
    WeatherCity(id: 'daegu', nameKo: '대구', nameEn: 'Daegu', regionKo: '대한민국', regionEn: 'South Korea', lat: 35.8714, lon: 128.6014, isKorea: true),
    WeatherCity(id: 'daejeon', nameKo: '대전', nameEn: 'Daejeon', regionKo: '대한민국', regionEn: 'South Korea', lat: 36.3504, lon: 127.3845, isKorea: true),
    WeatherCity(id: 'gwangju', nameKo: '광주', nameEn: 'Gwangju', regionKo: '대한민국', regionEn: 'South Korea', lat: 35.1595, lon: 126.8526, isKorea: true),
    WeatherCity(id: 'jeju', nameKo: '제주', nameEn: 'Jeju', regionKo: '대한민국', regionEn: 'South Korea', lat: 33.4996, lon: 126.5312, isKorea: true),
    // 해외 주요 도시
    WeatherCity(id: 'tokyo', nameKo: '도쿄', nameEn: 'Tokyo', regionKo: '일본', regionEn: 'Japan', lat: 35.6762, lon: 139.6503),
    WeatherCity(id: 'osaka', nameKo: '오사카', nameEn: 'Osaka', regionKo: '일본', regionEn: 'Japan', lat: 34.6937, lon: 135.5023),
    WeatherCity(id: 'taipei', nameKo: '타이베이', nameEn: 'Taipei', regionKo: '대만', regionEn: 'Taiwan', lat: 25.0330, lon: 121.5654),
    WeatherCity(id: 'hongkong', nameKo: '홍콩', nameEn: 'Hong Kong', regionKo: '홍콩', regionEn: 'Hong Kong', lat: 22.3193, lon: 114.1694),
    WeatherCity(id: 'singapore', nameKo: '싱가포르', nameEn: 'Singapore', regionKo: '싱가포르', regionEn: 'Singapore', lat: 1.3521, lon: 103.8198),
    WeatherCity(id: 'bangkok', nameKo: '방콕', nameEn: 'Bangkok', regionKo: '태국', regionEn: 'Thailand', lat: 13.7563, lon: 100.5018),
    WeatherCity(id: 'sydney', nameKo: '시드니', nameEn: 'Sydney', regionKo: '호주', regionEn: 'Australia', lat: -33.8688, lon: 151.2093),
    WeatherCity(id: 'newyork', nameKo: '뉴욕', nameEn: 'New York', regionKo: '미국', regionEn: 'USA', lat: 40.7128, lon: -74.0060),
    WeatherCity(id: 'la', nameKo: '로스앤젤레스', nameEn: 'Los Angeles', regionKo: '미국', regionEn: 'USA', lat: 34.0522, lon: -118.2437),
    WeatherCity(id: 'sf', nameKo: '샌프란시스코', nameEn: 'San Francisco', regionKo: '미국', regionEn: 'USA', lat: 37.7749, lon: -122.4194),
    WeatherCity(id: 'toronto', nameKo: '토론토', nameEn: 'Toronto', regionKo: '캐나다', regionEn: 'Canada', lat: 43.6532, lon: -79.3832),
    WeatherCity(id: 'london', nameKo: '런던', nameEn: 'London', regionKo: '영국', regionEn: 'UK', lat: 51.5072, lon: -0.1276),
    WeatherCity(id: 'paris', nameKo: '파리', nameEn: 'Paris', regionKo: '프랑스', regionEn: 'France', lat: 48.8566, lon: 2.3522),
    WeatherCity(id: 'milan', nameKo: '밀라노', nameEn: 'Milan', regionKo: '이탈리아', regionEn: 'Italy', lat: 45.4642, lon: 9.1900),
    WeatherCity(id: 'berlin', nameKo: '베를린', nameEn: 'Berlin', regionKo: '독일', regionEn: 'Germany', lat: 52.5200, lon: 13.4050),
    WeatherCity(id: 'dubai', nameKo: '두바이', nameEn: 'Dubai', regionKo: 'UAE', regionEn: 'UAE', lat: 25.2048, lon: 55.2708),
  ];

  static WeatherCity? byId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }
}
