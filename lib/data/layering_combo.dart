import '../core/format.dart';
import 'models.dart';

/// 내 레이어링 조합: 함께 뿌리는 향수들(①메인 + ②③레이어링)과, 저장할 때 골랐다면
/// 향수별로 어디에 몇 번 뿌리는지까지. 뿌리기 시트에서 한 번에 불러옵니다.
class LayeringCombo {
  const LayeringCombo({
    required this.id,
    required this.name,
    required this.perfumeIds,
    this.points = const {},
    required this.createdAt,
  });

  /// 한 사람이 저장해 둘 수 있는 조합 수.
  static const int maxCount = 30;
  static const int nameMaxLength = 20;

  final String id;

  /// 사용자가 붙인 이름. 비어 있으면 화면에서 향수 이름을 이어 붙여 보여 줍니다.
  final String name;

  /// [메인, 레이어링…] 순서의 향수 ID(2~3개, 중복 없음).
  final List<String> perfumeIds;

  /// 향수별 부위·횟수(없으면 향수만 불러옵니다).
  final Map<String, Map<BodyPart, int>> points;
  final DateTime createdAt;

  String get mainId => perfumeIds.first;
  List<String> get layeredIds => perfumeIds.sublist(1);
  bool get hasPattern => points.isNotEmpty;
  int get total =>
      points.values.fold(0, (sum, parts) => sum + parts.values.fold(0, (a, b) => a + b));

  /// 같은 향수 구성(순서까지 같음)인지.
  bool samePerfumes(List<String> ids) =>
      ids.length == perfumeIds.length &&
      [for (var i = 0; i < ids.length; i++) ids[i] == perfumeIds[i]].every((same) => same);

  LayeringCombo copyWith({String? name, Map<String, Map<BodyPart, int>>? points}) => LayeringCombo(
    id: id,
    name: name ?? this.name,
    perfumeIds: perfumeIds,
    points: points ?? this.points,
    createdAt: createdAt,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'perfume_ids': perfumeIds,
    if (points.isNotEmpty)
      'points': {
        for (final e in points.entries)
          e.key: {for (final p in e.value.entries) p.key.code: p.value},
      },
    'created_at': createdAt.toIso8601String(),
  };

  /// 저장본을 읽습니다. 향수가 2개 미만이면 조합이 아니므로 [FormatException].
  factory LayeringCombo.fromJson(Map<String, dynamic> json) {
    List<String> idsBy(String Function(String id) convert) {
      final ids = <String>[];
      for (final raw in (json['perfume_ids'] as List?) ?? const []) {
        final s = convert('$raw'.trim());
        if (s.isNotEmpty && !ids.contains(s)) ids.add(s);
        if (ids.length > SprayLog.maxLayeredCount) break;
      }
      return ids;
    }

    var ids = idsBy(currentPerfumeId);
    var merged = true;
    // 두 번 등록됐던 같은 향수끼리 만든 조합은 하나로 합치면 사라지므로 그대로 둡니다.
    if (ids.length < 2) {
      ids = idsBy((id) => id);
      merged = false;
    }
    if (ids.length < 2) throw const FormatException('layering combo needs 2+ perfumes');

    final points = <String, Map<BodyPart, int>>{};
    final rawPoints = switch (json['points']) {
      final Map raw when merged => withCurrentPerfumeIds({
        for (final e in raw.entries) '${e.key}': e.value,
      }),
      final Map raw => raw,
      _ => null,
    };
    if (rawPoints != null) {
      var budget = SprayLog.maxTotalSprays;
      for (final pid in ids) {
        final rawParts = rawPoints[pid];
        if (rawParts is! Map) continue;
        final parts = <BodyPart, int>{};
        rawParts.forEach((key, value) {
          if (budget <= 0) return;
          final part = BodyPart.fromCode('$key');
          if (part != null && value is num && value > 0) {
            final n = value.toInt().clamp(1, budget);
            parts[part] = n;
            budget -= n;
          }
        });
        if (parts.isNotEmpty) points[pid] = parts;
      }
    }
    final name = '${json['name'] ?? ''}'.trim();
    final safeName = truncateGraphemes(name, nameMaxLength);
    return LayeringCombo(
      id: '${json['id'] ?? 'combo-${ids.join('+')}'}',
      name: safeName,
      perfumeIds: ids,
      points: points,
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}') ?? DateTime(2026),
    );
  }
}
