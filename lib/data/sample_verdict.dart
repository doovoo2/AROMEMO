import 'bottle_supply.dart';
import 'models.dart';

const kVerdictWears = 3;
const kFreeVerdicts = 2;

/// 본품으로 바꾸거나 컬렉션에서 빼도 이미 남긴 답은 결과에 남습니다.
class SampleVerdict {
  const SampleVerdict({
    required this.perfumeId,
    required this.wears,
    required this.yes,
    required this.no,
    required this.stayed,
  });

  final String perfumeId;
  final List<SprayLog> wears;
  final int yes;
  final int no;

  /// 향이 남았다는 답이 없으면 null입니다.
  final Duration? stayed;
  int get total => wears.length;
  bool get ready => total >= kVerdictWears;
}

SampleVerdict sampleVerdictFor(String perfumeId, List<SprayLog> logs) {
  final wears = <SprayLog>[];
  var yes = 0;
  var no = 0;
  Duration? stayed;
  for (final log in logs) {
    final check = log.check;
    if (log.isLayered || log.perfumeId != perfumeId || check == null) continue;
    wears.add(log);
    if (check.again == WearAgain.yes) yes++;
    if (check.again == WearAgain.no) no++;
    final elapsed = check.answeredAt.difference(log.sprayedAt);
    if (check.stay != ScentStay.gone &&
        !elapsed.isNegative &&
        (stayed == null || elapsed > stayed)) {
      stayed = elapsed;
    }
  }
  wears.sort((a, b) => a.sprayedAt.compareTo(b.sprayedAt));
  return SampleVerdict(
    perfumeId: perfumeId,
    wears: List.unmodifiable(wears),
    yes: yes,
    no: no,
    stayed: stayed,
  );
}

/// 아직 답하지 않은 샘플 기록들. 묻는 때가 이른 것부터입니다.
///
/// 기록마다 정해 둔 때([SprayLog.askAt])에 한 번씩 묻고, 물은 뒤 하루가 지나거나([SprayLog.askUntil])
/// 사용자가 닫은([dismissed]) 것은 뺍니다. 향수마다 답이 [kVerdictWears]번 모이면 더 묻지 않습니다.
List<SprayLog> openWearChecks(
  List<SprayLog> logs,
  Map<String, BottleSetting> bottleSettings,
  DateTime now, {
  Set<String> dismissed = const {},
}) {
  final left = <String, int>{};
  for (final log in logs) {
    if (log.isLayered || log.check == null) continue;
    left[log.perfumeId] = (left[log.perfumeId] ?? kVerdictWears) - 1;
  }
  final open = [
    for (final log in logs)
      if (!log.isLayered &&
          log.check == null &&
          !dismissed.contains(log.id) &&
          bottleSettings[log.perfumeId]?.kind == BottleKind.sample &&
          !log.sprayedAt.isAfter(now) &&
          now.isBefore(log.askUntil))
        log,
  ]..sort((a, b) => a.askAt.compareTo(b.askAt));
  final asks = <SprayLog>[];
  for (final log in open) {
    final rest = left[log.perfumeId] ?? kVerdictWears;
    if (rest <= 0) continue;
    left[log.perfumeId] = rest - 1;
    asks.add(log);
  }
  return asks;
}

/// [open]([openWearChecks]의 결과) 가운데 정한 때가 되어 지금 물을 기록들(이른 순).
List<SprayLog> dueWearChecks(List<SprayLog> open, DateTime now) => [
  for (final log in open)
    if (!log.askAt.isAfter(now)) log,
];

/// 지금 물을 기록 하나(없으면 null).
SprayLog? pendingWearCheck(
  List<SprayLog> logs,
  Map<String, BottleSetting> bottleSettings,
  DateTime now, {
  Set<String> dismissed = const {},
}) =>
    dueWearChecks(openWearChecks(logs, bottleSettings, now, dismissed: dismissed), now).firstOrNull;
