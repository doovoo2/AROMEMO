import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/catalog_en.dart';
import 'package:fragrance_diary/data/links.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/perfume_metadata.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';

/// 2027-01-02 사용자 요청: "2026 어워즈" 모음 그림에서 앱에 없던 15종과 새 브랜드 4곳.
void main() {
  String first(String query) => Perfume.search(sampleCatalog, query).firstOrNull?.id ?? '없음';

  test('15종 모두 병 그림과 영어 소개, 성별이 있다', () {
    expect(catalog20270102b, hasLength(15));
    for (final p in catalog20270102b) {
      expect(kDescriptionEn, contains(p.id));
      final asset = bottleAssetPathFor(p);
      expect(asset, isNotNull, reason: p.id);
      expect(File(asset!).existsSync(), isTrue, reason: asset);
    }
    // 단남의 망고 스티키 라이스와 포멜로 우롱은 실제로도 같은 달걀 모양 병입니다.
    expect(catalog20270102b.map((p) => p.bottleKey).toSet(), hasLength(14));
    expect(
      {
        for (final p in catalog20270102b)
          if (genderOfPerfume(p) != PerfumeGender.unisex) p.id: genderOfPerfume(p),
      },
      {
        'dg_the_one_pour_homme_parfum': PerfumeGender.man,
        'issey_le_sel_dissey_edp': PerfumeGender.man,
        'issey_le_sel_dissey_parfum': PerfumeGender.man,
        'burberry_goddess_amber_vanilla_edp': PerfumeGender.women,
        'dg_your_devotion_intense_edp': PerfumeGender.women,
      },
    );
  });

  test('새 브랜드 이름은 한글·영문·일본어로 치면 그 브랜드가 앞에 모인다', () {
    for (final (brand, count, queries) in [
      ("d'Annam", 3, ['단남', '디안남', "d'Annam", 'dAnnam', 'ダンナム']),
      ('DedCool', 1, ['데드쿨', 'dedcool', 'Ded Cool', 'デッドクール']),
      ('Paris Corner', 1, ['파리 코너', '파리스코너', 'paris corner', 'パリス コーナー']),
      ('Maison Asrar', 1, ['메종 아스라르', 'maison asrar', 'メゾン アスラール']),
    ]) {
      for (final query in queries) {
        final found = Perfume.search(sampleCatalog, query).take(count).map((p) => p.brand);
        expect(found, List.filled(count, brand), reason: query);
      }
    }
    for (final (id, host) in [
      ('dannam_mango_sticky_rice_edp', 'dannam.co'),
      ('dedcool_mochi_milk_edp', 'dedcool.com'),
      ('maison_asrar_belgravia_edp', 'maisonasrar.com'),
    ]) {
      expect(officialWebsiteFor(sampleCatalog.firstWhere((p) => p.id == id))?.host, host);
    }
  });

  test('그림에 적힌 이름과 한글, 일본어로 찾으면 맨 앞에 나온다', () {
    for (final (query, id) in [
      ('Purpose 50', 'amouage_purpose_50_extrait'),
      ('아무아쥬 퍼포즈 50', 'amouage_purpose_50_extrait'),
      ('아무아쥬 퍼포즈', 'amouage_purpose_edp'),
      ('The One Pour Homme Parfum', 'dg_the_one_pour_homme_parfum'),
      ('더 원 뿌르 옴므 퍼퓸', 'dg_the_one_pour_homme_parfum'),
      ('더 원 포 맨 퍼퓸', 'dg_the_one_pour_homme_parfum'),
      ('더 원 포 맨 오 드 퍼퓸', 'dg_the_one_men_edp'),
      ('Ambre Levant', 'lv_ambre_levant_edp'),
      ('루이비통 앙브르 르방', 'lv_ambre_levant_edp'),
      ('アンブル ルヴァン', 'lv_ambre_levant_edp'),
      ('Goddess Amber Vanilla', 'burberry_goddess_amber_vanilla_edp'),
      ('버버리 가디스 앰버 바닐라', 'burberry_goddess_amber_vanilla_edp'),
      ('버버리 가디스', 'burberry_goddess'),
      ("Le Sel d'Issey Eau de Parfum", 'issey_le_sel_dissey_edp'),
      ('르 셀 디세이 오 드 퍼퓸', 'issey_le_sel_dissey_edp'),
      ("Le Sel d'Issey Parfum", 'issey_le_sel_dissey_parfum'),
      ('르 셀 디세이 퍼퓸', 'issey_le_sel_dissey_parfum'),
      ('르 셀 디세이', 'issey_le_sel_dissey'),
      ('Mango Sticky Rice', 'dannam_mango_sticky_rice_edp'),
      ('망고 스티키 라이스', 'dannam_mango_sticky_rice_edp'),
      ('Pomelo Oolong', 'dannam_pomelo_oolong_edp'),
      ('포멜로 우롱', 'dannam_pomelo_oolong_edp'),
      ('ポメロ ウーロン', 'dannam_pomelo_oolong_edp'),
      ('Japanese Whiskey', 'dannam_japanese_whiskey_edp'),
      ('재패니즈 위스키', 'dannam_japanese_whiskey_edp'),
      ('Your Devotion Intense', 'dg_your_devotion_intense_edp'),
      ('유어 디보션', 'dg_your_devotion_intense_edp'),
      ('디보션', 'dg_devotion'),
      ('Marshmallow Blush', 'paris_corner_marshmallow_blush_edp'),
      ('마시멜로우 블러쉬', 'paris_corner_marshmallow_blush_edp'),
      ('Mochi Milk', 'dedcool_mochi_milk_edp'),
      ('모찌 밀크', 'dedcool_mochi_milk_edp'),
      ('モチ ミルク', 'dedcool_mochi_milk_edp'),
      ('Liquid Brun Limited Edition', 'fa_liquid_brun_limited_extrait'),
      ('리퀴드 브룬 리미티드 에디션', 'fa_liquid_brun_limited_extrait'),
      ('리퀴드 브룬', 'fa_liquid_brun'),
      ('9PM Night Out', 'afnan_9pm_night_out_extrait'),
      ('9pm 나이트 아웃', 'afnan_9pm_night_out_extrait'),
      ('9PM', 'afnan_9pm'),
      ('Belgravia', 'maison_asrar_belgravia_edp'),
      ('벨그라비아', 'maison_asrar_belgravia_edp'),
      // 베이비캣은 같은 향수에 새 이름표를 붙인 것이라 따로 넣지 않고, 새 이름으로도 찾습니다.
      ('Babycat Raw Bourbon', 'ysl_babycat'),
      ('베이비캣 로 버번', 'ysl_babycat'),
      ('베이비캣', 'ysl_babycat'),
    ]) {
      expect(first(query), id, reason: query);
    }
  });
}
