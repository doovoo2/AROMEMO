import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/accord_table.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/perfume_metadata.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:material_ui/material_ui.dart';

/// 메인 어코드(27-01-02): 카탈로그 향수는 노트를 읽고 정한 표를, 직접 등록한 향수는 적어 준 노트를 씁니다.
void main() {
  Perfume mine({String family = '직접 등록', List<String> notes = const []}) => Perfume(
    id: 'custom-1',
    brand: '나',
    brandKo: '나',
    name: '내 향수',
    nameKo: '내 향수',
    concentration: Concentration.edp,
    year: 0,
    family: family,
    top: notes,
    middle: const [],
    base: const [],
    description: '',
    color: const Color(0xFF999999),
    shape: BottleShape.round,
    isCustom: true,
  );

  Set<String> keysOf(Perfume p) => {for (final a in mainAccordsFor(p)) a.key};

  test('카탈로그의 모든 향수에 표가 있고, 표에는 카탈로그 향수만 있다', () {
    expect(accordTable.keys.toSet(), {for (final p in sampleCatalog) p.id});
  });

  test('향수마다 아는 갈래가 겹치지 않게 3~5개이고 막대는 첫 번째부터 짧아진다', () {
    for (final p in sampleCatalog) {
      final words = accordTable[p.id]!.replaceAll('|', ' ').trim().split(RegExp(' +'));
      final accords = mainAccordsFor(p);
      // 모르는 열쇠말은 막대에서 빠지므로 수가 같으면 모두 아는 말입니다.
      expect([for (final a in accords) a.key], words, reason: p.id);
      expect(accords.length, inInclusiveRange(3, 5), reason: p.id);
      expect(words.toSet(), hasLength(words.length), reason: p.id);
      expect(accords.first.strength, 1, reason: p.id);
      for (var i = 1; i < accords.length; i++) {
        expect(accords[i].strength, lessThan(accords[i - 1].strength), reason: p.id);
        expect(accords[i].strength, greaterThanOrEqualTo(MainAccord.minStrength), reason: p.id);
      }
    }
  });

  test('직접 등록한 향수는 적은 것에서만 세고, 아무것도 적지 않았으면 지어내지 않는다', () {
    expect(mainAccordsFor(mine()), isEmpty);
    expect(keysOf(mine(notes: ['레몬'])), {'citrus'});
    expect(keysOf(mine(family: '우디', notes: ['바닐라'])), {'woody', 'vanilla'});
  });

  test('이름에 다른 재료의 말이 들어 있어도 잘못 읽지 않는다', () {
    expect(keysOf(mine(notes: ['파인애플'])), {'fruity'});
    expect(keysOf(mine(notes: ['튜베로즈'])), {'floral'});
    expect(keysOf(mine(notes: ['로즈마리'])), {'aromatic'});
    expect(keysOf(mine(notes: ['쿠마린'])), {'vanilla'});
    expect(keysOf(mine(notes: ['담배'])), {'leather'});
    expect(keysOf(mine(notes: ['플럼'])), {'fruity'});
  });
}
