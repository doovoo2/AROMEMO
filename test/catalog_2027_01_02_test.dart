import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n_data_en.dart';
import 'package:fragrance_diary/core/i18n_data_ja.dart';
import 'package:fragrance_diary/data/catalog_en.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/perfume_metadata.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';

/// 2027-01-02 사용자 요청: 새 향수 9종, 알테어·르 옴므로 바꾼 이름, 엠포리오 아르마니.
void main() {
  final catalogMap = {for (final p in sampleCatalog) p.id: p};
  String first(String query) => Perfume.search(sampleCatalog, query).firstOrNull?.id ?? '없음';

  test('9종 모두 저마다의 병 그림과 영어 소개, 성별이 있다', () {
    expect(catalog20270102, hasLength(9));
    for (final p in catalog20270102) {
      expect(kDescriptionEn, contains(p.id));
      final asset = bottleAssetPathFor(p);
      expect(asset, isNotNull, reason: p.id);
      expect(File(asset!).existsSync(), isTrue, reason: asset);
    }
    expect(catalog20270102.map((p) => p.bottleKey).toSet(), hasLength(9));
    expect(
      {
        for (final p in catalog20270102)
          if (genderOfPerfume(p) != PerfumeGender.unisex) p.id: genderOfPerfume(p),
      },
      {
        'guerlain_shalimar_lessence_edp': PerfumeGender.women,
        'chanel_coco_mademoiselle_crush_absolu_edp': PerfumeGender.women,
        'pdm_althair_exclusif_parfum': PerfumeGender.man,
        'armani_stronger_with_you_powerfully_edp': PerfumeGender.man,
      },
    );
    expect(kDataEn['아마레토'], 'amaretto');
    expect(kDataJa['아마레토'], 'アマレット');
  });

  test('적어 준 이름과 병에 적힌 이름, 일본어로 찾으면 맨 앞에 나온다', () {
    for (final (query, id) in [
      ('겔랑 샬리마 레쌍스', 'guerlain_shalimar_lessence_edp'),
      ("shalimar l'essence", 'guerlain_shalimar_lessence_edp'),
      ('シャリマー レサンス', 'guerlain_shalimar_lessence_edp'),
      ('아무아쥬 디시전', 'amouage_decision_edp'),
      ('ディシジョン', 'amouage_decision_edp'),
      ('엑스니힐로 블루 탈리스만 엑스트레', 'exnihilo_blue_talisman_extrait'),
      ('Blue Talisman Extrait de Parfum', 'exnihilo_blue_talisman_extrait'),
      ('블루 탈리스만', 'exnihilo_blue_talisman'),
      ('니샤네 멘트 투 비 신', 'nishane_meant_to_be_seen_extrait'),
      ('멘트 투 비 씬', 'nishane_meant_to_be_seen_extrait'),
      ('소스피로 일 파드리노', 'sospiro_il_padrino_edp'),
      ('イル パドリーノ', 'sospiro_il_padrino_edp'),
      ('퍼퓸드말리 알테어 익스클루시프', 'pdm_althair_exclusif_parfum'),
      ('알테어 익스클루시브', 'pdm_althair_exclusif_parfum'),
      ('스트롱거 위드 유 파워풀리', 'armani_stronger_with_you_powerfully_edp'),
      ('아무아쥬 이그지스턴스', 'amouage_existence_edp'),
      ('샤넬 코코 마드모아젤 크러쉬 압솔뤼', 'chanel_coco_mademoiselle_crush_absolu_edp'),
      ('샤넬 코코 마드모아젤 크러쉬 앱솔뤼', 'chanel_coco_mademoiselle_crush_absolu_edp'),
      ('코코 마드모아젤', 'chanel_coco_mademoiselle'),
      ('샬리마', 'guerlain_shalimar'),
    ]) {
      expect(first(query), id, reason: query);
    }
  });

  test('바꾼 이름으로 보이고, 예전 이름으로도 그대로 찾는다', () {
    expect(catalogMap['pdm_althair']!.nameKo, '알테어');
    expect(catalogMap['prada_lhomme']!.koQuery, '프라다 르 옴므');
    expect(catalogMap['prada_lhomme_intense']!.koQuery, '프라다 르 옴므 인텐스');
    expect(catalogMap['prada_lhomme_leau_edt']!.koQuery, '프라다 르 옴므 로');
    for (final (query, id) in [
      ('알테어', 'pdm_althair'),
      ('알타이어', 'pdm_althair'),
      ('퍼퓸 드 말리 알타이어', 'pdm_althair'),
      ('프라다 롬므', 'prada_lhomme'),
      ('롬므 프라다', 'prada_lhomme'),
      ('프라다 르옴므', 'prada_lhomme'),
      ('프라다 롬므 인텐스', 'prada_lhomme_intense'),
      ('프라다 르 옴므 인텐스', 'prada_lhomme_intense'),
      ('롬므 프라다 로', 'prada_lhomme_leau_edt'),
      ('프라다 르 옴므 로', 'prada_lhomme_leau_edt'),
      ('롬므', 'ysl_lhomme'),
    ]) {
      expect(first(query), id, reason: query);
    }
  });

  test('스트롱거 위드 유·파워 오브 유·비코즈 잇츠 유는 엠포리오 아르마니이고, 조르지오 아르마니로 쳐도 나온다', () {
    final emporio = sampleCatalog.where((p) => p.brand == 'Emporio Armani').toList();
    expect(emporio, hasLength(9));
    expect(emporio.map((p) => p.brandKo).toSet(), {'엠포리오 아르마니'});
    expect(emporio.where((p) => p.name.contains('Armani')), isEmpty);
    for (final p in sampleCatalog.where((p) => p.brand == 'Giorgio Armani')) {
      expect(p.name, isNot(matches('Stronger With You|Because It|Power of You')));
    }
    for (final p in emporio) {
      for (final brand in ['엠포리오 아르마니', '아르마니', '조르지오 아르마니', '조르지오아르마니']) {
        expect(first('$brand ${p.nameKo}'), p.id, reason: brand);
      }
      for (final brand in ['Emporio Armani', 'Armani', 'Giorgio Armani']) {
        expect(first('$brand ${p.name}'), p.id, reason: brand);
      }
    }
    for (final query in ['ジョルジオ アルマーニ ストロンガー ウィズ ユー', 'エンポリオ アルマーニ ストロンガー']) {
      final ids = Perfume.search(sampleCatalog, query).take(7).map((p) => p.id);
      expect(ids, contains('armani_swy_edt'), reason: query);
    }
    // 브랜드만 치면 그 브랜드가 앞에 모인다.
    final giorgio = sampleCatalog.where((p) => p.brand == 'Giorgio Armani').length;
    for (final (query, brand, count) in [
      ('조르지오 아르마니', 'Giorgio Armani', giorgio),
      ('Giorgio Armani', 'Giorgio Armani', giorgio),
      ('ジョルジオ アルマーニ', 'Giorgio Armani', giorgio),
      ('엠포리오 아르마니', 'Emporio Armani', 9),
      ('エンポリオ アルマーニ', 'Emporio Armani', 9),
    ]) {
      final brands = Perfume.search(sampleCatalog, query).take(count).map((p) => p.brand).toSet();
      expect(brands, {brand}, reason: query);
    }
    expect(
      Perfume.search(sampleCatalog, '아르마니').map((p) => p.brand).toSet(),
      containsAll(['Giorgio Armani', 'Emporio Armani']),
    );
  });
}
