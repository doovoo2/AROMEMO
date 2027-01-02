// 향의 계열 열두 가지와, 평소 드물던 계열을 자주 입은 달의 이야기.
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/character_report.dart';
import 'package:fragrance_diary/data/character_report_text.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/scent_groups.dart';

import 'support/character_logs.dart';

/// 계열이 정확히 [groups]인 카탈로그 향수.
Perfume _of(List<String> groups) => sampleCatalog.firstWhere((p) {
  final mine = scentGroupsOf(p);
  return mine.length == groups.length && mine.first == groups.first && mine.every(groups.contains);
});

final _gourmand = _of(['구르망']);
final _floral = _of(['플로럴']);

/// [month]에 하루 하나씩: 향수마다 며칠.
List<SprayLog> _month(
  int month,
  List<(Perfume, int)> wears, {
  Occasion occasion = Occasion.beforeWork,
  String look = 'denim',
}) {
  var day = 0;
  return [
    for (final (p, n) in wears)
      for (var i = 0; i < n; i++)
        SprayLog(
          id: '$month-${++day}',
          sprayedAt: DateTime(2027, month, day, 12),
          perfumeId: p.id,
          occasion: occasion,
          avatar: Avatar(lookId: look),
          points: const {BodyPart.wristL: 1},
        ),
  ];
}

CharacterReport _report(List<SprayLog> logs) {
  final results = characterTimeline(logs, catalogMap, DateTime(2027, 6)).results;
  return CharacterReport(results.last, past: results.take(results.length - 1).toList());
}

String _plain(String line) => storyParts(line).map((p) => p.text).join();

void main() {
  tearDown(() => L.current = AppLang.ko);

  test('카탈로그 향수의 계열은 열두 가지로 묶이고, 첫 낱말이 대표 계열이다', () {
    final none = sampleCatalog.where((p) => scentGroupsOf(p).isEmpty).length;
    expect(none / sampleCatalog.length, lessThan(0.02));
    final groups = {for (final p in sampleCatalog) ...scentGroupsOf(p)};
    expect(groups, kScentGroups.keys.toSet());
    expect(scentGroupsOf(catalogMap[warmId]!), ['앰버', '스파이시', '구르망']);
    for (final lang in [AppLang.en, AppLang.ja]) {
      L.current = lang;
      for (final g in kScentGroups.keys) {
        expect(trFamily(g), isNot(contains(RegExp('[가-힣]'))), reason: g);
      }
    }
  });

  test('평소 드물던 계열을 이번 달에 자주 입으면 그 달 이름으로 말하고, 첫 캐릭터에서는 말하지 않는다', () {
    final first = _month(1, [(_gourmand, 31)]);
    final march = _month(3, [(_gourmand, 10), (_floral, 11)]);
    final r = _report([
      ...first,
      ..._month(2, [(_gourmand, 20)]),
      ...march,
    ]);
    final fact = r.facts.singleWhere((f) => f.kind == StoryKind.unusual);
    expect((fact.group, fact.logs.length), ('플로럴', 11));
    final lines = ReportText.story(r.facts, months: r.result.months).map(_plain);
    expect(lines, contains('평소에는 손이 잘 안 가던 플로럴 향을 3월에는 자주 꺼냈어요. 새로운 나를 만났네요.'));

    bool unusual(List<SprayLog> logs) =>
        _report(logs).facts.any((f) => f.kind == StoryKind.unusual);
    expect(unusual(march), isFalse, reason: '견줄 지난 기록이 없습니다');
    // 평소에도 입던 계열이면 말하지 않습니다.
    expect(
      unusual([
        ..._month(1, [(_gourmand, 25), (_floral, 6)]),
        ...march,
      ]),
      isFalse,
    );
  });
}
