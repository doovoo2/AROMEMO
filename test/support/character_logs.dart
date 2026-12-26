import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_character.dart';

/// 이달의 향기 캐릭터 테스트에 쓰는 기록.
const warmId = 'tf_tobacco_vanille';
const freshId = 'adp_colonia';
const warmIds = [warmId, 'pdm_herod', 'mm_by_the_fireplace', 'kilian_angels_share', 'mm_jazz_club'];
const freshIds = [
  freshId,
  'pdm_sedley',
  'penhaligons_blenheim_bouquet',
  'lelabo_bergamote22',
  'mfk_petit_matin',
];

final catalogMap = {for (final p in sampleCatalog) p.id: p};

SprayLog log(
  DateTime at, {
  String id = warmId,
  Occasion occasion = Occasion.bedtime,
  List<String> tags = const [],
  double? temp,
  String? weather,
}) => SprayLog(
  id: 'log-${at.microsecondsSinceEpoch}',
  perfumeId: id,
  sprayedAt: at,
  occasion: occasion,
  points: const {BodyPart.wristL: 1},
  tags: tags,
  weatherTempC: temp,
  weatherKind: weather ?? (temp == null ? null : 'partlyCloudy'),
);

/// [from]부터 하루에 하나씩 저녁 8시에 [count]개.
List<SprayLog> everyDay({
  required DateTime from,
  required int count,
  String id = warmId,
  Occasion occasion = Occasion.bedtime,
  List<String> tags = const [],
  double? temp,
}) => [
  for (var i = 0; i < count; i++)
    log(
      DateTime(from.year, from.month, from.day + i, 20),
      id: id,
      occasion: occasion,
      tags: tags,
      temp: temp,
    ),
];

/// [c]가 나오는 기록 20개.
List<SprayLog> logsFor(ScentCharacter c, {DateTime? from}) {
  final start = from ?? DateTime(2026, 12, 1);
  final ids = c.warm ? warmIds : freshIds;
  return [
    for (var i = 0; i < 20; i++)
      log(
        DateTime(start.year, start.month, start.day + i, 20),
        id: c.regular && i % 4 != 0 ? ids.first : ids[i % ids.length],
        occasion: c.forMe ? Occasion.afterShower : Occasion.beforeDate,
      ),
  ];
}
