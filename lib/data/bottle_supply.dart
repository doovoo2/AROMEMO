import 'dart:math' as math;

import '../core/format.dart';
import '../core/i18n.dart';
import 'models.dart';

/// 한 번 뿌릴 때 나오는 양(ml). 분사구마다 0.07~0.1ml 정도라 넉넉히 0.1ml로 셉니다.
const mlPerSpray = 0.1;

/// 고를 수 있는 병 용량(ml). 5·10ml는 소분 향수용입니다.
const bottleSizeChoices = [5, 10, 30, 50, 70, 75, 100, 125, 200];

/// 기록을 시작할 때 병에 남아 있던 양.
const bottleStartLevels = [(1.0, '새 병'), (0.75, '3/4'), (0.5, '절반'), (0.25, '1/4')];

/// 최근 사용 속도를 볼 기간(일).
const _rateWindowDays = 60;

/// 기록이 며칠 안 됐을 때 하루 평균이 튀지 않도록 잡는 최소 기간(일).
const _minSpanDays = 7;

/// 향수 병 설정: 용량과, 기록을 시작할 때 남아 있던 비율.
class BottleSetting {
  const BottleSetting({this.ml = 100, this.startLevel = 1.0});

  factory BottleSetting.fromJson(Map<String, dynamic> json) => BottleSetting(
    ml: switch (json['ml']) {
      final num v => v.toInt().clamp(1, 1000),
      _ => 100,
    },
    startLevel: switch (json['start']) {
      final num v => v.toDouble().clamp(0.05, 1.0),
      _ => 1.0,
    },
  );

  final int ml;
  final double startLevel;

  /// 이 병으로 뿌릴 수 있는 총횟수(예: 100ml 새 병 = 1,000회).
  int get totalSprays => (ml * startLevel / mlPerSpray).round();

  BottleSetting copyWith({int? ml, double? startLevel}) =>
      BottleSetting(ml: ml ?? this.ml, startLevel: startLevel ?? this.startLevel);

  Map<String, dynamic> toJson() => {'ml': ml, 'start': startLevel};

  @override
  bool operator ==(Object other) =>
      other is BottleSetting && other.ml == ml && other.startLevel == startLevel;

  @override
  int get hashCode => Object.hash(ml, startLevel);
}

/// 병 하나의 남은 양과 소진 예상.
class BottleSupply {
  const BottleSupply({
    required this.setting,
    required this.used,
    required this.logCount,
    this.perDay,
    this.runOutAt,
  });

  final BottleSetting setting;

  /// 기록에 남은 분사 횟수 합계.
  final int used;

  /// 이 향수를 기록한 날(기록 수).
  final int logCount;

  /// 최근 60일 기준 하루 평균 분사 수. 최근 기록이 없으면 null.
  final double? perDay;

  /// 지금 속도로 다 쓰는 날. 다 썼거나 셀 수 없으면 null.
  final DateTime? runOutAt;

  int get total => setting.totalSprays;
  int get remaining => math.max(0, total - used);
  bool get empty => remaining == 0;

  /// 남은 비율(0~1).
  double get level => total == 0 ? 0 : remaining / total;

  double get remainingMl => remaining * mlPerSpray;
}

/// [logs]에서 [perfumeId] 기록만 모아 남은 횟수와 소진 시점을 셉니다.
BottleSupply bottleSupplyFor(
  String perfumeId,
  List<SprayLog> logs,
  BottleSetting setting,
  DateTime now,
) {
  var used = 0;
  var count = 0;
  var recent = 0;
  DateTime? oldestRecent;
  final windowStart = now.subtract(const Duration(days: _rateWindowDays));
  for (final l in logs) {
    // 레이어링 기록이면 이 향수가 뿌려진 횟수만 셉니다(예전 기록은 메인 향수에 전부).
    final sprays = l.totalFor(perfumeId);
    if (sprays == 0) continue;
    used += sprays;
    count++;
    if (l.sprayedAt.isAfter(windowStart) && !l.sprayedAt.isAfter(now)) {
      recent += sprays;
      if (oldestRecent == null || l.sprayedAt.isBefore(oldestRecent)) oldestRecent = l.sprayedAt;
    }
  }
  final remaining = math.max(0, setting.totalSprays - used);
  double? perDay;
  DateTime? runOutAt;
  if (oldestRecent != null && recent > 0) {
    final span = (now.difference(oldestRecent).inHours / 24).clamp(
      _minSpanDays.toDouble(),
      _rateWindowDays.toDouble(),
    );
    perDay = recent / span;
    if (remaining > 0) {
      final days = (remaining / perDay).ceil();
      runOutAt = DateTime(now.year, now.month, now.day + days);
    }
  }
  return BottleSupply(
    setting: setting,
    used: used,
    logCount: count,
    perDay: perDay,
    runOutAt: runOutAt,
  );
}

/// '약 3개월 후'처럼 남은 기간을 말로.
String runOutAfterLabel(DateTime runOutAt, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final days = runOutAt.difference(today).inHours / 24;
  if (days < 1.5) return tr('오늘내일', 'within a day or two');
  if (days < 14) {
    return tr('약 ${days.round()}일 후', 'in about ${days.round()} days', '約${days.round()}日後');
  }
  if (days < 60) {
    return tr(
      '약 ${(days / 7).round()}주 후',
      'in about ${(days / 7).round()} weeks',
      '約${(days / 7).round()}週間後',
    );
  }
  if (days < 730) {
    return tr(
      '약 ${(days / 30.4).round()}개월 후',
      'in about ${(days / 30.4).round()} months',
      '約${(days / 30.4).round()}か月後',
    );
  }
  return tr(
    '약 ${(days / 365).round()}년 후',
    'in about ${(days / 365).round()} years',
    '約${(days / 365).round()}年後',
  );
}

/// '2027년 4월쯤'처럼 다 쓰는 때를 말로(두 달 안이면 날짜까지).
String runOutDateLabel(DateTime runOutAt, DateTime now) {
  final soon = runOutAt.difference(now).inDays < 60;
  final year = runOutAt.year == now.year
      ? ''
      : tr('${runOutAt.year}년 ', ', ${runOutAt.year}', '${runOutAt.year}年');
  return soon
      ? tr(
          '$year${runOutAt.month}월 ${runOutAt.day}일쯤',
          'around ${monthShortEn(runOutAt.month)} ${runOutAt.day}$year',
          '$year${runOutAt.month}月${runOutAt.day}日ごろ',
        )
      : tr(
          '${runOutAt.year}년 ${runOutAt.month}월쯤',
          'around ${monthShortEn(runOutAt.month)} ${runOutAt.year}',
          '${runOutAt.year}年${runOutAt.month}月ごろ',
        );
}

/// 1,000처럼 세 자리마다 쉼표.
String groupDigits(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}
