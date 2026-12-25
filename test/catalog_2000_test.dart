import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/perfume_metadata.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';

import 'support/waiting_bottles.dart';

/// 2,000종 확장(12-25): 기존 브랜드 안에서만, 니치·디자이너 85% / 중동 15%, 아시아 브랜드 제외.
void main() {
  final added = [...catalogExpand2000A, ...catalogExpand2000B];

  test('새로 넣은 499종은 니치·디자이너 424종, 중동 75종이다', () {
    expect(added, hasLength(499));
    expect(added.where((p) => p.brandTier == BrandTier.middleEastAsia), hasLength(75));
  });

  test('새 향수는 원래 있던 브랜드에만 있고 아시아 브랜드에는 없다', () {
    final ids = {for (final p in added) p.id};
    final before = {
      for (final p in sampleCatalog)
        if (!ids.contains(p.id)) p.brand,
    };
    final brands = {for (final p in added) p.brand};
    expect(brands.difference(before), isEmpty);
    const asian = {
      'BORNTOSTANDOUT',
      'Comme des Garçons',
      'Granhand',
      'Issey Miyake',
      'Kenzo',
      'Nonfiction',
      'Pesade',
      'SHIRO',
      'SW19',
      'Tamburins',
      'Youssoful',
    };
    expect(before, containsAll(asian), reason: '이름이 틀리면 이 검사가 헛돕니다');
    expect(brands.intersection(asian), isEmpty);
  });

  test('같은 브랜드에 이름과 농도가 모두 같은 향수가 없다', () {
    final seen = <String>{};
    final twice = [
      for (final p in sampleCatalog)
        if (!seen.add('${p.brand}|${p.name.toLowerCase()}|${p.concentration}')) p.id,
    ];
    expect(twice, isEmpty);
  });

  test('새 향수의 성별은 하나하나 정한 값 그대로다', () {
    final genders = [for (final p in added) genderOfPerfume(p)];
    expect(genders.where((g) => g == PerfumeGender.women), hasLength(135));
    expect(genders.where((g) => g == PerfumeGender.man), hasLength(81));
    expect(genders.where((g) => g == PerfumeGender.unisex), hasLength(283));
  });

  test('그림이 없는 향수는 그림을 기다리는 목록과 정확히 같다', () {
    final without = {
      for (final p in sampleCatalog)
        if (bottleAssetPathFor(p) == null) p.id,
    };
    expect(without, waitingBottleIds);
    for (final p in added) {
      final asset = bottleAssetPathFor(p);
      if (asset != null) expect(File(asset).existsSync(), isTrue, reason: '$asset (${p.id})');
    }
  });
}
