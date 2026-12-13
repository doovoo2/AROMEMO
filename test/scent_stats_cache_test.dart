import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_stats.dart';

class _CountedPerfume extends Fake implements Perfume {
  _CountedPerfume(this.key);
  final String key;
  int reads = 0;
  @override
  String get id {
    reads++;
    return key;
  }

  @override
  String get nameLocal => key;
  @override
  String get family => '우디';
}

void main() {
  test('주간 집계는 순서를 유지하며 일별 향수 ID를 선형 횟수로 비교한다', () {
    final now = DateTime(2026, 12, 12);
    final catalog = {for (var i = 0; i < 200; i++) 'p$i': _CountedPerfume('p$i')};
    final logs = [
      for (final key in catalog.keys)
        SprayLog(
          id: 'log-$key',
          perfumeId: key,
          sprayedAt: now,
          occasion: Occasion.beforeWork,
          points: const {BodyPart.wristL: 1},
          tags: ['공통', key],
        ),
    ];
    final report = computeScentStats(
      logs: logs,
      catalogById: catalog,
      ownedIds: {},
      range: StatsRange.lastWeek,
      now: now,
    );
    final day = report.weeklyDays.single;
    expect(day.perfumes, orderedEquals(catalog.values));
    expect(day.perfumeNames, orderedEquals(catalog.keys));
    expect(day.hashtags, ['공통', ...catalog.keys]);
    final reads = catalog.values.fold<int>(0, (sum, p) => sum + p.reads);
    expect(reads, lessThanOrEqualTo(4 * logs.length));
  });

  test('미래 날짜는 이번 달·최근 3개월·최근 30일 착향 집계에서 제외한다', () {
    final perfume = sampleCatalog.first;
    for (final range in [StatsRange.thisMonth, StatsRange.last3Months, StatsRange.lastWeek]) {
      final report = computeScentStats(
        logs: [
          SprayLog(
            id: 'future',
            perfumeId: perfume.id,
            sprayedAt: DateTime(2026, 12, 13),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.wristL: 1},
          ),
        ],
        catalogById: {perfume.id: perfume},
        ownedIds: {perfume.id},
        range: range,
        now: DateTime(2026, 12, 12, 12),
      );
      expect(report.totalLogs, 0);
      expect(report.neglectedOwned, [perfume]);
    }
  });

  test('통계 캐시 날짜는 시각이 아니라 연·월·일로 비교한다', () {
    expect(
      isSameScentStatsCacheDay(DateTime(2026, 12, 12, 0), DateTime(2026, 12, 12, 23, 59)),
      isTrue,
    );
    expect(
      isSameScentStatsCacheDay(DateTime(2026, 12, 12, 23, 59), DateTime(2026, 12, 13)),
      isFalse,
    );
    expect(isSameScentStatsCacheDay(DateTime(2026, 12, 31), DateTime(2027, 1, 1)), isFalse);
  });
}
