import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/catalog_en.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/perfume_metadata.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';

/// 라이한(Rayhaan) 10종(12-29 사용자 요청).
void main() {
  List<Perfume> found(String query) => sampleCatalog.where((p) => p.matches(query)).toList();

  test('라이한 향수는 10종이고 저마다 자기 병 그림과 영어 소개가 있다', () {
    final all = sampleCatalog.where((p) => p.brand == 'Rayhaan').toList();
    expect(all, catalogRayhaan);
    expect(all, hasLength(10));
    expect(all.map((p) => p.bottleKey).toSet(), hasLength(10));
    for (final p in all) {
      expect(p.brandTier, BrandTier.middleEastAsia, reason: p.id);
      expect(kDescriptionEn, contains(p.id));
      final asset = bottleAssetPathFor(p);
      expect(asset, isNotNull, reason: p.id);
      expect(File(asset!).existsSync(), isTrue, reason: asset);
    }
  });

  test('성별은 하나하나 정한 값 그대로다', () {
    final genders = {for (final p in catalogRayhaan) p.name: genderOfPerfume(p)};
    expect(genders.values.where((g) => g == PerfumeGender.man), hasLength(9));
    expect(genders['Kiss'], PerfumeGender.women);
  });

  test('한글·영어·일본어로 어떻게 적어도 라이한이 나온다', () {
    for (final query in ['라이한', '레이한', 'Rayhaan', 'rayhan', 'ライハーン', 'レイハーン']) {
      expect(found(query), containsAll(catalogRayhaan), reason: query);
    }
    for (final query in ['라이한 타이거', 'rayhaan tiger', '레이한 타이거']) {
      expect(found(query).map((p) => p.id), contains('rayhaan_tiger_edp'), reason: query);
    }
    expect(found('라이한 퍼시픽'), hasLength(2));
  });
}
