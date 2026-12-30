import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/notes.dart';
import 'package:fragrance_diary/data/perfume_metadata.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';

/// 카탈로그의 노트 이름과 성별이 향수마다 갈리지 않게 지킵니다(12-30 코드 리뷰).
void main() {
  String bare(String s) => s.replaceAll(' ', '');

  test('같은 노트는 카탈로그에서 한 가지 이름으로만 적는다', () {
    final first = {for (final names in noteNames) names.first};
    final others = {
      for (final names in noteNames)
        for (final name in names.skip(1)) bare(name): names.first,
      // 검색에 넣으면 엉뚱한 향수까지 걸려서 여기서만 지키는 말. 노트 '우드'는 침향(oud)으로 옮겨집니다.
      '우드': '오드',
      '앰버우디': '앰버리 우드',
    };
    expect(
      {for (final n in others.keys) n}.intersection({for (final n in first) bare(n)}),
      isEmpty,
    );
    final spelled = <String, String>{};
    final wrong = <String>{};
    for (final p in sampleCatalog) {
      for (final n in {...p.top, ...p.middle, ...p.base, ...p.signature}) {
        if (others[bare(n)] case final name?) wrong.add('${p.id}: $n → $name');
        // 띄어쓰기만 다른 이름도 노트 수를 둘로 셉니다.
        final same = spelled.putIfAbsent(bare(n), () => n);
        if (same != n) wrong.add('${p.id}: $n → $same');
      }
    }
    expect(wrong, isEmpty);
  });

  test('어느 이름으로 찾아도 같은 향수가 나온다', () {
    Set<String> found(String query) => {
      for (final p in sampleCatalog)
        if (p.matches(query)) p.id,
    };
    for (final names in noteNames) {
      final having = {
        for (final p in sampleCatalog)
          if ([...p.top, ...p.middle, ...p.base].contains(names.first)) p.id,
      };
      for (final name in names) {
        expect(found(name), containsAll(having), reason: '${names.first} ← $name');
      }
    }
    expect(found('파출리').length, greaterThan(500));
  });

  test('직접 등록한 향수의 노트가 다른 이름이어도 찾는다', () {
    final mine = Perfume.fromJson({
      ...sampleCatalog.first.toJson(),
      'id': 'custom_1',
      'base': ['파출리'],
    });
    expect(mine.matches('패출리'), isTrue);
    expect(mine.matches('patchouli'), isTrue);
  });

  test('묶음의 노트는 모두 그림과 계열을 찾는다', () {
    expect([
      for (final names in noteNames)
        if (noteInfo(names.first).kind == NoteKind.other) names.first,
    ], isEmpty);
  });

  test('이름에 성별이 적힌 향수는 그 성별로 보인다', () {
    final women = RegExp(r'\b(woman|women|femme|her|donna)\b');
    final men = RegExp(r"\b(?<!no )(man|men|homme|uomo|him)\b(?!'s)");
    expect([
      for (final p in sampleCatalog)
        if ((women.hasMatch(p.name.toLowerCase()), men.hasMatch(p.name.toLowerCase()))
            case (final w, final m) when w != m)
          if (genderOfPerfume(p) != (w ? PerfumeGender.women : PerfumeGender.man))
            '${p.id}: ${p.name} = ${genderOfPerfume(p).name}',
    ], isEmpty);
    // 이름만으로는 알 수 없지만 여성용으로 파는 것.
    final byId = {for (final p in sampleCatalog) p.id: p};
    for (final id in ['chanel_chance_fraiche', 'armani_acqua_di_gioia']) {
      expect(genderOfPerfume(byId[id]!), PerfumeGender.women, reason: id);
    }
  });
}
