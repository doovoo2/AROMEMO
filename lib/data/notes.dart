import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';

/// 향 계열. 그림이 없는 노트의 대체 그림과 분사 이펙트의 입자 모양을 정합니다.
enum NoteKind {
  citrus('시트러스', 'Citrus', Color(0xFFF2C230), 'nb_lemon'),
  fruity('프루티', 'Fruity', Color(0xFFF59A45), 'nb_peach'),
  floral('플로럴', 'Floral', Color(0xFFEFA0C0), 'nb_rose'),
  green('그린', 'Green', Color(0xFF7DC36B), 'nb_patchouli'),
  herbal('허브', 'Herbal', Color(0xFF6DAE8B), 'nb_sage'),
  spicy('스파이시', 'Spicy', Color(0xFFE5622F), 'nb_pink_pepper'),
  woody('우디', 'Woody', Color(0xFFA0704F), 'nb_sandalwood'),
  smoky('스모키', 'Smoky', Color(0xFF8E9096), 'nb_incense'),
  amber('앰버·레진', 'Amber · Resin', Color(0xFFDDA03C), 'nb_amber_resin'),
  sweet('스위트', 'Sweet', Color(0xFFF0B98C), 'nb_vanilla_pod'),
  musk('머스크·파우더리', 'Musk · Powdery', Color(0xFFE4DDF2), 'nb_musk_cotton'),
  aquatic('아쿠아', 'Aquatic', Color(0xFF5FB2E3), 'nb_sea_salt'),
  leather('레더', 'Leather', Color(0xFF7B5236), 'nb_leather'),
  other('기타', 'Other', Color(0xFFC9B8E8), 'sparkles');

  const NoteKind(this.labelKo, this.labelEn, this.color, this.fallbackAsset);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final Color color;
  final String fallbackAsset;
}

/// 노트 하나의 그림(Microsoft Fluent Emoji 3D, MIT)과 계열.
class NoteInfo {
  const NoteInfo(this.asset, this.kind);

  final String asset;
  final NoteKind kind;

  String get assetPath => 'assets/notes/$asset.png';
}

/// 노트 이름(한글) → 그림·계열.
/// 딱 맞는 그림이 없는 노트는 가까운 그림으로 대신합니다(예: 무화과 → 포도, 인센스 → 연기).
const Map<String, NoteInfo> noteDictionary = {
  // 시트러스
  '베르가못': NoteInfo('nb_bergamot', NoteKind.citrus),
  '레몬': NoteInfo('nb_lemon', NoteKind.citrus),
  '시칠리아 레몬': NoteInfo('nb_lemon', NoteKind.citrus),
  '라임': NoteInfo('nb_bergamot', NoteKind.citrus),
  '자몽': NoteInfo('nb_grapefruit', NoteKind.citrus),
  '만다린': NoteInfo('nb_grapefruit', NoteKind.citrus),
  '오렌지': NoteInfo('nb_grapefruit', NoteKind.citrus),
  '스위트 오렌지': NoteInfo('nb_grapefruit', NoteKind.citrus),
  '귤': NoteInfo('nb_grapefruit', NoteKind.citrus),
  '유자': NoteInfo('nb_lemon', NoteKind.citrus),
  // 프루티
  '파인애플': NoteInfo('nb_pineapple', NoteKind.fruity),
  '블랙커런트': NoteInfo('nb_blackcurrant', NoteKind.fruity),
  '사과': NoteInfo('red_apple', NoteKind.fruity),
  '그린 애플': NoteInfo('green_apple', NoteKind.fruity),
  '배': NoteInfo('nb_pear', NoteKind.fruity),
  '서양배': NoteInfo('nb_pear', NoteKind.fruity),
  '멜론': NoteInfo('melon', NoteKind.fruity),
  '무화과': NoteInfo('nb_fig', NoteKind.fruity),
  '체리': NoteInfo('nb_cherry', NoteKind.fruity),
  '블랙 체리': NoteInfo('nb_cherry', NoteKind.fruity),
  '복숭아': NoteInfo('nb_peach', NoteKind.fruity),
  '딸기': NoteInfo('strawberry', NoteKind.fruity),
  '라즈베리': NoteInfo('strawberry', NoteKind.fruity),
  '블랙베리': NoteInfo('nb_blackcurrant', NoteKind.fruity),
  '리치': NoteInfo('nb_peach', NoteKind.fruity),
  '석류': NoteInfo('nb_fig', NoteKind.fruity),
  '포도': NoteInfo('grapes', NoteKind.fruity),
  '망고': NoteInfo('mango', NoteKind.fruity),
  '바나나': NoteInfo('banana', NoteKind.fruity),
  // 플로럴
  '자스민': NoteInfo('nb_jasmine', NoteKind.floral),
  '재스민': NoteInfo('nb_jasmine', NoteKind.floral),
  '장미': NoteInfo('nb_rose', NoteKind.floral),
  '로즈': NoteInfo('nb_rose', NoteKind.floral),
  '터키 장미': NoteInfo('nb_rose', NoteKind.floral),
  '프리지아': NoteInfo('nb_freesia', NoteKind.floral),
  '튤립': NoteInfo('tulip', NoteKind.floral),
  '바이올렛': NoteInfo('nb_iris', NoteKind.floral),
  '제비꽃': NoteInfo('nb_iris', NoteKind.floral),
  '아이리스': NoteInfo('nb_iris', NoteKind.floral),
  '오리스': NoteInfo('nb_iris', NoteKind.floral),
  '은방울꽃': NoteInfo('nb_lily_valley', NoteKind.floral),
  '오렌지 블러섬': NoteInfo('nb_orange_blossom', NoteKind.floral),
  '네롤리': NoteInfo('nb_orange_blossom', NoteKind.floral),
  '제라늄': NoteInfo('hibiscus', NoteKind.floral),
  '히비스커스': NoteInfo('hibiscus', NoteKind.floral),
  '피오니': NoteInfo('nb_peony', NoteKind.floral),
  '작약': NoteInfo('nb_peony', NoteKind.floral),
  '벚꽃': NoteInfo('nb_peony', NoteKind.floral),
  '튜베로즈': NoteInfo('nb_jasmine', NoteKind.floral),
  '목련': NoteInfo('nb_orange_blossom', NoteKind.floral),
  '일랑일랑': NoteInfo('nb_freesia', NoteKind.floral),
  '카모마일': NoteInfo('nb_freesia', NoteKind.floral),
  '연꽃': NoteInfo('lotus', NoteKind.floral),
  '로터스': NoteInfo('lotus', NoteKind.floral),
  '해바라기': NoteInfo('sunflower', NoteKind.floral),
  '꽃': NoteInfo('nb_peony', NoteKind.floral),
  // 그린
  '무화과 잎': NoteInfo('nb_fig', NoteKind.green),
  '월계수 잎': NoteInfo('nb_patchouli', NoteKind.green),
  '파인 니들': NoteInfo('nb_cedarwood', NoteKind.green),
  '사이프러스': NoteInfo('nb_cedarwood', NoteKind.green),
  '오크모스': NoteInfo('shamrock', NoteKind.green),
  '이끼': NoteInfo('shamrock', NoteKind.green),
  '주니퍼베리': NoteInfo('nb_blackcurrant', NoteKind.green),
  '갈바넘': NoteInfo('nb_patchouli', NoteKind.green),
  '올리브': NoteInfo('olive', NoteKind.green),
  '단풍': NoteInfo('maple_leaf', NoteKind.green),
  // 허브
  '세이지': NoteInfo('nb_sage', NoteKind.herbal),
  '민트': NoteInfo('nb_sage', NoteKind.herbal),
  '로즈마리': NoteInfo('nb_sage', NoteKind.herbal),
  '바질': NoteInfo('nb_sage', NoteKind.herbal),
  '타임': NoteInfo('nb_sage', NoteKind.herbal),
  '라벤더': NoteInfo('nb_lavender', NoteKind.herbal),
  '버베나': NoteInfo('nb_sage', NoteKind.herbal),
  '유칼립투스': NoteInfo('nb_sage', NoteKind.herbal),
  '녹차': NoteInfo('teacup_without_handle', NoteKind.herbal),
  '홍차': NoteInfo('teacup_without_handle', NoteKind.herbal),
  '차': NoteInfo('teacup_without_handle', NoteKind.herbal),
  // 스파이시
  '카다멈': NoteInfo('nb_cardamom', NoteKind.spicy),
  '쓰촨 페퍼': NoteInfo('nb_pink_pepper', NoteKind.spicy),
  '페퍼': NoteInfo('nb_pink_pepper', NoteKind.spicy),
  '후추': NoteInfo('nb_pink_pepper', NoteKind.spicy),
  '핑크 페퍼': NoteInfo('nb_pink_pepper', NoteKind.spicy),
  '사프란': NoteInfo('nb_saffron', NoteKind.spicy),
  '생강': NoteInfo('ginger_root', NoteKind.spicy),
  '진저': NoteInfo('ginger_root', NoteKind.spicy),
  '넛맥': NoteInfo('nb_cardamom', NoteKind.spicy),
  '시나몬': NoteInfo('nb_sandalwood', NoteKind.spicy),
  '클로브': NoteInfo('nb_cardamom', NoteKind.spicy),
  // 우디
  '자작나무': NoteInfo('nb_birch', NoteKind.smoky),
  '패출리': NoteInfo('nb_patchouli', NoteKind.woody),
  '로즈우드': NoteInfo('nb_sandalwood', NoteKind.woody),
  '오드': NoteInfo('nb_oud', NoteKind.woody),
  '샌달우드': NoteInfo('nb_sandalwood', NoteKind.woody),
  '시더우드': NoteInfo('nb_cedarwood', NoteKind.woody),
  '무화과나무': NoteInfo('nb_sandalwood', NoteKind.woody),
  '베티버': NoteInfo('nb_vetiver', NoteKind.woody),
  '우드': NoteInfo('nb_cedarwood', NoteKind.woody),
  '가이악 우드': NoteInfo('nb_oud', NoteKind.woody),
  '히노끼': NoteInfo('nb_cedarwood', NoteKind.woody),
  // 스모키·레더
  '인센스': NoteInfo('nb_incense', NoteKind.smoky),
  '스모크': NoteInfo('nb_incense', NoteKind.smoky),
  '타바코': NoteInfo('nb_vetiver', NoteKind.smoky),
  '담배': NoteInfo('nb_vetiver', NoteKind.smoky),
  '가죽': NoteInfo('nb_leather', NoteKind.leather),
  '스웨이드': NoteInfo('nb_leather', NoteKind.leather),
  // 앰버·레진
  '앰버': NoteInfo('nb_amber_resin', NoteKind.amber),
  '앰버그리스': NoteInfo('nb_ambergris', NoteKind.amber),
  '앰브록산': NoteInfo('nb_ambergris', NoteKind.amber),
  '라브다넘': NoteInfo('nb_amber_resin', NoteKind.amber),
  '엘레미': NoteInfo('nb_amber_resin', NoteKind.amber),
  '벤조인': NoteInfo('nb_amber_resin', NoteKind.amber),
  '미르': NoteInfo('nb_amber_resin', NoteKind.amber),
  '오일': NoteInfo('nb_amber_resin', NoteKind.amber),
  // 스위트
  '바닐라': NoteInfo('nb_vanilla_pod', NoteKind.sweet),
  '통카빈': NoteInfo('nb_tonka_bean', NoteKind.sweet),
  '통카': NoteInfo('nb_tonka_bean', NoteKind.sweet),
  '코코넛': NoteInfo('coconut', NoteKind.sweet),
  '비터 아몬드': NoteInfo('nb_almond', NoteKind.sweet),
  '아몬드': NoteInfo('nb_almond', NoteKind.sweet),
  '캐러멜': NoteInfo('nb_amber_resin', NoteKind.sweet),
  '프랄린': NoteInfo('nb_almond', NoteKind.sweet),
  '꿀': NoteInfo('nb_amber_resin', NoteKind.sweet),
  '허니': NoteInfo('nb_amber_resin', NoteKind.sweet),
  '초콜릿': NoteInfo('chocolate_bar', NoteKind.sweet),
  '카카오': NoteInfo('nb_tonka_bean', NoteKind.sweet),
  '커피': NoteInfo('hot_beverage', NoteKind.sweet),
  '우유': NoteInfo('glass_of_milk', NoteKind.sweet),
  '밀크': NoteInfo('glass_of_milk', NoteKind.sweet),
  '크림': NoteInfo('custard', NoteKind.sweet),
  '럼': NoteInfo('tumbler_glass', NoteKind.sweet),
  '코냑': NoteInfo('tumbler_glass', NoteKind.sweet),
  '와인': NoteInfo('wine_glass', NoteKind.sweet),
  // 머스크·파우더리
  '머스크': NoteInfo('nb_musk_cotton', NoteKind.musk),
  '화이트 머스크': NoteInfo('nb_musk_cotton', NoteKind.musk),
  '알데하이드': NoteInfo('bubbles', NoteKind.musk),
  '앰브레트': NoteInfo('nb_musk_cotton', NoteKind.musk),
  '앰브레트 씨드': NoteInfo('nb_musk_cotton', NoteKind.musk),
  '파우더': NoteInfo('nb_musk_cotton', NoteKind.musk),
  '비누': NoteInfo('bubbles', NoteKind.musk),
  '안개': NoteInfo('nb_musk_cotton', NoteKind.musk),
  // 아쿠아
  '씨 솔트': NoteInfo('nb_sea_salt', NoteKind.aquatic),
  '바다': NoteInfo('nb_sea_salt', NoteKind.aquatic),
  '마린': NoteInfo('nb_sea_salt', NoteKind.aquatic),
  '솔트': NoteInfo('nb_sea_salt', NoteKind.aquatic),
  '소금': NoteInfo('nb_sea_salt', NoteKind.aquatic),
  '물': NoteInfo('droplet', NoteKind.aquatic),
  '빗물': NoteInfo('droplet', NoteKind.aquatic),
  '눈': NoteInfo('snowflake', NoteKind.aquatic),
  '미네랄': NoteInfo('nb_ambergris', NoteKind.aquatic),
  // 기타
  '버섯': NoteInfo('mushroom', NoteKind.other),
  '트러플': NoteInfo('mushroom', NoteKind.other),
  '보석': NoteInfo('gem_stone', NoteKind.other),
};

/// 사전에 없는 노트의 계열을 이름 속 단어로 추정합니다(앞에 있는 계열이 우선).
const Map<NoteKind, List<String>> _kindKeywords = {
  NoteKind.smoky: ['스모크', '스모키', '연기', '인센스', '유향', '타바코', '담배', '타르', '숯'],
  NoteKind.leather: ['가죽', '레더', '스웨이드'],
  NoteKind.amber: ['앰버', '레진', '수지', '라브다넘', '벤조인', '엘레미', '몰약'],
  NoteKind.sweet: [
    '바닐라',
    '통카',
    '캐러멜',
    '꿀',
    '허니',
    '초콜',
    '카카오',
    '커피',
    '아몬드',
    '설탕',
    '슈가',
    '크림',
    '밀크',
    '우유',
    '쿠키',
    '구르망',
  ],
  NoteKind.musk: ['머스크', '사향', '파우더', '알데하이드', '코튼', '린넨', '비누', '클린'],
  NoteKind.citrus: ['레몬', '라임', '오렌지', '자몽', '베르가', '만다린', '유자', '귤', '시트러', '탠저린'],
  NoteKind.aquatic: ['바다', '오션', '마린', '아쿠아', '워터', '솔트', '소금', '빗물', '레인', '오존'],
  NoteKind.spicy: [
    '페퍼',
    '후추',
    '시나몬',
    '계피',
    '정향',
    '클로브',
    '카다멈',
    '생강',
    '진저',
    '넛맥',
    '사프란',
    '스파이스',
    '아니스',
  ],
  NoteKind.fruity: [
    '사과',
    '애플',
    '복숭아',
    '피치',
    '베리',
    '커런트',
    '체리',
    '멜론',
    '망고',
    '자두',
    '플럼',
    '리치',
    '포도',
    '과일',
    '프루트',
  ],
  NoteKind.floral: [
    '꽃',
    '플라워',
    '블러섬',
    '로즈',
    '장미',
    '자스민',
    '재스민',
    '릴리',
    '백합',
    '피오니',
    '튜베',
    '일랑',
    '미모사',
    '목서',
    '가드니아',
    '치자',
  ],
  NoteKind.herbal: ['허브', '민트', '바질', '세이지', '타임', '라벤더', '유칼립', '녹차', '홍차'],
  NoteKind.green: ['잎', '리프', '그린', '잔디', '이끼', '모스', '대나무', '오이', '토마토'],
  NoteKind.woody: ['우드', '나무', '시더', '샌달', '베티버', '오드', '패출리', '사이프러스', '히노키', '편백'],
};

NoteKind guessNoteKind(String name) {
  for (final e in _kindKeywords.entries) {
    if (e.value.any(name.contains)) return e.key;
  }
  return NoteKind.other;
}

/// 노트 그림·계열 찾기: 정확히 일치 → 이름 안의 가장 긴 사전 단어 → 계열 추정 순.
NoteInfo noteInfo(String name) {
  final key = name.trim();
  final exact = noteDictionary[key];
  if (exact != null) return exact;
  String? best;
  for (final k in noteDictionary.keys) {
    if (k.length >= 2 && key.contains(k) && (best == null || k.length > best.length)) {
      best = k;
    }
  }
  if (best != null) return noteDictionary[best]!;
  final kind = guessNoteKind(key);
  return NoteInfo(kind.fallbackAsset, kind);
}
