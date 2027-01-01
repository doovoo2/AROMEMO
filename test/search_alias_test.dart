import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/perfume_names_ja.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';

/// 사람들이 실제로 치는 말로 찾기(12-28 출시 전 진단 P1-5): 줄임말, 다르게 적은 이름, 가타카나, '○○향'.
void main() {
  List<Perfume> find(String q) => Perfume.search(sampleCatalog, q);
  List<String> ids(String q) => [for (final p in find(q)) p.id];

  test('줄여 부르거나 다르게 적은 이름으로도 그 향수가 맨 앞에 나온다', () {
    for (final (q, id) in const [
      ('아벤투스', 'creed_aventus'),
      ('BR540', 'mfk_br540_edp'),
      ('바카라540', 'mfk_br540_edp'),
      ('아나더13', 'lelabo_another13'),
      ('샹탈 33', 'lelabo_santal33'),
      ('우드세이지엔씨솔트', 'jm_wood_sage'),
      ('우드 세이지 앤 씨 솔트', 'jm_wood_sage'),
      ('블란쉬', 'byredo_blanche'),
      ('블랑슈', 'byredo_blanche'),
      ('하시바트', 'nishane_hacivat'),
      ('니샤네 하시바트', 'nishane_hacivat'),
      ('savage', 'dior_sauvage_edt'),
      ('사바쥬', 'dior_sauvage_edt'),
      ('엔젤쉐어', 'kilian_angels_share'),
      ('엔젤스쉐어', 'kilian_angels_share'),
      ('잉글리시 페어', 'jm_pear_freesia'),
      ('할페티', 'penhaligons_halfeti'),
      ('씨케이원', 'ck_one'),
      ('페뷸러스', 'tf_fabulous'),
      ('파라독스', 'prada_paradoxe'),
    ]) {
      expect(ids(q), isNotEmpty, reason: q);
      expect(ids(q).first, id, reason: q);
    }
    expect(ids('녹차'), contains('arden_green_tea'));
    expect(ids('필로시쿠스').take(2), everyElement(startsWith('diptyque_philosykos')));
  });

  test('낱말 차례를 바꿔 쳐도, 친 낱말이 그대로 든 향수가 다른 낱말의 일부로 걸린 것보다 앞이다', () {
    for (final (q, id) in const [
      // 'ロー'는 'ロム'의 첫 글자이기도 해서 세 향수가 모두 맞습니다(27-01-01 Mac 점검).
      ('プラダ ロム ロー', 'prada_lhomme_leau_edt'),
      ('ロム ロー プラダ', 'prada_lhomme_leau_edt'),
      ('ロム プラダ ロー', 'prada_lhomme_leau_edt'),
      ('ロー ロム プラダ', 'prada_lhomme_leau_edt'),
      ('プラダ ロム', 'prada_lhomme'),
      ('プラダロム', 'prada_lhomme'),
      ('プラダ ロム アンタンス', 'prada_lhomme_intense'),
      ('プラダ ロム インテンス', 'prada_lhomme_intense'),
      ('クロエ ロー クロエ', 'chloe_leau'),
      ('불리 1803 오 로즈', 'buly_rose_de_damas'),
      ('Burberry Her Parfum Burberry', 'burberry_her_parfum'),
    ]) {
      expect(ids(q).first, id, reason: q);
    }
  });

  test("L'Homme는 '르 옴므'로 읽어도 나오고, 그냥 옴므(Pour Homme)보다 앞이다", () {
    for (final (q, id) in const [
      ('프라다 르 옴므', 'prada_lhomme'),
      ('프라다 르옴므', 'prada_lhomme'),
      ('프라다르옴므', 'prada_lhomme'),
      ('프라다 롬므', 'prada_lhomme'),
      ('르 옴므 프라다', 'prada_lhomme'),
      ('프라다 르 옴므 프라다', 'prada_lhomme'),
      ("prada l'homme", 'prada_lhomme'),
      ('프라다 르 옴므 오 드 뚜왈렛', 'prada_lhomme'),
      ('프라다 르 옴므 로', 'prada_lhomme_leau_edt'),
      ('프라다 르옴므 로', 'prada_lhomme_leau_edt'),
      ('프라다 롬므 로', 'prada_lhomme_leau_edt'),
      ('르 옴므 프라다 로', 'prada_lhomme_leau_edt'),
      ('프라다 르옴므 프라다 로', 'prada_lhomme_leau_edt'),
      ("prada l'homme l'eau", 'prada_lhomme_leau_edt'),
      ('프라다 르 옴므 인텐스', 'prada_lhomme_intense'),
      ('입생로랑 르 옴므', 'ysl_lhomme'),
      ('롬므', 'ysl_lhomme'),
      ('겔랑 르 옴므 이데알', 'guerlain_lhomme_ideal'),
      ('르 옴므 아 라 로즈', 'mfk_lhomme_a_la_rose'),
    ]) {
      expect(ids(q), isNotEmpty, reason: q);
      expect(ids(q).first, id, reason: q);
    }
    // 이름에 L'Homme가 든 향수는 모두.
    final all = [
      for (final p in sampleCatalog)
        if (p.name.contains("L'Homme")) p.id,
    ];
    expect(all, hasLength(greaterThanOrEqualTo(11)));
    expect(ids('르 옴므').take(all.length).toSet(), all.toSet());
    expect(ids('뿌르 옴므').take(5), isNot(contains(startsWith('prada_lhomme'))));
  });

  test('병에 적힌 이름을 부향률과 용량까지 다 쳐도 그 향수가 맨 앞에 나온다', () {
    // '가이던스 오 드 퍼퓸'은 아무것도 안 나오던 것(2027-01-01).
    for (final (q, id) in const [
      ('아무아쥬 가이던스 오 드 퍼퓸', 'amouage_guidance'),
      ('아무아쥬 가이던스 오드퍼퓸', 'amouage_guidance'),
      ('아무아쥬 가이던스 오 드 퍼', 'amouage_guidance'),
      ('아무아쥬 가이던스 오 드 퍼퓸 100ml', 'amouage_guidance'),
      ('Amouage Guidance Eau de Parfum', 'amouage_guidance'),
      ('Amouage Guidance EDP', 'amouage_guidance'),
      ('디올 쟈도르 오 드 퍼퓸', 'dior_jador_edp'),
      ('디올 소바쥬 오 드 뚜왈렛', 'dior_sauvage_edt'),
      ('디올 소바쥬 오 드 뜨왈렛', 'dior_sauvage_edt'),
      ('メモ パリ マドゥライ オードパルファン', 'memo_paris_madurai_edp'),
      ('メモ パリ マドゥライ オードパルファム', 'memo_paris_madurai_edp'),
    ]) {
      expect(ids(q), isNotEmpty, reason: q);
      expect(ids(q).first, id, reason: q);
    }
  });

  test('부향률이 틀려도 향수는 나오고, 친 부향률과 같은 것이 앞이다', () {
    expect(ids('아무아쥬 가이던스 오 드 뚜왈렛'), contains('amouage_guidance'));
    final sauvage = find('소바쥬 오 드 퍼퓸');
    expect(sauvage.first.concentration, Concentration.edp);
    expect(sauvage.map((p) => p.id), contains('dior_sauvage_edt'));
  });

  test('부향률만 치거나 오드(침향)를 치면 떼지 않고 이름에서 찾는다', () {
    for (final q in ['오 드 퍼퓸', 'Eau de Parfum', '르 퍼퓸', 'Le Parfum']) {
      final key = searchKey(q);
      expect(searchKey('${find(q).first.nameKo} ${find(q).first.name}'), contains(key), reason: q);
      expect(find(q).length, lessThan(sampleCatalog.length ~/ 10), reason: q);
    }
    expect(ids('톰 포드 오드').first, 'tf_oud_wood');
    expect(find('톰 포드 오드').length, lessThan(20));
  });

  test('카탈로그의 어떤 향수든 브랜드·이름·부향률을 이어 치면 나온다', () {
    // 전부 돌리면 1분이 걸려 일곱 개마다 하나씩, 이름이 가장 짧은 것들은 모두 봅니다.
    final some = [
      for (final (i, p) in sampleCatalog.indexed)
        if (i % 7 == 0 || p.nameKo.length == 1) p,
    ];
    for (final p in some) {
      for (final q in [
        '${p.brandKo} ${p.nameKo} ${p.concentration.labelKo}',
        '${p.brand} ${p.name} ${p.concentration.labelEn}',
        '${p.brandKo} ${p.nameKo} ${p.concentration.labelJa}',
      ]) {
        expect(find(q), contains(p), reason: q);
      }
    }
  });

  test('브랜드 약칭과 줄임말은 그 브랜드를 먼저 보여 준다', () {
    for (final (q, brand) in const [
      ('tf', 'Tom Ford'),
      ('LV', 'Louis Vuitton'),
      ('jm', 'Jo Malone London'),
      ('mm', 'Maison Margiela'),
      ('fm', 'Frédéric Malle'),
      ('sl', 'Serge Lutens'),
      ('레플리카', 'Maison Margiela'),
      ('replica', 'Maison Margiela'),
      ('산마노', 'Santa Maria Novella'),
      ('프말', 'Frédéric Malle'),
      ('diptique', 'Diptyque'),
      ('byrdo', 'Byredo'),
    ]) {
      final own = sampleCatalog.where((p) => p.brand == brand).length;
      final found = find(q);
      expect(found.length, greaterThanOrEqualTo(own), reason: q);
      expect(found.take(own).map((p) => p.brand).toSet(), {brand}, reason: q);
    }
    expect(ids('tf oud wood').first, 'tf_oud_wood');
    expect(ids('lv imagination').first, 'lv_imagination');
  });

  test('브랜드 약칭은 이름 가운데에 우연히 든 글자로는 걸리지 않는다', () {
    // 'tf'가 Brit For Her에, 'mm'이 Summer에, 'lv'가 Silver에 걸리던 것(12-28 Mac 점검).
    for (final (code, brand) in const [
      ('tf', 'Tom Ford'),
      ('lv', 'Louis Vuitton'),
      ('jm', 'Jo Malone London'),
      ('mm', 'Maison Margiela'),
      ('fm', 'Frédéric Malle'),
      ('sl', 'Serge Lutens'),
      ('adp', 'Acqua di Parma'),
    ]) {
      final found = find(code);
      expect(found.where((p) => p.brand == brand), hasLength(greaterThan(5)), reason: code);
      for (final p in found.where((p) => p.brand != brand)) {
        final words = '${p.brand} ${p.name}'.toLowerCase().split(RegExp(r'[^a-z0-9]+'));
        expect(
          words.any((w) => w.startsWith(code)),
          isTrue,
          reason: '$code → ${p.brand} ${p.name}',
        );
      }
    }
    // 약칭으로 시작하는 낱말을 치는 중이면 그 향수도 그대로 나온다.
    expect(ids('silver'), isNotEmpty);
    expect(ids('summer'), isNotEmpty);
  });

  test("끝에 붙인 '향'·'향수'는 떼고도 찾는다", () {
    for (final (q, bare) in const [
      ('장미향', '장미'),
      ('우디향', '우디'),
      ('비누향', '비누'),
      ('비누 향기', '비누'),
      ('장미의 향', '장미'),
      ('디올 향수', '디올'),
      ('rose perfume', 'rose'),
      ('ローズの香り', 'ローズ'),
      ('ローズ 香水', 'ローズ'),
    ]) {
      expect(ids(bare), isNotEmpty, reason: bare);
      expect(ids(q), ids(bare), reason: q);
    }
    // 뗄 것만 있거나 영문 한 글자만 남으면 목록 전체가 나오지 않습니다.
    expect(find('a perfume').length, lessThan(sampleCatalog.length ~/ 10));
    expect(find('향수').length, lessThan(sampleCatalog.length ~/ 10));
  });

  test("이름 끝과 브랜드 첫 글자가 이어진 '우디'로는 걸리지 않는다", () {
    final found = find('우디');
    expect(found, isNotEmpty);
    for (final p in found) {
      final all = [p.brandKo, p.nameKo, p.family, ...p.top, ...p.middle, ...p.base];
      expect(all.any((s) => s.replaceAll(' ', '').contains('우디')), isTrue, reason: p.id);
    }
  });

  test('이름을 가타카나로 쳐도 그 향수가 나온다', () {
    for (final (q, id) in const [
      ('フィロシコス', 'diptyque_philosykos'),
      ('シロ サボン', 'shiro_savon'),
      ('サボン', 'shiro_savon'),
      ('ミスディオール', 'dior_miss_dior_parfum'),
      ('ミス ディオール ブルーミングブーケ', 'dior_blooming_bouquet'),
      ('ソヴァージュ', 'dior_sauvage_edt'),
      ('ソバージュ', 'dior_sauvage_edt'),
      ('ブルー ドゥ シャネル', 'chanel_bleu_edp'),
      ('ブルードゥシャネル', 'chanel_bleu_edp'),
      ('チャンス オー タンドゥル', 'chanel_chance_tendre'),
      ('ココ マドモアゼル', 'chanel_coco_mademoiselle'),
      ('レイジーサンデーモーニング', 'mm_lazy_sunday'),
      ('イングリッシュペアー＆フリージア', 'jm_pear_freesia'),
      ('ウッドセージ＆シーソルト', 'jm_wood_sage'),
      ('ウッドセージアンドシーソルト', 'jm_wood_sage'),
      ('フルール ドゥ ポー', 'diptyque_fleur_de_peau'),
      ('アナザー13', 'lelabo_another13'),
      ('サンタル33', 'lelabo_santal33'),
      ('ルラボ サンタル33', 'lelabo_santal33'),
      ('ブランシュ', 'byredo_blanche'),
      ('ナイルの庭', 'hermes_un_jardin_nil'),
      ('リブレ', 'ysl_libre_edp'),
      ('パラドックス', 'prada_paradoxe'),
      ('デリーナ', 'pdm_delina'),
      ('ロストチェリー', 'tf_lost_cherry'),
      ('バカラ ルージュ 540', 'mfk_br540_edp'),
      ('アバントゥス', 'creed_aventus'),
      ('アヴェントゥス', 'creed_aventus'),
      ('エンジェルズシェア', 'kilian_angels_share'),
      ('ブラックオピウム', 'ysl_black_opium'),
      ('エクラ ドゥ アルページュ', 'lanvin_eclat_darpege'),
      ('きんもくせい', 'shiro_kinmokusei'),
      ('金木犀', 'shiro_kinmokusei'),
    ]) {
      expect(ids(q), contains(id), reason: q);
      // 농도만 다른 같은 이름이 여럿일 수 있습니다.
      expect(ids(q).indexOf(id), lessThan(6), reason: '$q: ${ids(q).take(6)}');
    }
    expect(ids('ソープ'), isNotEmpty);
    for (final q in ['石鹸', '石けん', 'せっけん', '石鹸の香り']) {
      expect(ids(q), ids('ソープ'), reason: q);
    }
  });

  test('가타카나 표에는 카탈로그에 있는 향수와 낱말만 있다', () {
    final names = {for (final p in sampleCatalog) p.id: p.name};
    expect(kPerfumeNamesJa.keys.where((id) => !names.containsKey(id)), isEmpty);
    final words = {
      for (final name in names.values)
        for (final w in name.split(RegExp(r'[\s\-–—/,.+]+'))) searchKey(w),
    };
    expect(kNameWordsJa.keys.where((w) => !words.contains(w)), isEmpty);
    final kana = RegExp(r'^[ァ-ヺー一-龥0-9]+(/[ァ-ヺー一-龥0-9]+)?$');
    expect(kNameWordsJa.entries.where((e) => !kana.hasMatch(e.value)), isEmpty);
  });

  test('같은 목록과 검색어를 다시 물으면 찾아 둔 결과를 그대로 쓰고, 목록이 바뀌면 새로 찾는다', () {
    final first = Perfume.search(sampleCatalog, '로즈');
    expect(identical(Perfume.search(sampleCatalog, '로즈'), first), isTrue);
    final fewer = sampleCatalog.sublist(0, 200);
    expect(Perfume.search(fewer, '로즈').length, lessThan(first.length));
    expect(Perfume.search(sampleCatalog, '  '), same(sampleCatalog));
  });
}
