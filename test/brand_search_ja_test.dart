import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/brand_names_ja.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';

void main() {
  tearDown(() => L.current = AppLang.ko);

  List<Perfume> search(String q) => [
    for (final g in organizeCatalog(
      sampleCatalog.where(Perfume.matcher(q)).toList(),
      sort: CatalogSort.defaultOrder,
      query: q,
    ))
      ...g.items,
  ];

  test('카탈로그의 모든 브랜드에 일본어 이름이 있고, 카탈로그에 없는 브랜드는 없다', () {
    final catalogBrands = {for (final p in sampleCatalog) p.brand};
    final missing = catalogBrands.difference(kBrandNamesJa.keys.toSet());
    final extra = kBrandNamesJa.keys.toSet().difference(catalogBrands);
    expect(missing, isEmpty, reason: '누락된 브랜드: $missing');
    expect(extra, isEmpty, reason: '카탈로그에 없는 브랜드: $extra');
    for (final entry in kBrandNamesJa.entries) {
      expect(entry.value, isNotEmpty, reason: entry.key);
      for (final alias in entry.value) {
        expect(alias.trim(), isNotEmpty, reason: entry.key);
        expect(searchKey(alias), isNotEmpty, reason: '${entry.key}: $alias');
      }
    }
  });

  test('상위 50개 브랜드의 일본어 이름으로 찾으면 그 브랜드가 맨 위에 나온다', () {
    final counts = <String, int>{};
    for (final p in sampleCatalog) {
      counts[p.brand] = (counts[p.brand] ?? 0) + 1;
    }
    final top50 = counts.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        return cmp != 0 ? cmp : a.key.compareTo(b.key);
      });
    expect(top50.length, greaterThanOrEqualTo(50));

    for (final entry in top50.take(50)) {
      final brand = entry.key;
      final jaName = kBrandNamesJa[brand]!.first;
      final found = search(jaName);
      expect(found, isNotEmpty, reason: '$brand ($jaName)');
      expect(found.first.brand, brand, reason: '$brand ($jaName) -> ${found.first.brand}');

      // 그 브랜드의 모든 향수가 결과에 포함됩니다.
      final expectedIds = sampleCatalog.where((p) => p.brand == brand).map((p) => p.id).toSet();
      expect(found.map((p) => p.id).toSet(), containsAll(expectedIds), reason: '$brand ($jaName)');
    }
  });

  test('모든 131개 브랜드의 일본어 기본 이름과 별칭으로 그 브랜드가 검색된다', () {
    for (final entry in kBrandNamesJa.entries) {
      final brand = entry.key;
      final expectedIds = sampleCatalog.where((p) => p.brand == brand).map((p) => p.id).toSet();
      for (final alias in entry.value) {
        final found = search(alias);
        expect(found, isNotEmpty, reason: '$brand: $alias');
        expect(found.first.brand, brand, reason: '$brand ($alias) -> ${found.first.brand}');
        expect(found.map((p) => p.id).toSet(), containsAll(expectedIds), reason: '$brand: $alias');
      }
    }
  });

  test('・·띄어쓰기·히라가나/가타카나·전각/반각·긴소리표(ー) 차이를 무시하고 찾는다', () {
    for (final (query, expectedBrand) in const [
      // ・ / 띄어쓰기 / 전각 공백
      ('ディプティック', 'Diptyque'),
      ('ディプ ティック', 'Diptyque'),
      ('ディプ　ティック', 'Diptyque'),
      ('イヴサンローラン', 'Yves Saint Laurent'),
      ('イヴ・サンローラン', 'Yves Saint Laurent'),
      ('イヴ　サンローラン', 'Yves Saint Laurent'),
      ('サンタマリアノヴェッラ', 'Santa Maria Novella'),
      ('サンタ・マリア・ノヴェッラ', 'Santa Maria Novella'),
      // 히라가나
      ('でぃぷてぃっく', 'Diptyque'),
      ('しゃねる', 'Chanel'),
      ('じょーまろーん', 'Jo Malone London'),
      ('めぞんまるじぇら', 'Maison Margiela'),
      ('いそっぷ', 'Aesop'),
      // 반각 가타카나 (탁점·반탁점 포함)
      ('ﾃﾞｨﾌﾟﾃｨｯｸ', 'Diptyque'),
      ('ｼｬﾈﾙ', 'Chanel'),
      ('ﾒｿﾞﾝ ﾏﾙｼﾞｪﾗ', 'Maison Margiela'),
      ('ﾊﾞｲﾚｰﾄﾞ', 'Byredo'),
      ('ｲｳﾞ･ｻﾝﾛｰﾗﾝ', 'Yves Saint Laurent'),
      ('ﾋﾞｰﾃﾞｨｰｹｰ', 'BDK Parfums'),
      // 전각 영숫자
      ('ＤＩＯＲ', 'Dior'),
      ('ＢＤＫ', 'BDK Parfums'),
      ('ＳＷ１９', 'SW19'),
      ('ノービレ１９４２', 'Nobile 1942'),
      // 긴소리표(ー / ｰ) 유무
      ('バイレド', 'Byredo'),
      ('バイレード', 'Byredo'),
      ('ディオル', 'Dior'),
      ('ジョマロン', 'Jo Malone London'),
      ('ｼﾞｮｰﾏﾛｰﾝ', 'Jo Malone London'),
      ('ｼﾞｮﾏﾛﾝ', 'Jo Malone London'),
    ]) {
      final found = search(query);
      expect(found, isNotEmpty, reason: query);
      expect(found.first.brand, expectedBrand, reason: '$query -> ${found.first.brand}');
    }
  });

  test('일본어 화면에서도 화면에 표시되는 브랜드 이름은 원어 그대로다', () {
    L.current = AppLang.ja;
    final diptyque = sampleCatalog.firstWhere((p) => p.brand == 'Diptyque');
    expect(diptyque.brandLocal, 'Diptyque');
    final ysl = sampleCatalog.firstWhere((p) => p.brand == 'Yves Saint Laurent');
    expect(ysl.brandLocal, 'Yves Saint Laurent');
  });

  test('일본어 브랜드만 치면 그 브랜드 향수의 순서는 바뀌지 않는다', () {
    for (final (q, brand) in const [
      ('ディプティック', 'Diptyque'),
      ('シャネル', 'Chanel'),
      ('ディオール', 'Dior'),
      ('ジョー マローン ロンドン', 'Jo Malone London'),
      ('イヴ・サンローラン', 'Yves Saint Laurent'),
    ]) {
      final own = [
        for (final p in sampleCatalog)
          if (p.brand == brand) p,
      ];
      expect(Perfume.rankByQuery(own, q), own, reason: q);
    }
  });
}
