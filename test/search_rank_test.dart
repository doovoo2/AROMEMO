import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 검색 결과의 순서(12-25): 이름이 맞는 향수가 먼저, 노트에만 있는 향수는 나중.
void main() {
  setUpAll(loadKoreanFont);

  List<Perfume> search(String q, {CatalogSort sort = CatalogSort.defaultOrder}) => [
    for (final g in organizeCatalog(
      sampleCatalog.where(Perfume.matcher(q)).toList(),
      sort: sort,
      query: q,
    ))
      ...g.items,
  ];

  test('이름을 그대로 치면 그 향수가 맨 앞에 나온다', () {
    for (final (q, id) in [
      ('Blossom Love', 'amouage_blossom_love_edp'),
      ('블로썸 러브', 'amouage_blossom_love_edp'),
      ('블로썸러브', 'amouage_blossom_love_edp'),
      ('Jeux de Peau', 'sl_jeux_de_peau_edp'),
      ('jeuxdepeau', 'sl_jeux_de_peau_edp'),
      ('아무아쥬 블로썸 러브', 'amouage_blossom_love_edp'),
      ('블로썸 러브 아무아쥬', 'amouage_blossom_love_edp'),
      ('Serge Lutens Jeux de Peau', 'sl_jeux_de_peau_edp'),
    ]) {
      expect(search(q).first.id, id, reason: q);
    }
  });

  test('어떤 향수든 이름을 치면, 앞에는 이름이 같은 향수만 있다', () {
    for (var i = 0; i < sampleCatalog.length; i += 7) {
      final p = sampleCatalog[i];
      for (final name in {p.name, p.nameKo, '${p.brandKo} ${p.nameKo}'}) {
        final found = search(name);
        final at = found.indexOf(p);
        expect(at, isNonNegative, reason: '${p.id}: $name');
        // 농도만 다른 같은 이름은 여러 개일 수 있습니다.
        expect(at, lessThan(12), reason: '${p.id}: $name');
      }
    }
  });

  test('이름에 있는 향수가 노트에만 있는 향수보다 먼저 나온다', () {
    for (final q in ['rose', 'oud', '바닐라', '머스크', 'musk']) {
      final key = searchKey(q);
      bool named(Perfume p) =>
          [p.name, p.nameKo, p.brand, p.brandKo].any((s) => searchKey(s).contains(key));
      final found = search(q);
      final lastNamed = found.lastIndexWhere(named);
      final firstNoteOnly = found.indexWhere((p) => !named(p));
      expect(lastNamed, isNonNegative, reason: q);
      expect(firstNoteOnly, greaterThan(lastNamed), reason: '$q: ${found[firstNoteOnly].id}');
    }
    // 'oud'는 'Cloud'의 일부보다 낱말 'Oud'가 먼저입니다.
    final oud = search('oud').map((p) => p.name).toList();
    expect(oud.first.toLowerCase(), startsWith('oud'));
    final cloud = oud.indexWhere((n) => n.startsWith('Cloud'));
    final royal = oud.lastIndexWhere((n) => n.toLowerCase().contains(' oud'));
    expect(cloud, greaterThan(royal));
  });

  test("'오드'를 치면 '오 드 퍼퓸'이 든 이름보다 오드 향수가 먼저 나온다", () {
    final names = search('오드').map((p) => p.nameKo).toList();
    expect(names.first, startsWith('오드'));
    final lastOud = names.lastIndexWhere((n) => n.split(' ').any((w) => w.startsWith('오드')));
    final firstEauDe = names.indexWhere((n) => !n.contains('오드') && n.contains('오 드'));
    if (firstEauDe >= 0) expect(firstEauDe, greaterThan(lastOud));
  });

  test('검색해도 나오는 향수는 그대로고, 순서만 바뀐다', () {
    for (final q in ['', ' ', 'love', '장미', '디올 장미', '샤넬', 'ysl', '5', '없는향수이름']) {
      final before = sampleCatalog.where(Perfume.matcher(q)).toList();
      final after = Perfume.rankByQuery(before, q);
      expect(after, hasLength(before.length), reason: q);
      expect(after.toSet(), before.toSet(), reason: q);
      if (q.trim().isEmpty) expect(after, before);
    }
  });

  test('브랜드만 치면 그 브랜드 향수의 순서는 바뀌지 않는다', () {
    for (final (q, brand) in [
      ('ysl', 'Yves Saint Laurent'),
      ('조말론', 'Jo Malone London'),
      ('샤넬', 'Chanel'),
      ('chanel', 'Chanel'),
      ('클로에', 'Chloé'),
      ('디올', 'Dior'),
      ('아르마니', 'Giorgio Armani'),
      ('페라가모', 'Salvatore Ferragamo'),
    ]) {
      final own = [
        for (final p in sampleCatalog)
          if (p.brand == brand) p,
      ];
      expect(own, isNotEmpty, reason: brand);
      expect(Perfume.rankByQuery(own, q), own, reason: q);
    }
  });

  test('이름순을 고르면 검색해도 가나다순 그대로다', () {
    final names = search('love', sort: CatalogSort.name).map((p) => p.nameLocal).toList();
    expect(names, [...names]..sort());
  });

  testWidgets('향수 탭과 향수 추가 화면에서도 이름이 맞는 향수가 첫 칸이다', (tester) async {
    for (final (screen, item) in [
      (const CatalogScreen() as Widget, '_PerfumeCard'),
      (const AddPerfumeScreen(), '_ResultRow'),
    ]) {
      await bootScreen(tester, screen);
      await tester.enterText(find.byType(TextField).first, 'blossom love');
      await settle(tester, 4);
      final first = find.byWidgetPredicate((w) => w.runtimeType.toString() == item).first;
      final perfume = (tester.widget(first) as dynamic).perfume as Perfume;
      expect(perfume.id, 'amouage_blossom_love_edp', reason: item);
      await closeScreen(tester);
    }
  });
}
