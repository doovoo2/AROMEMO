import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../data/avatar.dart';
import '../data/models.dart';

/// 의상 스타일 카테고리 10종:
/// - 여성 6종(페미닌·출근룩·애슬레저·보이쉬·하객룩·데이트룩, 각 20종 = 120룩)
/// - 남성 4종(비즈니스 캐쥬얼·캐쥬얼·스포티·댄디, 각 3종 = 12룩)
enum WcStyleCategory {
  feminine('페미닌', '🌸'),
  office('출근룩', '💼'),
  athleisure('애슬레저', '🧘'),
  boyish('보이쉬', '🧢'),
  guest('하객룩', '💐'),
  date('데이트룩', '💕'),
  maleBizCasual('비즈니스 캐쥬얼', '👔', isMale: true),
  maleCasual('캐쥬얼', '👕', isMale: true),
  maleSporty('스포티', '🏃', isMale: true),
  maleDandy('댄디', '🧥', isMale: true);

  const WcStyleCategory(this._label, this.emoji, {this.isMale = false});
  final String _label;
  String get label => trData(_label);
  final String emoji;
  final bool isMale;

  static const List<WcStyleCategory> femaleCategories = [
    feminine,
    office,
    athleisure,
    boyish,
    guest,
    date,
  ];

  static const List<WcStyleCategory> maleCategories = [
    maleBizCasual,
    maleCasual,
    maleSporty,
    maleDandy,
  ];
}

/// 나노바나나 시그니처 수채화 일러스트의 페이퍼돌 레이어 세트(고유 실루엣 45종, 앞·뒤 완비).
/// 기존 25종 + 신규 20종(미니스커트·테니스 스커트·무릎 기장 치마 등) 모두 10종 나노바나나 헤어와 자유 조합됩니다.
class SignatureWatercolorLayerSet {
  const SignatureWatercolorLayerSet({
    required this.id,
    required this._label,
    required this._caption,
    required this.category,
    required this.silhouette,
    required this.outfitKey,
    required this.baseFront,
    required this.baseBack,
    required this.topFront,
    required this.topBack,
    required this.bottomFront,
    required this.bottomBack,
    required this.hairFront,
    required this.hairBack,
    required this.defaultTopColor,
    required this.defaultBottomColor,
    required this.defaultHairColor,
    this.defaultHairId,
    this.fallbackHairId = 'layered_ccurl',
  });

  final String id;
  final String _label;
  String get label => trData(_label);
  final String _caption;
  String get caption => trData(_caption);
  final WcStyleCategory category;
  final AvatarSilhouette silhouette;
  final AvatarOutfit outfitKey;
  final String baseFront;
  final String baseBack;
  final String topFront;
  final String topBack;
  final String bottomFront;
  final String bottomBack;
  final String hairFront;
  final String hairBack;
  final int defaultTopColor;
  final int defaultBottomColor;
  final int defaultHairColor;

  /// 신규 슬릭 전용 20종처럼 기본 상태에서도 모듈러 헤어를 함께 얹는 경우의 기본 헤어 ID.
  final String? defaultHairId;

  /// 기존 25종에서 의상 컬러를 바꿀 때 슬릭 베이스 위에 얹어 머리카락 겹침을 방지하는 대표 헤어 ID.
  final String fallbackHairId;

  bool get isSlickOnly => defaultHairId != null;

  String baseFor(BodyView view) => view == BodyView.back ? baseBack : baseFront;
  String slickFor(BodyView view) => view == BodyView.back
      ? 'assets/avatars/wc/${id}_slick_back.png'
      : 'assets/avatars/wc/${id}_slick_front.png';
  String topFor(BodyView view) => view == BodyView.back ? topBack : topFront;
  String bottomFor(BodyView view) => view == BodyView.back ? bottomBack : bottomFront;
  String hairFor(BodyView view) => view == BodyView.back ? hairBack : hairFront;

  /// 신규 20종 슬릭 전용 실루엣을 간결하게 선언하기 위한 헬퍼 생성자.
  const SignatureWatercolorLayerSet.slick({
    required this.id,
    required this._label,
    required this._caption,
    required this.category,
    required this.silhouette,
    required this.outfitKey,
    required this.defaultTopColor,
    required this.defaultBottomColor,
    required String defaultHair,
  }) : baseFront = 'assets/avatars/wc/${id}_slick_front.png',
       baseBack = 'assets/avatars/wc/${id}_slick_back.png',
       topFront = 'assets/avatars/wc/${id}_front_top.png',
       topBack = 'assets/avatars/wc/${id}_back_top.png',
       bottomFront = 'assets/avatars/wc/${id}_front_bottom.png',
       bottomBack = 'assets/avatars/wc/${id}_back_bottom.png',
       hairFront = 'assets/avatars/hairs/${defaultHair}_front_over_mask.png',
       hairBack = 'assets/avatars/hairs/${defaultHair}_back_mask.png',
       defaultHairColor = WcHairstyle.defaultColorIndex,
       defaultHairId = defaultHair,
       fallbackHairId = defaultHair;

  // ═══════════════════════════════════════════════════════════════════════════
  // 1. 페미닌 (여성스러운 스타일) — 고유 실루엣 9종
  // ═══════════════════════════════════════════════════════════════════════════
  static const rose = SignatureWatercolorLayerSet(
    id: 'rose',
    label: '로즈 퍼프 원피스',
    caption: '긴 웨이브 · 퍼프 원피스',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    baseFront: 'assets/avatars/rose_front.png',
    baseBack: 'assets/avatars/rose_back.png',
    topFront: 'assets/avatars/wc/rose_front_top.png',
    topBack: 'assets/avatars/wc/rose_back_top.png',
    bottomFront: 'assets/avatars/wc/rose_front_bottom.png',
    bottomBack: 'assets/avatars/wc/rose_back_bottom.png',
    hairFront: 'assets/avatars/wc/rose_front_hair.png',
    hairBack: 'assets/avatars/wc/rose_back_hair.png',
    defaultTopColor: 2,
    defaultBottomColor: 0,
    defaultHairColor: 1,
    fallbackHairId: 'long_scurl',
  );

  static const lavender = SignatureWatercolorLayerSet(
    id: 'lavender',
    label: '라벤더 레이스 투피스',
    caption: '반묶음 · 레이스 플리츠',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.officeBlouse,
    baseFront: 'assets/avatars/lavender_front.png',
    baseBack: 'assets/avatars/lavender_back.png',
    topFront: 'assets/avatars/wc/lavender_front_top.png',
    topBack: 'assets/avatars/wc/lavender_back_top.png',
    bottomFront: 'assets/avatars/wc/lavender_front_bottom.png',
    bottomBack: 'assets/avatars/wc/lavender_back_bottom.png',
    hairFront: 'assets/avatars/wc/lavender_front_hair.png',
    hairBack: 'assets/avatars/wc/lavender_back_hair.png',
    defaultTopColor: 0,
    defaultBottomColor: 3,
    defaultHairColor: 2,
    fallbackHairId: 'half_up',
  );

  static const knit = SignatureWatercolorLayerSet(
    id: 'knit',
    label: '크림 가디건 니트',
    caption: 'C컬 단발 · 가디건 플리츠',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.knitDress,
    baseFront: 'assets/avatars/wc/knit_front.png',
    baseBack: 'assets/avatars/wc/knit_back.png',
    topFront: 'assets/avatars/wc/knit_front_top.png',
    topBack: 'assets/avatars/wc/knit_back_top.png',
    bottomFront: 'assets/avatars/wc/knit_front_bottom.png',
    bottomBack: 'assets/avatars/wc/knit_back_bottom.png',
    hairFront: 'assets/avatars/wc/knit_front_hair.png',
    hairBack: 'assets/avatars/wc/knit_back_hair.png',
    defaultTopColor: 0,
    defaultBottomColor: 2,
    defaultHairColor: 2,
    fallbackHairId: 'ccurl_bob',
  );

  static const ballet = SignatureWatercolorLayerSet(
    id: 'ballet',
    label: '발레코어 티어드',
    caption: '올림 번 · 티어드 롱',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.balletCore,
    baseFront: 'assets/avatars/wc/ballet_front.png',
    baseBack: 'assets/avatars/wc/ballet_back.png',
    topFront: 'assets/avatars/wc/ballet_front_top.png',
    topBack: 'assets/avatars/wc/ballet_back_top.png',
    bottomFront: 'assets/avatars/wc/ballet_front_bottom.png',
    bottomBack: 'assets/avatars/wc/ballet_back_bottom.png',
    hairFront: 'assets/avatars/wc/ballet_front_hair.png',
    hairBack: 'assets/avatars/wc/ballet_back_hair.png',
    defaultTopColor: 1,
    defaultBottomColor: 0,
    defaultHairColor: 1,
    fallbackHairId: 'low_bun',
  );

  static const femFloral = SignatureWatercolorLayerSet(
    id: 'fem_floral',
    label: '피치 플로럴 랩',
    caption: '잔꽃 쉬폰 · 리본 랩원피스',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.sweatPleats,
    baseFront: 'assets/avatars/wc/fem_floral_front.png',
    baseBack: 'assets/avatars/wc/fem_floral_back.png',
    topFront: 'assets/avatars/wc/fem_floral_front_top.png',
    topBack: 'assets/avatars/wc/fem_floral_back_top.png',
    bottomFront: 'assets/avatars/wc/fem_floral_front_bottom.png',
    bottomBack: 'assets/avatars/wc/fem_floral_back_bottom.png',
    hairFront: 'assets/avatars/wc/fem_floral_front_hair.png',
    hairBack: 'assets/avatars/wc/fem_floral_back_hair.png',
    defaultTopColor: 1,
    defaultBottomColor: 1,
    defaultHairColor: 2,
    fallbackHairId: 'long_scurl',
  );

  static const femMiniTweed = SignatureWatercolorLayerSet.slick(
    id: 'fem_mini_tweed',
    label: '핑크 트위드 미니',
    caption: '크롭 트위드 · A라인 미니스커트',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    defaultTopColor: 1,
    defaultBottomColor: 1,
    defaultHair: 'long_scurl',
  );

  static const femKneePleats = SignatureWatercolorLayerSet.slick(
    id: 'fem_knee_pleats',
    label: '버터 니트 무릎 플리츠',
    caption: '크롭 가디건 · 무릎 기장 플리츠',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.knitDress,
    defaultTopColor: 6,
    defaultBottomColor: 0,
    defaultHair: 'layered_ccurl',
  );

  static const femRibbonMini = SignatureWatercolorLayerSet.slick(
    id: 'fem_ribbon_mini',
    label: '리본 블라우스 미니',
    caption: '퍼프 블라우스 · 로즈 미니스커트',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    defaultTopColor: 0,
    defaultBottomColor: 2,
    defaultHair: 'half_up',
  );

  static const femShirtDress = SignatureWatercolorLayerSet.slick(
    id: 'fem_shirt_dress',
    label: '스카이 셔츠 미니원피스',
    caption: '벨티드 셔츠 · 무릎 위 원피스',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.oversizedShirt,
    defaultTopColor: 4,
    defaultBottomColor: 4,
    defaultHair: 'long_straight',
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // 2. 출근룩 (회사 출근 복장 스타일) — 고유 실루엣 9종
  // ═══════════════════════════════════════════════════════════════════════════
  static const blazer = SignatureWatercolorLayerSet(
    id: 'blazer',
    label: '카멜 시크 블레이저',
    caption: '포니테일 · 슬랙스 셋업',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.oversizedBlazer,
    baseFront: 'assets/avatars/wc/blazer_front.png',
    baseBack: 'assets/avatars/wc/blazer_back.png',
    topFront: 'assets/avatars/wc/blazer_front_top.png',
    topBack: 'assets/avatars/wc/blazer_back_top.png',
    bottomFront: 'assets/avatars/wc/blazer_front_bottom.png',
    bottomBack: 'assets/avatars/wc/blazer_back_bottom.png',
    hairFront: 'assets/avatars/wc/blazer_front_hair.png',
    hairBack: 'assets/avatars/wc/blazer_back_hair.png',
    defaultTopColor: 7,
    defaultBottomColor: 0,
    defaultHairColor: 1,
    fallbackHairId: 'high_ponytail',
  );

  static const offTrench = SignatureWatercolorLayerSet(
    id: 'off_trench',
    label: '베이지 트렌치 출근룩',
    caption: '단발 · 베이지 트렌치 슬랙스',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.trenchJeans,
    baseFront: 'assets/avatars/wc/off_trench_front.png',
    baseBack: 'assets/avatars/wc/off_trench_back.png',
    topFront: 'assets/avatars/wc/off_trench_front_top.png',
    topBack: 'assets/avatars/wc/off_trench_back_top.png',
    bottomFront: 'assets/avatars/wc/off_trench_front_bottom.png',
    bottomBack: 'assets/avatars/wc/off_trench_back_bottom.png',
    hairFront: 'assets/avatars/wc/off_trench_front_hair.png',
    hairBack: 'assets/avatars/wc/off_trench_back_hair.png',
    defaultTopColor: 7,
    defaultBottomColor: 9,
    defaultHairColor: 1,
    fallbackHairId: 'ccurl_bob',
  );

  static const offTweed = SignatureWatercolorLayerSet(
    id: 'off_tweed',
    label: '크림 트위드 H라인',
    caption: '반묶음 · 아이보리 트위드 셋업',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    baseFront: 'assets/avatars/wc/off_tweed_front.png',
    baseBack: 'assets/avatars/wc/off_tweed_back.png',
    topFront: 'assets/avatars/wc/off_tweed_front_top.png',
    topBack: 'assets/avatars/wc/off_tweed_back_top.png',
    bottomFront: 'assets/avatars/wc/off_tweed_front_bottom.png',
    bottomBack: 'assets/avatars/wc/off_tweed_back_bottom.png',
    hairFront: 'assets/avatars/wc/off_tweed_front_hair.png',
    hairBack: 'assets/avatars/wc/off_tweed_back_hair.png',
    defaultTopColor: 0,
    defaultBottomColor: 2,
    defaultHairColor: 1,
    fallbackHairId: 'half_up',
  );

  static const offSilk = SignatureWatercolorLayerSet(
    id: 'off_silk',
    label: '실크 타이 블라우스',
    caption: '긴 생머리 · 와이드 슬랙스',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.oversizedShirt,
    baseFront: 'assets/avatars/wc/off_silk_front.png',
    baseBack: 'assets/avatars/wc/off_silk_back.png',
    topFront: 'assets/avatars/wc/off_silk_front_top.png',
    topBack: 'assets/avatars/wc/off_silk_back_top.png',
    bottomFront: 'assets/avatars/wc/off_silk_front_bottom.png',
    bottomBack: 'assets/avatars/wc/off_silk_back_bottom.png',
    hairFront: 'assets/avatars/wc/off_silk_front_hair.png',
    hairBack: 'assets/avatars/wc/off_silk_back_hair.png',
    defaultTopColor: 4,
    defaultBottomColor: 0,
    defaultHairColor: 1,
    fallbackHairId: 'long_straight',
  );

  static const offVest = SignatureWatercolorLayerSet(
    id: 'off_vest',
    label: '오트밀 니트 베스트',
    caption: '로우 포니테일 · 셔츠 슬랙스',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.preppyVest,
    baseFront: 'assets/avatars/wc/off_vest_front.png',
    baseBack: 'assets/avatars/wc/off_vest_back.png',
    topFront: 'assets/avatars/wc/off_vest_front_top.png',
    topBack: 'assets/avatars/wc/off_vest_back_top.png',
    bottomFront: 'assets/avatars/wc/off_vest_front_bottom.png',
    bottomBack: 'assets/avatars/wc/off_vest_back_bottom.png',
    hairFront: 'assets/avatars/wc/off_vest_front_hair.png',
    hairBack: 'assets/avatars/wc/off_vest_back_hair.png',
    defaultTopColor: 7,
    defaultBottomColor: 8,
    defaultHairColor: 1,
    fallbackHairId: 'low_bun',
  );

  static const offKneePencil = SignatureWatercolorLayerSet.slick(
    id: 'off_knee_pencil',
    label: '네이비 무릎 펜슬 스커트',
    caption: '실크 블라우스 · 무릎 H라인',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.officeBlouse,
    defaultTopColor: 0,
    defaultBottomColor: 8,
    defaultHair: 'low_bun',
  );

  static const offMiniSet = SignatureWatercolorLayerSet.slick(
    id: 'off_mini_set',
    label: '베이지 자켓 미니스커트',
    caption: '크롭 블레이저 · A라인 미니',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.oversizedBlazer,
    defaultTopColor: 7,
    defaultBottomColor: 7,
    defaultHair: 'short_straight',
  );

  static const offCardiganKnee = SignatureWatercolorLayerSet.slick(
    id: 'off_cardigan_knee',
    label: '네이비 가디건 무릎 플레어',
    caption: '골드버튼 니트 · 무릎 플레어',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.knitDress,
    defaultTopColor: 8,
    defaultBottomColor: 0,
    defaultHair: 'layered_ccurl',
  );

  static const offShirtWrap = SignatureWatercolorLayerSet.slick(
    id: 'off_shirt_wrap',
    label: '스트라이프 셔츠 무릎 랩',
    caption: '블루 셔츠 · 카멜 랩 스커트',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.officeBlouse,
    defaultTopColor: 4,
    defaultBottomColor: 7,
    defaultHair: 'long_straight',
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // 3. 애슬레저 (애슬레저룩 스타일) — 고유 실루엣 9종
  // ═══════════════════════════════════════════════════════════════════════════
  static const athZipup = SignatureWatercolorLayerSet(
    id: 'ath_zipup',
    label: '세이지 집업 레깅스',
    caption: '하이 포니테일 · 크롭 집업',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.athleisure,
    baseFront: 'assets/avatars/wc/ath_zipup_front.png',
    baseBack: 'assets/avatars/wc/ath_zipup_back.png',
    topFront: 'assets/avatars/wc/ath_zipup_front_top.png',
    topBack: 'assets/avatars/wc/ath_zipup_back_top.png',
    bottomFront: 'assets/avatars/wc/ath_zipup_front_bottom.png',
    bottomBack: 'assets/avatars/wc/ath_zipup_back_bottom.png',
    hairFront: 'assets/avatars/wc/ath_zipup_front_hair.png',
    hairBack: 'assets/avatars/wc/ath_zipup_back_hair.png',
    defaultTopColor: 5,
    defaultBottomColor: 9,
    defaultHairColor: 1,
    fallbackHairId: 'high_ponytail',
  );

  static const athTennis = SignatureWatercolorLayerSet(
    id: 'ath_tennis',
    label: '버터 테니스 스커트',
    caption: '헤어밴드 · 화이트 플리츠',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.blokecore,
    baseFront: 'assets/avatars/wc/ath_tennis_front.png',
    baseBack: 'assets/avatars/wc/ath_tennis_back.png',
    topFront: 'assets/avatars/wc/ath_tennis_front_top.png',
    topBack: 'assets/avatars/wc/ath_tennis_back_top.png',
    bottomFront: 'assets/avatars/wc/ath_tennis_front_bottom.png',
    bottomBack: 'assets/avatars/wc/ath_tennis_back_bottom.png',
    hairFront: 'assets/avatars/wc/ath_tennis_front_hair.png',
    hairBack: 'assets/avatars/wc/ath_tennis_back_hair.png',
    defaultTopColor: 6,
    defaultBottomColor: 0,
    defaultHairColor: 1,
    fallbackHairId: 'high_ponytail',
  );

  static const athPilates = SignatureWatercolorLayerSet(
    id: 'ath_pilates',
    label: '로즈 필라테스 랩',
    caption: '올림 번 · 플레어 요가팬츠',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.sweatSet,
    baseFront: 'assets/avatars/wc/ath_pilates_front.png',
    baseBack: 'assets/avatars/wc/ath_pilates_back.png',
    topFront: 'assets/avatars/wc/ath_pilates_front_top.png',
    topBack: 'assets/avatars/wc/ath_pilates_back_top.png',
    bottomFront: 'assets/avatars/wc/ath_pilates_front_bottom.png',
    bottomBack: 'assets/avatars/wc/ath_pilates_back_bottom.png',
    hairFront: 'assets/avatars/wc/ath_pilates_front_hair.png',
    hairBack: 'assets/avatars/wc/ath_pilates_back_hair.png',
    defaultTopColor: 2,
    defaultBottomColor: 7,
    defaultHairColor: 1,
    fallbackHairId: 'low_bun',
  );

  static const athHoodie = SignatureWatercolorLayerSet(
    id: 'ath_hoodie',
    label: '라벤더 후디 바이커',
    caption: '내추럴 웨이브 · 오버 후디',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.hoodieWide,
    baseFront: 'assets/avatars/wc/ath_hoodie_front.png',
    baseBack: 'assets/avatars/wc/ath_hoodie_back.png',
    topFront: 'assets/avatars/wc/ath_hoodie_front_top.png',
    topBack: 'assets/avatars/wc/ath_hoodie_back_top.png',
    bottomFront: 'assets/avatars/wc/ath_hoodie_front_bottom.png',
    bottomBack: 'assets/avatars/wc/ath_hoodie_back_bottom.png',
    hairFront: 'assets/avatars/wc/ath_hoodie_front_hair.png',
    hairBack: 'assets/avatars/wc/ath_hoodie_back_hair.png',
    defaultTopColor: 3,
    defaultBottomColor: 9,
    defaultHairColor: 2,
    fallbackHairId: 'hippie_perm',
  );

  static const athJogger = SignatureWatercolorLayerSet(
    id: 'ath_jogger',
    label: '스카이 윈드브레이커',
    caption: '미디엄 레이어드 · 크림 조거',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.hoodieJogger,
    baseFront: 'assets/avatars/wc/ath_jogger_front.png',
    baseBack: 'assets/avatars/wc/ath_jogger_back.png',
    topFront: 'assets/avatars/wc/ath_jogger_front_top.png',
    topBack: 'assets/avatars/wc/ath_jogger_back_top.png',
    bottomFront: 'assets/avatars/wc/ath_jogger_front_bottom.png',
    bottomBack: 'assets/avatars/wc/ath_jogger_back_bottom.png',
    hairFront: 'assets/avatars/wc/ath_jogger_front_hair.png',
    hairBack: 'assets/avatars/wc/ath_jogger_back_hair.png',
    defaultTopColor: 4,
    defaultBottomColor: 0,
    defaultHairColor: 2,
    fallbackHairId: 'layered_ccurl',
  );

  static const athTennisPink = SignatureWatercolorLayerSet.slick(
    id: 'ath_tennis_pink',
    label: '블러쉬 테니스 스커트',
    caption: '화이트 집업 · 핑크 테니스 미니',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.athleisure,
    defaultTopColor: 0,
    defaultBottomColor: 1,
    defaultHair: 'high_ponytail',
  );

  static const athGolfMini = SignatureWatercolorLayerSet.slick(
    id: 'ath_golf_mini',
    label: '민트 골프 미니스커트',
    caption: '카라 반팔 니트 · 화이트 미니',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.athleisure,
    defaultTopColor: 5,
    defaultBottomColor: 0,
    defaultHair: 'ccurl_bob',
  );

  static const athBalletMini = SignatureWatercolorLayerSet.slick(
    id: 'ath_ballet_mini',
    label: '스카이 발레 랩 미니',
    caption: '볼레로 · 쉬폰 랩 · 레그워머',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.balletCore,
    defaultTopColor: 4,
    defaultBottomColor: 0,
    defaultHair: 'low_bun',
  );

  static const athSweatMini = SignatureWatercolorLayerSet.slick(
    id: 'ath_sweat_mini',
    label: '맨투맨 테니스 스커트',
    caption: '크림 스웻셔츠 · 네이비 플리츠',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.sweatPleats,
    defaultTopColor: 0,
    defaultBottomColor: 8,
    defaultHair: 'layered_ccurl',
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // 4. 보이쉬 (보이쉬 스타일) — 고유 실루엣 9종
  // ═══════════════════════════════════════════════════════════════════════════
  static const boyVarsity = SignatureWatercolorLayerSet(
    id: 'boy_varsity',
    label: '그린 바시티 데님',
    caption: '숏 울프컷 · 스타디움 점퍼',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.varsity,
    baseFront: 'assets/avatars/wc/boy_varsity_front.png',
    baseBack: 'assets/avatars/wc/boy_varsity_back.png',
    topFront: 'assets/avatars/wc/boy_varsity_front_top.png',
    topBack: 'assets/avatars/wc/boy_varsity_back_top.png',
    bottomFront: 'assets/avatars/wc/boy_varsity_front_bottom.png',
    bottomBack: 'assets/avatars/wc/boy_varsity_back_bottom.png',
    hairFront: 'assets/avatars/wc/boy_varsity_front_hair.png',
    hairBack: 'assets/avatars/wc/boy_varsity_back_hair.png',
    defaultTopColor: 5,
    defaultBottomColor: 4,
    defaultHairColor: 2,
    fallbackHairId: 'leaf_short',
  );

  static const boyCargo = SignatureWatercolorLayerSet(
    id: 'boy_cargo',
    label: '오버셔츠 카고 팬츠',
    caption: '보이쉬 단발 · 카키 카고',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.graphicCargo,
    baseFront: 'assets/avatars/wc/boy_cargo_front.png',
    baseBack: 'assets/avatars/wc/boy_cargo_back.png',
    topFront: 'assets/avatars/wc/boy_cargo_front_top.png',
    topBack: 'assets/avatars/wc/boy_cargo_back_top.png',
    bottomFront: 'assets/avatars/wc/boy_cargo_front_bottom.png',
    bottomBack: 'assets/avatars/wc/boy_cargo_back_bottom.png',
    hairFront: 'assets/avatars/wc/boy_cargo_front_hair.png',
    hairBack: 'assets/avatars/wc/boy_cargo_back_hair.png',
    defaultTopColor: 0,
    defaultBottomColor: 5,
    defaultHairColor: 1,
    fallbackHairId: 'short_straight',
  );

  static const denim = SignatureWatercolorLayerSet(
    id: 'denim',
    label: '데님 재킷 미니스커트',
    caption: '웨이브 · 청재킷 · 미니스커트',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.denimMini,
    baseFront: 'assets/avatars/wc/denim_front.png',
    baseBack: 'assets/avatars/wc/denim_back.png',
    topFront: 'assets/avatars/wc/denim_front_top.png',
    topBack: 'assets/avatars/wc/denim_back_top.png',
    bottomFront: 'assets/avatars/wc/denim_front_bottom.png',
    bottomBack: 'assets/avatars/wc/denim_back_bottom.png',
    hairFront: 'assets/avatars/wc/denim_front_hair.png',
    hairBack: 'assets/avatars/wc/denim_back_hair.png',
    defaultTopColor: 4,
    defaultBottomColor: 8,
    defaultHairColor: 1,
    fallbackHairId: 'hippie_perm',
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // 6. 남성 전용 스타일 4대 카테고리 (비즈니스 캐쥬얼 · 캐쥬얼 · 스포티 · 댄디)
  // ═══════════════════════════════════════════════════════════════════════════
  static const mascShirt = SignatureWatercolorLayerSet(
    id: 'masc_shirt',
    label: '스카이 셔츠 슬랙스',
    caption: '댄디 숏컷 · 비즈니스 캐쥬얼',
    category: WcStyleCategory.maleBizCasual,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.shirtSlacks,
    baseFront: 'assets/avatars/wc/masc_shirt_front.png',
    baseBack: 'assets/avatars/wc/masc_shirt_back.png',
    topFront: 'assets/avatars/wc/masc_shirt_front_top.png',
    topBack: 'assets/avatars/wc/masc_shirt_back_top.png',
    bottomFront: 'assets/avatars/wc/masc_shirt_front_bottom.png',
    bottomBack: 'assets/avatars/wc/masc_shirt_back_bottom.png',
    hairFront: 'assets/avatars/wc/masc_shirt_front_hair.png',
    hairBack: 'assets/avatars/wc/masc_shirt_back_hair.png',
    defaultTopColor: 4,
    defaultBottomColor: 9,
    defaultHairColor: 0,
    fallbackHairId: 'leaf_short',
  );

  static const mascCargo = SignatureWatercolorLayerSet(
    id: 'masc_cargo',
    label: '올리브 가디건 치노',
    caption: '가르마 숏컷 · 릴랙스 캐쥬얼',
    category: WcStyleCategory.maleCasual,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.graphicCargo,
    baseFront: 'assets/avatars/wc/masc_cargo_front.png',
    baseBack: 'assets/avatars/wc/masc_cargo_back.png',
    topFront: 'assets/avatars/wc/masc_cargo_front_top.png',
    topBack: 'assets/avatars/wc/masc_cargo_back_top.png',
    bottomFront: 'assets/avatars/wc/masc_cargo_front_bottom.png',
    bottomBack: 'assets/avatars/wc/masc_cargo_back_bottom.png',
    hairFront: 'assets/avatars/wc/masc_cargo_front_hair.png',
    hairBack: 'assets/avatars/wc/masc_cargo_back_hair.png',
    defaultTopColor: 5,
    defaultBottomColor: 7,
    defaultHairColor: 1,
    fallbackHairId: 'leaf_short',
  );

  static const mascVarsity = SignatureWatercolorLayerSet(
    id: 'masc_varsity',
    label: '네이비 트랙 조거룩',
    caption: '투블럭 숏컷 · 스포티 집업',
    category: WcStyleCategory.maleSporty,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.varsity,
    baseFront: 'assets/avatars/wc/masc_varsity_front.png',
    baseBack: 'assets/avatars/wc/masc_varsity_back.png',
    topFront: 'assets/avatars/wc/masc_varsity_front_top.png',
    topBack: 'assets/avatars/wc/masc_varsity_back_top.png',
    bottomFront: 'assets/avatars/wc/masc_varsity_front_bottom.png',
    bottomBack: 'assets/avatars/wc/masc_varsity_back_bottom.png',
    hairFront: 'assets/avatars/wc/masc_varsity_front_hair.png',
    hairBack: 'assets/avatars/wc/masc_varsity_back_hair.png',
    defaultTopColor: 8,
    defaultBottomColor: 9,
    defaultHairColor: 1,
    fallbackHairId: 'leaf_short',
  );

  static const mascTrench = SignatureWatercolorLayerSet(
    id: 'masc_trench',
    label: '카멜 모던 롱 트렌치',
    caption: '가르마 숏컷 · 댄디 롱 트렌치',
    category: WcStyleCategory.maleDandy,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.trenchCoat,
    baseFront: 'assets/avatars/wc/masc_trench_front.png',
    baseBack: 'assets/avatars/wc/masc_trench_back.png',
    topFront: 'assets/avatars/wc/masc_trench_front_top.png',
    topBack: 'assets/avatars/wc/masc_trench_back_top.png',
    bottomFront: 'assets/avatars/wc/masc_trench_front_bottom.png',
    bottomBack: 'assets/avatars/wc/masc_trench_back_bottom.png',
    hairFront: 'assets/avatars/wc/masc_trench_front_hair.png',
    hairBack: 'assets/avatars/wc/masc_trench_back_hair.png',
    defaultTopColor: 7,
    defaultBottomColor: 8,
    defaultHairColor: 1,
    fallbackHairId: 'leaf_short',
  );

  static const boyCargoMini = SignatureWatercolorLayerSet.slick(
    id: 'boy_cargo_mini',
    label: '블루종 카고 미니스커트',
    caption: '크롭 점퍼 · 카키 카고 미니',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.y2kCargo,
    defaultTopColor: 9,
    defaultBottomColor: 5,
    defaultHair: 'leaf_short',
  );

  static const boyDenimKnee = SignatureWatercolorLayerSet.slick(
    id: 'boy_denim_knee',
    label: '럭비티 데님 무릎 스커트',
    caption: '스트라이프 티 · 생지 데님 스커트',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.stripeTee,
    defaultTopColor: 0,
    defaultBottomColor: 8,
    defaultHair: 'short_straight',
  );

  static const boyPreppyMini = SignatureWatercolorLayerSet.slick(
    id: 'boy_preppy_mini',
    label: '프레피 넥타이 미니',
    caption: '오버 블레이저 · 체크 미니스커트',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.preppyVest,
    defaultTopColor: 8,
    defaultBottomColor: 9,
    defaultHair: 'short_straight',
  );

  static const boyHoodieMini = SignatureWatercolorLayerSet.slick(
    id: 'boy_hoodie_mini',
    label: '후디 데님 미니스커트',
    caption: '오버 집업 후디 · 연청 미니',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.hoodieWide,
    defaultTopColor: 9,
    defaultBottomColor: 4,
    defaultHair: 'hippie_perm',
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // 5. 하객룩 (결혼식 하객 스타일) — 고유 실루엣 9종
  // ═══════════════════════════════════════════════════════════════════════════
  static const gstTweed = SignatureWatercolorLayerSet(
    id: 'gst_tweed',
    label: '로즈 트위드 원피스',
    caption: '우아한 웨이브 · 진주 버튼',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.longCoat,
    baseFront: 'assets/avatars/wc/gst_tweed_front.png',
    baseBack: 'assets/avatars/wc/gst_tweed_back.png',
    topFront: 'assets/avatars/wc/gst_tweed_front_top.png',
    topBack: 'assets/avatars/wc/gst_tweed_back_top.png',
    bottomFront: 'assets/avatars/wc/gst_tweed_front_bottom.png',
    bottomBack: 'assets/avatars/wc/gst_tweed_back_bottom.png',
    hairFront: 'assets/avatars/wc/gst_tweed_front_hair.png',
    hairBack: 'assets/avatars/wc/gst_tweed_back_hair.png',
    defaultTopColor: 1,
    defaultBottomColor: 1,
    defaultHairColor: 1,
    fallbackHairId: 'long_scurl',
  );

  static const gstSatin = SignatureWatercolorLayerSet(
    id: 'gst_satin',
    label: '샴페인 새틴 드레스',
    caption: '로우 업번 · 카울넥 롱',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.slipCardigan,
    baseFront: 'assets/avatars/wc/gst_satin_front.png',
    baseBack: 'assets/avatars/wc/gst_satin_back.png',
    topFront: 'assets/avatars/wc/gst_satin_front_top.png',
    topBack: 'assets/avatars/wc/gst_satin_back_top.png',
    bottomFront: 'assets/avatars/wc/gst_satin_front_bottom.png',
    bottomBack: 'assets/avatars/wc/gst_satin_back_bottom.png',
    hairFront: 'assets/avatars/wc/gst_satin_front_hair.png',
    hairBack: 'assets/avatars/wc/gst_satin_back_hair.png',
    defaultTopColor: 6,
    defaultBottomColor: 6,
    defaultHairColor: 1,
    fallbackHairId: 'low_bun',
  );

  static const gstCape = SignatureWatercolorLayerSet(
    id: 'gst_cape',
    label: '케이프 쉬폰 롱',
    caption: '볼륨 단발 · 더스티 블루',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.campShirt,
    baseFront: 'assets/avatars/wc/gst_cape_front.png',
    baseBack: 'assets/avatars/wc/gst_cape_back.png',
    topFront: 'assets/avatars/wc/gst_cape_front_top.png',
    topBack: 'assets/avatars/wc/gst_cape_back_top.png',
    bottomFront: 'assets/avatars/wc/gst_cape_front_bottom.png',
    bottomBack: 'assets/avatars/wc/gst_cape_back_bottom.png',
    hairFront: 'assets/avatars/wc/gst_cape_front_hair.png',
    hairBack: 'assets/avatars/wc/gst_cape_back_hair.png',
    defaultTopColor: 0,
    defaultBottomColor: 4,
    defaultHairColor: 1,
    fallbackHairId: 'ccurl_bob',
  );

  static const gstNavy = SignatureWatercolorLayerSet(
    id: 'gst_navy',
    label: '네이비 플레어 드레스',
    caption: '리본 반묶음 · 스퀘어넥 미디',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.shortCoatMuffler,
    baseFront: 'assets/avatars/wc/gst_navy_front.png',
    baseBack: 'assets/avatars/wc/gst_navy_back.png',
    topFront: 'assets/avatars/wc/gst_navy_front_top.png',
    topBack: 'assets/avatars/wc/gst_navy_back_top.png',
    bottomFront: 'assets/avatars/wc/gst_navy_front_bottom.png',
    bottomBack: 'assets/avatars/wc/gst_navy_back_bottom.png',
    hairFront: 'assets/avatars/wc/gst_navy_front_hair.png',
    hairBack: 'assets/avatars/wc/gst_navy_back_hair.png',
    defaultTopColor: 8,
    defaultBottomColor: 8,
    defaultHairColor: 1,
    fallbackHairId: 'half_up',
  );

  static const gstLace = SignatureWatercolorLayerSet(
    id: 'gst_lace',
    label: '라일락 레이스 원피스',
    caption: '긴 웨이브 · 퍼프 시스루',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.paddingWide,
    baseFront: 'assets/avatars/wc/gst_lace_front.png',
    baseBack: 'assets/avatars/wc/gst_lace_back.png',
    topFront: 'assets/avatars/wc/gst_lace_front_top.png',
    topBack: 'assets/avatars/wc/gst_lace_back_top.png',
    bottomFront: 'assets/avatars/wc/gst_lace_front_bottom.png',
    bottomBack: 'assets/avatars/wc/gst_lace_back_bottom.png',
    hairFront: 'assets/avatars/wc/gst_lace_front_hair.png',
    hairBack: 'assets/avatars/wc/gst_lace_back_hair.png',
    defaultTopColor: 3,
    defaultBottomColor: 3,
    defaultHairColor: 2,
    fallbackHairId: 'long_scurl',
  );

  static const gstKneeFlare = SignatureWatercolorLayerSet.slick(
    id: 'gst_knee_flare',
    label: '아이보리 무릎 트위드',
    caption: '반팔 트위드 · 무릎 위 플레어',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    defaultTopColor: 0,
    defaultBottomColor: 0,
    defaultHair: 'half_up',
  );

  static const gstMiniPearl = SignatureWatercolorLayerSet.slick(
    id: 'gst_mini_pearl',
    label: '블랙 레이스카라 미니',
    caption: '진주 버튼 · 무릎 위 원피스',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    defaultTopColor: 9,
    defaultBottomColor: 9,
    defaultHair: 'long_straight',
  );

  static const gstKneeWrap = SignatureWatercolorLayerSet.slick(
    id: 'gst_knee_wrap',
    label: '라벤더 무릎 쉬폰 랩',
    caption: '플러터 소매 · 무릎 기장 랩',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.slipCardigan,
    defaultTopColor: 3,
    defaultBottomColor: 3,
    defaultHair: 'layered_ccurl',
  );

  static const gstTweedMini = SignatureWatercolorLayerSet.slick(
    id: 'gst_tweed_mini',
    label: '스카이 트위드 미니',
    caption: '진주 트위드 · A라인 미니셋업',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    defaultTopColor: 4,
    defaultBottomColor: 4,
    defaultHair: 'ccurl_bob',
  );

  // ── 6. 데이트룩 고유 나노바나나 실루엣 8종 ──
  static const dateOffshoulder = SignatureWatercolorLayerSet.slick(
    id: 'date_offshoulder',
    label: '오프숄더 니트 새틴',
    caption: '오프숄더 니트 · 새틴 미디',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.slipCardigan,
    defaultTopColor: 0,
    defaultBottomColor: 1,
    defaultHair: 'long_scurl',
  );

  static const dateChiffonMini = SignatureWatercolorLayerSet.slick(
    id: 'date_chiffon_mini',
    label: '쉬폰 플라워 미니',
    caption: '파스텔 쉬폰 · A라인 미니',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    defaultTopColor: 1,
    defaultBottomColor: 1,
    defaultHair: 'half_up',
  );

  static const dateTweedPleats = SignatureWatercolorLayerSet.slick(
    id: 'date_tweed_pleats',
    label: '크림 트위드 플리츠',
    caption: '크롭 트위드 · 미니 플리츠',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    defaultTopColor: 0,
    defaultBottomColor: 7,
    defaultHair: 'layered_ccurl',
  );

  static const datePuffFlare = SignatureWatercolorLayerSet.slick(
    id: 'date_puff_flare',
    label: '퍼프 스퀘어 플레어',
    caption: '퍼프 소매 · 스퀘어넥 플레어',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    defaultTopColor: 3,
    defaultBottomColor: 3,
    defaultHair: 'long_straight',
  );

  static const dateBoleroSlip = SignatureWatercolorLayerSet.slick(
    id: 'date_bolero_slip',
    label: '볼레로 실크 슬립',
    caption: '크롭 볼레로 · 새틴 슬립',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.slipCardigan,
    defaultTopColor: 0,
    defaultBottomColor: 2,
    defaultHair: 'long_scurl',
  );

  static const dateTrenchMini = SignatureWatercolorLayerSet.slick(
    id: 'date_trench_mini',
    label: '크롭 트렌치 미니',
    caption: '숏 트렌치 · 플리츠 미니스커트',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.trenchCoat,
    defaultTopColor: 7,
    defaultBottomColor: 8,
    defaultHair: 'ccurl_bob',
  );

  static const dateBurgundyTweed = SignatureWatercolorLayerSet.slick(
    id: 'date_burgundy_tweed',
    label: '버건디 트위드 미니',
    caption: '로즈 트위드 · 진주 미니',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    defaultTopColor: 2,
    defaultBottomColor: 2,
    defaultHair: 'half_up',
  );

  static const dateBlueLace = SignatureWatercolorLayerSet.slick(
    id: 'date_blue_lace',
    label: '스카이 레이스 랩',
    caption: '파스텔 블루 · 레이스 랩미디',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    defaultTopColor: 4,
    defaultBottomColor: 4,
    defaultHair: 'layered_ccurl',
  );

  static const List<SignatureWatercolorLayerSet> all = [
    // 페미닌 9
    rose, lavender, knit, ballet, femFloral,
    femMiniTweed, femKneePleats, femRibbonMini, femShirtDress,
    // 출근룩 9
    blazer, offTrench, offTweed, offSilk, offVest,
    offKneePencil, offMiniSet, offCardiganKnee, offShirtWrap,
    // 애슬레저 9
    athZipup, athTennis, athPilates, athHoodie, athJogger,
    athTennisPink, athGolfMini, athBalletMini, athSweatMini,
    // 보이쉬 7 (여성 전용 보이쉬 실루엣)
    boyVarsity, boyCargo, denim,
    boyCargoMini, boyDenimKnee, boyPreppyMini, boyHoodieMini,
    // 하객룩 9
    gstTweed, gstSatin, gstCape, gstNavy, gstLace,
    gstKneeFlare, gstMiniPearl, gstKneeWrap, gstTweedMini,
    // 데이트룩 8 (신규 나노바나나 데이트 실루엣)
    dateOffshoulder, dateChiffonMini, dateTweedPleats, datePuffFlare,
    dateBoleroSlip, dateTrenchMini, dateBurgundyTweed, dateBlueLace,
    // 남성 4대 카테고리 (비즈니스 캐쥬얼 · 캐쥬얼 · 스포티 · 댄디)
    mascShirt, mascCargo, mascVarsity, mascTrench,
  ];

  static SignatureWatercolorLayerSet? byId(String? id) {
    if (id == null) return null;
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  static List<SignatureWatercolorLayerSet> forCategory(WcStyleCategory c) =>
      all.where((s) => s.category == c).toList(growable: false);

  static SignatureWatercolorLayerSet of(Avatar avatar) {
    if (avatar.wcStyleId != null) {
      final preset = WcStylePreset.byId(avatar.wcStyleId);
      if (preset != null) return preset.layerSet;
      final direct = byId(avatar.wcStyleId);
      if (direct != null) return direct;
    }
    for (final s in all) {
      if (s.outfitKey == avatar.outfit) return s;
    }
    if (avatar.silhouette == AvatarSilhouette.masculine) return mascShirt;
    if (avatar.preset == AvatarPreset.lavenderMist) return lavender;
    return rose;
  }
}

/// 5개 스타일 카테고리 × 각 10종 = 총 50종 큐레이션 수채화 스타일!
/// 카테고리마다 9종은 100% 무손실 나노바나나 원화 실루엣, 1종은 검증된 시그니처 컬러 에디션으로 구성됩니다.
class WcStylePreset {
  const WcStylePreset({
    required this.id,
    required this._label,
    required this._caption,
    required this.category,
    required this.layerSet,
    required this.topColor,
    required this.bottomColor,
    required this.hairColor,
    this.pairedHairId,
  });

  final String id;
  final String _label;
  String get label => trData(_label);
  final String _caption;
  String get caption => trData(_caption);
  final WcStyleCategory category;
  final SignatureWatercolorLayerSet layerSet;
  final int topColor;
  final int bottomColor;
  final int hairColor;
  final String? pairedHairId;

  Avatar toPreviewAvatar({String? overrideHairId}) => Avatar(
    style: AvatarStyle.watercolor,
    preset: layerSet == SignatureWatercolorLayerSet.lavender
        ? AvatarPreset.lavenderMist
        : AvatarPreset.roseBlossom,
    silhouette: layerSet.silhouette,
    outfit: layerSet.outfitKey,
    topColor: topColor,
    bottomColor: bottomColor,
    hairColor: hairColor,
    wcStyleId: id,
    wcHairId: overrideHairId ?? pairedHairId ?? layerSet.defaultHairId,
  );

  static const List<WcStylePreset> all = [
    // ── 1. 페미닌 (10종 = 9 고유 실루엣 + 1 시그니처 컬러) ──
    WcStylePreset(
      id: 'fem_rose_orig',
      label: '로즈 퍼프 원피스',
      caption: '오리지널 로즈 · 긴 웨이브',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.rose,
      topColor: 2,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_mini_tweed',
      label: '핑크 트위드 미니',
      caption: '크롭 재킷 · A라인 미니스커트',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femMiniTweed,
      topColor: 1,
      bottomColor: 1,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_ribbon_mini',
      label: '리본 블라우스 미니',
      caption: '퍼프 블라우스 · 로즈 미니스커트',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femRibbonMini,
      topColor: 0,
      bottomColor: 2,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_knee_pleats',
      label: '버터 니트 무릎 플리츠',
      caption: '크롭 가디건 · 무릎 기장 플리츠',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femKneePleats,
      topColor: 6,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_shirt_dress',
      label: '스카이 셔츠 미니원피스',
      caption: '벨티드 셔츠 · 무릎 위 원피스',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femShirtDress,
      topColor: 4,
      bottomColor: 4,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_lav_orig',
      label: '라벤더 레이스 투피스',
      caption: '크림 블라우스 · 라벤더 플리츠',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.lavender,
      topColor: 0,
      bottomColor: 3,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'fem_knit_orig',
      label: '크림 가디건 니트',
      caption: 'C컬 단발 · 로즈 플리츠',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.knit,
      topColor: 0,
      bottomColor: 2,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'fem_ballet_orig',
      label: '발레코어 티어드',
      caption: '올림 번 · 로즈 리본 롱',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.ballet,
      topColor: 1,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_floral_orig',
      label: '피치 플로럴 랩',
      caption: '잔꽃 쉬폰 · 리본 랩원피스',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femFloral,
      topColor: 1,
      bottomColor: 1,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'fem_rose_sky',
      label: '스카이 퍼프 원피스',
      caption: '파스텔 블루 · 흑발 웨이브',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.rose,
      topColor: 4,
      bottomColor: 0,
      hairColor: 0,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'fem_mini_tweed_ivory',
      label: '아이보리 트위드 미니',
      caption: '크림 트위드 · 반묶음 웨이브',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femMiniTweed,
      topColor: 0,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'fem_ribbon_mini_lav',
      label: '라벤더 리본 미니',
      caption: '실크 블라우스 · 라일락 미니',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femRibbonMini,
      topColor: 0,
      bottomColor: 3,
      hairColor: 2,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'fem_knee_pleats_rose',
      label: '로즈 니트 무릎 플리츠',
      caption: '모브 가디건 · 아이보리 플리츠',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femKneePleats,
      topColor: 2,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'fem_shirt_dress_blush',
      label: '블러쉬 셔츠 미니원피스',
      caption: '핑크 벨티드 셔츠 · 생머리',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femShirtDress,
      topColor: 1,
      bottomColor: 1,
      hairColor: 0,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'fem_lav_sage',
      label: '세이지 레이스 투피스',
      caption: '아이보리 레이스 · 민트 플리츠',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.lavender,
      topColor: 0,
      bottomColor: 5,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'fem_knit_sky',
      label: '스카이 가디건 플리츠',
      caption: '파스텔 블루 니트 · 크림 스커트',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.knit,
      topColor: 4,
      bottomColor: 0,
      hairColor: 2,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'fem_ballet_lav',
      label: '라벤더 발레코어 롱',
      caption: '라일락 리본 · 로우번 티어드',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.ballet,
      topColor: 3,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'fem_floral_sky',
      label: '블루 플로럴 랩원피스',
      caption: '스카이 쉬폰 · 히피 웨이브',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femFloral,
      topColor: 4,
      bottomColor: 4,
      hairColor: 2,
      pairedHairId: 'hippie_perm',
    ),
    WcStylePreset(
      id: 'fem_rose_butter',
      label: '버터 퍼프 원피스',
      caption: '샴페인 옐로우 · 긴 생머리',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.rose,
      topColor: 6,
      bottomColor: 6,
      hairColor: 1,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'fem_mini_tweed_navy',
      label: '네이비 트위드 미니',
      caption: '클래식 네이비 · 칼단발 시크',
      category: WcStyleCategory.feminine,
      layerSet: SignatureWatercolorLayerSet.femMiniTweed,
      topColor: 8,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),

    // ── 2. 출근룩 (10종 = 9 고유 실루엣 + 1 시그니처 컬러) ──
    WcStylePreset(
      id: 'off_blazer_orig',
      label: '카멜 시크 블레이저',
      caption: '포니테일 · 아이보리 슬랙스',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.blazer,
      topColor: 7,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_knee_pencil',
      label: '네이비 무릎 펜슬',
      caption: '크림 실크 · 무릎 H라인 스커트',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offKneePencil,
      topColor: 0,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_mini_set',
      label: '베이지 자켓 미니셋업',
      caption: '크롭 블레이저 · 미니스커트',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offMiniSet,
      topColor: 7,
      bottomColor: 7,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_cardigan_knee',
      label: '가디건 무릎 플레어',
      caption: '네이비 니트 · 크림 무릎 스커트',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offCardiganKnee,
      topColor: 8,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_shirt_wrap',
      label: '스트라이프 셔츠 무릎 랩',
      caption: '오피스 셔츠 · 카멜 랩 스커트',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offShirtWrap,
      topColor: 4,
      bottomColor: 7,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_trench_orig',
      label: '베이지 트렌치 출근룩',
      caption: '단발 · 차콜 슬랙스',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offTrench,
      topColor: 7,
      bottomColor: 9,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_tweed_orig',
      label: '크림 트위드 H라인',
      caption: '반묶음 · 모브 펜슬 스커트',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offTweed,
      topColor: 0,
      bottomColor: 2,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_silk_orig',
      label: '스카이 타이 블라우스',
      caption: '실크 리본 · 크림 와이드팬츠',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offSilk,
      topColor: 4,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_vest_orig',
      label: '오트밀 니트 베스트',
      caption: '로우 포니테일 · 네이비 팬츠',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offVest,
      topColor: 7,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_blazer_navy',
      label: '네이비 테일러드 수트',
      caption: '다크 네이비 · 모던 오피스',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.blazer,
      topColor: 8,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'off_knee_pencil_charcoal',
      label: '차콜 무릎 펜슬 스커트',
      caption: '아이보리 실크 · 차콜 H라인',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offKneePencil,
      topColor: 0,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'off_mini_set_navy',
      label: '네이비 자켓 미니셋업',
      caption: '네이비 블레이저 · 미니스커트',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offMiniSet,
      topColor: 8,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'off_cardigan_knee_camel',
      label: '카멜 가디건 무릎 플레어',
      caption: '카멜 니트 · 차콜 무릎 스커트',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offCardiganKnee,
      topColor: 7,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'off_shirt_wrap_ivory',
      label: '아이보리 셔츠 네이비 랩',
      caption: '화이트 셔츠 · 네이비 랩스커트',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offShirtWrap,
      topColor: 0,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'off_trench_charcoal',
      label: '차콜 트렌치 출근룩',
      caption: '다크 트렌치 · 아이보리 슬랙스',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offTrench,
      topColor: 9,
      bottomColor: 0,
      hairColor: 0,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'off_tweed_sky',
      label: '스카이 트위드 H라인',
      caption: '파스텔 트위드 · 네이비 스커트',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offTweed,
      topColor: 4,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'off_silk_blush',
      label: '블러쉬 실크 타이 룩',
      caption: '로즈 실크 · 차콜 와이드팬츠',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offSilk,
      topColor: 1,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'off_vest_charcoal',
      label: '차콜 니트 베스트 오피스',
      caption: '차콜 베스트 · 아이보리 팬츠',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offVest,
      topColor: 9,
      bottomColor: 0,
      hairColor: 0,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'off_blazer_ivory',
      label: '아이보리 시크 블레이저',
      caption: '올화이트 수트 · 커리어 우먼',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.blazer,
      topColor: 0,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'off_mini_set_charcoal',
      label: '차콜 자켓 미니셋업',
      caption: '다크 크롭 자켓 · 체크 미니',
      category: WcStyleCategory.office,
      layerSet: SignatureWatercolorLayerSet.offMiniSet,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),

    // ── 3. 애슬레저 (10종 = 9 고유 실루엣 + 1 시그니처 컬러) ──
    WcStylePreset(
      id: 'ath_tennis_pink',
      label: '블러쉬 테니스 스커트',
      caption: '화이트 집업 · 핑크 테니스 미니',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athTennisPink,
      topColor: 0,
      bottomColor: 1,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_golf_mini',
      label: '민트 골프 미니스커트',
      caption: '카라 반팔 니트 · 화이트 미니',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athGolfMini,
      topColor: 5,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_ballet_mini',
      label: '스카이 발레 랩 미니',
      caption: '볼레로 · 쉬폰 랩 · 레그워머',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athBalletMini,
      topColor: 4,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_sweat_mini',
      label: '맨투맨 테니스 스커트',
      caption: '크림 스웻셔츠 · 네이비 플리츠',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athSweatMini,
      topColor: 0,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_tennis_orig',
      label: '버터 테니스 스커트',
      caption: '헤어밴드 · 화이트 플리츠',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athTennis,
      topColor: 6,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_zipup_orig',
      label: '세이지 집업 레깅스',
      caption: '크롭 집업 · 차콜 레깅스',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athZipup,
      topColor: 5,
      bottomColor: 9,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_pilates_orig',
      label: '로즈 필라테스 랩',
      caption: '올림 번 · 모카 플레어팬츠',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athPilates,
      topColor: 2,
      bottomColor: 7,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_hoodie_orig',
      label: '라벤더 후디 바이커',
      caption: '오버 후디 · 바이커 쇼츠',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athHoodie,
      topColor: 3,
      bottomColor: 9,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'ath_jogger_orig',
      label: '스카이 윈드브레이커',
      caption: '크롭 바람막이 · 크림 조거',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athJogger,
      topColor: 4,
      bottomColor: 0,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'ath_zipup_lav',
      label: '라벤더 집업 레깅스',
      caption: '파스텔 라벤더 · 블랙 레깅스',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athZipup,
      topColor: 3,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'ath_tennis_sky',
      label: '스카이 테니스 스커트',
      caption: '크림 집업 · 스카이 플리츠',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athTennisPink,
      topColor: 0,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'ath_golf_navy',
      label: '네이비 골프 미니스커트',
      caption: '네이비 카라 니트 · 화이트 미니',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athGolfMini,
      topColor: 8,
      bottomColor: 0,
      hairColor: 0,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'ath_ballet_blush',
      label: '블러쉬 발레 랩 미니',
      caption: '핑크 볼레로 · 쉬폰 랩 스커트',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athBalletMini,
      topColor: 1,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'ath_sweat_sage',
      label: '세이지 맨투맨 플리츠',
      caption: '민트 스웻셔츠 · 화이트 미니',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athSweatMini,
      topColor: 5,
      bottomColor: 0,
      hairColor: 2,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'ath_tennis_lav',
      label: '라벤더 테니스 셋업',
      caption: '라일락 니트 · 아이보리 플리츠',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athTennis,
      topColor: 3,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'ath_zipup_ivory',
      label: '아이보리 집업 네이비',
      caption: '화이트 크롭 집업 · 네이비 레깅스',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athZipup,
      topColor: 0,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'ath_pilates_sage',
      label: '세이지 필라테스 랩',
      caption: '민트 랩탑 · 차콜 플레어팬츠',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athPilates,
      topColor: 5,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'ath_hoodie_blush',
      label: '블러쉬 후디 바이커',
      caption: '핑크 오버후디 · 차콜 바이커',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athHoodie,
      topColor: 1,
      bottomColor: 9,
      hairColor: 2,
      pairedHairId: 'hippie_perm',
    ),
    WcStylePreset(
      id: 'ath_jogger_butter',
      label: '버터 윈드브레이커 조거',
      caption: '크림 바람막이 · 차콜 조거',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athJogger,
      topColor: 6,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'ath_golf_butter',
      label: '버터 골프 클래식 미니',
      caption: '옐로우 카라 니트 · 네이비 미니',
      category: WcStyleCategory.athleisure,
      layerSet: SignatureWatercolorLayerSet.athGolfMini,
      topColor: 6,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'high_ponytail',
    ),

    // ── 4. 보이쉬 (10종 = 9 고유 실루엣 + 1 시그니처 컬러) ──
    WcStylePreset(
      id: 'boy_preppy_mini',
      label: '프레피 넥타이 미니',
      caption: '오버 블레이저 · 체크 미니스커트',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyPreppyMini,
      topColor: 8,
      bottomColor: 9,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_cargo_mini',
      label: '블루종 카고 미니',
      caption: '크롭 점퍼 · 카키 카고 미니',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyCargoMini,
      topColor: 9,
      bottomColor: 5,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_denim_knee',
      label: '럭비티 데님 무릎 스커트',
      caption: '스트라이프 티 · 생지 데님',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyDenimKnee,
      topColor: 0,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_hoodie_mini',
      label: '후디 데님 미니스커트',
      caption: '오버 집업 후디 · 연청 미니',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyHoodieMini,
      topColor: 9,
      bottomColor: 4,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_varsity_orig',
      label: '그린 바시티 데님',
      caption: '숏 울프컷 · 스타디움 점퍼',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyVarsity,
      topColor: 5,
      bottomColor: 4,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'boy_cargo_orig',
      label: '스트라이프 카고룩',
      caption: '오버 셔츠 · 카키 카고팬츠',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyCargo,
      topColor: 0,
      bottomColor: 5,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_denim_orig',
      label: '빈티지 청재킷 미니',
      caption: '크롭 데님 · 네이비 미니스커트',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.denim,
      topColor: 4,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_varsity_navy',
      label: '네이비 바시티 데님',
      caption: '네이비 스타디움 · 와이드 데님',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyVarsity,
      topColor: 8,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'leaf_short',
    ),
    WcStylePreset(
      id: 'boy_cargo_sky',
      label: '스카이 셔츠 카고룩',
      caption: '오버 스카이 셔츠 · 차콜 카고',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyCargo,
      topColor: 4,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'boy_denim_charcoal',
      label: '흑청 데님 미니스커트',
      caption: '차콜 데님 · 시크 스트릿',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.denim,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'boy_preppy_camel',
      label: '카멜 프레피 넥타이',
      caption: '베이지 블레이저 · 브라운 미니',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyPreppyMini,
      topColor: 7,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'leaf_short',
    ),
    WcStylePreset(
      id: 'boy_cargo_charcoal',
      label: '차콜 블루종 카고 미니',
      caption: '올블랙 점퍼 · 차콜 카고미니',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyCargoMini,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'boy_denim_sage',
      label: '세이지 럭비 데님스커트',
      caption: '민트 럭비티 · 미드블루 데님',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyDenimKnee,
      topColor: 5,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'boy_hoodie_navy',
      label: '네이비 후디 데님 미니',
      caption: '네이비 집업 후디 · 크림 미니',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyHoodieMini,
      topColor: 8,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'leaf_short',
    ),
    WcStylePreset(
      id: 'boy_varsity_charcoal',
      label: '차콜 바시티 와이드진',
      caption: '블랙 스타디움 · 다크 데님',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyVarsity,
      topColor: 9,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'leaf_short',
    ),
    WcStylePreset(
      id: 'boy_cargo_camel',
      label: '베이지 셔츠 카고팬츠',
      caption: '오버 카멜 셔츠 · 아이보리 카고',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyCargo,
      topColor: 7,
      bottomColor: 0,
      hairColor: 2,
      pairedHairId: 'hippie_perm',
    ),
    WcStylePreset(
      id: 'boy_denim_ivory',
      label: '화이트 청재킷 미니',
      caption: '아이보리 데님 · 연청 스커트',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.denim,
      topColor: 0,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'boy_preppy_sage',
      label: '세이지 프레피 미니',
      caption: '그린 블레이저 · 네이비 미니',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyPreppyMini,
      topColor: 5,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'boy_hoodie_butter',
      label: '버터 후디 스트릿 미니',
      caption: '크림 후디 · 생지 데님 미니',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyHoodieMini,
      topColor: 6,
      bottomColor: 8,
      hairColor: 2,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'boy_cargo_navy',
      label: '네이비 블루종 카고룩',
      caption: '네이비 점퍼 · 베이지 카고미니',
      category: WcStyleCategory.boyish,
      layerSet: SignatureWatercolorLayerSet.boyCargoMini,
      topColor: 8,
      bottomColor: 7,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),

    // ── 5. 하객룩 (10종 = 9 고유 실루엣 + 1 시그니처 컬러) ──
    WcStylePreset(
      id: 'gst_knee_flare',
      label: '아이보리 무릎 트위드',
      caption: '반팔 트위드 · 무릎 위 플레어',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstKneeFlare,
      topColor: 0,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_mini_pearl',
      label: '블랙 레이스카라 미니',
      caption: '진주 버튼 · 무릎 위 원피스',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstMiniPearl,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
    ),
    WcStylePreset(
      id: 'gst_knee_wrap',
      label: '라벤더 무릎 쉬폰 랩',
      caption: '플러터 소매 · 무릎 기장 랩',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstKneeWrap,
      topColor: 3,
      bottomColor: 3,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_tweed_mini',
      label: '스카이 트위드 미니',
      caption: '진주 트위드 · A라인 미니셋업',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstTweedMini,
      topColor: 4,
      bottomColor: 4,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_tweed_orig',
      label: '로즈 트위드 원피스',
      caption: '우아한 웨이브 · 진주 버튼',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstTweed,
      topColor: 1,
      bottomColor: 1,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_satin_orig',
      label: '샴페인 새틴 드레스',
      caption: '로우 업번 · 카울넥 실크',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstSatin,
      topColor: 6,
      bottomColor: 6,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_cape_orig',
      label: '더스티블루 케이프 롱',
      caption: '볼륨 단발 · 쉬폰 케이프',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstCape,
      topColor: 0,
      bottomColor: 4,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_navy_orig',
      label: '네이비 플레어 드레스',
      caption: '리본 반묶음 · 스퀘어넥 미디',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstNavy,
      topColor: 8,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_lace_orig',
      label: '라일락 레이스 원피스',
      caption: '시스루 퍼프 · 리본 미디',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstLace,
      topColor: 3,
      bottomColor: 3,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'gst_tweed_lav',
      label: '라벤더 트위드 드레스',
      caption: '라일락 트위드 · 흑발 웨이브',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstTweed,
      topColor: 3,
      bottomColor: 3,
      hairColor: 0,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'gst_knee_flare_blush',
      label: '블러쉬 무릎 트위드',
      caption: '파스텔 핑크 트위드 · 플레어',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstKneeFlare,
      topColor: 1,
      bottomColor: 1,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'gst_mini_pearl_navy',
      label: '네이비 레이스카라 미니',
      caption: '네이비 진주 버튼 · 단정 미니',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstMiniPearl,
      topColor: 8,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'gst_knee_wrap_blush',
      label: '로즈 무릎 쉬폰 랩',
      caption: '더스티 로즈 · 우아한 쉬폰 랩',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstKneeWrap,
      topColor: 2,
      bottomColor: 2,
      hairColor: 1,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'gst_tweed_mini_ivory',
      label: '크림 진주 트위드 미니',
      caption: '아이보리 트위드 · 하객 셋업',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstTweedMini,
      topColor: 0,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'gst_tweed_navy',
      label: '네이비 트위드 원피스',
      caption: '클래식 네이비 · 진주 포인트',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstTweed,
      topColor: 8,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'gst_satin_blush',
      label: '로즈 새틴 드레스',
      caption: '블러쉬 실크 · 우아한 드레이프',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstSatin,
      topColor: 1,
      bottomColor: 1,
      hairColor: 1,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'gst_cape_lav',
      label: '라벤더 케이프 롱',
      caption: '파스텔 라일락 · 쉬폰 케이프',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstCape,
      topColor: 0,
      bottomColor: 3,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'gst_navy_charcoal',
      label: '차콜 스퀘어넥 드레스',
      caption: '모던 차콜 · 슬림 플레어 미디',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstNavy,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'gst_lace_sky',
      label: '스카이 레이스 원피스',
      caption: '파스텔 블루 · 시스루 퍼프',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstLace,
      topColor: 4,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'gst_knee_flare_sage',
      label: '세이지 무릎 트위드',
      caption: '민트 반팔 트위드 · 산뜻 하객',
      category: WcStyleCategory.guest,
      layerSet: SignatureWatercolorLayerSet.gstKneeFlare,
      topColor: 5,
      bottomColor: 5,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),

    // ── 6. 데이트룩 (20종 = 8 신규 나노바나나 실루엣 + 12 로맨틱 컬러 에디션) ──
    WcStylePreset(
      id: 'date_offshoulder_orig',
      label: '오프숄더 니트 새틴',
      caption: '아이보리 니트 · 블러쉬 새틴',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateOffshoulder,
      topColor: 0,
      bottomColor: 1,
      hairColor: 1,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'date_chiffon_mini_orig',
      label: '블러쉬 쉬폰 플라워 미니',
      caption: '파스텔 핑크 쉬폰 · 반묶음',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateChiffonMini,
      topColor: 1,
      bottomColor: 1,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'date_tweed_pleats_orig',
      label: '크림 트위드 미니 플리츠',
      caption: '크롭 트위드 · 카멜 플리츠',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateTweedPleats,
      topColor: 0,
      bottomColor: 7,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'date_puff_flare_orig',
      label: '라벤더 퍼프 스퀘어넥',
      caption: '라일락 퍼프 · 청순 플레어',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.datePuffFlare,
      topColor: 3,
      bottomColor: 3,
      hairColor: 1,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'date_bolero_slip_orig',
      label: '볼레로 로즈 실크 슬립',
      caption: '크림 볼레로 · 로즈 새틴 슬립',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateBoleroSlip,
      topColor: 0,
      bottomColor: 2,
      hairColor: 1,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'date_trench_mini_orig',
      label: '카멜 크롭 트렌치 미니',
      caption: '숏 트렌치 · 네이비 플리츠',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateTrenchMini,
      topColor: 7,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'date_burgundy_tweed_orig',
      label: '버건디 진주 트위드 미니',
      caption: '로즈 버건디 · 리본 반묶음',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateBurgundyTweed,
      topColor: 2,
      bottomColor: 2,
      hairColor: 0,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'date_blue_lace_orig',
      label: '스카이 레이스 랩미디',
      caption: '파스텔 블루 레이스 · 랩원피스',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateBlueLace,
      topColor: 4,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'date_offshoulder_lav',
      label: '라벤더 오프숄더 새틴',
      caption: '크림 오프숄더 · 라일락 새틴',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateOffshoulder,
      topColor: 0,
      bottomColor: 3,
      hairColor: 2,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'date_chiffon_sky',
      label: '스카이 쉬폰 플라워 미니',
      caption: '하늘빛 쉬폰 · 러블리 히피펌',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateChiffonMini,
      topColor: 4,
      bottomColor: 4,
      hairColor: 2,
      pairedHairId: 'hippie_perm',
    ),
    WcStylePreset(
      id: 'date_tweed_pleats_blush',
      label: '블러쉬 트위드 플리츠',
      caption: '핑크 트위드 · 아이보리 플리츠',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateTweedPleats,
      topColor: 1,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'date_puff_flare_rose',
      label: '로즈 퍼프 스퀘어넥',
      caption: '로즈 핑크 · 흑발 S컬 웨이브',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.datePuffFlare,
      topColor: 2,
      bottomColor: 2,
      hairColor: 0,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'date_bolero_champagne',
      label: '샴페인 볼레로 슬립',
      caption: '아이보리 볼레로 · 샴페인 슬립',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateBoleroSlip,
      topColor: 0,
      bottomColor: 6,
      hairColor: 1,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'date_trench_mini_ivory',
      label: '아이보리 크롭 트렌치',
      caption: '크림 숏트렌치 · 카멜 플리츠',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateTrenchMini,
      topColor: 0,
      bottomColor: 7,
      hairColor: 1,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'date_burgundy_navy',
      label: '미드나잇 트위드 미니',
      caption: '다크 네이비 트위드 · 디너 룩',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateBurgundyTweed,
      topColor: 8,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'date_blue_lace_ivory',
      label: '아이보리 레이스 랩미디',
      caption: '화이트 레이스 · 청순 데이트',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateBlueLace,
      topColor: 0,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'date_offshoulder_charcoal',
      label: '차콜 오프숄더 디너룩',
      caption: '시크 차콜 니트 · 샴페인 새틴',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateOffshoulder,
      topColor: 9,
      bottomColor: 6,
      hairColor: 0,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'date_chiffon_butter',
      label: '버터 쉬폰 피크닉 미니',
      caption: '파스텔 옐로우 · 상큼 포니테일',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateChiffonMini,
      topColor: 6,
      bottomColor: 6,
      hairColor: 2,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'date_bolero_lav',
      label: '라벤더 볼레로 슬립',
      caption: '라일락 볼레로 · 아이보리 슬립',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.dateBoleroSlip,
      topColor: 3,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'date_puff_flare_sage',
      label: '세이지 퍼프 가든 원피스',
      caption: '민트 퍼프 플레어 · C컬 단발',
      category: WcStyleCategory.date,
      layerSet: SignatureWatercolorLayerSet.datePuffFlare,
      topColor: 5,
      bottomColor: 5,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),

    // ── 6. 남성 · 비즈니스 캐쥬얼 (3종) ──
    WcStylePreset(
      id: 'male_biz_sky',
      label: '스카이 셔츠 슬랙스',
      caption: '옥스포드 셔츠 · 차콜 슬랙스',
      category: WcStyleCategory.maleBizCasual,
      layerSet: SignatureWatercolorLayerSet.mascShirt,
      topColor: 4,
      bottomColor: 9,
      hairColor: 0,
    ),
    WcStylePreset(
      id: 'male_biz_ivory',
      label: '아이보리 셔츠 네이비',
      caption: '화이트 셔츠 · 네이비 슬랙스',
      category: WcStyleCategory.maleBizCasual,
      layerSet: SignatureWatercolorLayerSet.mascShirt,
      topColor: 0,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'male_biz_charcoal',
      label: '모던 차콜 셋업',
      caption: '다크 차콜 셔츠 · 블랙 슬랙스',
      category: WcStyleCategory.maleBizCasual,
      layerSet: SignatureWatercolorLayerSet.mascShirt,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
    ),

    // ── 7. 남성 · 캐쥬얼 (3종) ──
    WcStylePreset(
      id: 'male_cas_cargo',
      label: '올리브 가디건 치노',
      caption: '올리브 니트 가디건 · 베이지 치노',
      category: WcStyleCategory.maleCasual,
      layerSet: SignatureWatercolorLayerSet.mascCargo,
      topColor: 5,
      bottomColor: 7,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'male_cas_sky',
      label: '스카이 가디건 네이비',
      caption: '파스텔 블루 가디건 · 네이비 치노',
      category: WcStyleCategory.maleCasual,
      layerSet: SignatureWatercolorLayerSet.mascCargo,
      topColor: 4,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'male_cas_camel',
      label: '카멜 가디건 차콜',
      caption: '카멜 니트 가디건 · 차콜 팬츠',
      category: WcStyleCategory.maleCasual,
      layerSet: SignatureWatercolorLayerSet.mascCargo,
      topColor: 7,
      bottomColor: 9,
      hairColor: 0,
    ),

    // ── 8. 남성 · 스포티 (3종) ──
    WcStylePreset(
      id: 'male_spt_navy',
      label: '네이비 트랙 조거룩',
      caption: '슬레이트 트랙 집업 · 차콜 조거',
      category: WcStyleCategory.maleSporty,
      layerSet: SignatureWatercolorLayerSet.mascVarsity,
      topColor: 8,
      bottomColor: 9,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'male_spt_green',
      label: '포레스트 트랙 조거',
      caption: '세이지 그린 집업 · 네이비 조거',
      category: WcStyleCategory.maleSporty,
      layerSet: SignatureWatercolorLayerSet.mascVarsity,
      topColor: 5,
      bottomColor: 8,
      hairColor: 0,
    ),
    WcStylePreset(
      id: 'male_spt_charcoal',
      label: '차콜 모노 스포티',
      caption: '차콜 집업 · 올블랙 조거',
      category: WcStyleCategory.maleSporty,
      layerSet: SignatureWatercolorLayerSet.mascVarsity,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
    ),

    // ── 9. 남성 · 댄디 (3종) ──
    WcStylePreset(
      id: 'male_dan_camel',
      label: '카멜 모던 롱 트렌치',
      caption: '클래식 카멜 · 데님 트렌치',
      category: WcStyleCategory.maleDandy,
      layerSet: SignatureWatercolorLayerSet.mascTrench,
      topColor: 7,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'male_dan_navy',
      label: '미드나잇 네이비 트렌치',
      caption: '네이비 코트 · 블랙 슬림진',
      category: WcStyleCategory.maleDandy,
      layerSet: SignatureWatercolorLayerSet.mascTrench,
      topColor: 8,
      bottomColor: 9,
      hairColor: 0,
    ),
    WcStylePreset(
      id: 'male_dan_charcoal',
      label: '차콜 시크 트렌치',
      caption: '모던 차콜 코트 · 다크 슬랙스',
      category: WcStyleCategory.maleDandy,
      layerSet: SignatureWatercolorLayerSet.mascTrench,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
    ),
  ];

  static List<WcStylePreset> forCategory(WcStyleCategory category) =>
      all.where((p) => p.category == category).toList(growable: false);

  static WcStylePreset? byId(String? id) {
    if (id == null) return null;
    for (final p in all) {
      if (p.id == id) return p;
    }
    return null;
  }

  static WcStylePreset of(Avatar avatar) {
    final exact = byId(avatar.wcStyleId);
    if (exact != null) return exact;
    final set = SignatureWatercolorLayerSet.of(avatar);
    for (final p in all) {
      if (p.layerSet.id == set.id) return p;
    }
    return all.first;
  }
}

/// 나노바나나로 제작한 20~30대 인기 헤어스타일 10종 (50종 스타일 × 10종+ 헤어 = 500+ 조합!).
class WcHairstyle {
  const WcHairstyle({required this.id, required this._label, required this._caption});

  final String id;
  final String _label;
  String get label => trData(_label);
  final String _caption;
  String get caption => trData(_caption);

  /// 기본 체스트넛 브라운 원화 인덱스 (`avatarHairColors[1]`).
  static const int defaultColorIndex = 1;

  String get frontOver => 'assets/avatars/hairs/${id}_front_over.png';
  String get frontOverMask => 'assets/avatars/hairs/${id}_front_over_mask.png';
  String get frontBehind => 'assets/avatars/hairs/${id}_front_behind.png';
  String get frontBehindMask => 'assets/avatars/hairs/${id}_front_behind_mask.png';
  String get back => 'assets/avatars/hairs/${id}_back.png';
  String get backMask => 'assets/avatars/hairs/${id}_back_mask.png';

  static const longStraight = WcHairstyle(id: 'long_straight', label: '긴 생머리', caption: '청순 실키 롱');
  static const longScurl = WcHairstyle(id: 'long_scurl', label: '긴 S컬', caption: '여신 볼륨 웨이브');
  static const layeredCcurl = WcHairstyle(
    id: 'layered_ccurl',
    label: '레이어드 C컬',
    caption: '쇄골 중단발 C컬',
  );
  static const shortStraight = WcHairstyle(
    id: 'short_straight',
    label: '태슬컷',
    caption: '짧은 생머리 칼단발',
  );
  static const ccurlBob = WcHairstyle(id: 'ccurl_bob', label: 'C컬 단발', caption: '사랑스러운 볼륨 보브');
  static const hippiePerm = WcHairstyle(id: 'hippie_perm', label: '히피펌', caption: '젤리·물결 웨이브');
  static const halfUp = WcHairstyle(id: 'half_up', label: '반묶음', caption: '리본 하프업 웨이브');
  static const highPonytail = WcHairstyle(
    id: 'high_ponytail',
    label: '포니테일',
    caption: '상큼 하이 포니테일',
  );
  static const lowBun = WcHairstyle(id: 'low_bun', label: '로우번', caption: '단아한 업스타일');
  static const leafShort = WcHairstyle(id: 'leaf_short', label: '리프 숏컷', caption: '세련된 보이쉬 숏컷');

  static const List<WcHairstyle> all = [
    longStraight,
    longScurl,
    layeredCcurl,
    shortStraight,
    ccurlBob,
    hippiePerm,
    halfUp,
    highPonytail,
    lowBun,
    leafShort,
  ];

  static WcHairstyle? byId(String? id) {
    if (id == null || id.isEmpty || id == 'original') return null;
    for (final h in all) {
      if (h.id == id) return h;
    }
    return null;
  }
}

/// 나노바나나 시그니처 수채화 일러스트 위에 실시간 의상 컬러와 10종 나노바나나 헤어를 합성하는 위젯.
class SignatureWatercolorSprite extends StatelessWidget {
  const SignatureWatercolorSprite({
    super.key,
    required this.avatar,
    required this.view,
    this.width,
    this.height,
    this.ambientTint,
  });

  final Avatar avatar;
  final BodyView view;
  final double? width;
  final double? height;
  final Color? ambientTint;

  @override
  Widget build(BuildContext context) {
    final set = SignatureWatercolorLayerSet.of(avatar);
    final customTop = avatar.topColor != set.defaultTopColor;
    final customBottom = avatar.bottomColor != set.defaultBottomColor;

    // 남성 실루엣은 짧은 댄디컷이라 어깨/칼라 겹침이 없으므로 기본 남성 헤어를 그대로 유지하면서
    // 상·하의·헤어 컬러를 깔끔하게 합성합니다(여성 긴 머리 오합성 방지!).
    final isMasculine = set.silhouette == AvatarSilhouette.masculine;
    final explicitHair = isMasculine ? null : WcHairstyle.byId(avatar.wcHairId);
    final WcHairstyle? activeModularHair = isMasculine
        ? null
        : (explicitHair ??
              WcHairstyle.byId(set.defaultHairId) ??
              ((customTop || customBottom) ? WcHairstyle.byId(set.fallbackHairId) : null));

    final topColor = Color.lerp(avatar.top, Colors.white, 0.08)!;
    final bottomColor = Color.lerp(avatar.bottom, Colors.white, 0.06)!;
    final hairColor = Color.lerp(avatar.hairTone, Colors.white, 0.04)!;

    final w = width;
    // 작은 카드 썸네일(<96px)만 살짝 다운샘플링하고, 고해상도(3배) 폰에서도 선명하도록 상한을 384px로 넉넉히 둡니다.
    // 다이어리·오늘·아바타 편집의 실크기 캐릭터는 원본 고해상도 그대로 디코딩합니다.
    final cacheWidth = (w != null && w < 96)
        ? (w * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(192, 384)
        : null;
    Widget img(String asset, {Color? tint}) {
      return Image.asset(
        asset,
        width: width,
        height: height,
        cacheWidth: cacheWidth,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
        color: tint,
        colorBlendMode: tint == null ? null : BlendMode.modulate,
      );
    }

    Widget stacked;
    if (activeModularHair == null) {
      // 오리지널 의상 원화 렌더링 (남성 실루엣은 짧은 헤어라 의상 컬러 변경도 원화 위에 바로 무손실 합성)
      final customHair = avatar.hairColor != set.defaultHairColor;
      stacked = Stack(
        fit: StackFit.passthrough,
        children: [
          img(set.baseFor(view)),
          if (isMasculine && customTop) img(set.topFor(view), tint: topColor),
          if (isMasculine && customBottom) img(set.bottomFor(view), tint: bottomColor),
          if (customHair) img(set.hairFor(view), tint: hairColor),
        ],
      );
    } else {
      // 나노바나나 10종 모듈러 헤어 × 슬릭 베이스 의상 합성 (어깨 잔상·목선 구멍 0%!)
      final dyeHair = avatar.hairColor != WcHairstyle.defaultColorIndex;
      if (view == BodyView.back) {
        stacked = Stack(
          fit: StackFit.passthrough,
          children: [
            img(set.slickFor(BodyView.back)),
            if (customTop) img(set.topBack, tint: topColor),
            if (customBottom) img(set.bottomBack, tint: bottomColor),
            img(
              dyeHair ? activeModularHair.backMask : activeModularHair.back,
              tint: dyeHair ? hairColor : null,
            ),
          ],
        );
      } else {
        stacked = Stack(
          fit: StackFit.passthrough,
          children: [
            img(
              dyeHair ? activeModularHair.frontBehindMask : activeModularHair.frontBehind,
              tint: dyeHair ? hairColor : null,
            ),
            img(set.slickFor(BodyView.front)),
            if (customTop) img(set.topFront, tint: topColor),
            if (customBottom) img(set.bottomFront, tint: bottomColor),
            img(
              dyeHair ? activeModularHair.frontOverMask : activeModularHair.frontOver,
              tint: dyeHair ? hairColor : null,
            ),
          ],
        );
      }
    }

    if (ambientTint != null && ambientTint != const Color(0xFFFFFFFF)) {
      stacked = ColorFiltered(
        colorFilter: ColorFilter.mode(ambientTint!, BlendMode.modulate),
        child: stacked,
      );
    }
    return stacked;
  }
}
