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

/// 다시 물을 샘플 기록 하나(2~24시간 전, 아직 답하지 않은 것 중 가장 최근).
/// 같은 향수를 더 나중에 뿌린 기록에 이미 답했으면 그 전 기록은 묻지 않습니다. 답하자마자 같은 질문이
/// 또 나오면 답이 저장되지 않은 것처럼 보입니다.
SprayLog? pendingWearCheck(
  List<SprayLog> logs,
  Map<String, BottleSetting> bottleSettings,
  DateTime now, {
  String? dismissedLogId,
}) {
  final answeredAt = <String, DateTime>{};
  for (final log in logs) {
    if (log.isLayered || log.check == null) continue;
    final last = answeredAt[log.perfumeId];
    if (last == null || log.sprayedAt.isAfter(last)) answeredAt[log.perfumeId] = log.sprayedAt;
  }
  SprayLog? newest;
  for (final log in logs) {
    if (log.isLayered ||
        log.check != null ||
        (answeredAt[log.perfumeId]?.isAfter(log.sprayedAt) ?? false) ||
        bottleSettings[log.perfumeId]?.kind != BottleKind.sample) {
      continue;
    }
    final elapsed = now.difference(log.sprayedAt);
    if (elapsed < const Duration(hours: 2) || elapsed >= const Duration(hours: 24)) continue;
    if (newest == null || log.sprayedAt.isAfter(newest.sprayedAt)) newest = log;
  }
  // 가장 최근 질문을 닫았을 때 이전 질문이 곧바로 나타나 둘이 번갈아 뜨지 않도록 합니다.
  return newest?.id == dismissedLogId ? null : newest;
}
