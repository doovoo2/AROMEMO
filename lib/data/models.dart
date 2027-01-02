import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/i18n_data_en.dart';
import '../core/i18n_data_ja.dart';
import 'avatar.dart';
import 'brand_names_ja.dart';
import 'catalog_en.dart';
import 'log_sticker.dart';
import 'perfume_names_ja.dart';

/// 향수 농도(부향률). 높은 순(Extrait → EDC)이며, 분사 가이드의 기본 횟수를 정합니다.
enum Concentration {
  extrait('엑스트레 드 퍼퓸', 'Extrait de Parfum', 'エクストレ・ド・パルファン', 'Extrait'),
  parfum('퍼퓸', 'Parfum', 'パルファン', 'Parfum'),
  edp('오 드 퍼퓸', 'Eau de Parfum', 'オードパルファン', 'EDP'),
  edt('오 드 뚜왈렛', 'Eau de Toilette', 'オードトワレ', 'EDT'),
  edc('오 드 코롱', 'Eau de Cologne', 'オーデコロン', 'EDC');

  const Concentration(this.labelKo, this.labelEn, this.labelJa, this.short);
  final String labelKo;
  final String labelEn;
  final String labelJa;
  String get label => tr(labelKo, labelEn, labelJa);
  final String short;
}

/// 두 번 등록됐던 향수: 지운 id → 남긴 id(12-17). 예전 기록·컬렉션·백업이 끊기지 않도록 계속 둡니다.
const replacedPerfumeIds = <String, String>{
  'guerlain_lhomme_ideal_edp': 'guerlain_lhomme_ideal',
  'lelabo_fleur_doranger_27': 'lelabo_fleur_doranger27',
  'hermes_tdh_eau_givree': 'hermes_terre_eau_givree',
};

/// 저장된 향수 id를 지금 카탈로그의 id로 바꿉니다.
String currentPerfumeId(String id) => replacedPerfumeIds[id] ?? id;

/// 향수 id가 열쇠인 저장값을 지금 id로 맞춥니다. 둘 다 있으면 남긴 향수의 값을 씁니다.
Map<String, V> withCurrentPerfumeIds<V>(Map<String, V> byId) {
  if (!byId.keys.any(replacedPerfumeIds.containsKey)) return byId;
  final out = <String, V>{};
  byId.forEach((id, value) {
    final current = currentPerfumeId(id);
    if (current == id || !byId.containsKey(current)) out[current] = value;
  });
  return out;
}

/// 검색할 때 무시하는 기호(영문·숫자가 아닌 ASCII 글자와 긴소리표 `ー`·전각 기호는 따로 무시합니다).
final _searchIgnored = '’‘“”´·・‐–—―－〜～＆、。°ー\u00a0\u3000'.codeUnits.toSet();

/// 반각 가타카나(U+FF66~U+FF9D)를 전각 가타카나로 바꿉니다. `ｰ`(U+FF70)는 긴소리표라 비웁니다.
const _halfwidthKana = 'ヲァィゥェォャュョッ\u0000アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワン';

/// 반각 탁점(`ﾞ`)·반탁점(`ﾟ`)을 앞 글자에 합칩니다.
int? _combineKanaMark(int prev, int mark) {
  if (mark == 0xff9e) {
    if (prev == 0x30a6) return 0x30f4; // ウ + ﾞ → ヴ
    if ((prev >= 0x30ab && prev <= 0x30c1 && prev.isOdd) ||
        (prev >= 0x30c4 && prev <= 0x30c9 && prev.isEven) ||
        (prev >= 0x30cf && prev <= 0x30dd && prev % 3 == 0)) {
      return prev + 1;
    }
  } else if (mark == 0xff9f) {
    if (prev >= 0x30cf && prev <= 0x30dd && prev % 3 == 0) return prev + 2;
  }
  return null;
}

/// 악센트를 뗀 글자. 왼쪽 글자가 오른쪽 같은 자리의 글자가 됩니다.
final _unaccented = Map.fromIterables(
  'àáâãäåāçèéêëēìíîïñòóôõöōùúûüýÿ'.codeUnits,
  'aaaaaaaceeeeeiiiinoooooouuuuyy'.codeUnits,
);

/// 검색어와 이름을 같은 꼴로 맞춥니다: 소문자, 띄어쓰기·기호·악센트·긴소리표 없음,
/// 히라가나→가타카나, 전각·반각 통일.
String searchKey(String text) {
  final out = <int>[];
  for (final c in text.toLowerCase().codeUnits) {
    if (c < 0x80) {
      final letterOrDigit = (c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x7a);
      if (letterOrDigit) out.add(c);
    } else if (c >= 0x3041 && c <= 0x3096) {
      out.add(c + 0x60); // 히라가나 → 가타카나
    } else if (c >= 0xff00 && c <= 0xffef) {
      if (c >= 0xff10 && c <= 0xff19) {
        out.add(c - 0xfee0); // 전각 숫자 → 반각
      } else if (c >= 0xff21 && c <= 0xff3a) {
        out.add(c - 0xfee0 + 0x20); // 전각 대문자 → 반각 소문자
      } else if (c >= 0xff41 && c <= 0xff5a) {
        out.add(c - 0xfee0); // 전각 소문자 → 반각
      } else if (c >= 0xff66 && c <= 0xff9d) {
        final full = _halfwidthKana.codeUnitAt(c - 0xff66);
        if (full != 0) out.add(full); // 반각 가타카나 → 전각(ｰ 제외)
      } else if ((c == 0xff9e || c == 0xff9f) && out.isNotEmpty) {
        final combined = _combineKanaMark(out.last, c);
        if (combined != null) out[out.length - 1] = combined;
      }
    } else if (c == 0x153 || c == 0xe6) {
      out.addAll(c == 0x153 ? 'oe'.codeUnits : 'ae'.codeUnits); // œ·æ
    } else if (!_searchIgnored.contains(c)) {
      out.add(_unaccented[c] ?? c);
    }
  }
  return String.fromCharCodes(out);
}

/// 소리가 비슷한 표기를 하나로 모읍니다(소바주·소바쥬, 루즈·루쥬, 클로에·끌로에, ソヴァージュ·ソバージュ).
/// [searchKey]를 거친 글에 씁니다. 결과는 비교에만 쓰고 화면에는 보이지 않습니다.
///
/// 노트에는 [tense]를 끄고 씁니다. 된소리까지 합치면 엉뚱한 노트가 나올 수 있습니다.
String _soundKey(String key, {bool tense = true}) {
  const lead = {1: 15, 4: 16, 8: 17, 10: 9, 13: 14}; // ㄲㄸㅃㅆㅉ → ㅋㅌㅍㅅㅊ
  const vowel = {10: 15, 11: 15}; // ㅙ·ㅚ → ㅞ (ㅐ·ㅔ는 합치지 않음: 배 → 베르가못)
  const afterJ = {2: 0, 6: 4, 12: 8, 13: 18, 17: 18, 7: 5}; // ㅈ·ㅊ 뒤: ㅑㅕㅛㅜㅠㅖ → ㅏㅓㅗㅡㅡㅔ
  final out = StringBuffer();
  var hangul = false;
  var kana = false;
  for (final c in key.codeUnits) {
    if (c < 0xac00 || c > 0xd7a3) {
      kana = kana || c >= 0x30a1;
      out.writeCharCode(c);
      continue;
    }
    hangul = true;
    final n = c - 0xac00;
    var l = n ~/ 588;
    var v = n % 588 ~/ 28;
    if (tense) l = lead[l] ?? l;
    v = vowel[v] ?? v;
    if (l == 12 || l == 14) v = afterJ[v] ?? v;
    out.writeCharCode(0xac00 + l * 588 + v * 28 + n % 28);
  }
  var text = out.toString();
  if (hangul) text = _replaceEach(text, _sameSoundKo);
  if (kana) text = _replaceEach(text, _sameSoundJa);
  return text;
}

String _replaceEach(String text, Map<String, String> pairs) {
  for (final MapEntry(:key, :value) in pairs.entries) {
    text = text.replaceAll(key, value);
  }
  return text;
}

/// 외래어를 다르게 적는 낱말(된소리와 ㅈ·ㅊ 뒤 모음을 맞춘 다음의 꼴).
const _sameSoundKo = {
  '산탈': '상탈',
  '샹탈': '상탈',
  '오피엄': '오피움',
  '재스민': '자스민',
  '찬스': '샹스',
  '로옴므': '롬므',
  '아이디얼': '이데알',
  '블란': '블랑',
  '블랑슈': '블랑시',
  '쉬': '시',
  '쉐': '셰',
  '앤': '엔',
};

/// ヴァ·バ처럼 섞어 쓰는 가나([searchKey]를 거쳐 긴소리표가 없습니다)와 비누(石鹸·石けん·せっけん·ソープ).
const _sameSoundJa = {
  'ヴァ': 'バ',
  'ヴィ': 'ビ',
  'ヴェ': 'ベ',
  'ヴォ': 'ボ',
  'ヴ': 'ブ',
  'ドゥ': 'ド',
  'トゥ': 'ト',
  '石鹸': 'ソプ',
  '石ケン': 'ソプ',
  'セッケン': 'ソプ',
};

/// 사람들이 흔히 다르게 쓰는 브랜드 이름. 화면에는 나오지 않고 검색에만 씁니다.
const _brandAliases = <String, List<String>>{
  'BDK Parfums': ['비디케이'],
  'Yves Saint Laurent': ['이브생로랑', '생로랑', 'YSL'],
  'Maison Francis Kurkdjian': ['메종프랑시스커정', 'MFK'],
  'Diptyque': ['딥디크', 'Diptique', 'Dyptique'],
  'Giorgio Armani': ['아르마니', '알마니', 'Armani'],
  'Emporio Armani': ['아르마니', '알마니', 'Armani'],
  'Dior': ['크리스찬디올', '크리스챤디올'],
  'Dolce & Gabbana': ['돌체가바나', 'D&G'],
  'Comme des Garçons': ['CDG'],
  'Salvatore Ferragamo': ['페라가모', '살바토레페라가모', 'Ferragamo'],
  'Rabanne': ['파코라반', 'Paco Rabanne'],
  'Parfums de Marly': ['PDM', '퍼드말'],
  'Byredo': ['Byrdo'],
  // 카탈로그의 마르지엘라 향수는 모두 레플리카입니다.
  'Maison Margiela': ['레플리카', 'Replica', 'レプリカ'],
  'Kilian Paris': ['바이킬리안', '킬리안파리스', 'By Kilian'],
  'Frédéric Malle': ['프레데릭말레', '프말'],
  'Goutal Paris': ['아닉구딸', 'Annick Goutal'],
  'Calvin Klein': ['켈빈클라인', 'CK'],
  'Van Cleef & Arpels': ['반클리프앤아펠'],
  'Estée Lauder': ['에스떼로더'],
  'Viktor & Rolf': ['빅터롤프'],
  'Santa Maria Novella': ['SMN', '산마노'],
  'Rayhaan': ['레이한', '라이하안', 'Rayhan', 'Raihan'],
  'Fueguia 1833': ['푸에기아', '후에기아', 'Fuegia'],
  'Stéphane Humbert Lucas': ['스테판 험버트 루카스', '스테판 움베르 뤼카', '스테판움베르루카777', 'SHL', 'SHL 777'],
  'INSENF': ['인샌프', 'In Senf'],
  // 한국에 들어온 곳이 없어 한글 이름이 정해지지 않은 브랜드(2027-01-02).
  "d'Annam": ['디안남', '다남', '드 안남', 'd Annam'],
  'DedCool': ['디드쿨', 'Ded Cool'],
  'Paris Corner': ['파리스 코너', '패리스 코너'],
  'Maison Asrar': ['메종 아스라', '마이손 아스라르'],
};

/// 다른 브랜드로 알고 찾는 사람이 많은 브랜드(2027-01-02까지 앱에서도 조르지오 아르마니였습니다).
/// 향수 이름을 함께 칠 때만 씁니다. '조르지오 아르마니'만 치면 그 브랜드가 앞에 서야 합니다.
const _mistakenBrands = <String, List<String>>{
  'Emporio Armani': ['조르지오 아르마니', 'Giorgio Armani', 'ジョルジオ アルマーニ'],
};

/// 두세 글자 브랜드 약칭. 친 낱말 전체가 같을 때만 그 브랜드로 봅니다([_Key.isInName]).
const _brandCodes = <String, String>{
  'tf': 'Tom Ford',
  'lv': 'Louis Vuitton',
  'jm': 'Jo Malone London',
  'mm': 'Maison Margiela',
  'fm': 'Frédéric Malle',
  'sl': 'Serge Lutens',
  'adp': 'Acqua di Parma',
};

/// 이름이 바뀐 향수의 예전 이름이나 흔한 표기. 화면에는 나오지 않고 검색에만 씁니다.
const _perfumeAliases = <String, List<String>>{
  // 이솝 프래그런트 페이블즈 개편(2026-09) 이전 이름과 흔한 외래어 표기.
  'aesop_tacit': ['테싯', 'Tacit'],
  'aesop_hwyl': ['휠', 'Hwyl'],
  'aesop_rozu': ['로즈', 'Rōzu'],
  'aesop_karst': ['카르스트', 'Karst'],
  'aesop_eidesis': ['이더시스', 'Eidesis'],
  'aesop_eremia': ['에레미아', 'Erémia'],
  'aesop_ouranon': ['우라논', 'Ouranon'],
  'aesop_virere': ['비레레', 'Virēre'],
  'aesop_aurner': ['오르너', '엔타이어리 오르너', 'Aurner'],
  'kilian_voulez_vous': ['불레부 쿠셰 아베크 무아', '블레 부 쿠셰 아베크 무아', 'VVCAM'],
  'creed_iris_debonair': ['아이리스 데보네르', 'Iris Debonaire'],
  // 한글로 옮기는 법이 여럿인 이름과 줄여 부르는 이름.
  'kilian_angels_share': ['엔젤 셰어'],
  'creed_aventus': ['아벤투스'],
  'creed_aventus_for_her': ['아벤투스 포 허'],
  'creed_absolu_aventus': ['압솔뤼 아벤투스'],
  'creed_aventus_cologne': ['아벤투스 코롱'],
  'mfk_br540_edp': ['BR540', '바카라 540'],
  'mfk_br540_extrait': ['BR540 엑스트레', '바카라 540 엑스트레'],
  'dior_sauvage_edt': ['사바쥬', 'Savage'],
  'dior_sauvage_edp': ['사바쥬', 'Savage'],
  'dior_sauvage_parfum': ['사바쥬', 'Savage'],
  'dior_sauvage_elixir': ['사바쥬 엘릭서', 'Savage Elixir'],
  'dior_sauvage_eau_forte': ['사바쥬', 'Savage'],
  'lelabo_another13': ['아나더 13'],
  'nishane_hacivat': ['하시바트', '하지바트'],
  'nishane_hacivat_x_extrait': ['하시바트 X', '하지바트 X'],
  'diptyque_philosykos': ['필로시쿠스', '필로시코스'],
  'diptyque_philosykos_edp': ['필로시쿠스', '필로시코스'],
  'penhaligons_halfeti': ['하르페티', '하페티'],
  'prada_paradoxe': ['파라독스'],
  // 2027-01-02에 '르 옴므'로 바꾼 이름. '프라다 롬므'로 부르는 사람도 있습니다.
  'prada_lhomme': ['프라다 롬므', "Prada L'Homme"],
  'prada_lhomme_leau_edt': ['프라다 롬므 로', "Prada L'Homme L'Eau"],
  'prada_lhomme_intense': ['프라다 롬므 인텐스'],
  // 2027-01-02에 '알테어'로 바꾼 이름.
  'pdm_althair': ['알타이어'],
  'pdm_althair_exclusif_parfum': ['알타이어 익스클루시프', '알테어 익스클루시브', '알테어 엑스클루시프'],
  'guerlain_shalimar_lessence_edp': ['샤리마 레쌍스', '샬리마 에센스'],
  'amouage_existence_edp': ['엑시스턴스', '익지스턴스'],
  'chanel_coco_mademoiselle_crush_absolu_edp': ['코코 마드모아젤 크러쉬 앱솔뤼', '코코 마드모아젤 크러쉬 압솔루'],
  // 같은 향수에 새 이름표를 붙여 파는 이름(2025). 공식 사이트의 상품 번호가 같습니다.
  'ysl_babycat': ['베이비캣 로 버번', '베이비 캣', 'Babycat Raw Bourbon'],
  'dg_the_one_pour_homme_parfum': ['더 원 포 맨 퍼퓸', '더 원 옴므 퍼퓸', 'The One for Men Parfum'],
  'lv_ambre_levant_edp': ['앰버 르방', '앙브르 레방', '암브르 르방'],
  'burberry_goddess_amber_vanilla_edp': ['가데스 앰버 바닐라', '가디스 엠버 바닐라'],
  'dg_your_devotion_intense_edp': ['유어 디보션 인텐스', '유어 디보션', 'Your Devotion Intense'],
  'paris_corner_marshmallow_blush_edp': ['마쉬멜로우 블러쉬', '마시멜로우 블러시'],
  'dedcool_mochi_milk_edp': ['모치 밀크'],
  'dannam_japanese_whiskey_edp': ['재패니스 위스키', '저패니즈 위스키', 'Japanese Whisky'],
  'fa_liquid_brun': ['리퀴드 브룬', '리퀴드 브런'],
  'fa_liquid_brun_limited_extrait': ['리퀴드 브룬 리미티드 에디션', '리퀴드 브런 리미티드 에디션'],
  'maison_asrar_belgravia_edp': ['벨그레이비어', '벨그라비어'],
  'tf_fabulous': ['페뷸러스', '퍼킹 패뷸러스'],
  'guerlain_shalimar': ['샤리마', '샬리마르'],
  'ck_one': ['씨케이 원'],
  'ysl_y_edp': ['와이'],
  'ysl_y_edt': ['와이'],
  // 바이레도의 밤 향수 모음. 모음 이름으로도 찾습니다.
  'byredo_casablanca_lily_extrait': ['나이트 베일스', 'Night Veils'],
  'byredo_vanille_antique': ['나이트 베일스', 'Night Veils'],
  'byredo_rouge_chaotique': ['나이트 베일스', 'Night Veils'],
  'byredo_sellier': ['나이트 베일스', 'Night Veils'],
  // 인센프의 두 모음(더 클로젯 컬렉션·더 테이블 컬렉션)과 흔한 표기.
  'insenf_cashmere_100_edp': ['더 클로젯 컬렉션', 'The Closet Collection'],
  'insenf_pink_sweats_edp': ['더 클로젯 컬렉션', 'The Closet Collection', '핑크 스웨츠'],
  'insenf_sun_bleached_edp': ['더 클로젯 컬렉션', 'The Closet Collection'],
  'insenf_orange_patina_edp': ['더 클로젯 컬렉션', 'The Closet Collection'],
  'insenf_chateau_de_velours_edp': ['더 클로젯 컬렉션', 'The Closet Collection', '샤또 드 벨루어', '샤토 드 벨루르'],
  'insenf_work_wear_edp': ['더 클로젯 컬렉션', 'The Closet Collection'],
  'insenf_all_black_edp': ['더 클로젯 컬렉션', 'The Closet Collection'],
  'insenf_leaf_crush_edp': ['더 테이블 컬렉션', 'The Table Collection'],
  'insenf_vanille_glace_edp': ['더 테이블 컬렉션', 'The Table Collection'],
  'insenf_blue_flame_edp': ['더 테이블 컬렉션', 'The Table Collection'],
  'insenf_charred_wood_edp': ['더 테이블 컬렉션', 'The Table Collection'],
  'insenf_ruby_glazed_edp': ['더 테이블 컬렉션', 'The Table Collection'],
};

/// 같은 노트를 부르는 말들. 카탈로그에는 늘 맨 앞의 이름을 적고, 나머지는 검색에만 씁니다. 향수마다 다르게
/// 적으면 '패출리'와 '파출리'처럼 찾는 결과·대표 노트·모은 노트 수가 둘로 갈립니다(12-30).
/// 띄어쓰기만 다른 말은 검색이 알아서 같게 봅니다.
const _noteNames = <List<String>>[
  ['패출리', '파출리', '파촐리'],
  ['가죽', '레더'],
  ['배', '서양배'],
  ['생강', '진저'],
  ['모스', '이끼'],
  ['오렌지 블로썸', '오렌지 블라썸'],
  ['고수', '코리앤더'],
  ['암브록산', '앰브록산'],
  ['목련', '매그놀리아'],
  ['가이악우드', '과이악 우드'],
  ['피오니', '작약'],
  ['페퍼', '후추'],
  ['오스만투스', '금목서'],
  ['암브레트', '앰브레트'],
  ['정향', '클로브'],
  ['오키드', '난초'],
  ['바이올렛 잎', '바이올렛 리프'],
  ['버번 바닐라', '부르봉 바닐라'],
  ['바다 소금', '씨 솔트', '바닷소금'],
  ['토바코', '타바코'],
  ['그린 애플', '청사과'],
  ['스티락스', '스타이랙스', '스티랙스'],
  ['장미', '로즈'],
  ['그린 티', '녹차'],
  ['수선화', '나르시서스', '나르시스'],
  ['감초', '리코리스'],
  ['이소 이 슈퍼', '이소 이 수퍼', '아이소 이 슈퍼'],
  ['쿠민', '커민'],
  ['발삼 전나무', '발삼 퍼'],
  ['설탕', '슈가'],
  ['소나무', '파인', '파인(소나무)'],
  ['아키갈라우드', '아키갈라우우드'],
  ['소금', '솔트'],
  ['밀랍', '비즈왁스'],
  ['쓰촨 페퍼', '사천 페퍼'],
  ['천도복숭아', '넥타린'],
  ['자작나무', '버치'],
  ['시칠리아 레몬', '시칠리안 레몬'],
  ['쌀', '라이스', '찹쌀'],
  ['용과', '드래곤프루트', '피타야'],
  ['캐시메란', '캐시미란'],
  ['토바코 잎', '타바코 잎'],
  ['복숭아꽃', '피치 블라썸'],
  ['라오스 오드', '라오스 우드'],
  ['라브다넘', '라다넘'],
  ['아몬드 블로썸', '아몬드 블라썸'],
  ['미르', '머르'],
  ['브라운 슈가', '브라운 슈거'],
  ['탠저린', '탕헤린'],
  ['건과일', '드라이드 프루트'],
  ['아르테미시아', '아르테미지아'],
  ['벚꽃', '체리 블라썸'],
  ['버번 베티버', '부르봉 베티버'],
  ['전나무 발삼', '퍼 발삼'],
  ['밤', '체스트넛'],
  ['자스민', '재스민'],
  ['파인 니들', '소나무 잎'],
  ['라즈베리 블로썸', '라즈베리 블라썸'],
  ['암브레트 씨앗', '앰브레트 씨드'],
  ['사과', '애플'],
  ['히노끼', '편백', '히노키'],
  ['카스토레움', '캐스토레움'],
  ['인디안 튜베로즈', '인디언 튜베로즈'],
  ['토바코 블로썸', '토바코 꽃'],
  ['당근 씨', '당근 씨앗'],
  ['시칠리아 오렌지', '시칠리안 오렌지'],
  ['당근', '캐럿'],
  ['피토스포럼', '돈나무'],
  ['천연 바닐라', '내추럴 바닐라'],
  ['해초', '해조류'],
  ['린든 블로썸', '린덴 블라썸'],
  ['캄퍼', '캠퍼'],
  ['타게테스', '타겟'],
  ['앰버 엑스트림', '앰버 익스트림'],
  ['브라질 오렌지', '브라질리안 오렌지'],
  ['블랙 티', '홍차'],
  ['밀크', '우유'],
  ['버번 제라늄', '부르봉 제라늄'],
  ['버번 페퍼', '부르봉 페퍼'],
];

@visibleForTesting
List<List<String>> get noteNames => _noteNames;

/// 노트 이름 → 같은 노트의 이름들(직접 등록한 향수의 노트가 뒤의 이름이어도 찾습니다).
final _noteAliases = {
  for (final names in _noteNames)
    for (final name in names) name.replaceAll(' ', ''): names,
};

/// 검색어 끝에 붙여 쓰는 '향'·'향수' 같은 말. 이름과 노트에는 없으므로 떼고도 찾습니다(장미향 → 장미).
final _scentWord = RegExp(
  r'(의)?\s*(향수|향기|향)$|\s(scent|perfume|fragrance)s?$|の?(香り|香水)$',
  caseSensitive: false,
);

/// 견줄 수 있게 다듬은 검색어 하나.
class _SearchQuery {
  _SearchQuery._(String query, [this._concentration])
    : _whole = _Key(searchKey(query)),
      _spaced = _soundKey(Perfume._spaced(query)),
      _words = [
        for (final w in query.trim().split(Perfume._ws).map(searchKey))
          if (w.isNotEmpty) _Key(w),
      ];

  /// [query] 그대로와, 끝의 '향'·'perfume' 같은 말을 뗀 것, 부향률 이름을 뗀 것. 찾을 글자가 없으면 비어 있습니다.
  static List<_SearchQuery> of(String query) {
    final bare = query.trim().replaceFirst(_scentWord, '');
    return [
      if (searchKey(query).isNotEmpty) _SearchQuery._(query),
      if (_enough(bare) && bare != query.trim()) _SearchQuery._(bare),
      ?_withoutConcentration(query),
    ];
  }

  /// 말을 떼고 남은 것으로 찾을 만한지. 'a perfume'의 a처럼 영문 한 글자만 남으면 거의 모든 향수가 걸립니다.
  static bool _enough(String rest) {
    final key = searchKey(rest);
    return key.length > 1 || (key.isNotEmpty && key.codeUnitAt(0) >= 0x80);
  }

  /// '가이던스 오 드 퍼퓸'처럼 병에 적힌 이름을 끝까지 치면 카탈로그 이름에는 부향률이 없어 아무것도 나오지
  /// 않습니다(2027-01-01). 끝의 부향률과 용량을 떼고 찾되, 부향률이 같은 것을 앞에 둡니다. 치는 도중의
  /// '오 드 퍼'도 떼지만, 붙여 쓴 '오드'는 노트 이름이라 그대로 둡니다.
  static _SearchQuery? _withoutConcentration(String query) {
    final words = query.trim().replaceFirst(_volume, '').split(Perfume._ws);
    // 부향률만 친 것은 이름에 그 말이 든 향수를 찾는 것입니다.
    final whole = searchKey(words.join());
    if (_concentrationNames.values.any((names) => names.contains(whole))) return null;
    for (var i = 1; i < words.length; i++) {
      final tail = searchKey(words.skip(i).join());
      if (tail.isEmpty) continue;
      for (final MapEntry(key: concentration, value: names) in _concentrationNames.entries) {
        if (names.any((n) => n == tail || (words.length - i > 1 && n.startsWith(tail)))) {
          final rest = words.take(i).join(' ');
          final isName = _articles.contains(searchKey(rest));
          return isName || !_enough(rest) ? null : _SearchQuery._(rest, concentration);
        }
      }
    }
    return null;
  }

  /// 이것만 남으면 부향률이 아니라 '르 퍼퓸'이라는 이름입니다.
  static const _articles = {'르', 'le', 'ル'};

  static final _volume = RegExp(r'\s+\d+\s*ml$', caseSensitive: false);

  /// 부향률을 적는 말들([searchKey]를 거친 꼴).
  static final _concentrationNames = {
    for (final MapEntry(:key, :value) in const {
      Concentration.extrait: ['엑스트레', 'Extrait', 'エクストレ'],
      Concentration.parfum: ['パルファム'],
      Concentration.edp: ['오 데 퍼퓸', '오 드 파르팡', 'オードパルファム'],
      Concentration.edt: ['오 드 뜨왈렛', '오 드 투알렛', '오 드 트왈렛', '오 데 토일렛'],
      Concentration.edc: ['오 데 코롱', 'オードコロン'],
    }.entries)
      key: [
        for (final s in [key.labelKo, key.labelEn, key.labelJa, ...value]) searchKey(s),
      ],
  };

  final _Key _whole;
  final String _spaced;
  final List<_Key> _words;

  /// 검색어에서 뗀 부향률([_withoutConcentration]).
  final Concentration? _concentration;

  bool matches(Perfume p) =>
      _whole.isIn(p) || (_words.length > 1 && _words.every((word) => word.isIn(p)));

  late final String _exact = '\n${_whole.name}\n';
  late final String _start = '\n$_spaced';
  late final String _word = ' $_spaced';
  late final List<_Key> _nameWords = [for (final w in _spaced.split(' ')) _Key._(w, w)];

  /// 작을수록 이름이 잘 맞습니다. 부향률을 떼고 찾은 것은 친 그대로 이름에 있는 것보다 뒤입니다.
  int rank(Perfume p) {
    final rank = _rank(p);
    final behind = switch (_concentration) {
      null => 0,
      final c => p.concentration == c ? 4 : 20,
    };
    return (rank + behind) * 8 + (rank < 4 ? 0 : math.min(7, _partial(p)));
  }

  /// 낱말이 흩어져 있을 때 이름·브랜드의 낱말과 똑같지 않은 것의 수. 'プラダ ロム ロー'의 ロー는 ロム의 첫 글자이기도
  /// 해서, 이것을 세지 않으면 L'Eau가 아닌 향수도 똑같이 맞은 것이 됩니다(2027-01-01).
  int _partial(Perfume p) => _nameWords.where((w) {
    bool whole(String hay) =>
        _wordEnds.any((end) => _wordStarts.any((s) => hay.contains('$s${w.name}$end')));
    return !whole(p._wordHay) && !(w.kana && whole(p._jaWordHay));
  }).length;

  static const _wordStarts = ['\n', ' '];
  static const _wordEnds = [' ', '\n'];

  int _rank(Perfume p) {
    bool either(String text, String hay, String Function() jaHay) =>
        hay.contains(text) || (_whole.kana && jaHay().contains(text));
    if (either(_exact, p._exactHay, () => p._jaHay)) return 0; // 이름이나 브랜드 그대로
    if (either(_start, p._wordHay, () => p._jaWordHay)) return 1; // 첫 낱말부터
    if (either(_word, p._wordHay, () => p._jaWordHay)) return 2; // 중간 낱말부터
    if (_whole.isInName(p)) return 3; // 낱말의 일부, 붙여 쓴 검색어
    // 낱말이 흩어져 있으면 이름·브랜드에 없는 낱말(노트·부향률)이 적은 것부터.
    return 4 + _nameWords.where((w) => !w.isInName(p)).length;
  }
}

/// 다듬은 글자 한 덩이. 이름과 노트는 소리를 맞추는 정도가 달라 둘로 둡니다([_soundKey]).
class _Key {
  _Key(String key) : this._(_soundKey(key), _soundKey(key, tense: false), _brandCodes[key]);
  _Key._(this.name, this._note, [this._brand])
    : kana = name.codeUnits.any((c) => c >= 0x3000 && c < 0xac00);

  final String name;
  final String _note;

  /// 브랜드 약칭이면 그 브랜드.
  final String? _brand;

  /// 가나나 한자가 있으면 가타카나 이름까지 봅니다.
  final bool kana;

  bool isInName(Perfume p) {
    // 약칭은 두세 글자라 'Brit For'의 'tF', 'Silver'의 'lv'에도 들어 있습니다. 낱말 첫머리만 봅니다.
    if (_brand != null) {
      return p.brand == _brand || p._wordHay.contains('\n$name') || p._wordHay.contains(' $name');
    }
    return p._nameHay.contains(name) || (kana && p._jaHay.contains(name));
  }

  bool isIn(Perfume p) => isInName(p) || (_brand == null && p._searchHay.contains(_note));
}

/// 제품 사진 대신 그리는 병 실루엣의 모양.
enum BottleShape { classic, tall, round, square }

/// 브랜드 구분 (국내 인기 35개 브랜드: 니치 20 · 디자이너 10 · 중동·아시아 5).
enum BrandTier { niche, designer, middleEastAsia }

class Perfume {
  const Perfume({
    required this.id,
    required this.brand,
    required this.brandKo,
    required this.name,
    required this.nameKo,
    required this.concentration,
    required this.year,
    required this.family,
    required this.top,
    required this.middle,
    required this.base,
    required this.description,
    required this.color,
    this.shape = BottleShape.classic,
    this.signature = const [],
    this.isCustom = false,
    this.brandTier = BrandTier.niche,
    this.bottleKey,
  });

  final String id;
  final String brand;
  final String brandKo;
  final String name;
  final String nameKo;
  final Concentration concentration;

  /// 출시 연도. 모르면 0.
  final int year;
  final String family;
  final List<String> top;
  final List<String> middle;
  final List<String> base;
  final String description;
  final Color color;
  final BottleShape shape;

  /// 이 향수를 대표하는 노트(분사 이펙트에 쓰임). 비어 있으면 층별 첫 노트를 씁니다.
  final List<String> signature;

  /// 사용자가 직접 등록한 향수인지.
  final bool isCustom;

  /// 브랜드 구분(니치 · 디자이너 · 중동·아시아).
  final BrandTier brandTier;

  /// 보틀 에셋 키(null이면 id 자체를 사용). 동일 하우스·라인 보틀을 일관되게 매핑합니다.
  final String? bottleKey;

  String get displayName => (L.isEn || L.isJa)
      ? (brand.isEmpty ? name : '$brand $name')
      : (brandKo.isEmpty ? nameKo : '$brandKo $nameKo');

  /// 지금 언어의 향수 이름·브랜드(영어·일본어 화면은 글로벌 원어 표기). 직접 등록한 향수는
  /// 영어 칸이 비어 있을 수 있어 그때는 입력한 이름을 씁니다.
  String get nameLocal => (L.isEn || L.isJa) && name.isNotEmpty ? name : nameKo;
  String get brandLocal => (L.isEn || L.isJa) && brand.isNotEmpty ? brand : brandKo;

  /// 지금 언어의 향 계열 이름(저장값은 한국어 그대로).
  String get familyLocal => trFamily(family);

  /// 메모 없이 직접 등록한 향수의 소개 글(저장할 때의 언어로 남아 있습니다).
  static String get customDefaultDescription =>
      tr('직접 등록한 향수예요.', 'A perfume I added myself.', '自分で登録した香水です。');
  static const _customDefaults = {'직접 등록한 향수예요.', 'A perfume I added myself.', '自分で登録した香水です。'};

  /// 지금 언어의 소개 글. 번역이 없으면 계열·대표 노트로 자연스럽게 소개합니다.
  String get descriptionLocal {
    if (isCustom && description.isNotEmpty) {
      // 사용자가 쓴 메모는 어느 언어에서나 그대로, 적지 않았을 때의 기본 문구만 옮깁니다.
      return _customDefaults.contains(description) ? customDefaultDescription : description;
    }
    if (L.isJa) {
      final notes = signatureNotes.map(trData).join('・');
      final fam = familyLocal.trim();
      if (fam.isEmpty) return notes.isEmpty ? description : '主なノート：$notes。';
      return notes.isEmpty ? '$famの香り。' : '$famの香り。主なノート：$notes。';
    }
    if (!L.isEn) return description;
    final en = kDescriptionEn[id];
    if (en != null) return en;
    final notes = signatureNotes.map(trData).join(', ');
    final fam = familyLocal.trim();
    if (fam.isEmpty) return notes.isEmpty ? description : 'Key notes: $notes.';
    return notes.isEmpty ? 'A $fam fragrance.' : 'A $fam fragrance with $notes.';
  }

  /// 한글 검색어. 해외 사이트 검색어는 `links.dart`의 `ratingLinksFor`가 만듭니다.
  String get koQuery => '$brandKo $nameKo'.trim();

  /// 분사 이펙트·요약에 쓰는 대표 노트(최대 3개).
  List<String> get signatureNotes {
    if (signature.isNotEmpty) return signature.take(3).toList();
    return [?top.firstOrNull, ?middle.firstOrNull, ?base.firstOrNull];
  }

  static final _ws = RegExp(r'\s+');
  static final _primaryFamilyCache = Expando<String>('Perfume.primaryFamily');
  static final _searchHayCache = Expando<String>('Perfume.searchHay');
  static final _nameHayCache = Expando<String>('Perfume.nameHay');
  static final _wordHayCache = Expando<String>('Perfume.wordHay');
  static final _exactHayCache = Expando<String>('Perfume.exactHay');
  static final _jaWordHayCache = Expando<String>('Perfume.jaWordHay');
  static final _jaHayCache = Expando<String>('Perfume.jaHay');
  static final _dataKeyCache = <String, String>{};

  /// 컬렉션 향조별 정렬·분류에 쓰는 대표 향조(예: '플로럴 머스크' → '플로럴').
  String get primaryFamily => _primaryFamilyCache[this] ??= _computePrimaryFamily();

  String _computePrimaryFamily() {
    final trimmed = family.trim();
    if (trimmed.isEmpty) return '기타';
    const known = [
      '플로럴',
      '프루티',
      '시트러스',
      '우디',
      '앰버',
      '머스크',
      '그린',
      '아로마틱',
      '스파이시',
      '구르망',
      '아쿠아',
      '레더',
    ];
    final firstWord = trimmed.split(_ws).first;
    if (known.contains(firstWord)) return firstWord;
    for (final k in known) {
      if (trimmed.contains(k)) return k;
    }
    // 영어 화면은 오리엔탈을 amber로 부릅니다(향수 업계가 oriental 대신 쓰는 말). 묶음이 둘로 갈리지 않게 합칩니다.
    return firstWord == '오리엔탈' ? '앰버' : firstWord;
  }

  /// 검색용 브랜드·이름. 조각을 줄바꿈으로 이어, 서로 다른 조각에 걸친 우연한 일치를 막습니다.
  /// 이어 붙여 쓴 검색어("루이비통리멍시떼")도 찾도록 브랜드와 이름은 한 조각으로 둡니다. 이름 뒤에 브랜드를
  /// 붙이면 이름 끝과 브랜드 첫 글자가 이어져('…글로우디올'의 '우디') 엉뚱한 향수가 걸리므로 붙이지 않습니다.
  String get _nameHay => _nameHayCache[this] ??= _soundKey(
    [
      for (final name in _koNames) '$brandKo$name',
      '$brand$name',
      for (final alias in _perfumeAliases[id] ?? const <String>[]) ...[
        '$brandKo$alias',
        '$brand$alias',
      ],
      ...?_brandAliases[brand],
      for (final alias in [...?_brandAliases[brand], ...?_mistakenBrands[brand]]) ...[
        for (final name in _koNames) '$alias$name',
        '$alias$name',
      ],
      ...?kBrandNamesJa[brand],
    ].map(searchKey).join('\n'),
  );

  /// 가타카나로 읽은 이름. 한 줄에 하나, 낱말 사이는 한 칸, 앞뒤는 줄바꿈입니다. 이름은 원어로만 보이지만
  /// 일본에서는 가타카나로 많이 찾습니다. 읽는 법을 모르는 낱말은 `□`로 둡니다.
  String get _jaWordHay => _jaWordHayCache[this] ??= _soundKey(
    [
      '',
      ...{
        for (final s in kPerfumeNamesJa[id] ?? const <String>[]) _spaced(s),
        for (final last in const [false, true])
          for (final and in const ['', 'アンド']) ..._readInKana(name, last: last, and: and),
      },
      '',
    ].join('\n'),
  );

  /// [_jaWordHay]에서 띄어쓰기를 뺀 것과, 브랜드를 앞에 붙인 것.
  String get _jaHay => _jaHayCache[this] ??= () {
    final names = _jaWordHay.replaceAll(' ', '');
    final brandJa = _soundKey(searchKey(kBrandNamesJa[brand]?.first ?? ''));
    if (brandJa.isEmpty) return names;
    return '$names${names.split('\n').where((n) => n.isNotEmpty).map((n) => '$brandJa$n').join('\n')}\n';
  }();

  static final _jaGap = RegExp(r'[\s\-–—/,.+]+');

  static List<String> _readInKana(String name, {required bool last, required String and}) {
    final words = <String>[];
    var known = false;
    for (final word in name.split(_jaGap)) {
      if (word == '&') {
        if (and.isNotEmpty) words.add(and);
        continue;
      }
      final key = searchKey(word);
      if (key.isEmpty) continue;
      final readings = kNameWordsJa[key]?.split('/');
      known = known || readings != null;
      words.add(switch (readings) {
        null => int.tryParse(key) == null ? '□' : key,
        _ => searchKey(last ? readings.last : readings.first),
      });
    }
    return [if (known) words.join(' ')];
  }

  /// 한글 이름. N°5는 "넘버5", "No5", "5"로도, L'Homme는 "롬므"와 "르 옴므"로도 찾습니다.
  Set<String> get _koNames => {
    nameKo,
    if (name.contains("L'Homme")) nameKo.replaceAll(_lHomme, '르 옴므'),
    if (nameKo.contains('N°'))
      for (final no in const ['넘버', 'No', '']) nameKo.replaceAll('N°', no),
  };

  static final _lHomme = RegExp('롬므|로옴므');

  /// 이름과 브랜드를 낱말 사이 띄어쓰기를 살려 적은 것. 한 줄에 하나, 앞뒤는 줄바꿈입니다.
  /// 검색 결과의 순서를 정할 때 'Oud'로 시작하는 낱말과 'Cloud'의 일부를 가립니다. 브랜드도 넣어야
  /// '샤넬'을 쳤을 때 이름에 샤넬이 든 '블루 드 샤넬'만 앞으로 몰리지 않습니다.
  String get _wordHay => _wordHayCache[this] ??= _soundKey(
    [
      '',
      for (final s in {
        ..._koNames,
        name,
        ...?_perfumeAliases[id],
        brandKo,
        brand,
        ...?kBrandNamesJa[brand],
        for (final MapEntry(:key, :value) in _brandCodes.entries)
          if (value == brand) key,
      })
        _spaced(s),
      '',
    ].join('\n'),
  );

  /// 이름만, 브랜드만, 둘을 다 적은 것. 띄어쓰기는 없고, 한 줄에 하나, 앞뒤는 줄바꿈입니다.
  String get _exactHay => _exactHayCache[this] ??= '${_wordHay.replaceAll(' ', '')}$_nameHay\n';

  static final _wordGap = RegExp(r"[\s\-–—'’‘´·・･&＆/]+");

  /// [searchKey]와 같되 낱말 사이를 한 칸씩 띄웁니다.
  static String _spaced(String text) => [
    for (final w in text.split(_wordGap).map(searchKey))
      if (w.isNotEmpty) w,
  ].join(' ');

  /// 검색용 부향률·향조·노트. 노트는 영어·일본어 이름으로도 찾을 수 있게(장미 → rose, ローズ).
  String get _searchHay => _searchHayCache[this] ??= [
    searchKey(concentration.short),
    for (final w in {family, ...family.split(' '), ...top, ...middle, ...base})
      _dataKeyCache[w] ??= [
        for (final s in {w, ...?_noteAliases[w.replaceAll(' ', '')], ?kDataEn[w], ?kDataJa[w]})
          _soundKey(searchKey(s), tense: false),
      ].join('\n'),
  ].join('\n');

  /// 띄어쓰기를 어떻게 했든, 작은따옴표나 악센트가 있든 없든 찾습니다.
  /// 먼저 통째로 붙여서 찾고, 없으면 띄어 쓴 낱말이 모두 들어 있는지 봅니다.
  bool matches(String query) => matcher(query)(this);

  /// [matches]와 같은 판정을 하는 함수. 목록 전체를 거를 때는 이것을 한 번 만들어 씁니다
  /// (검색어를 향수마다 다시 다듬지 않아, 글자를 칠 때마다 목록 전체를 훑는 시간이 줄어듭니다).
  static bool Function(Perfume perfume) matcher(String query) {
    if (query.trim().isEmpty) return (_) => true;
    final tries = _SearchQuery.of(query);
    return (p) => tries.any((q) => q.matches(p));
  }

  /// 검색 결과([matcher]로 거른 [items])를 이름이 잘 맞는 것부터 다시 늘어놓습니다. 똑같이 맞으면
  /// [items]의 순서 그대로입니다. 낱말이 노트에만 있는 향수가 앞을 차지해, 이름을 그대로 쳐도 한참 내려야
  /// 찾던 것을 고칩니다(12-25).
  static List<Perfume> rankByQuery(List<Perfume> items, String query) {
    if (items.length < 2) return items;
    final tries = _SearchQuery.of(query);
    if (tries.isEmpty) return items;
    final byRank = <int, List<Perfume>>{};
    for (final p in items) {
      final rank = tries.map((q) => q.rank(p)).reduce(math.min);
      (byRank[rank] ??= []).add(p);
    }
    return [for (final rank in byRank.keys.toList()..sort()) ...byRank[rank]!];
  }

  /// [items]에서 [query]에 맞는 향수를 이름이 잘 맞는 것부터. 화면이 다시 그려질 때마다 목록 전체를 훑지 않게
  /// 마지막 결과를 기억합니다(목록이 바뀌면 새 목록 객체가 오므로 다시 찾습니다).
  static List<Perfume> search(List<Perfume> items, String query) {
    if (query.trim().isEmpty) return items;
    if (_lastSearch case (final list, final q, final found)?
        when identical(list, items) && q == query) {
      return found;
    }
    final found = rankByQuery(items.where(matcher(query)).toList(), query);
    _lastSearch = (items, query, found);
    return found;
  }

  static (List<Perfume>, String, List<Perfume>)? _lastSearch;

  Map<String, Object?> toJson() => {
    'id': id,
    'brand': brand,
    'brand_ko': brandKo,
    'name': name,
    'name_ko': nameKo,
    'concentration': concentration.name,
    'year': year,
    'family': family,
    'top': top,
    'middle': middle,
    'base': base,
    'description': description,
    'color': color.toARGB32(),
    'shape': shape.name,
    'signature': signature,
    'is_custom': isCustom,
    'brand_tier': brandTier.name,
    if (bottleKey != null) 'bottle_key': bottleKey,
  };

  factory Perfume.fromJson(Map<String, dynamic> json) {
    List<String> strings(Object? v) => [for (final e in (v as List? ?? const [])) '$e'];
    final brand = json['brand'] as String? ?? '';
    final name = json['name'] as String? ?? '';
    return Perfume(
      id: json['id'] as String,
      brand: brand,
      brandKo: json['brand_ko'] as String? ?? brand,
      name: name,
      nameKo: json['name_ko'] as String? ?? name,
      concentration: Concentration.values.asNameMap()[json['concentration']] ?? Concentration.edp,
      year: (json['year'] as num?)?.toInt() ?? 0,
      family: json['family'] as String? ?? '',
      top: strings(json['top']),
      middle: strings(json['middle']),
      base: strings(json['base']),
      description: json['description'] as String? ?? '',
      color: Color((json['color'] as num?)?.toInt() ?? 0xFFC9A27E),
      shape: BottleShape.values.asNameMap()[json['shape']] ?? BottleShape.classic,
      signature: strings(json['signature']),
      isCustom: json['is_custom'] as bool? ?? false,
      brandTier: BrandTier.values.asNameMap()[json['brand_tier']] ?? BrandTier.niche,
      bottleKey: json['bottle_key'] as String?,
    );
  }
}

/// 분사 시점.
enum Occasion {
  beforeWork('before_work', '출근 전', 'Before work', Icons.work_outline_rounded),
  goingOut('going_out', '외출 전', 'Before going out', Icons.directions_walk_rounded),
  afterShower('after_shower', '샤워 후', 'After a shower', Icons.shower_outlined),
  afterWorkout('after_workout', '운동 후', 'After a workout', Icons.fitness_center_rounded),
  beforeDate('before_date', '약속 전', 'Before a date', Icons.favorite_border_rounded),
  bedtime('bedtime', '잠들기 전', 'Before bed', Icons.bedtime_outlined),
  custom('custom', '기타', 'Other', Icons.more_horiz_rounded);

  const Occasion(this.code, this.labelKo, this.labelEn, this.icon);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final String code;
  final IconData icon;

  static Occasion fromCode(String? code) =>
      Occasion.values.firstWhere((o) => o.code == code, orElse: () => Occasion.custom);

  /// 지금 시각으로 가장 그럴듯한 시점을 기본값으로 고릅니다.
  static Occasion suggestFor(DateTime t) {
    final h = t.hour;
    final weekend = t.weekday >= DateTime.saturday;
    if (h >= 5 && h < 10) return weekend ? Occasion.goingOut : Occasion.beforeWork;
    if (h >= 10 && h < 18) return Occasion.goingOut;
    if (h >= 18 && h < 21) return Occasion.beforeDate;
    return Occasion.bedtime;
  }
}

enum BodyView { front, back, extra }

/// 분사 부위. 아바타 위 좌표는 AvatarGeometry.anchorOf가 계산합니다.
/// 앞모습은 '거울에 비친 나' 기준이라 내 왼쪽이 화면 왼쪽에 옵니다.
enum BodyPart {
  earL('ear_l', '왼쪽 귀 뒤', 'Behind left ear', BodyView.front),
  earR('ear_r', '오른쪽 귀 뒤', 'Behind right ear', BodyView.front),
  neckL('neck_l', '왼쪽 목', 'Left neck', BodyView.front),
  neckR('neck_r', '오른쪽 목', 'Right neck', BodyView.front),
  collarboneL('collarbone_l', '왼쪽 쇄골', 'Left collarbone', BodyView.front),
  collarboneR('collarbone_r', '오른쪽 쇄골', 'Right collarbone', BodyView.front),
  chest('chest', '가슴', 'Chest', BodyView.front),
  abdomen('abdomen', '복부', 'Stomach', BodyView.front),
  elbowL('elbow_l', '왼쪽 팔 안쪽', 'Left inner elbow', BodyView.front),
  elbowR('elbow_r', '오른쪽 팔 안쪽', 'Right inner elbow', BodyView.front),
  wristL('wrist_l', '왼쪽 손목', 'Left wrist', BodyView.front),
  wristR('wrist_r', '오른쪽 손목', 'Right wrist', BodyView.front),
  hair('hair', '머리카락', 'Hair', BodyView.back),
  nape('nape', '목 뒤', 'Back of neck', BodyView.back),
  lowerBack('lower_back', '허리 뒤', 'Lower back', BodyView.back),
  kneeBackL('knee_back_l', '왼쪽 무릎 뒤', 'Behind left knee', BodyView.back),
  kneeBackR('knee_back_r', '오른쪽 무릎 뒤', 'Behind right knee', BodyView.back),
  ankleL('ankle_l', '왼쪽 발목', 'Left ankle', BodyView.back),
  ankleR('ankle_r', '오른쪽 발목', 'Right ankle', BodyView.back),
  clothes('clothes', '옷', 'Clothes', BodyView.extra),
  mist('mist', '공중 분사', 'Mist in the air', BodyView.extra);

  const BodyPart(this.code, this.labelKo, this.labelEn, this.view);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final String code;
  final BodyView view;

  static BodyPart? fromCode(String code) {
    for (final p in BodyPart.values) {
      if (p.code == code) return p;
    }
    return null;
  }
}

enum ScentStay { strong, soft, gone }

enum WearAgain { yes, maybe, no }

class WearCheck {
  const WearCheck({required this.stay, required this.again, required this.answeredAt});

  final ScentStay stay;
  final WearAgain again;
  final DateTime answeredAt;

  Map<String, String> toJson() => {
    'stay': stay.name,
    'again': again.name,
    'at': answeredAt.toIso8601String(),
  };

  static final _timestamp = RegExp(
    r'^\d{4}-\d\d-\d\d[T ](?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d(?:\.\d+)?)?(?:Z|[+-](?:[01]\d|2[0-3]):?[0-5]\d)?$',
  );

  static WearCheck? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final stay = ScentStay.values.where((v) => v.name == raw['stay']).firstOrNull;
    final again = WearAgain.values.where((v) => v.name == raw['again']).firstOrNull;
    final at = raw['at'];
    if (stay == null || again == null || at is! String || !_timestamp.hasMatch(at)) return null;
    // DateTime.tryParse는 2월 30일도 다음 달로 넘겨 받으므로 날짜는 따로 대조합니다.
    final date = DateTime.tryParse(at.substring(0, 10));
    final time = DateTime.tryParse(at);
    if (date == null || time == null || !date.toIso8601String().startsWith(at.substring(0, 10))) {
      return null;
    }
    return WearCheck(stay: stay, again: again, answeredAt: time);
  }

  @override
  bool operator ==(Object other) =>
      other is WearCheck &&
      other.stay == stay &&
      other.again == again &&
      other.answeredAt == answeredAt;

  @override
  int get hashCode => Object.hash(stay, again, answeredAt);
}

/// 분사 기록 한 건: 어떤 향수를, 언제, 어디에, 몇 번 + 해시태그·한 줄 메모·사진.
class SprayLog {
  SprayLog({
    required this.id,
    required this.perfumeId,
    required this.sprayedAt,
    required this.occasion,
    required this.points,
    this.layeredPerfumeIds = const [],
    this.perfumePoints = const {},
    this.tags = const [],
    this.memo,
    this.photoBase64,
    this.photoAsset,
    this.photoFile,
    this.weatherKind,
    this.weatherTempC,
    this.weatherPlace,
    this.avatar,
    this.check,
    this.askAfterMinutes,
    Iterable<LogSticker> stickers = const [],
  }) : stickers = LogSticker.normalized(stickers);

  final List<LogSticker> stickers;

  /// 샘플을 뿌리고 "아까 그 향, 지금 어때요?"를 묻기까지(분). 사용자가 정하되 24시간을 넘지 않습니다(12-27).
  static const int askAfterMin = 10;
  static const int askAfterMax = 24 * 60;
  static const int askAfterDefault = 2 * 60;

  /// 한 줄 메모 길이. 일기장·공유 카드에서 사진과 함께 두 줄 안에 보이는 길이입니다(12-23).
  /// 예전 버전은 20자까지라, 그 버전에서 열면 20자에서 잘립니다.
  static const int memoMaxLength = 40;
  static const int weatherPlaceMaxLength = 40;
  static const int maxLayeredCount = 2;
  static const int maxTotalSprays = 99;
  static const int maxTags = 20;
  static const int maxTagLength = 40;
  static const int maxPhotoBytes = 1024 * 1024;
  static const int maxPhotoBase64Chars = ((maxPhotoBytes + 2) ~/ 3) * 4;

  /// 바이트 한도를 넘는 첨부 사진인지 확인합니다. 잘못된 base64는 마이그레이션에서 원본을 보존할 수 있도록 여기서 거르지 않습니다.
  static bool isPhotoTooLarge(String? encoded) {
    if (encoded == null || encoded.isEmpty) return false;
    if (encoded.length > maxPhotoBase64Chars) return true;
    try {
      return base64Decode(encoded).length > maxPhotoBytes;
    } catch (_) {
      return false;
    }
  }

  /// 저장소가 사진 파일로 쓸 수 있는 base64인지 확인합니다.
  static bool isValidPhotoBase64(String? encoded) {
    if (encoded == null || encoded.isEmpty || encoded.length > maxPhotoBase64Chars) return false;
    try {
      final bytes = base64Decode(encoded);
      return bytes.isNotEmpty && bytes.length <= maxPhotoBytes;
    } catch (_) {
      return false;
    }
  }

  /// 번들에 포함된 예시 사진 경로만 허용합니다(임의 에셋 경로 주입 방지).
  static const Set<String> allowedPhotoAssets = {
    'assets/diary/cafe_latte.jpg',
    'assets/diary/park_autumn.jpg',
    'assets/diary/sea_sunset.jpg',
    'assets/diary/room_book.jpg',
  };

  final String id;
  final String perfumeId;
  final DateTime sprayedAt;
  final Occasion occasion;

  /// 부위별 횟수. 레이어링이면 모든 향수를 합친 값입니다(향수별은 [perfumePoints]).
  final Map<BodyPart, int> points;

  /// 메인 향수([perfumeId])와 함께 레이어링한 추가 향수 ID 목록(최대 2개).
  final List<String> layeredPerfumeIds;

  /// 레이어링 기록에서 향수별 부위·횟수(메인 포함, 향수 ID → 부위 → 횟수).
  /// 레이어링이 아니거나 이 값이 생기기 전 기록이면 비어 있고, 그때는 [points]를 모두
  /// 메인 향수가 뿌린 것으로 봅니다([pointsFor]).
  final Map<String, Map<BodyPart, int>> perfumePoints;
  final List<String> tags;
  final String? memo;
  final String? photoBase64;

  /// 앱에 들어 있는 예시 사진 경로(assets/diary/...). 사용자가 첨부한 사진은 [photoBase64].
  final String? photoAsset;

  /// 기기에 파일로 저장된 첨부 사진의 경로(SQLite 저장소에서 읽은 기록). 저장본 JSON에는 넣지 않습니다.
  final String? photoFile;

  /// 기록 시점의 날씨 상태 이름(`WeatherKind.name`, 예: clear, rain)과 기온(°C).
  final String? weatherKind;
  final double? weatherTempC;

  /// 그 날씨를 조회한 지역 이름(예: 부산광역시). 좌표는 저장하지 않습니다.
  final String? weatherPlace;

  /// 이 기록을 남길 때의 내 아바타. 나중에 아바타를 바꿔도 이 기록의 모습은 그대로입니다.
  /// null이면(이 값이 생기기 전 기록 등) 지금 아바타로 그리고, 아바타를 바꾸는 순간
  /// 바꾸기 전 모습으로 굳힙니다(`LogsController.keepAvatar`).
  final Avatar? avatar;
  final WearCheck? check;

  /// 사용자가 정한, 뿌리고 다시 묻기까지의 시간(분). 정하지 않았으면 null이고 [askAfterDefault]로 봅니다.
  final int? askAfterMinutes;

  /// 다시 묻는 때. 알림은 분 단위로 오므로, 알림을 눌렀을 때 질문이 이미 열려 있게 초를 버립니다.
  DateTime get askAt {
    final at = sprayedAt.add(Duration(minutes: askAfterMinutes ?? askAfterDefault));
    return at.subtract(
      Duration(seconds: at.second, milliseconds: at.millisecond, microseconds: at.microsecond),
    );
  }

  /// 답을 받는 마지막 때: 물은 뒤 하루.
  DateTime get askUntil => askAt.add(const Duration(days: 1));

  /// 메인 + 레이어링 향수 ID 전체.
  List<String> get allPerfumeIds =>
      layeredPerfumeIds.isEmpty ? [perfumeId] : [perfumeId, ...layeredPerfumeIds];

  bool get isLayered => layeredPerfumeIds.isNotEmpty;

  /// 향수별 횟수가 따로 남아 있는 레이어링 기록인지.
  bool get hasPerfumeBreakdown => perfumePoints.isNotEmpty;

  /// 이 기록에서 [id] 향수가 뿌려진 부위·횟수.
  Map<BodyPart, int> pointsFor(String id) {
    if (hasPerfumeBreakdown) return perfumePoints[id] ?? const {};
    return id == perfumeId ? points : const {};
  }

  /// 이 기록에서 [id] 향수를 뿌린 횟수.
  int totalFor(String id) => pointsFor(id).values.fold(0, (sum, v) => sum + v);

  /// [id] 향수의 부위별 횟수 요약(예: '왼쪽 손목 1 · 목 2').
  String partsSummaryFor(String id) => summaryOf(pointsFor(id));

  /// 따로 저장된 첨부 사진을 붙인 기록(사진이 없으면 그대로).
  SprayLog withPhoto(String? photo) =>
      photo == null || photo.isEmpty ? this : _with(photoBase64: photo);

  /// 파일로 저장된 첨부 사진 경로를 붙인 기록(경로가 없으면 그대로).
  SprayLog withPhotoFile(String? path) =>
      path == null || path.isEmpty ? this : _with(photoFile: path);

  /// 그때의 아바타를 남긴 기록(이미 남아 있으면 그대로).
  SprayLog withAvatar(Avatar value) => avatar != null ? this : _with(avatar: value);

  SprayLog withCheck(WearCheck? value) => _with(check: value, replaceCheck: true);

  SprayLog withStickers(List<LogSticker> value) => _with(stickers: value);

  /// 다시 물을 시간을 정한 기록. 범위를 벗어나면 가장 가까운 값으로 맞춥니다.
  SprayLog withAskAfter(int minutes) =>
      _with(askAfterMinutes: minutes.clamp(askAfterMin, askAfterMax));

  SprayLog _with({
    String? photoBase64,
    String? photoFile,
    Avatar? avatar,
    WearCheck? check,
    bool replaceCheck = false,
    List<LogSticker>? stickers,
    int? askAfterMinutes,
  }) => SprayLog(
    id: id,
    perfumeId: perfumeId,
    sprayedAt: sprayedAt,
    occasion: occasion,
    points: points,
    layeredPerfumeIds: layeredPerfumeIds,
    perfumePoints: perfumePoints,
    tags: tags,
    memo: memo,
    photoBase64: photoBase64 ?? this.photoBase64,
    photoAsset: photoAsset,
    photoFile: photoFile ?? this.photoFile,
    weatherKind: weatherKind,
    weatherTempC: weatherTempC,
    weatherPlace: weatherPlace,
    avatar: avatar ?? this.avatar,
    check: replaceCheck ? check : this.check,
    stickers: stickers ?? this.stickers,
    askAfterMinutes: askAfterMinutes ?? this.askAfterMinutes,
  );

  /// 고친 기록. 기록 번호와 그때의 아바타는 그대로 둡니다.
  ///
  /// [keepPhoto]면 붙어 있던 사진을 그대로 두고, 아니면 [photoBase64]로 바꿉니다(null이면 사진 없음).
  /// 다른 날로 옮기면 그날의 날씨를 알 수 없어 날씨를 비웁니다.
  /// 살까 말까 답은 향수가 바뀌거나 레이어링이 되면 비웁니다.
  SprayLog edited({
    required String perfumeId,
    required List<String> layeredPerfumeIds,
    required Map<BodyPart, int> points,
    required Map<String, Map<BodyPart, int>> perfumePoints,
    required DateTime sprayedAt,
    required Occasion occasion,
    required List<String> tags,
    required String? memo,
    required bool keepPhoto,
    String? photoBase64,
  }) {
    final sameDay = isSameDay(sprayedAt, this.sprayedAt);
    final log = SprayLog(
      id: id,
      perfumeId: perfumeId,
      sprayedAt: sprayedAt,
      occasion: occasion,
      points: points,
      layeredPerfumeIds: layeredPerfumeIds,
      perfumePoints: perfumePoints,
      tags: tags,
      memo: memo,
      photoBase64: keepPhoto ? this.photoBase64 : photoBase64,
      photoAsset: keepPhoto ? photoAsset : null,
      photoFile: keepPhoto ? photoFile : null,
      weatherKind: sameDay ? weatherKind : null,
      weatherTempC: sameDay ? weatherTempC : null,
      weatherPlace: sameDay ? weatherPlace : null,
      avatar: avatar,
      check: !isLayered && layeredPerfumeIds.isEmpty && perfumeId == this.perfumeId ? check : null,
      askAfterMinutes: askAfterMinutes,
      stickers: stickers,
    );
    // 시각만 고치면 답은 남습니다. 고친 시각으로는 답할 수 없던 때의 답이면 비웁니다.
    final at = log.check?.answeredAt;
    if (at == null || (!at.isBefore(sprayedAt) && !at.isAfter(log.askUntil))) return log;
    return log.withCheck(null);
  }

  int get total => points.values.fold(0, (sum, v) => sum + v);

  String get partsSummary => summaryOf(points);

  /// 향수별 부위·횟수를 부위별 합계로 합칩니다(부위 순서는 BodyPart 순서).
  static Map<BodyPart, int> mergePerfumePoints(Map<String, Map<BodyPart, int>> byPerfume) {
    final merged = <BodyPart, int>{};
    for (final parts in byPerfume.values) {
      parts.forEach((part, n) {
        if (n > 0) merged[part] = (merged[part] ?? 0) + n;
      });
    }
    return {for (final part in BodyPart.values) part: ?merged[part]};
  }

  static String summaryOf(Map<BodyPart, int> points) => [
    for (final e in points.entries)
      if (e.value > 0) '${e.key.label} ${e.value}',
  ].join(' · ');

  /// 저장본의 {부위 코드: 횟수}. 모르는 부위와 0 이하는 빼고, 합이 [budget]을 넘지 않게 자릅니다.
  static Map<BodyPart, int> parsePoints(Map raw, [int budget = maxTotalSprays]) {
    final points = <BodyPart, int>{};
    raw.forEach((key, value) {
      if (budget <= 0) return;
      final part = BodyPart.fromCode('$key');
      if (part != null && value is num && value > 0) {
        budget -= points[part] = value.toInt().clamp(1, budget);
      }
    });
    return points;
  }

  /// 저장본의 {향수 ID: {부위 코드: 횟수}}에서 [ids]의 것만 읽습니다. 한도는 향수를 모두 합쳐 셉니다.
  static Map<String, Map<BodyPart, int>> parsePerfumePoints(Map raw, List<String> ids) {
    final byPerfume = <String, Map<BodyPart, int>>{};
    var budget = maxTotalSprays;
    for (final id in ids) {
      if (raw[id] case final Map rawParts) {
        final parts = parsePoints(rawParts, budget);
        if (parts.isEmpty) continue;
        byPerfume[id] = parts;
        budget -= parts.values.fold(0, (sum, n) => sum + n);
      }
    }
    return byPerfume;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'perfume_id': perfumeId,
    'sprayed_at': sprayedAt.toIso8601String(),
    'occasion': occasion.code,
    'points': {for (final e in points.entries) e.key.code: e.value},
    if (layeredPerfumeIds.isNotEmpty) 'layered_perfume_ids': layeredPerfumeIds,
    if (perfumePoints.isNotEmpty)
      'perfume_points': {
        for (final e in perfumePoints.entries)
          e.key: {for (final p in e.value.entries) p.key.code: p.value},
      },
    if (tags.isNotEmpty) 'tags': tags,
    'memo': ?memo,
    'photo_base64': ?photoBase64,
    'photo_asset': ?photoAsset,
    'weather_kind': ?weatherKind,
    'weather_temp_c': ?weatherTempC,
    'weather_place': ?weatherPlace,
    'avatar': ?avatar?.toJson(),
    'check': ?check?.toJson(),
    'ask_after_min': ?askAfterMinutes,
    if (stickers.isNotEmpty) 'stickers': [for (final s in stickers) s.toJson()],
  };

  factory SprayLog.fromJson(Map<String, dynamic> json) {
    final points = parsePoints((json['points'] as Map?) ?? const {});
    final rawTags = (json['tags'] as List?) ?? const [];
    final tags = <String>[];
    for (final t in rawTags) {
      final bounded = trimGraphemes('$t', maxTagLength);
      if (bounded.isEmpty) continue;
      tags.add(bounded);
      if (tags.length >= maxTags) break;
    }
    final rawMemo = json['memo'] as String?;
    final memo = rawMemo == null ? null : truncateGraphemes(rawMemo, memoMaxLength);
    final rawPlace = json['weather_place'];
    final weatherPlace = rawPlace is String ? trimGraphemes(rawPlace, weatherPlaceMaxLength) : '';
    final rawPhoto = json['photo_base64'] as String?;
    final photoBase64 = rawPhoto != null && rawPhoto.isNotEmpty && !isPhotoTooLarge(rawPhoto)
        ? rawPhoto
        : null;
    final rawAsset = json['photo_asset'] as String?;
    final photoAsset = rawAsset != null && allowedPhotoAssets.contains(rawAsset) ? rawAsset : null;
    // 아바타만 깨졌을 때 기록 전체를 잃지 않게 합니다.
    Avatar? avatar;
    final rawAvatar = json['avatar'];
    if (rawAvatar is Map) {
      try {
        avatar = Avatar.fromJson(Map<String, dynamic>.from(rawAvatar));
      } catch (_) {}
    }
    final primaryId = currentPerfumeId(json['perfume_id'] as String);
    final rawLayered = (json['layered_perfume_ids'] as List?) ?? const [];
    final layered = <String>[];
    for (final item in rawLayered) {
      final s = currentPerfumeId('$item'.trim());
      if (s.isNotEmpty && s != primaryId && !layered.contains(s)) {
        layered.add(s);
        if (layered.length >= maxLayeredCount) break;
      }
    }
    // 향수별 횟수: 이 기록의 향수(메인·레이어링)만 받고, 있으면 합계(points)도 여기서 다시 셉니다.
    final perfumePoints = switch (json['perfume_points']) {
      final Map raw when layered.isNotEmpty => parsePerfumePoints(
        withCurrentPerfumeIds({for (final e in raw.entries) '${e.key}': e.value}),
        [primaryId, ...layered],
      ),
      _ => const <String, Map<BodyPart, int>>{},
    };
    return SprayLog(
      id: json['id'] as String,
      perfumeId: primaryId,
      sprayedAt: DateTime.parse(json['sprayed_at'] as String),
      occasion: Occasion.fromCode(json['occasion'] as String?),
      points: perfumePoints.isEmpty ? points : mergePerfumePoints(perfumePoints),
      layeredPerfumeIds: layered,
      perfumePoints: perfumePoints,
      tags: tags,
      memo: memo,
      photoBase64: photoBase64,
      photoAsset: photoAsset,
      weatherKind: json['weather_kind'] as String?,
      weatherTempC: switch (json['weather_temp_c']) {
        final num value when value.isFinite => value.toDouble(),
        _ => null,
      },
      weatherPlace: weatherPlace.isEmpty ? null : weatherPlace,
      avatar: avatar,
      check: WearCheck.fromJson(json['check']),
      stickers: json['stickers'] == null ? const [] : LogSticker.decode(json['stickers']),
      askAfterMinutes: switch (json['ask_after_min']) {
        final int value when value >= askAfterMin && value <= askAfterMax => value,
        _ => null,
      },
    );
  }
}
