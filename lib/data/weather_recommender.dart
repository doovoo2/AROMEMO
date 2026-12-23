import '../core/format.dart' show trimGraphemes;
import '../core/i18n.dart';
import 'models.dart';

/// 날씨 상태(OpenWeather weather condition ID 기반).
enum WeatherKind {
  clear('맑음', 'Clear', '☀️'),
  partlyCloudy('구름 조금', 'Partly cloudy', '⛅'),
  cloudy('흐림', 'Cloudy', '☁️'),
  fog('안개', 'Fog', '🌫️'),
  rain('비', 'Rain', '🌧️'),
  snow('눈', 'Snow', '❄️'),
  storm('소나기', 'Showers', '⛈️');

  const WeatherKind(this.labelKo, this.labelEn, this.emoji);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final String emoji;

  static WeatherKind? fromOpenWeatherId(int id) {
    if (id >= 200 && id <= 299) return WeatherKind.storm;
    if ((id >= 300 && id <= 399) || (id >= 500 && id <= 599)) return WeatherKind.rain;
    if (id >= 600 && id <= 699) return WeatherKind.snow;
    if (id == 771 || id == 781) return WeatherKind.storm;
    if (id >= 700 && id <= 799) return WeatherKind.fog;
    if (id == 800) return WeatherKind.clear;
    if (id == 801 || id == 802) return WeatherKind.partlyCloudy;
    if (id == 803 || id == 804) return WeatherKind.cloudy;
    return null;
  }

  /// 기록에 저장된 이름([SprayLog.weatherKind])을 읽습니다. 저장된 날씨가 없으면 null.
  static WeatherKind? ofLog(SprayLog log) => WeatherKind.values.asNameMap()[log.weatherKind];
}

/// 현재 위치 기반 날씨 스냅샷.
class WeatherSnapshot {
  const WeatherSnapshot({
    required this.locationName,
    required this.tempC,
    required this.humidity,
    required this.windKmh,
    required this.kind,
    required this.isLiveLocation,
    this.cityId,
    this.isPlaceholder = false,
    this.isStaleLocation = false,
    required this.fetchedAt,
  });

  final String locationName;
  final double tempC;
  final int humidity;
  final double windKmh;
  final WeatherKind kind;
  final bool isLiveLocation;
  final String? cityId;

  /// 실제로 조회한 날씨가 아니라 계절에 맞춘 임시 값인지. 화면에 실제 날씨처럼 보여 주면 안 됩니다.
  final bool isPlaceholder;

  /// 지금 위치를 찾지 못해 기기에 남은 오래된 위치로 받은 날씨인지. 이동했을 수 있어 기록에는 남기지 않습니다.
  final bool isStaleLocation;
  final DateTime fetchedAt;

  /// 기록에 남길 지역 이름. 이름을 알아내지 못해 '내 위치'로만 나온 경우는 나중에 보면
  /// 어디인지 알 수 없으므로 남기지 않습니다.
  /// 긴 해외 지명은 저장본을 읽을 때와 같은 길이로 자릅니다(길이가 다르면 파일 백업이 실패).
  String? get recordPlace {
    if (const {'내 위치', 'My location', '現在地'}.contains(locationName)) return null;
    final place = trimGraphemes(locationName, SprayLog.weatherPlaceMaxLength);
    return place.isEmpty ? null : place;
  }

  WeatherSnapshot withCityId(String? value) => _copy(cityId: value);

  /// 기기가 알려 준 지역 이름과 위치 상태를 붙입니다.
  WeatherSnapshot withLocation({String? name, required bool stale}) =>
      _copy(locationName: name, isStaleLocation: stale, cityId: cityId);

  WeatherSnapshot _copy({String? locationName, bool? isStaleLocation, required String? cityId}) =>
      WeatherSnapshot(
        locationName: locationName ?? this.locationName,
        tempC: tempC,
        humidity: humidity,
        windKmh: windKmh,
        kind: kind,
        isLiveLocation: isLiveLocation,
        cityId: cityId,
        isPlaceholder: isPlaceholder,
        isStaleLocation: isStaleLocation ?? this.isStaleLocation,
        fetchedAt: fetchedAt,
      );

  /// OpenWeather `/data/2.5/weather`(`units=metric`) 응답을 변환합니다.
  /// 일부 값이 빠지거나 범위·형식이 어긋난 응답은 임의의 기온·맑음으로 채워 기록하지 않습니다.
  static WeatherSnapshot? fromOpenWeather(
    Map<String, dynamic> json, {
    required String locationName,
    required bool isLiveLocation,
    required DateTime fetchedAt,
  }) {
    final main = json['main'];
    final wind = json['wind'];
    final weatherList = json['weather'];
    if (main is! Map || wind is! Map || weatherList is! List || weatherList.isEmpty) {
      return null;
    }
    final firstWeather = weatherList.first;
    if (firstWeather is! Map) return null;

    final temp = main['temp'];
    final humidity = main['humidity'];
    final windSpeed = wind['speed'];
    final conditionId = firstWeather['id'];
    if (temp is! num ||
        !temp.isFinite ||
        humidity is! num ||
        !humidity.isFinite ||
        humidity < 0 ||
        humidity > 100 ||
        windSpeed is! num ||
        !windSpeed.isFinite ||
        windSpeed < 0 ||
        conditionId is! num ||
        !conditionId.isFinite ||
        conditionId != conditionId.toInt()) {
      return null;
    }
    final kind = WeatherKind.fromOpenWeatherId(conditionId.toInt());
    if (kind == null) return null;

    return WeatherSnapshot(
      locationName: locationName,
      tempC: temp.toDouble(),
      humidity: humidity.round(),
      windKmh: windSpeed.toDouble() * 3.6,
      kind: kind,
      isLiveLocation: isLiveLocation,
      fetchedAt: fetchedAt,
    );
  }

  /// 오프라인/권한 거부 시 계절에 맞춘 자연스러운 기본 날씨.
  factory WeatherSnapshot.seasonalFallback(DateTime now, {bool placeholder = true}) {
    final m = now.month;
    if (m == 12 || m <= 2) {
      return WeatherSnapshot(
        locationName: '서울',
        tempC: 4.0,
        humidity: 44,
        windKmh: 9.0,
        kind: WeatherKind.clear,
        isLiveLocation: false,
        isPlaceholder: placeholder,
        fetchedAt: now,
      );
    }
    if (m >= 6 && m <= 8) {
      return WeatherSnapshot(
        locationName: '서울',
        tempC: 27.0,
        humidity: 68,
        windKmh: 7.0,
        kind: WeatherKind.partlyCloudy,
        isLiveLocation: false,
        isPlaceholder: placeholder,
        fetchedAt: now,
      );
    }
    return WeatherSnapshot(
      locationName: '서울',
      tempC: 16.0,
      humidity: 52,
      windKmh: 8.0,
      kind: WeatherKind.clear,
      isLiveLocation: false,
      isPlaceholder: placeholder,
      fetchedAt: now,
    );
  }

  bool get isCold => tempC <= 10.0;
  bool get isHot => tempC >= 23.0;
  bool get isHumid => humidity >= 70 || kind == WeatherKind.rain || kind == WeatherKind.storm;
  bool get isDry => humidity <= 45;

  String get summaryBadge => tr(
    '${tempC.round()}° · ${kind.label} · 습도 $humidity%',
    '${tempC.round()}° · ${kind.label} · humidity $humidity%',
    '${tempC.round()}° · ${kind.label} · 湿度$humidity%',
  );
}

/// 날씨 기반 보유 향수 추천 결과 1건.
class WeatherPerfumePick {
  const WeatherPerfumePick({
    required this.perfume,
    required this.rank,
    required this.score,
    required this.tag,
    required this.reason,
  });

  final Perfume perfume;
  final int rank;
  final double score;
  final String tag;
  final String reason;
}

class _WeatherProfile {
  const _WeatherProfile({
    required this.isWarmDeep,
    required this.isFreshCitrus,
    required this.isCleanMusk,
    required this.isFloral,
    required this.isRainyWoody,
    required this.isHeavySweet,
  });

  final bool isWarmDeep;
  final bool isFreshCitrus;
  final bool isCleanMusk;
  final bool isFloral;
  final bool isRainyWoody;
  final bool isHeavySweet;
}

final Expando<_WeatherProfile> _weatherProfileCache = Expando<_WeatherProfile>('weatherProfile');

const _kWarmDeepKws = ['우디', '오드', '앰버', '바닐라', '통카', '스파이시', '가죽', '샌달우드', '체리', '인센스'];
const _kFreshCitrusKws = ['시트러스', '레몬', '베르가못', '씨 솔트', '아로마틱', '그린', '무화과', '배', '파인애플', '세이지'];
const _kCleanMuskKws = ['머스크', '알데하이드', '비누', '린넨', '화이트', '아이리스', '코튼'];
const _kFloralKws = ['플로럴', '장미', '프리지아', '자스민', '라벤더', '바이올렛', '꽃'];
const _kRainyWoodyKws = ['우디', '샌달우드', '오드', '자작나무'];
const _kHeavySweetKws = ['바닐라', '체리'];

_WeatherProfile _profileOf(Perfume p) => _weatherProfileCache[p] ??= (() {
  final text =
      '${p.family} ${p.top.join(' ')} ${p.middle.join(' ')} ${p.base.join(' ')} ${p.description}';
  return _WeatherProfile(
    isWarmDeep: _kWarmDeepKws.any(text.contains),
    isFreshCitrus: _kFreshCitrusKws.any(text.contains),
    isCleanMusk: _kCleanMuskKws.any(text.contains),
    isFloral: _kFloralKws.any(text.contains),
    isRainyWoody: _kRainyWoodyKws.any(text.contains),
    isHeavySweet: _kHeavySweetKws.any(text.contains),
  );
})();

/// 현재 날씨(기온·습도·강수)를 분석해 보유 향수 중 가장 잘 어울리는 Top 3를 추천합니다.
List<WeatherPerfumePick> recommendTop3ByWeather(List<Perfume> owned, WeatherSnapshot weather) {
  if (owned.isEmpty) return const [];

  final scored = <(Perfume, double, String, String)>[];
  for (final p in owned) {
    final profile = _profileOf(p);
    var score = 50.0;
    var tag = tr('오늘의 무드', "Today's mood");
    var reason = tr('오늘 날씨와 밸런스가 좋아요', "A good balance with today's weather");

    final isWarmDeep = profile.isWarmDeep;
    final isFreshCitrus = profile.isFreshCitrus;
    final isCleanMusk = profile.isCleanMusk;
    final isFloral = profile.isFloral;

    // 1) 기온별 농도(부향률) + 향조 매칭
    if (weather.isCold) {
      if (isWarmDeep) {
        score += 24;
        tag = tr('포근한 잔향', 'Cozy dry-down');
        reason = tr(
          '쌀쌀한 ${weather.tempC.round()}°에 따뜻한 우디·앰버가 오래 남아요',
          'Warm woods and amber linger in the chilly ${weather.tempC.round()}°',
          '肌寒い${weather.tempC.round()}°に、あたたかいウッディ・アンバーが長く残ります',
        );
      }
      if (p.concentration == Concentration.extrait || p.concentration == Concentration.parfum) {
        score += 14;
      } else if (p.concentration == Concentration.edp) {
        score += 10;
      } else if (p.concentration == Concentration.edc) {
        score -= 8;
      }
      if (isFloral && !isWarmDeep) {
        score += 8;
        tag = tr('우아한 온기', 'Graceful warmth');
        reason = tr('찬 공기 속에서 플로럴 잔향이 깔끔하게 피어나요', 'A clean floral trail blooms in the cold air');
      }
      if (isCleanMusk && !isWarmDeep) {
        score += 12;
        tag = tr('포근 머스크', 'Cozy musk');
        reason = tr(
          '차가운 겨울 공기에 포근한 살냄새처럼 감겨요',
          'Wraps you like a soft skin scent in the cold winter air',
        );
      }
    } else if (weather.isHot) {
      if (isFreshCitrus) {
        score += 26;
        tag = tr('청량 상쾌', 'Cool and fresh');
        reason = tr(
          '더운 ${weather.tempC.round()}°에 맑은 시트러스·그린이 산뜻해요',
          'Clear citrus and greens feel fresh in the hot ${weather.tempC.round()}°',
          '暑い${weather.tempC.round()}°に、澄んだシトラス・グリーンが爽やかです',
        );
      }
      if (isCleanMusk) {
        score += 18;
        if (!isFreshCitrus) {
          tag = tr('깨끗한 비누', 'Clean soap');
          reason = tr('무더운 날에도 답답함 없이 깔끔하게 유지돼요', 'Stays clean, never stuffy, even on a muggy day');
        }
      }
      if (p.concentration == Concentration.edc || p.concentration == Concentration.edt) {
        score += 14;
      } else if (p.concentration == Concentration.extrait) {
        score -= 14;
      }
      if (isWarmDeep && !isFreshCitrus) score -= 12;
    } else {
      // 선선한 11~22°C
      if (isFloral) {
        score += 20;
        tag = tr('산들 플로럴', 'Breezy floral');
        reason = tr(
          '선선한 ${weather.tempC.round()}° 바람에 꽃향이 기분 좋게 퍼져요',
          'Floral notes drift nicely on a cool ${weather.tempC.round()}° breeze',
          '涼しい${weather.tempC.round()}°の風に、花の香りが心地よく広がります',
        );
      }
      if (isFreshCitrus) {
        score += 15;
        if (!isFloral) {
          tag = tr('산뜻 데일리', 'Fresh daily');
          reason = tr(
            '쾌적한 기온에 상쾌한 첫향이 부담 없이 어울려요',
            'A fresh opening that suits the pleasant temperature',
          );
        }
      }
      if (isWarmDeep) {
        score += 12;
        if (!isFloral && !isFreshCitrus) {
          tag = tr('차분한 무드', 'Calm mood');
          reason = tr('적당한 기온에 깊이 있는 우디 노트가 은은해요', 'Deep woody notes stay subtle in mild weather');
        }
      }
      if (p.concentration == Concentration.edp || p.concentration == Concentration.edt) {
        score += 8;
      }
    }

    // 2) 비/눈/고습도 보정
    if (weather.kind == WeatherKind.rain || weather.kind == WeatherKind.storm) {
      if (isFreshCitrus || isCleanMusk) {
        score += 12;
        tag = tr('비 오는 날 딱', 'Made for rain');
        reason = tr(
          '습한 비 오는 날, 눅눅함을 덜어 주는 깔끔한 향이에요',
          'A clean scent that lifts the damp on a humid, rainy day',
        );
      } else if (profile.isRainyWoody) {
        score += 10;
        tag = tr('비 오는 우디', 'Rainy woods');
        reason = tr(
          '빗소리와 차분한 우디 노트가 완벽하게 어우러져요',
          'Calm woody notes go perfectly with the sound of rain',
        );
      }
    } else if (weather.kind == WeatherKind.snow) {
      if (isWarmDeep || isCleanMusk) {
        score += 14;
        tag = tr('눈 오는 포근함', 'Snowy coziness');
        reason = tr(
          '눈 내리는 날 포근하게 감싸 주는 겨울 시그니처예요',
          'A winter signature that wraps you up on a snowy day',
        );
      }
    } else if (weather.isHumid) {
      if (isCleanMusk || isFreshCitrus) score += 8;
      if (profile.isHeavySweet) score -= 6;
    } else if (weather.isDry) {
      if (isWarmDeep || isFloral) score += 5;
    }

    // 동점 시 안정적 결정성 유지
    score += (p.id.hashCode.abs() % 7) * 0.05;
    scored.add((p, score, tag, reason));
  }

  scored.sort((a, b) => b.$2.compareTo(a.$2));
  return [
    for (var i = 0; i < scored.length && i < 3; i++)
      WeatherPerfumePick(
        perfume: scored[i].$1,
        rank: i + 1,
        score: scored[i].$2,
        tag: scored[i].$3,
        reason: scored[i].$4,
      ),
  ];
}
