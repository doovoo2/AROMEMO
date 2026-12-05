import 'models.dart';

/// 날씨 상태(Open-Meteo WMO weather_code 기반).
enum WeatherKind {
  clear('맑음', '☀️'),
  partlyCloudy('구름 조금', '⛅'),
  cloudy('흐림', '☁️'),
  fog('안개', '🌫️'),
  rain('비', '🌧️'),
  snow('눈', '❄️'),
  storm('소나기', '⛈️');

  const WeatherKind(this.label, this.emoji);
  final String label;
  final String emoji;

  static WeatherKind fromWmoCode(int code) {
    if (code == 0 || code == 1) return WeatherKind.clear;
    if (code == 2) return WeatherKind.partlyCloudy;
    if (code == 3) return WeatherKind.cloudy;
    if (code == 45 || code == 48) return WeatherKind.fog;
    if (code >= 71 && code <= 77 || code == 85 || code == 86) return WeatherKind.snow;
    if (code >= 95) return WeatherKind.storm;
    if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return WeatherKind.rain;
    return WeatherKind.partlyCloudy;
  }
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
    required this.fetchedAt,
  });

  final String locationName;
  final double tempC;
  final int humidity;
  final double windKmh;
  final WeatherKind kind;
  final bool isLiveLocation;
  final DateTime fetchedAt;

  /// 오프라인/권한 거부 시 계절에 맞춘 자연스러운 기본 날씨.
  factory WeatherSnapshot.seasonalFallback(DateTime now) {
    final m = now.month;
    if (m == 12 || m <= 2) {
      return WeatherSnapshot(
        locationName: '서울',
        tempC: 4.0,
        humidity: 44,
        windKmh: 9.0,
        kind: WeatherKind.clear,
        isLiveLocation: false,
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
      fetchedAt: now,
    );
  }

  bool get isCold => tempC <= 10.0;
  bool get isHot => tempC >= 23.0;
  bool get isHumid => humidity >= 70 || kind == WeatherKind.rain || kind == WeatherKind.storm;
  bool get isDry => humidity <= 45;

  String get summaryBadge => '${tempC.round()}° · ${kind.label} · 습도 $humidity%';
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

/// 현재 날씨(기온·습도·강수)를 분석해 보유 향수 중 가장 잘 어울리는 Top 3를 추천합니다.
List<WeatherPerfumePick> recommendTop3ByWeather(List<Perfume> owned, WeatherSnapshot weather) {
  if (owned.isEmpty) return const [];

  final scored = <(Perfume, double, String, String)>[];
  for (final p in owned) {
    final text =
        '${p.family} ${p.top.join(' ')} ${p.middle.join(' ')} ${p.base.join(' ')} ${p.description}';
    var score = 50.0;
    var tag = '오늘의 무드';
    var reason = '오늘 날씨와 밸런스가 좋아요';

    bool hasAny(List<String> kws) => kws.any(text.contains);

    final isWarmDeep = hasAny(['우디', '오드', '앰버', '바닐라', '통카', '스파이시', '가죽', '샌달우드', '체리', '인센스']);
    final isFreshCitrus = hasAny([
      '시트러스',
      '레몬',
      '베르가못',
      '씨 솔트',
      '아로마틱',
      '그린',
      '무화과',
      '배',
      '파인애플',
      '세이지',
    ]);
    final isCleanMusk = hasAny(['머스크', '알데하이드', '비누', '린넨', '화이트', '아이리스', '코튼']);
    final isFloral = hasAny(['플로럴', '장미', '프리지아', '자스민', '라벤더', '바이올렛', '꽃']);

    // 1) 기온별 농도(부향률) + 향조 매칭
    if (weather.isCold) {
      if (isWarmDeep) {
        score += 24;
        tag = '포근한 잔향';
        reason = '쌀쌀한 ${weather.tempC.round()}°에 따뜻한 우디·앰버가 오래 남아요';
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
        tag = '우아한 온기';
        reason = '찬 공기 속에서 플로럴 잔향이 깔끔하게 피어나요';
      }
      if (isCleanMusk && !isWarmDeep) {
        score += 12;
        tag = '포근 머스크';
        reason = '차가운 겨울 공기에 포근한 살냄새처럼 감겨요';
      }
    } else if (weather.isHot) {
      if (isFreshCitrus) {
        score += 26;
        tag = '청량 상쾌';
        reason = '더운 ${weather.tempC.round()}°에 맑은 시트러스·그린이 산뜻해요';
      }
      if (isCleanMusk) {
        score += 18;
        if (!isFreshCitrus) {
          tag = '깨끗한 비누';
          reason = '무더운 날에도 답답함 없이 깔끔하게 유지돼요';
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
        tag = '산들 플로럴';
        reason = '선선한 ${weather.tempC.round()}° 바람에 꽃향이 기분 좋게 퍼져요';
      }
      if (isFreshCitrus) {
        score += 15;
        if (!isFloral) {
          tag = '산뜻 데일리';
          reason = '쾌적한 기온에 상쾌한 첫향이 부담 없이 어울려요';
        }
      }
      if (isWarmDeep) {
        score += 12;
        if (!isFloral && !isFreshCitrus) {
          tag = '차분한 무드';
          reason = '적당한 기온에 깊이 있는 우디 노트가 은은해요';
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
        tag = '비 오는 날 딱';
        reason = '습한 비 오는 날, 눅눅함을 덜어 주는 깔끔한 향이에요';
      } else if (hasAny(['우디', '샌달우드', '오드', '자작나무'])) {
        score += 10;
        tag = '비 오는 우디';
        reason = '빗소리와 차분한 우디 노트가 완벽하게 어우러져요';
      }
    } else if (weather.kind == WeatherKind.snow) {
      if (isWarmDeep || isCleanMusk) {
        score += 14;
        tag = '눈 오는 포근함';
        reason = '눈 내리는 날 포근하게 감싸 주는 겨울 시그니처예요';
      }
    } else if (weather.isHumid) {
      if (isCleanMusk || isFreshCitrus) score += 8;
      if (hasAny(['바닐라', '체리'])) score -= 6;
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
