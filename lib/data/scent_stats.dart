import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import 'diary_place.dart';
import 'models.dart';
import 'record_tags.dart';
import 'weather_recommender.dart';

/// 통계 조회 기간(주 · 달 · 3개월 · 전체).
enum StatsRange {
  lastWeek('1주일', '1 week'),
  thisMonth('이번 달', '1 month'),
  last3Months('3개월', '3 months'),
  allTime('전체', 'All');

  const StatsRange(this.labelKo, this.labelEn);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
}

/// 1주일 통계에서 날짜별 날씨·착향 향수·해시태그를 간략히 보여 주기 위한 일별 요약.
class WeeklyDayDigest {
  const WeeklyDayDigest({
    required this.date,
    required this.weatherKind,
    required this.tempC,
    required this.perfumeNames,
    required this.perfumes,
    required this.sprayCount,
    required this.hashtags,
  });

  final DateTime date;
  final WeatherKind weatherKind;
  final double tempC;
  final List<String> perfumeNames;
  final List<Perfume> perfumes;
  final int sprayCount;
  final List<String> hashtags;
}

class PerfumeWearStat {
  const PerfumeWearStat({
    required this.perfume,
    required this.wearCount,
    required this.sprayCount,
    required this.share,
  });

  final Perfume perfume;
  final int wearCount;
  final int sprayCount;
  final double share;
}

class FamilyDnaStat {
  const FamilyDnaStat({
    required this.keyKo,
    required this.labelEn,
    required this.count,
    required this.share,
    required this.color,
  });

  final String keyKo;
  final String labelEn;
  final int count;
  final double share;
  final Color color;

  String get label => tr(keyKo, labelEn);
}

/// 통계 결과를 같은 날짜에서만 재사용할 수 있는지 비교합니다.
bool isSameScentStatsCacheDay(DateTime? cachedAt, DateTime now) =>
    cachedAt != null &&
    cachedAt.year == now.year &&
    cachedAt.month == now.month &&
    cachedAt.day == now.day;

class ScentStatsReport {
  const ScentStatsReport({
    required this.range,
    required this.anchorDate,
    required this.totalLogs,
    required this.totalSprays,
    required this.activeDays,
    required this.uniquePerfumes,
    required this.layeredLogs,
    required this.topPerfumes,
    required this.familyDna,
    required this.topMoodTags,
    required this.topPlaces,
    required this.neglectedOwned,
    this.topOccasion,
    this.weeklyDays = const [],
  });

  final StatsRange range;
  final DateTime anchorDate;
  final int totalLogs;
  final int totalSprays;
  final int activeDays;
  final int uniquePerfumes;
  final int layeredLogs;
  final List<PerfumeWearStat> topPerfumes;
  final List<FamilyDnaStat> familyDna;
  final List<String> topMoodTags;
  final List<DiaryPlace> topPlaces;
  final List<Perfume> neglectedOwned;
  final Occasion? topOccasion;
  final List<WeeklyDayDigest> weeklyDays;

  String get periodTitle {
    return switch (range) {
      StatsRange.lastWeek => _weeklyTitle(),
      StatsRange.thisMonth => tr(
        '${anchorDate.year}년 ${anchorDate.month}월 향기 결산',
        '${_enMonth(anchorDate.month)} ${anchorDate.year} Scent Recap',
        '${anchorDate.year}年${anchorDate.month}月の香りレポート',
      ),
      StatsRange.last3Months => tr('최근 3개월 향기 결산', 'Last 3 Months Scent Recap'),
      StatsRange.allTime => tr('전체 향기 아카이브 결산', 'All-Time Scent Recap'),
    };
  }

  String _weeklyTitle() {
    final end = DateTime(anchorDate.year, anchorDate.month, anchorDate.day);
    final start = DateTime(anchorDate.year, anchorDate.month, anchorDate.day - 6);
    return tr(
      '최근 1주일 결산 (${start.month}/${start.day}–${end.month}/${end.day})',
      'Weekly Recap (${_enMonth(start.month)} ${start.day}–${_enMonth(end.month)} ${end.day})',
      '直近1週間のレポート (${start.month}/${start.day}–${end.month}/${end.day})',
    );
  }

  static String _enMonth(int m) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][(m - 1).clamp(0, 11)];
}

/// 향수 계열 문자열을 대표 DNA 7축으로 정규화합니다.
(String, String, Color) classifyFamilyDna(String family) {
  final f = family.toLowerCase();
  if (f.contains('플로럴') || f.contains('로즈') || f.contains('floral') || f.contains('rose')) {
    return ('플로럴', 'Floral', const Color(0xFFD96E94));
  }
  if (f.contains('우디') ||
      f.contains('우드') ||
      f.contains('베티버') ||
      f.contains('wood') ||
      f.contains('oud')) {
    return ('우디', 'Woody', const Color(0xFF8C694D));
  }
  if (f.contains('시트러스') || f.contains('citrus')) {
    return ('시트러스', 'Citrus', const Color(0xFFE7A93C));
  }
  if (f.contains('머스크') ||
      f.contains('알데하이드') ||
      f.contains('파우더') ||
      f.contains('코튼') ||
      f.contains('musk')) {
    return ('머스크', 'Musk', const Color(0xFF9F8FC7));
  }
  if (f.contains('앰버') ||
      f.contains('바닐라') ||
      f.contains('구르망') ||
      f.contains('오리엔탈') ||
      f.contains('amber') ||
      f.contains('vanilla')) {
    return ('앰버·바닐라', 'Amber & Vanilla', const Color(0xFFC97848));
  }
  if (f.contains('그린') ||
      f.contains('티') ||
      f.contains('아로마') ||
      f.contains('허벌') ||
      f.contains('green') ||
      f.contains('tea')) {
    return ('그린·티', 'Green & Tea', const Color(0xFF66A176));
  }
  if (f.contains('아쿠아') ||
      f.contains('마린') ||
      f.contains('프레시') ||
      f.contains('aqua') ||
      f.contains('marine')) {
    return ('아쿠아틱', 'Aquatic', const Color(0xFF569EC4));
  }
  return ('스파이시·프루티', 'Spicy & Fruity', const Color(0xFFC25763));
}

/// 선택한 기간의 분사 기록을 집계해 주간/월간/3개월/전체 향기 통계 리포트를 계산합니다.
ScentStatsReport computeScentStats({
  required List<SprayLog> logs,
  required Map<String, Perfume> catalogById,
  required Set<String> ownedIds,
  required StatsRange range,
  required DateTime now,
  WeatherSnapshot? todayWeather,
}) {
  final todayStart = DateTime(now.year, now.month, now.day);
  final weekStart = DateTime(now.year, now.month, now.day - 6);
  final threeMonthsStart = DateTime(now.year, now.month, now.day - 90);

  final filtered = logs.where((l) {
    final logDay = DateTime(l.sprayedAt.year, l.sprayedAt.month, l.sprayedAt.day);
    return switch (range) {
      StatsRange.lastWeek => !logDay.isBefore(weekStart) && !logDay.isAfter(todayStart),
      StatsRange.thisMonth => l.sprayedAt.year == now.year && l.sprayedAt.month == now.month,
      StatsRange.last3Months => !logDay.isBefore(threeMonthsStart),
      StatsRange.allTime => true,
    };
  }).toList();

  var totalSprays = 0;
  var layeredLogs = 0;
  final dayKeys = <String>{};
  final wearByPerfume = <String, int>{};
  final sprayByPerfume = <String, int>{};
  final familyCounts = <String, int>{};
  final familyMeta = <String, (String, Color)>{};
  final occasionCounts = <Occasion, int>{};
  final moodCounts = <String, int>{};
  final placeCounts = <DiaryPlace, int>{};

  for (final l in filtered) {
    totalSprays += l.total;
    if (l.isLayered) layeredLogs++;
    dayKeys.add('${l.sprayedAt.year}-${l.sprayedAt.month}-${l.sprayedAt.day}');
    occasionCounts[l.occasion] = (occasionCounts[l.occasion] ?? 0) + 1;

    final place = DiaryPlace.fromTags(l.tags, occasion: l.occasion);
    placeCounts[place] = (placeCounts[place] ?? 0) + 1;

    for (final tag in l.tags) {
      if (RecordTagCategory.mood.presets.contains(tag)) {
        moodCounts[tag] = (moodCounts[tag] ?? 0) + 1;
      }
    }

    for (final pid in l.allPerfumeIds) {
      final sprays = l.totalFor(pid); // 레이어링이면 그 향수가 뿌려진 횟수만
      if (l.hasPerfumeBreakdown && sprays == 0) continue;
      wearByPerfume[pid] = (wearByPerfume[pid] ?? 0) + 1;
      if (sprays > 0) sprayByPerfume[pid] = (sprayByPerfume[pid] ?? 0) + sprays;
      final perfume = catalogById[pid];
      if (perfume != null) {
        final (ko, en, color) = classifyFamilyDna(perfume.family);
        familyCounts[ko] = (familyCounts[ko] ?? 0) + 1;
        familyMeta[ko] = (en, color);
      }
    }
  }

  final totalWears = wearByPerfume.values.fold<int>(0, (a, b) => a + b);
  final sortedPerfumes = wearByPerfume.entries.toList()
    ..sort((a, b) {
      final cmp = b.value.compareTo(a.value);
      if (cmp != 0) return cmp;
      return (sprayByPerfume[b.key] ?? 0).compareTo(sprayByPerfume[a.key] ?? 0);
    });
  final topPerfumes = <PerfumeWearStat>[
    for (final e in sortedPerfumes)
      if (catalogById[e.key] != null)
        PerfumeWearStat(
          perfume: catalogById[e.key]!,
          wearCount: e.value,
          sprayCount: sprayByPerfume[e.key] ?? e.value,
          share: totalWears > 0 ? e.value / totalWears : 0,
        ),
  ].take(5).toList();

  final totalFamily = familyCounts.values.fold<int>(0, (a, b) => a + b);
  final sortedFamilies = familyCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  final familyDna = <FamilyDnaStat>[
    for (final e in sortedFamilies.take(6))
      FamilyDnaStat(
        keyKo: e.key,
        labelEn: familyMeta[e.key]!.$1,
        count: e.value,
        share: totalFamily > 0 ? e.value / totalFamily : 0,
        color: familyMeta[e.key]!.$2,
      ),
  ];

  Occasion? topOccasion;
  var bestOcc = 0;
  for (final e in occasionCounts.entries) {
    if (e.value > bestOcc) {
      bestOcc = e.value;
      topOccasion = e.key;
    }
  }

  final topMoodTags = (moodCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
      .take(3)
      .map((e) => e.key)
      .toList();

  final topPlaces = (placeCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
      .take(3)
      .map((e) => e.key)
      .toList();

  // 최근 30일간 한 번도 안 뿌린 보유 향수 ("오랜만에 뿌려볼까요?")
  final cutoff30 = now.subtract(const Duration(days: 30));
  final recent30Ids = <String>{
    for (final l in logs)
      if (!l.sprayedAt.isBefore(cutoff30)) ...l.allPerfumeIds,
  };
  final neglectedOwned = <Perfume>[
    for (final id in ownedIds)
      if (!recent30Ids.contains(id) && catalogById[id] != null) catalogById[id]!,
  ].take(4).toList();

  final weeklyDays = range == StatsRange.lastWeek
      ? _buildWeeklyDigest(
          logs: filtered,
          catalogById: catalogById,
          todayStart: todayStart,
          todayWeather: todayWeather,
        )
      : const <WeeklyDayDigest>[];

  return ScentStatsReport(
    range: range,
    anchorDate: now,
    totalLogs: filtered.length,
    totalSprays: totalSprays,
    activeDays: dayKeys.length,
    uniquePerfumes: wearByPerfume.length,
    layeredLogs: layeredLogs,
    topPerfumes: topPerfumes,
    familyDna: familyDna,
    topMoodTags: topMoodTags,
    topPlaces: topPlaces,
    neglectedOwned: neglectedOwned,
    topOccasion: topOccasion,
    weeklyDays: weeklyDays,
  );
}

List<WeeklyDayDigest> _buildWeeklyDigest({
  required List<SprayLog> logs,
  required Map<String, Perfume> catalogById,
  required DateTime todayStart,
  required WeatherSnapshot? todayWeather,
}) {
  final byDay = <DateTime, List<SprayLog>>{};
  for (final l in logs) {
    final d = DateTime(l.sprayedAt.year, l.sprayedAt.month, l.sprayedAt.day);
    (byDay[d] ??= []).add(l);
  }
  final sortedDays = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  final result = <WeeklyDayDigest>[];
  for (final day in sortedDays) {
    final dayLogs = byDay[day]!;
    final perfumes = <String>[];
    final perfumeObjects = <Perfume>[];
    final tags = <String>[];
    var sprays = 0;
    WeatherKind? savedKind;
    double? savedTemp;

    for (final l in dayLogs) {
      sprays += l.total;
      if (savedKind == null && l.weatherKind != null) {
        savedKind = WeatherKind.values.asNameMap()[l.weatherKind];
        savedTemp = l.weatherTempC;
      }
      for (final pid in l.allPerfumeIds) {
        final pObj = catalogById[pid];
        if (pObj != null && !perfumeObjects.any((e) => e.id == pObj.id)) {
          perfumeObjects.add(pObj);
        }
        final name = pObj?.nameLocal;
        if (name != null && !perfumes.contains(name)) perfumes.add(name);
      }
      for (final t in l.tags) {
        if (!tags.contains(t)) tags.add(t);
      }
    }

    final (kind, tempC) = _resolveDayWeather(
      day: day,
      todayStart: todayStart,
      todayWeather: todayWeather,
      savedKind: savedKind,
      savedTemp: savedTemp,
      tags: tags,
      memos: [for (final l in dayLogs) ?l.memo],
    );

    result.add(
      WeeklyDayDigest(
        date: day,
        weatherKind: kind,
        tempC: tempC,
        perfumeNames: perfumes,
        perfumes: perfumeObjects,
        sprayCount: sprays,
        hashtags: tags,
      ),
    );
  }
  return result;
}

(WeatherKind, double) _resolveDayWeather({
  required DateTime day,
  required DateTime todayStart,
  required WeatherSnapshot? todayWeather,
  required WeatherKind? savedKind,
  required double? savedTemp,
  required List<String> tags,
  required List<String> memos,
}) {
  final fallback = WeatherSnapshot.seasonalFallback(day);
  if (savedKind != null) {
    return (savedKind, savedTemp ?? fallback.tempC);
  }
  if (day == todayStart && todayWeather != null) {
    return (todayWeather.kind, todayWeather.tempC);
  }
  final text = '${tags.join(' ')} ${memos.join(' ')}'.toLowerCase();
  if (text.contains('눈') || text.contains('snow')) {
    return (WeatherKind.snow, fallback.tempC.clamp(-4.0, 2.0));
  }
  if (text.contains('비') || text.contains('우산') || text.contains('rain')) {
    return (WeatherKind.rain, fallback.tempC - 1.0);
  }
  if (text.contains('흐림') || text.contains('구름') || text.contains('cloud')) {
    return (WeatherKind.cloudy, fallback.tempC);
  }
  // 과거 기록에 날씨 메타데이터가 없을 때는 계절 기준에 날짜별 자연스러운 변동을 부여합니다.
  final seed = day.year * 1000 + day.month * 37 + day.day * 13;
  const cycle = [
    WeatherKind.clear,
    WeatherKind.partlyCloudy,
    WeatherKind.clear,
    WeatherKind.cloudy,
    WeatherKind.partlyCloudy,
  ];
  final delta = (seed % 5) - 2; // -2 ~ +2°C
  return (cycle[seed % cycle.length], fallback.tempC + delta);
}
