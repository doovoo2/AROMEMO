import 'dart:math' as math;

import '../core/format.dart';
import '../core/i18n.dart';
import 'models.dart';

export '../core/format.dart' show PriceCurrency, groupDigits;

enum BottleKind { full, sample }

enum BottleDecision { buy, sampleEnough, notForMe }

class BottlePrice {
  const BottlePrice({required this.amount, required this.currency})
    : assert(amount > 0 && amount <= maxAmount);

  static const maxAmount = 100000000;
  final double amount;
  final PriceCurrency currency;

  static bool isValidAmount(num amount) => amount.isFinite && amount > 0 && amount <= maxAmount;

  static BottlePrice? fromJson(Map<String, dynamic> json) {
    final amount = json['price'];
    final currency = PriceCurrency.values.where((v) => v.name == json['currency']).firstOrNull;
    if (currency == null || amount is! num || !isValidAmount(amount)) return null;
    return BottlePrice(amount: amount.toDouble(), currency: currency);
  }

  @override
  bool operator ==(Object other) =>
      other is BottlePrice && other.amount == amount && other.currency == currency;

  @override
  int get hashCode => Object.hash(amount, currency);
}

/// 산 값 입력 문자열을 통화 규칙에 맞게 숫자로 읽습니다. 잘못된 입력이나 범위 밖은 null.
///
/// - 마지막 구분 기호(., ,) 뒤가 1~2자리면 소수점, 3자리면 천 단위 구분자로 봅니다.
///   예: `85,50` → 85.5, `1,234` → 1234, `1.234,56` → 1234.56, `1,234.56` → 1234.56.
/// - 원·엔은 소수를 저장하지 않고 반올림합니다(반올림 결과가 0이면 null).
double? parsePriceInput(String raw, PriceCurrency currency) {
  final cleaned = raw.replaceAll(RegExp(r'[\s\u00A0]'), '');
  if (cleaned.isEmpty || !RegExp(r'^[0-9.,]+$').hasMatch(cleaned)) return null;

  bool isValidThousands(String part, {String? disallowedSep}) {
    if (part.isEmpty) return false;
    final hasDot = part.contains('.');
    final hasComma = part.contains(',');
    if (hasDot && hasComma) return false;
    if (!hasDot && !hasComma) return RegExp(r'^\d+$').hasMatch(part);
    final sep = hasDot ? '.' : ',';
    if (sep == disallowedSep) return false;
    final groups = part.split(sep);
    if (groups.first.isEmpty || groups.first.length > 3) return false;
    for (var i = 1; i < groups.length; i++) {
      if (groups[i].length != 3) return false;
    }
    return true;
  }

  final lastDot = cleaned.lastIndexOf('.');
  final lastComma = cleaned.lastIndexOf(',');
  final lastSepIdx = math.max(lastDot, lastComma);

  double? value;
  if (lastSepIdx < 0) {
    value = double.tryParse(cleaned);
  } else {
    final sep = cleaned[lastSepIdx];
    final before = cleaned.substring(0, lastSepIdx);
    final after = cleaned.substring(lastSepIdx + 1);
    if (before.isEmpty || after.isEmpty) return null;
    if (after.length == 1 || after.length == 2) {
      if (!isValidThousands(before, disallowedSep: sep)) return null;
      final whole = before.replaceAll('.', '').replaceAll(',', '');
      value = double.tryParse('$whole.$after');
    } else if (after.length == 3) {
      if (!isValidThousands(cleaned)) return null;
      value = double.tryParse(cleaned.replaceAll('.', '').replaceAll(',', ''));
    } else {
      return null;
    }
  }

  if (value == null || !value.isFinite) return null;
  if (currency == PriceCurrency.krw || currency == PriceCurrency.jpy) {
    value = value.roundToDouble();
  }
  return BottlePrice.isValidAmount(value) ? value : null;
}

/// 한 번 뿌릴 때 나오는 양(ml). 분사구마다 0.07~0.1ml 정도라 넉넉히 0.1ml로 셉니다.
const mlPerSpray = 0.1;

/// 샘플로 볼 수 있는 가장 큰 용량(ml). 더 크면 본품입니다(12-27 사용자 결정).
const maxSampleMl = 10;

/// 고를 수 있는 용량(ml). 본품의 5·10ml는 소분 향수용입니다.
List<int> bottleSizeChoices(BottleKind kind) => kind == BottleKind.sample
    ? const [1, 2, 3, 5, 8, maxSampleMl]
    : const [5, 10, 30, 50, 70, 75, 100, 125, 200];

/// 기록을 시작할 때 병에 남아 있던 양.
const bottleStartLevels = [(1.0, '새 병'), (0.75, '3/4'), (0.5, '절반'), (0.25, '1/4')];

/// 최근 사용 속도를 볼 기간(일).
const _rateWindowDays = 60;

/// 기록이 며칠 안 됐을 때 하루 평균이 튀지 않도록 잡는 최소 기간(일).
const _minSpanDays = 7;

/// 향수 병 설정: 용량과, 이 병을 세기 시작할 때 남아 있던 비율.
class BottleSetting {
  const BottleSetting({
    int? ml,
    this.startLevel = 1.0,
    this.openedAt,
    this.kind = BottleKind.full,
    this.price,
    this._boughtOn,
    this.decision,
    this.rebuy,
  }) : ml = kind == BottleKind.sample
           ? (ml == null
                 ? 2
                 : ml > maxSampleMl
                 ? maxSampleMl
                 : ml)
           : ml ?? 100;

  static String _dateOnly(DateTime date) => date.toIso8601String().split('T').first;

  static DateTime? _parseDate(Object? raw) {
    if (raw is! String || raw.length != 10) return null;
    final date = DateTime.tryParse(raw);
    return date != null && _dateOnly(date) == raw ? date : null;
  }

  factory BottleSetting.fromJson(Map<String, dynamic> json) => BottleSetting(
    ml: switch (json['ml']) {
      final num v when v.isFinite => v.toInt().clamp(1, 1000),
      _ => null,
    },
    startLevel: switch (json['start']) {
      final num v when v.isFinite => v.toDouble().clamp(0.05, 1.0),
      _ => 1.0,
    },
    openedAt: switch (json['opened']) {
      final String v => DateTime.tryParse(v),
      _ => null,
    },
    kind: json['kind'] == 'sample' ? BottleKind.sample : BottleKind.full,
    price: BottlePrice.fromJson(json),
    boughtOn: _parseDate(json['boughtOn']),
    decision: BottleDecision.values.where((v) => v.name == json['decision']).firstOrNull,
    rebuy: json['rebuy'] is bool ? json['rebuy'] as bool : null,
  );

  final int ml;
  final double startLevel;
  final BottleKind kind;
  final BottlePrice? price;
  final DateTime? _boughtOn;
  DateTime? get boughtOn {
    final date = _boughtOn;
    return date == null ? null : DateTime(date.year, date.month, date.day);
  }

  final BottleDecision? decision;
  final bool? rebuy;

  /// '새 병 열었어요'를 누른 때. 이때부터의 기록만 이 병에서 뿌린 것으로 셉니다. null이면 모든 기록.
  final DateTime? openedAt;

  /// 이 병으로 뿌릴 수 있는 총횟수(예: 100ml 새 병 = 1,000회).
  int get totalSprays => (ml * startLevel / mlPerSpray).round();

  BottleSetting copyWith({
    int? ml,
    double? startLevel,
    BottleKind? kind,
    BottlePrice? price,
    DateTime? boughtOn,
    BottleDecision? decision,
    bool? rebuy,
    bool clearPrice = false,
    bool clearBoughtOn = false,
    bool clearDecision = false,
    bool clearRebuy = false,
    DateTime? openedAt,
    bool clearOpenedAt = false,
  }) => BottleSetting(
    // 종류를 바꾸면 기본 용량과 샘플이 될 수 없는 큰 용량만 새 종류에 맞추고, 직접 고른 다른 용량은 그대로 둡니다.
    ml:
        ml ??
        (kind != null &&
                kind != this.kind &&
                (this.ml == BottleSetting(kind: this.kind).ml ||
                    kind == BottleKind.sample && this.ml > maxSampleMl)
            ? null
            : this.ml),
    startLevel: startLevel ?? this.startLevel,
    openedAt: clearOpenedAt ? null : openedAt ?? this.openedAt,
    kind: kind ?? this.kind,
    price: clearPrice ? null : price ?? this.price,
    boughtOn: clearBoughtOn ? null : boughtOn ?? this.boughtOn,
    decision: clearDecision ? null : decision ?? this.decision,
    rebuy: clearRebuy ? null : rebuy ?? this.rebuy,
  );

  /// 샘플에서 본품으로 새로 들일 때에는 지난 결정만 남깁니다.
  BottleSetting toNewFullBottle(DateTime now) => BottleSetting(openedAt: now, decision: decision);

  /// 같은 용량의 새 병을 [now]에 열었습니다(가득 찬 양에서 다시 셈).
  BottleSetting newBottle(DateTime now) => copyWith(startLevel: 1, openedAt: now);

  /// 새 병을 연 때를 지우고 모든 기록을 셉니다.
  BottleSetting countingAllLogs() => copyWith(clearOpenedAt: true);

  Map<String, dynamic> toJson() => {
    'ml': ml,
    'start': startLevel,
    'opened': ?openedAt?.toIso8601String(),
    if (kind == BottleKind.sample) 'kind': kind.name,
    'price': ?price?.amount,
    'currency': ?price?.currency.name,
    if (boughtOn case final date?) 'boughtOn': _dateOnly(date),
    'decision': ?decision?.name,
    'rebuy': ?rebuy,
  };

  @override
  bool operator ==(Object other) =>
      other is BottleSetting &&
      other.ml == ml &&
      other.startLevel == startLevel &&
      other.openedAt == openedAt &&
      other.kind == kind &&
      other.price == price &&
      other.boughtOn == boughtOn &&
      other.decision == decision &&
      other.rebuy == rebuy;

  @override
  int get hashCode => Object.hash(ml, startLevel, openedAt, kind, price, boughtOn, decision, rebuy);
}

/// 병 하나의 남은 양과 소진 예상.
class BottleSupply {
  const BottleSupply({
    required this.setting,
    required this.used,
    required this.logCount,
    this.openedAt,
    this.perDay,
    this.runOutAt,
  });

  final BottleSetting setting;

  /// 이 병에서 뿌린 것으로 기록된 횟수.
  final int used;

  /// 이 향수를 기록한 날(기록 수).
  final int logCount;

  /// 이때부터의 기록만 [used]에 셌습니다. 모든 기록을 셌으면 null.
  final DateTime? openedAt;

  /// 최근 60일 기준 하루 평균 분사 수(새 병을 열기 전 기록도 포함). 최근 기록이 없으면 null.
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
  // 폰 시계가 앞서 있을 때 연 병이면 그때까지 아무것도 세지 못하므로, 앞날의 시각은 쓰지 않습니다
  // (여행으로 시간대가 바뀐 하루 안쪽 차이는 그대로 둠).
  final openedAt = switch (setting.openedAt) {
    final t? when !t.isAfter(now.add(const Duration(days: 1))) => t,
    _ => null,
  };
  for (final l in logs) {
    // 레이어링 기록이면 이 향수가 뿌려진 횟수만 셉니다(예전 기록은 메인 향수에 전부).
    final sprays = l.totalFor(perfumeId);
    if (sprays == 0) continue;
    if (openedAt == null || !l.sprayedAt.isBefore(openedAt)) used += sprays;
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
    openedAt: openedAt,
    perDay: perDay,
    runOutAt: runOutAt,
  );
}

/// 기록상 다 쓴 샘플. [used]는 이 샘플에서 뿌린 횟수, [openedAt]은 새 병으로 다시 센 때(없으면 null)입니다.
class EndedSample {
  const EndedSample({required this.perfumeId, required this.used, this.openedAt});

  final String perfumeId;
  final int used;
  final DateTime? openedAt;

  /// 안내를 닫은 샘플을 알아보는 이름. 같은 향수의 새 샘플을 똑같은 횟수로 다 써도 다시 묻습니다.
  String get key => [perfumeId, '$used', ?openedAt?.toIso8601String()].join(':');
}

/// [collection]에서 기록상 다 쓴 샘플들. 최근에 뿌린 것부터입니다.
List<EndedSample> endedSamples(
  Set<String> collection,
  Map<String, BottleSetting> settings,
  List<SprayLog> logs,
  DateTime now,
) {
  final ended = <(DateTime, EndedSample)>[];
  for (final id in collection) {
    final setting = settings[id];
    if (setting == null || setting.kind != BottleKind.sample) continue;
    final supply = bottleSupplyFor(id, logs, setting, now);
    if (!supply.empty) continue;
    var last = DateTime(0);
    for (final log in logs) {
      if (log.totalFor(id) > 0 && log.sprayedAt.isAfter(last)) last = log.sprayedAt;
    }
    ended.add((last, EndedSample(perfumeId: id, used: supply.used, openedAt: supply.openedAt)));
  }
  ended.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final (_, sample) in ended) sample];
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
