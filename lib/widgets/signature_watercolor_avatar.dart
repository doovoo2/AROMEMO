import '../core/i18n.dart';
import '../data/avatar.dart';
import '../data/paper_doll_manifest.dart';

/// 의상 스타일 카테고리 10종(여성 6 · 남성 4). 편집기에서 이 순서로 보입니다.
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

  static final femaleCategories = [
    for (final c in values)
      if (!c.isMale) c,
  ];
  static final maleCategories = [
    for (final c in values)
      if (c.isMale) c,
  ];
}

/// 의상 한 벌의 카테고리와 실루엣. 그림은 종이인형 에셋(assets/avatars/doll)에 있고
/// [id]가 의상 파일 이름입니다(lib/data/paper_doll_manifest.dart).
class SignatureWatercolorLayerSet {
  const SignatureWatercolorLayerSet({
    required this.id,
    required this.category,
    required this.silhouette,
    required this.outfitKey,
    this.defaultHairId,
  });

  final String id;
  final WcStyleCategory category;
  final AvatarSilhouette silhouette;
  final AvatarOutfit outfitKey;

  /// 이 의상의 기본 헤어. 없으면 paper_doll_manifest의 dollDefaultHairs에 있습니다.
  final String? defaultHairId;

  // ═══════════════════════════════════════════════════════════════════════════
  // 1. 페미닌 (여성스러운 스타일)
  // ═══════════════════════════════════════════════════════════════════════════
  static const rose = SignatureWatercolorLayerSet(
    id: 'rose',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
  );

  static const lavender = SignatureWatercolorLayerSet(
    id: 'lavender',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.officeBlouse,
  );

  static const knit = SignatureWatercolorLayerSet(
    id: 'knit',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.knitDress,
  );

  static const ballet = SignatureWatercolorLayerSet(
    id: 'ballet',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.balletCore,
  );

  static const femFloral = SignatureWatercolorLayerSet(
    id: 'fem_floral',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.sweatPleats,
  );

  static const femMiniTweed = SignatureWatercolorLayerSet(
    id: 'fem_mini_tweed',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    defaultHairId: 'long_scurl',
  );

  static const femKneePleats = SignatureWatercolorLayerSet(
    id: 'fem_knee_pleats',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.knitDress,
    defaultHairId: 'layered_ccurl',
  );

  static const femRibbonMini = SignatureWatercolorLayerSet(
    id: 'fem_ribbon_mini',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    defaultHairId: 'half_up',
  );

  static const femShirtDress = SignatureWatercolorLayerSet(
    id: 'fem_shirt_dress',
    category: WcStyleCategory.feminine,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.oversizedShirt,
    defaultHairId: 'long_straight',
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // 2. 출근룩 (회사 출근 복장 스타일)
  // ═══════════════════════════════════════════════════════════════════════════
  static const blazer = SignatureWatercolorLayerSet(
    id: 'blazer',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.oversizedBlazer,
  );

  static const offTrench = SignatureWatercolorLayerSet(
    id: 'off_trench',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.trenchJeans,
  );

  static const offTweed = SignatureWatercolorLayerSet(
    id: 'off_tweed',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
  );

  static const offSilk = SignatureWatercolorLayerSet(
    id: 'off_silk',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.oversizedShirt,
  );

  static const offVest = SignatureWatercolorLayerSet(
    id: 'off_vest',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.preppyVest,
  );

  static const offKneePencil = SignatureWatercolorLayerSet(
    id: 'off_knee_pencil',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.officeBlouse,
    defaultHairId: 'low_bun',
  );

  static const offMiniSet = SignatureWatercolorLayerSet(
    id: 'off_mini_set',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.oversizedBlazer,
    defaultHairId: 'short_straight',
  );

  static const offCardiganKnee = SignatureWatercolorLayerSet(
    id: 'off_cardigan_knee',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.knitDress,
    defaultHairId: 'layered_ccurl',
  );

  static const offShirtWrap = SignatureWatercolorLayerSet(
    id: 'off_shirt_wrap',
    category: WcStyleCategory.office,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.officeBlouse,
    defaultHairId: 'long_straight',
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // 3. 애슬레저 (애슬레저룩 스타일)
  // ═══════════════════════════════════════════════════════════════════════════
  static const athZipup = SignatureWatercolorLayerSet(
    id: 'ath_zipup',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.athleisure,
  );

  static const athTennis = SignatureWatercolorLayerSet(
    id: 'ath_tennis',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.blokecore,
  );

  static const athPilates = SignatureWatercolorLayerSet(
    id: 'ath_pilates',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.sweatSet,
  );

  static const athHoodie = SignatureWatercolorLayerSet(
    id: 'ath_hoodie',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.hoodieWide,
  );

  static const athJogger = SignatureWatercolorLayerSet(
    id: 'ath_jogger',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.hoodieJogger,
  );

  static const athTennisPink = SignatureWatercolorLayerSet(
    id: 'ath_tennis_pink',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.athleisure,
    defaultHairId: 'high_ponytail',
  );

  static const athGolfMini = SignatureWatercolorLayerSet(
    id: 'ath_golf_mini',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.athleisure,
    defaultHairId: 'ccurl_bob',
  );

  static const athBalletMini = SignatureWatercolorLayerSet(
    id: 'ath_ballet_mini',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.balletCore,
    defaultHairId: 'low_bun',
  );

  static const athSweatMini = SignatureWatercolorLayerSet(
    id: 'ath_sweat_mini',
    category: WcStyleCategory.athleisure,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.sweatPleats,
    defaultHairId: 'layered_ccurl',
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // 4. 보이쉬 (보이쉬 스타일)
  // ═══════════════════════════════════════════════════════════════════════════
  static const boyVarsity = SignatureWatercolorLayerSet(
    id: 'boy_varsity',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.varsity,
  );

  static const boyCargo = SignatureWatercolorLayerSet(
    id: 'boy_cargo',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.graphicCargo,
  );

  static const denim = SignatureWatercolorLayerSet(
    id: 'denim',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.denimMini,
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // 6. 남성 전용 스타일 4대 카테고리 (비즈니스 캐쥬얼 · 캐쥬얼 · 스포티 · 댄디)
  // ═══════════════════════════════════════════════════════════════════════════
  static const mascShirt = SignatureWatercolorLayerSet(
    id: 'masc_shirt',
    category: WcStyleCategory.maleBizCasual,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.shirtSlacks,
  );

  static const mascCargo = SignatureWatercolorLayerSet(
    id: 'masc_cargo',
    category: WcStyleCategory.maleCasual,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.graphicCargo,
  );

  static const mascVarsity = SignatureWatercolorLayerSet(
    id: 'masc_varsity',
    category: WcStyleCategory.maleSporty,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.varsity,
  );

  static const mascTrench = SignatureWatercolorLayerSet(
    id: 'masc_trench',
    category: WcStyleCategory.maleDandy,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.trenchCoat,
  );

  // ═══ 아바타 v2에서 새로 그린 의상(2026-12-11) ═══
  static const boyTeeJeans = SignatureWatercolorLayerSet(
    id: 'boy_tee_jeans',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.graphicCargo,
  );

  static const mascBlazer = SignatureWatercolorLayerSet(
    id: 'masc_blazer',
    category: WcStyleCategory.maleBizCasual,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.shirtSlacks,
  );

  static const mascKnitPolo = SignatureWatercolorLayerSet(
    id: 'masc_knit_polo',
    category: WcStyleCategory.maleBizCasual,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.shirtSlacks,
  );

  static const mascHoodie = SignatureWatercolorLayerSet(
    id: 'masc_hoodie',
    category: WcStyleCategory.maleCasual,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.shirtSlacks,
  );

  static const mascOxfordShorts = SignatureWatercolorLayerSet(
    id: 'masc_oxford_shorts',
    category: WcStyleCategory.maleCasual,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.shirtSlacks,
  );

  static const mascWindbreaker = SignatureWatercolorLayerSet(
    id: 'masc_windbreaker',
    category: WcStyleCategory.maleSporty,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.shirtSlacks,
  );

  static const mascVarsityJeans = SignatureWatercolorLayerSet(
    id: 'masc_varsity_jeans',
    category: WcStyleCategory.maleSporty,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.shirtSlacks,
  );

  static const mascCoat = SignatureWatercolorLayerSet(
    id: 'masc_coat',
    category: WcStyleCategory.maleDandy,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.trenchCoat,
  );

  static const mascSuitVest = SignatureWatercolorLayerSet(
    id: 'masc_suit_vest',
    category: WcStyleCategory.maleDandy,
    silhouette: AvatarSilhouette.masculine,
    outfitKey: AvatarOutfit.shirtSlacks,
  );

  static const boyCargoMini = SignatureWatercolorLayerSet(
    id: 'boy_cargo_mini',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.y2kCargo,
    defaultHairId: 'leaf_short',
  );

  static const boyDenimKnee = SignatureWatercolorLayerSet(
    id: 'boy_denim_knee',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.stripeTee,
    defaultHairId: 'short_straight',
  );

  static const boyPreppyMini = SignatureWatercolorLayerSet(
    id: 'boy_preppy_mini',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.preppyVest,
    defaultHairId: 'short_straight',
  );

  static const boyHoodieMini = SignatureWatercolorLayerSet(
    id: 'boy_hoodie_mini',
    category: WcStyleCategory.boyish,
    silhouette: AvatarSilhouette.neutral,
    outfitKey: AvatarOutfit.hoodieWide,
    defaultHairId: 'hippie_perm',
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // 5. 하객룩 (결혼식 하객 스타일)
  // ═══════════════════════════════════════════════════════════════════════════
  static const gstTweed = SignatureWatercolorLayerSet(
    id: 'gst_tweed',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.longCoat,
  );

  static const gstSatin = SignatureWatercolorLayerSet(
    id: 'gst_satin',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.slipCardigan,
  );

  static const gstCape = SignatureWatercolorLayerSet(
    id: 'gst_cape',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.campShirt,
  );

  static const gstNavy = SignatureWatercolorLayerSet(
    id: 'gst_navy',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.shortCoatMuffler,
  );

  static const gstLace = SignatureWatercolorLayerSet(
    id: 'gst_lace',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.paddingWide,
  );

  static const gstKneeFlare = SignatureWatercolorLayerSet(
    id: 'gst_knee_flare',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    defaultHairId: 'half_up',
  );

  static const gstMiniPearl = SignatureWatercolorLayerSet(
    id: 'gst_mini_pearl',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    defaultHairId: 'long_straight',
  );

  static const gstKneeWrap = SignatureWatercolorLayerSet(
    id: 'gst_knee_wrap',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.slipCardigan,
    defaultHairId: 'layered_ccurl',
  );

  static const gstTweedMini = SignatureWatercolorLayerSet(
    id: 'gst_tweed_mini',
    category: WcStyleCategory.guest,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    defaultHairId: 'ccurl_bob',
  );

  // ── 6. 데이트룩 고유 나노바나나 실루엣 8종 ──
  static const dateOffshoulder = SignatureWatercolorLayerSet(
    id: 'date_offshoulder',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.slipCardigan,
    defaultHairId: 'long_scurl',
  );

  static const dateChiffonMini = SignatureWatercolorLayerSet(
    id: 'date_chiffon_mini',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    defaultHairId: 'half_up',
  );

  static const dateTweedPleats = SignatureWatercolorLayerSet(
    id: 'date_tweed_pleats',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    defaultHairId: 'layered_ccurl',
  );

  static const datePuffFlare = SignatureWatercolorLayerSet(
    id: 'date_puff_flare',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    defaultHairId: 'long_straight',
  );

  static const dateBoleroSlip = SignatureWatercolorLayerSet(
    id: 'date_bolero_slip',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.slipCardigan,
    defaultHairId: 'long_scurl',
  );

  static const dateTrenchMini = SignatureWatercolorLayerSet(
    id: 'date_trench_mini',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.trenchCoat,
    defaultHairId: 'ccurl_bob',
  );

  static const dateBurgundyTweed = SignatureWatercolorLayerSet(
    id: 'date_burgundy_tweed',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.tweedSet,
    defaultHairId: 'half_up',
  );

  static const dateBlueLace = SignatureWatercolorLayerSet(
    id: 'date_blue_lace',
    category: WcStyleCategory.date,
    silhouette: AvatarSilhouette.feminine,
    outfitKey: AvatarOutfit.puffDress,
    defaultHairId: 'layered_ccurl',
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
    // 아바타 v2 새 의상
    boyTeeJeans, mascBlazer, mascKnitPolo, mascHoodie, mascOxfordShorts,
    mascWindbreaker, mascVarsityJeans, mascCoat, mascSuitVest,
  ];

  static final Map<String, SignatureWatercolorLayerSet> _byId = {for (final s in all) s.id: s};

  static final Map<AvatarOutfit, SignatureWatercolorLayerSet> _byOutfit = {
    for (final s in all.reversed) s.outfitKey: s,
  };

  static SignatureWatercolorLayerSet? byId(String? id) => id == null ? null : _byId[id];

  static SignatureWatercolorLayerSet of(Avatar avatar) {
    if (avatar.wcStyleId != null) {
      final preset = WcStylePreset.byId(avatar.wcStyleId);
      if (preset != null) return preset.layerSet;
      final direct = byId(avatar.wcStyleId);
      if (direct != null) return direct;
    }
    // 룩 id 없이 저장된 예전 아바타: 의상 갈래로 고르되, 남성에게 여성 옷(또는 그 반대)을 입히지 않습니다.
    final male = avatar.silhouette == AvatarSilhouette.masculine;
    final byOutfit = _byOutfit[avatar.outfit];
    if (byOutfit != null && byOutfit.category.isMale == male) return byOutfit;
    return male ? mascShirt : rose;
  }
}

/// 편집기에서 고르는 완성 룩: 의상 한 벌 + 상의·하의 색 + 머리색(+ 어울리는 헤어).
/// 같은 의상을 쓰는 룩 가운데 [all]에서 먼저 나오는 것이 그 의상의 원본 색입니다([originalOf]).
class WcStylePreset {
  const WcStylePreset({
    required this.id,
    required this._label,
    required this.layerSet,
    required this.topColor,
    required this.bottomColor,
    required this.hairColor,
    this.pairedHairId,
  });

  final String id;
  final String _label;
  String get label => trData(_label);
  final SignatureWatercolorLayerSet layerSet;
  WcStyleCategory get category => layerSet.category;
  final int topColor;
  final int bottomColor;
  final int hairColor;
  final String? pairedHairId;

  Avatar toPreviewAvatar({String? overrideHairId}) => Avatar(
    silhouette: layerSet.silhouette,
    outfit: layerSet.outfitKey,
    topColor: topColor,
    bottomColor: bottomColor,
    hairColor: hairColor,
    wcStyleId: id,
    wcHairId: overrideHairId ?? pairedHairId,
  );

  static const List<WcStylePreset> all = [
    // ── 1. 페미닌 ──
    WcStylePreset(
      id: 'fem_rose_orig',
      label: '로즈 퍼프 원피스',
      layerSet: SignatureWatercolorLayerSet.rose,
      topColor: 2,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_mini_tweed',
      label: '핑크 트위드 미니',
      layerSet: SignatureWatercolorLayerSet.femMiniTweed,
      topColor: 1,
      bottomColor: 1,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_ribbon_mini',
      label: '리본 블라우스 미니',
      layerSet: SignatureWatercolorLayerSet.femRibbonMini,
      topColor: 0,
      bottomColor: 2,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_knee_pleats',
      label: '버터 니트 무릎 플리츠',
      layerSet: SignatureWatercolorLayerSet.femKneePleats,
      topColor: 6,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_shirt_dress',
      label: '스카이 셔츠 미니원피스',
      layerSet: SignatureWatercolorLayerSet.femShirtDress,
      topColor: 4,
      bottomColor: 4,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_lav_orig',
      label: '라벤더 레이스 투피스',
      layerSet: SignatureWatercolorLayerSet.lavender,
      topColor: 0,
      bottomColor: 3,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'fem_knit_orig',
      label: '크림 가디건 니트',
      layerSet: SignatureWatercolorLayerSet.knit,
      topColor: 0,
      bottomColor: 2,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'fem_ballet_orig',
      label: '발레코어 티어드',
      layerSet: SignatureWatercolorLayerSet.ballet,
      topColor: 1,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'fem_floral_orig',
      label: '피치 플로럴 랩',
      layerSet: SignatureWatercolorLayerSet.femFloral,
      topColor: 1,
      bottomColor: 1,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'fem_rose_sky',
      label: '스카이 퍼프 원피스',
      layerSet: SignatureWatercolorLayerSet.rose,
      topColor: 4,
      bottomColor: 0,
      hairColor: 0,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'fem_mini_tweed_ivory',
      label: '아이보리 트위드 미니',
      layerSet: SignatureWatercolorLayerSet.femMiniTweed,
      topColor: 0,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'fem_ribbon_mini_lav',
      label: '라벤더 리본 미니',
      layerSet: SignatureWatercolorLayerSet.femRibbonMini,
      topColor: 0,
      bottomColor: 3,
      hairColor: 2,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'fem_knee_pleats_rose',
      label: '로즈 니트 무릎 플리츠',
      layerSet: SignatureWatercolorLayerSet.femKneePleats,
      topColor: 2,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'fem_shirt_dress_blush',
      label: '블러쉬 셔츠 미니원피스',
      layerSet: SignatureWatercolorLayerSet.femShirtDress,
      topColor: 1,
      bottomColor: 1,
      hairColor: 0,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'fem_lav_sage',
      label: '세이지 레이스 투피스',
      layerSet: SignatureWatercolorLayerSet.lavender,
      topColor: 0,
      bottomColor: 5,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'fem_knit_sky',
      label: '스카이 가디건 플리츠',
      layerSet: SignatureWatercolorLayerSet.knit,
      topColor: 4,
      bottomColor: 0,
      hairColor: 2,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'fem_ballet_lav',
      label: '라벤더 발레코어 롱',
      layerSet: SignatureWatercolorLayerSet.ballet,
      topColor: 3,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'fem_floral_sky',
      label: '블루 플로럴 랩원피스',
      layerSet: SignatureWatercolorLayerSet.femFloral,
      topColor: 4,
      bottomColor: 4,
      hairColor: 2,
      pairedHairId: 'hippie_perm',
    ),
    WcStylePreset(
      id: 'fem_rose_butter',
      label: '버터 퍼프 원피스',
      layerSet: SignatureWatercolorLayerSet.rose,
      topColor: 6,
      bottomColor: 6,
      hairColor: 1,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'fem_mini_tweed_navy',
      label: '네이비 트위드 미니',
      layerSet: SignatureWatercolorLayerSet.femMiniTweed,
      topColor: 8,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),

    // ── 2. 출근룩 ──
    WcStylePreset(
      id: 'off_blazer_orig',
      label: '카멜 시크 블레이저',
      layerSet: SignatureWatercolorLayerSet.blazer,
      topColor: 7,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_knee_pencil',
      label: '네이비 무릎 펜슬',
      layerSet: SignatureWatercolorLayerSet.offKneePencil,
      topColor: 0,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_mini_set',
      label: '베이지 자켓 미니셋업',
      layerSet: SignatureWatercolorLayerSet.offMiniSet,
      topColor: 7,
      bottomColor: 7,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_cardigan_knee',
      label: '가디건 무릎 플레어',
      layerSet: SignatureWatercolorLayerSet.offCardiganKnee,
      topColor: 8,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_shirt_wrap',
      label: '스트라이프 셔츠 무릎 랩',
      layerSet: SignatureWatercolorLayerSet.offShirtWrap,
      topColor: 4,
      bottomColor: 7,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_trench_orig',
      label: '베이지 트렌치 출근룩',
      layerSet: SignatureWatercolorLayerSet.offTrench,
      topColor: 7,
      bottomColor: 9,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_tweed_orig',
      label: '크림 트위드 H라인',
      layerSet: SignatureWatercolorLayerSet.offTweed,
      topColor: 0,
      bottomColor: 2,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_silk_orig',
      label: '스카이 타이 블라우스',
      layerSet: SignatureWatercolorLayerSet.offSilk,
      topColor: 4,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_vest_orig',
      label: '오트밀 니트 베스트',
      layerSet: SignatureWatercolorLayerSet.offVest,
      topColor: 7,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'off_blazer_navy',
      label: '네이비 테일러드 수트',
      layerSet: SignatureWatercolorLayerSet.blazer,
      topColor: 8,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'off_knee_pencil_charcoal',
      label: '차콜 무릎 펜슬 스커트',
      layerSet: SignatureWatercolorLayerSet.offKneePencil,
      topColor: 0,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'off_mini_set_navy',
      label: '네이비 자켓 미니셋업',
      layerSet: SignatureWatercolorLayerSet.offMiniSet,
      topColor: 8,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'off_cardigan_knee_camel',
      label: '카멜 가디건 무릎 플레어',
      layerSet: SignatureWatercolorLayerSet.offCardiganKnee,
      topColor: 7,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'off_shirt_wrap_ivory',
      label: '아이보리 셔츠 네이비 랩',
      layerSet: SignatureWatercolorLayerSet.offShirtWrap,
      topColor: 0,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'off_trench_charcoal',
      label: '차콜 트렌치 출근룩',
      layerSet: SignatureWatercolorLayerSet.offTrench,
      topColor: 9,
      bottomColor: 0,
      hairColor: 0,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'off_tweed_sky',
      label: '스카이 트위드 H라인',
      layerSet: SignatureWatercolorLayerSet.offTweed,
      topColor: 4,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'off_silk_blush',
      label: '블러쉬 실크 타이 룩',
      layerSet: SignatureWatercolorLayerSet.offSilk,
      topColor: 1,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'off_vest_charcoal',
      label: '차콜 니트 베스트 오피스',
      layerSet: SignatureWatercolorLayerSet.offVest,
      topColor: 9,
      bottomColor: 0,
      hairColor: 0,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'off_blazer_ivory',
      label: '아이보리 시크 블레이저',
      layerSet: SignatureWatercolorLayerSet.blazer,
      topColor: 0,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'off_mini_set_charcoal',
      label: '차콜 자켓 미니셋업',
      layerSet: SignatureWatercolorLayerSet.offMiniSet,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),

    // ── 3. 애슬레저 ──
    WcStylePreset(
      id: 'ath_tennis_pink',
      label: '블러쉬 테니스 스커트',
      layerSet: SignatureWatercolorLayerSet.athTennisPink,
      topColor: 0,
      bottomColor: 1,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_golf_mini',
      label: '민트 골프 미니스커트',
      layerSet: SignatureWatercolorLayerSet.athGolfMini,
      topColor: 5,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_ballet_mini',
      label: '스카이 발레 랩 미니',
      layerSet: SignatureWatercolorLayerSet.athBalletMini,
      topColor: 4,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_sweat_mini',
      label: '맨투맨 테니스 스커트',
      layerSet: SignatureWatercolorLayerSet.athSweatMini,
      topColor: 0,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_tennis_orig',
      label: '버터 테니스 스커트',
      layerSet: SignatureWatercolorLayerSet.athTennis,
      topColor: 6,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_zipup_orig',
      label: '세이지 집업 레깅스',
      layerSet: SignatureWatercolorLayerSet.athZipup,
      topColor: 5,
      bottomColor: 9,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_pilates_orig',
      label: '로즈 필라테스 랩',
      layerSet: SignatureWatercolorLayerSet.athPilates,
      topColor: 2,
      bottomColor: 7,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'ath_hoodie_orig',
      label: '라벤더 후디 바이커',
      layerSet: SignatureWatercolorLayerSet.athHoodie,
      topColor: 3,
      bottomColor: 9,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'ath_jogger_orig',
      label: '스카이 윈드브레이커',
      layerSet: SignatureWatercolorLayerSet.athJogger,
      topColor: 4,
      bottomColor: 0,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'ath_zipup_lav',
      label: '라벤더 집업 레깅스',
      layerSet: SignatureWatercolorLayerSet.athZipup,
      topColor: 3,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'ath_tennis_sky',
      label: '스카이 테니스 스커트',
      layerSet: SignatureWatercolorLayerSet.athTennisPink,
      topColor: 0,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'ath_golf_navy',
      label: '네이비 골프 미니스커트',
      layerSet: SignatureWatercolorLayerSet.athGolfMini,
      topColor: 8,
      bottomColor: 0,
      hairColor: 0,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'ath_ballet_blush',
      label: '블러쉬 발레 랩 미니',
      layerSet: SignatureWatercolorLayerSet.athBalletMini,
      topColor: 1,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'ath_sweat_sage',
      label: '세이지 맨투맨 플리츠',
      layerSet: SignatureWatercolorLayerSet.athSweatMini,
      topColor: 5,
      bottomColor: 0,
      hairColor: 2,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'ath_tennis_lav',
      label: '라벤더 테니스 셋업',
      layerSet: SignatureWatercolorLayerSet.athTennis,
      topColor: 3,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'ath_zipup_ivory',
      label: '아이보리 집업 네이비',
      layerSet: SignatureWatercolorLayerSet.athZipup,
      topColor: 0,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'ath_pilates_sage',
      label: '세이지 필라테스 랩',
      layerSet: SignatureWatercolorLayerSet.athPilates,
      topColor: 5,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'ath_hoodie_blush',
      label: '블러쉬 후디 바이커',
      layerSet: SignatureWatercolorLayerSet.athHoodie,
      topColor: 1,
      bottomColor: 9,
      hairColor: 2,
      pairedHairId: 'hippie_perm',
    ),
    WcStylePreset(
      id: 'ath_jogger_butter',
      label: '버터 윈드브레이커 조거',
      layerSet: SignatureWatercolorLayerSet.athJogger,
      topColor: 6,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'ath_golf_butter',
      label: '버터 골프 클래식 미니',
      layerSet: SignatureWatercolorLayerSet.athGolfMini,
      topColor: 6,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'high_ponytail',
    ),

    // ── 4. 보이쉬 ──
    WcStylePreset(
      id: 'boy_preppy_mini',
      label: '프레피 넥타이 미니',
      layerSet: SignatureWatercolorLayerSet.boyPreppyMini,
      topColor: 8,
      bottomColor: 9,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_cargo_mini',
      label: '블루종 카고 미니',
      layerSet: SignatureWatercolorLayerSet.boyCargoMini,
      topColor: 9,
      bottomColor: 5,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_denim_knee',
      label: '럭비티 데님 무릎 스커트',
      layerSet: SignatureWatercolorLayerSet.boyDenimKnee,
      topColor: 0,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_hoodie_mini',
      label: '후디 데님 미니스커트',
      layerSet: SignatureWatercolorLayerSet.boyHoodieMini,
      topColor: 9,
      bottomColor: 4,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_varsity_orig',
      label: '그린 바시티 데님',
      layerSet: SignatureWatercolorLayerSet.boyVarsity,
      topColor: 5,
      bottomColor: 4,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'boy_cargo_orig',
      label: '스트라이프 카고룩',
      layerSet: SignatureWatercolorLayerSet.boyCargo,
      topColor: 0,
      bottomColor: 5,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_denim_orig',
      label: '빈티지 청재킷 미니',
      layerSet: SignatureWatercolorLayerSet.denim,
      topColor: 4,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'boy_varsity_navy',
      label: '네이비 바시티 데님',
      layerSet: SignatureWatercolorLayerSet.boyVarsity,
      topColor: 8,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'leaf_short',
    ),
    WcStylePreset(
      id: 'boy_cargo_sky',
      label: '스카이 셔츠 카고룩',
      layerSet: SignatureWatercolorLayerSet.boyCargo,
      topColor: 4,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'boy_denim_charcoal',
      label: '흑청 데님 미니스커트',
      layerSet: SignatureWatercolorLayerSet.denim,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'boy_preppy_camel',
      label: '카멜 프레피 넥타이',
      layerSet: SignatureWatercolorLayerSet.boyPreppyMini,
      topColor: 7,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'leaf_short',
    ),
    WcStylePreset(
      id: 'boy_cargo_charcoal',
      label: '차콜 블루종 카고 미니',
      layerSet: SignatureWatercolorLayerSet.boyCargoMini,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'boy_denim_sage',
      label: '세이지 럭비 데님스커트',
      layerSet: SignatureWatercolorLayerSet.boyDenimKnee,
      topColor: 5,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'boy_hoodie_navy',
      label: '네이비 후디 데님 미니',
      layerSet: SignatureWatercolorLayerSet.boyHoodieMini,
      topColor: 8,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'leaf_short',
    ),
    WcStylePreset(
      id: 'boy_varsity_charcoal',
      label: '차콜 바시티 와이드진',
      layerSet: SignatureWatercolorLayerSet.boyVarsity,
      topColor: 9,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'leaf_short',
    ),
    WcStylePreset(
      id: 'boy_cargo_camel',
      label: '베이지 셔츠 카고팬츠',
      layerSet: SignatureWatercolorLayerSet.boyCargo,
      topColor: 7,
      bottomColor: 0,
      hairColor: 2,
      pairedHairId: 'hippie_perm',
    ),
    WcStylePreset(
      id: 'boy_denim_ivory',
      label: '화이트 청재킷 미니',
      layerSet: SignatureWatercolorLayerSet.denim,
      topColor: 0,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'boy_preppy_sage',
      label: '세이지 프레피 미니',
      layerSet: SignatureWatercolorLayerSet.boyPreppyMini,
      topColor: 5,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'boy_hoodie_butter',
      label: '버터 후디 스트릿 미니',
      layerSet: SignatureWatercolorLayerSet.boyHoodieMini,
      topColor: 6,
      bottomColor: 8,
      hairColor: 2,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'boy_cargo_navy',
      label: '네이비 블루종 카고룩',
      layerSet: SignatureWatercolorLayerSet.boyCargoMini,
      topColor: 8,
      bottomColor: 7,
      hairColor: 0,
      pairedHairId: 'short_straight',
    ),

    WcStylePreset(
      id: 'boy_tee_jeans_white',
      label: '화이트 티 데님',
      layerSet: SignatureWatercolorLayerSet.boyTeeJeans,
      topColor: 0,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'boy_tee_jeans_butter',
      label: '버터 티 블랙진',
      layerSet: SignatureWatercolorLayerSet.boyTeeJeans,
      topColor: 6,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'pixie',
    ),

    // ── 5. 하객룩 ──
    WcStylePreset(
      id: 'gst_knee_flare',
      label: '아이보리 무릎 트위드',
      layerSet: SignatureWatercolorLayerSet.gstKneeFlare,
      topColor: 0,
      bottomColor: 0,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_mini_pearl',
      label: '블랙 레이스카라 미니',
      layerSet: SignatureWatercolorLayerSet.gstMiniPearl,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
    ),
    WcStylePreset(
      id: 'gst_knee_wrap',
      label: '라벤더 무릎 쉬폰 랩',
      layerSet: SignatureWatercolorLayerSet.gstKneeWrap,
      topColor: 3,
      bottomColor: 3,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_tweed_mini',
      label: '스카이 트위드 미니',
      layerSet: SignatureWatercolorLayerSet.gstTweedMini,
      topColor: 4,
      bottomColor: 4,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_tweed_orig',
      label: '로즈 트위드 원피스',
      layerSet: SignatureWatercolorLayerSet.gstTweed,
      topColor: 1,
      bottomColor: 1,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_satin_orig',
      label: '샴페인 새틴 드레스',
      layerSet: SignatureWatercolorLayerSet.gstSatin,
      topColor: 6,
      bottomColor: 6,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_cape_orig',
      label: '더스티블루 케이프 롱',
      layerSet: SignatureWatercolorLayerSet.gstCape,
      topColor: 0,
      bottomColor: 4,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_navy_orig',
      label: '네이비 플레어 드레스',
      layerSet: SignatureWatercolorLayerSet.gstNavy,
      topColor: 8,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'gst_lace_orig',
      label: '라일락 레이스 원피스',
      layerSet: SignatureWatercolorLayerSet.gstLace,
      topColor: 3,
      bottomColor: 3,
      hairColor: 2,
    ),
    WcStylePreset(
      id: 'gst_tweed_lav',
      label: '라벤더 트위드 드레스',
      layerSet: SignatureWatercolorLayerSet.gstTweed,
      topColor: 3,
      bottomColor: 3,
      hairColor: 0,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'gst_knee_flare_blush',
      label: '블러쉬 무릎 트위드',
      layerSet: SignatureWatercolorLayerSet.gstKneeFlare,
      topColor: 1,
      bottomColor: 1,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'gst_mini_pearl_navy',
      label: '네이비 레이스카라 미니',
      layerSet: SignatureWatercolorLayerSet.gstMiniPearl,
      topColor: 8,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'gst_knee_wrap_blush',
      label: '로즈 무릎 쉬폰 랩',
      layerSet: SignatureWatercolorLayerSet.gstKneeWrap,
      topColor: 2,
      bottomColor: 2,
      hairColor: 1,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'gst_tweed_mini_ivory',
      label: '크림 진주 트위드 미니',
      layerSet: SignatureWatercolorLayerSet.gstTweedMini,
      topColor: 0,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'gst_tweed_navy',
      label: '네이비 트위드 원피스',
      layerSet: SignatureWatercolorLayerSet.gstTweed,
      topColor: 8,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'gst_satin_blush',
      label: '로즈 새틴 드레스',
      layerSet: SignatureWatercolorLayerSet.gstSatin,
      topColor: 1,
      bottomColor: 1,
      hairColor: 1,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'gst_cape_lav',
      label: '라벤더 케이프 롱',
      layerSet: SignatureWatercolorLayerSet.gstCape,
      topColor: 0,
      bottomColor: 3,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'gst_navy_charcoal',
      label: '차콜 스퀘어넥 드레스',
      layerSet: SignatureWatercolorLayerSet.gstNavy,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'gst_lace_sky',
      label: '스카이 레이스 원피스',
      layerSet: SignatureWatercolorLayerSet.gstLace,
      topColor: 4,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'gst_knee_flare_sage',
      label: '세이지 무릎 트위드',
      layerSet: SignatureWatercolorLayerSet.gstKneeFlare,
      topColor: 5,
      bottomColor: 5,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),

    // ── 6. 데이트룩 ──
    WcStylePreset(
      id: 'date_offshoulder_orig',
      label: '오프숄더 니트 새틴',
      layerSet: SignatureWatercolorLayerSet.dateOffshoulder,
      topColor: 0,
      bottomColor: 1,
      hairColor: 1,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'date_chiffon_mini_orig',
      label: '블러쉬 쉬폰 플라워 미니',
      layerSet: SignatureWatercolorLayerSet.dateChiffonMini,
      topColor: 1,
      bottomColor: 1,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'date_tweed_pleats_orig',
      label: '크림 트위드 미니 플리츠',
      layerSet: SignatureWatercolorLayerSet.dateTweedPleats,
      topColor: 0,
      bottomColor: 7,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'date_puff_flare_orig',
      label: '라벤더 퍼프 스퀘어넥',
      layerSet: SignatureWatercolorLayerSet.datePuffFlare,
      topColor: 3,
      bottomColor: 3,
      hairColor: 1,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'date_bolero_slip_orig',
      label: '볼레로 로즈 실크 슬립',
      layerSet: SignatureWatercolorLayerSet.dateBoleroSlip,
      topColor: 0,
      bottomColor: 2,
      hairColor: 1,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'date_trench_mini_orig',
      label: '카멜 크롭 트렌치 미니',
      layerSet: SignatureWatercolorLayerSet.dateTrenchMini,
      topColor: 7,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),
    WcStylePreset(
      id: 'date_burgundy_tweed_orig',
      label: '버건디 진주 트위드 미니',
      layerSet: SignatureWatercolorLayerSet.dateBurgundyTweed,
      topColor: 2,
      bottomColor: 2,
      hairColor: 0,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'date_blue_lace_orig',
      label: '스카이 레이스 랩미디',
      layerSet: SignatureWatercolorLayerSet.dateBlueLace,
      topColor: 4,
      bottomColor: 4,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'date_offshoulder_lav',
      label: '라벤더 오프숄더 새틴',
      layerSet: SignatureWatercolorLayerSet.dateOffshoulder,
      topColor: 0,
      bottomColor: 3,
      hairColor: 2,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'date_chiffon_sky',
      label: '스카이 쉬폰 플라워 미니',
      layerSet: SignatureWatercolorLayerSet.dateChiffonMini,
      topColor: 4,
      bottomColor: 4,
      hairColor: 2,
      pairedHairId: 'hippie_perm',
    ),
    WcStylePreset(
      id: 'date_tweed_pleats_blush',
      label: '블러쉬 트위드 플리츠',
      layerSet: SignatureWatercolorLayerSet.dateTweedPleats,
      topColor: 1,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'half_up',
    ),
    WcStylePreset(
      id: 'date_puff_flare_rose',
      label: '로즈 퍼프 스퀘어넥',
      layerSet: SignatureWatercolorLayerSet.datePuffFlare,
      topColor: 2,
      bottomColor: 2,
      hairColor: 0,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'date_bolero_champagne',
      label: '샴페인 볼레로 슬립',
      layerSet: SignatureWatercolorLayerSet.dateBoleroSlip,
      topColor: 0,
      bottomColor: 6,
      hairColor: 1,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'date_trench_mini_ivory',
      label: '아이보리 크롭 트렌치',
      layerSet: SignatureWatercolorLayerSet.dateTrenchMini,
      topColor: 0,
      bottomColor: 7,
      hairColor: 1,
      pairedHairId: 'short_straight',
    ),
    WcStylePreset(
      id: 'date_burgundy_navy',
      label: '미드나잇 트위드 미니',
      layerSet: SignatureWatercolorLayerSet.dateBurgundyTweed,
      topColor: 8,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'long_straight',
    ),
    WcStylePreset(
      id: 'date_blue_lace_ivory',
      label: '아이보리 레이스 랩미디',
      layerSet: SignatureWatercolorLayerSet.dateBlueLace,
      topColor: 0,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'long_scurl',
    ),
    WcStylePreset(
      id: 'date_offshoulder_charcoal',
      label: '차콜 오프숄더 디너룩',
      layerSet: SignatureWatercolorLayerSet.dateOffshoulder,
      topColor: 9,
      bottomColor: 6,
      hairColor: 0,
      pairedHairId: 'low_bun',
    ),
    WcStylePreset(
      id: 'date_chiffon_butter',
      label: '버터 쉬폰 피크닉 미니',
      layerSet: SignatureWatercolorLayerSet.dateChiffonMini,
      topColor: 6,
      bottomColor: 6,
      hairColor: 2,
      pairedHairId: 'high_ponytail',
    ),
    WcStylePreset(
      id: 'date_bolero_lav',
      label: '라벤더 볼레로 슬립',
      layerSet: SignatureWatercolorLayerSet.dateBoleroSlip,
      topColor: 3,
      bottomColor: 0,
      hairColor: 1,
      pairedHairId: 'layered_ccurl',
    ),
    WcStylePreset(
      id: 'date_puff_flare_sage',
      label: '세이지 퍼프 가든 원피스',
      layerSet: SignatureWatercolorLayerSet.datePuffFlare,
      topColor: 5,
      bottomColor: 5,
      hairColor: 1,
      pairedHairId: 'ccurl_bob',
    ),

    // ── 6. 남성 · 비즈니스 캐쥬얼 ──
    WcStylePreset(
      id: 'male_biz_sky',
      label: '스카이 셔츠 슬랙스',
      layerSet: SignatureWatercolorLayerSet.mascShirt,
      topColor: 4,
      bottomColor: 9,
      hairColor: 0,
    ),
    WcStylePreset(
      id: 'male_biz_ivory',
      label: '아이보리 셔츠 네이비',
      layerSet: SignatureWatercolorLayerSet.mascShirt,
      topColor: 0,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'male_biz_charcoal',
      label: '모던 차콜 셋업',
      layerSet: SignatureWatercolorLayerSet.mascShirt,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
    ),

    WcStylePreset(
      id: 'male_biz_blazer_navy',
      label: '네이비 블레이저 셋업',
      layerSet: SignatureWatercolorLayerSet.mascBlazer,
      topColor: 8,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'slick_back',
    ),
    WcStylePreset(
      id: 'male_biz_blazer_camel',
      label: '카멜 블레이저 데일리',
      layerSet: SignatureWatercolorLayerSet.mascBlazer,
      topColor: 7,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'two_block',
    ),
    WcStylePreset(
      id: 'male_biz_polo_beige',
      label: '베이지 니트 폴로',
      layerSet: SignatureWatercolorLayerSet.mascKnitPolo,
      topColor: 7,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'two_block',
    ),
    WcStylePreset(
      id: 'male_biz_polo_sage',
      label: '세이지 니트 폴로',
      layerSet: SignatureWatercolorLayerSet.mascKnitPolo,
      topColor: 5,
      bottomColor: 0,
      hairColor: 0,
      pairedHairId: 'comma',
    ),

    // ── 7. 남성 · 캐쥬얼 ──
    WcStylePreset(
      id: 'male_cas_cargo',
      label: '올리브 가디건 치노',
      layerSet: SignatureWatercolorLayerSet.mascCargo,
      topColor: 5,
      bottomColor: 7,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'male_cas_sky',
      label: '스카이 가디건 네이비',
      layerSet: SignatureWatercolorLayerSet.mascCargo,
      topColor: 4,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'male_cas_camel',
      label: '카멜 가디건 차콜',
      layerSet: SignatureWatercolorLayerSet.mascCargo,
      topColor: 7,
      bottomColor: 9,
      hairColor: 0,
    ),

    WcStylePreset(
      id: 'male_cas_hoodie_sky',
      label: '스카이 후디 데님',
      layerSet: SignatureWatercolorLayerSet.mascHoodie,
      topColor: 4,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'comma',
    ),
    WcStylePreset(
      id: 'male_cas_hoodie_lilac',
      label: '라일락 후디 블랙진',
      layerSet: SignatureWatercolorLayerSet.mascHoodie,
      topColor: 3,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'soft_perm',
    ),
    WcStylePreset(
      id: 'male_cas_oxford_sage',
      label: '세이지 옥스퍼드 반바지',
      layerSet: SignatureWatercolorLayerSet.mascOxfordShorts,
      topColor: 5,
      bottomColor: 7,
      hairColor: 1,
      pairedHairId: 'soft_perm',
    ),
    WcStylePreset(
      id: 'male_cas_oxford_navy',
      label: '네이비 옥스퍼드 반바지',
      layerSet: SignatureWatercolorLayerSet.mascOxfordShorts,
      topColor: 8,
      bottomColor: 0,
      hairColor: 0,
      pairedHairId: 'two_block',
    ),

    // ── 8. 남성 · 스포티 ──
    WcStylePreset(
      id: 'male_spt_navy',
      label: '네이비 트랙 조거룩',
      layerSet: SignatureWatercolorLayerSet.mascVarsity,
      topColor: 8,
      bottomColor: 9,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'male_spt_green',
      label: '포레스트 트랙 조거',
      layerSet: SignatureWatercolorLayerSet.mascVarsity,
      topColor: 5,
      bottomColor: 8,
      hairColor: 0,
    ),
    WcStylePreset(
      id: 'male_spt_charcoal',
      label: '차콜 모노 스포티',
      layerSet: SignatureWatercolorLayerSet.mascVarsity,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
    ),

    WcStylePreset(
      id: 'male_spt_wind_ivory',
      label: '아이보리 윈드브레이커',
      layerSet: SignatureWatercolorLayerSet.mascWindbreaker,
      topColor: 0,
      bottomColor: 8,
      hairColor: 0,
      pairedHairId: 'short_crop',
    ),
    WcStylePreset(
      id: 'male_spt_wind_sky',
      label: '스카이 윈드브레이커',
      layerSet: SignatureWatercolorLayerSet.mascWindbreaker,
      topColor: 4,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'taper_coils',
    ),
    WcStylePreset(
      id: 'male_spt_varsity_navy',
      label: '네이비 바시티 재킷',
      layerSet: SignatureWatercolorLayerSet.mascVarsityJeans,
      topColor: 8,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'wolf',
    ),
    WcStylePreset(
      id: 'male_spt_varsity_rose',
      label: '로즈 바시티 재킷',
      layerSet: SignatureWatercolorLayerSet.mascVarsityJeans,
      topColor: 2,
      bottomColor: 8,
      hairColor: 1,
      pairedHairId: 'high_top',
    ),

    // ── 9. 남성 · 댄디 ──
    WcStylePreset(
      id: 'male_dan_camel',
      label: '카멜 모던 롱 트렌치',
      layerSet: SignatureWatercolorLayerSet.mascTrench,
      topColor: 7,
      bottomColor: 8,
      hairColor: 1,
    ),
    WcStylePreset(
      id: 'male_dan_navy',
      label: '미드나잇 네이비 트렌치',
      layerSet: SignatureWatercolorLayerSet.mascTrench,
      topColor: 8,
      bottomColor: 9,
      hairColor: 0,
    ),
    WcStylePreset(
      id: 'male_dan_charcoal',
      label: '차콜 시크 트렌치',
      layerSet: SignatureWatercolorLayerSet.mascTrench,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
    ),
    WcStylePreset(
      id: 'male_dan_coat_camel',
      label: '카멜 오버코트',
      layerSet: SignatureWatercolorLayerSet.mascCoat,
      topColor: 7,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'medium_layered',
    ),
    WcStylePreset(
      id: 'male_dan_coat_navy',
      label: '네이비 오버코트',
      layerSet: SignatureWatercolorLayerSet.mascCoat,
      topColor: 8,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'man_bun',
    ),
    WcStylePreset(
      id: 'male_dan_vest_charcoal',
      label: '차콜 수트 베스트',
      layerSet: SignatureWatercolorLayerSet.mascSuitVest,
      topColor: 9,
      bottomColor: 9,
      hairColor: 0,
      pairedHairId: 'slick_back',
    ),
    WcStylePreset(
      id: 'male_dan_vest_rose',
      label: '로즈 수트 베스트',
      layerSet: SignatureWatercolorLayerSet.mascSuitVest,
      topColor: 2,
      bottomColor: 9,
      hairColor: 1,
      pairedHairId: 'locs_short',
    ),
  ];

  static final Map<String, WcStylePreset> _byId = {for (final p in all) p.id: p};

  static final Map<String, WcStylePreset> _firstByLayerSetId = {
    for (final p in all.reversed) p.layerSet.id: p,
  };

  static List<WcStylePreset> forCategory(WcStyleCategory category) =>
      all.where((p) => p.category == category).toList(growable: false);

  static WcStylePreset? byId(String? id) => id == null ? null : _byId[id];

  /// 그 의상의 원본 색 룩.
  static WcStylePreset originalOf(SignatureWatercolorLayerSet set) => _firstByLayerSetId[set.id]!;

  static WcStylePreset of(Avatar avatar) =>
      byId(avatar.wcStyleId) ?? originalOf(SignatureWatercolorLayerSet.of(avatar));
}

/// 헤어스타일(여성 20 · 남성 14). 마네킹마다 따로 그린 레이어가 있습니다(assets/avatars/doll/hairs).
class WcHairstyle {
  const WcHairstyle({required this.id, required this._label});

  final String id;
  final String _label;
  String get label => trData(_label);

  static const List<WcHairstyle> all = [
    WcHairstyle(id: 'long_straight', label: '긴 생머리'),
    WcHairstyle(id: 'long_scurl', label: '긴 S컬'),
    WcHairstyle(id: 'layered_ccurl', label: '레이어드 C컬'),
    WcHairstyle(id: 'short_straight', label: '태슬컷'),
    WcHairstyle(id: 'ccurl_bob', label: 'C컬 단발'),
    WcHairstyle(id: 'hippie_perm', label: '히피펌'),
    WcHairstyle(id: 'half_up', label: '반묶음'),
    WcHairstyle(id: 'high_ponytail', label: '포니테일'),
    WcHairstyle(id: 'low_bun', label: '로우번'),
    WcHairstyle(id: 'leaf_short', label: '리프 숏컷'),
    WcHairstyle(id: 'french_bob', label: '프렌치 웨이브 단발'),
    WcHairstyle(id: 'hush_medium', label: '허쉬컷 미디엄'),
    WcHairstyle(id: 'high_bun', label: '하이번'),
    WcHairstyle(id: 'side_braid', label: '사이드 브레이드'),
    WcHairstyle(id: 'twin_braids', label: '양갈래 브레이드'),
    WcHairstyle(id: 'afro', label: '아프로'),
    WcHairstyle(id: 'box_braids', label: '박스 브레이드'),
    WcHairstyle(id: 'pixie', label: '픽시컷'),
    WcHairstyle(id: 'locs', label: '로크스'),
    WcHairstyle(id: 'hijab', label: '히잡'),
  ];

  /// 남성 마네킹에 따로 그린 헤어(짧은 머리부터).
  static const List<WcHairstyle> forMale = [
    WcHairstyle(id: 'dandy_short', label: '댄디컷'),
    WcHairstyle(id: 'wolf', label: '울프컷'),
    WcHairstyle(id: 'short_crop', label: '크롭컷'),
    WcHairstyle(id: 'two_block', label: '투블럭'),
    WcHairstyle(id: 'comma', label: '쉼표머리'),
    WcHairstyle(id: 'soft_perm', label: '소프트 펌'),
    WcHairstyle(id: 'slick_back', label: '올백'),
    WcHairstyle(id: 'buzz', label: '버즈컷'),
    WcHairstyle(id: 'medium_layered', label: '중단발 레이어드'),
    WcHairstyle(id: 'man_bun', label: '맨번'),
    WcHairstyle(id: 'high_top', label: '하이탑 페이드'),
    WcHairstyle(id: 'taper_coils', label: '테이퍼 코일'),
    WcHairstyle(id: 'twists', label: '트위스트'),
    WcHairstyle(id: 'locs_short', label: '쇼트 로크스'),
  ];

  static final Map<String, WcHairstyle> _byId = {
    for (final h in forMale) h.id: h,
    for (final h in all) h.id: h,
  };

  static List<WcHairstyle> forGender({required bool male}) => male ? forMale : all;

  static WcHairstyle? byId(String? id) => _byId[id];
}

/// 처음 시작할 때 고르는 완성 룩 12개(아바타 v2, 2026-12-11). 의상·헤어·얼굴·피부톤·머리색을 한 번에 입힙니다.
/// 여러 피부톤·머리 질감·나이·머리 가리개가 고루 보이도록 골랐습니다.
class StarterLook {
  const StarterLook(
    this.presetId,
    this.hairId,
    this.faceId,
    this.skinTone,
    this.hairColor, {
    this.glassesId,
  });

  final String presetId;
  final String hairId;
  final String faceId;
  final int skinTone;
  final int hairColor;

  /// 안경(없으면 null).
  final String? glassesId;

  WcStylePreset get preset => WcStylePreset.byId(presetId)!;

  /// [base](이름 등)에 이 룩을 입힌 아바타.
  Avatar applyTo(Avatar base) {
    final p = preset;
    return base.copyWith(
      silhouette: p.layerSet.silhouette,
      outfit: p.layerSet.outfitKey,
      topColor: p.topColor,
      bottomColor: p.bottomColor,
      hairColor: hairColor,
      skinTone: skinTone,
      wcStyleId: p.id,
      wcHairId: hairId,
      faceId: faceId,
      glassesId: glassesId,
    );
  }

  static const List<StarterLook> all = [
    StarterLook('fem_rose_orig', 'long_scurl', 'classic', 1, 1),
    StarterLook('off_blazer_orig', 'low_bun', 'chic', 0, 0),
    StarterLook('ath_hoodie_orig', 'box_braids', 'cute', 5, 0),
    StarterLook('boy_tee_jeans_white', 'pixie', 'soft', 3, 4),
    StarterLook('gst_navy_orig', 'afro', 'classic', 4, 0),
    StarterLook('date_bolero_slip_orig', 'hijab', 'mature', 2, 7),
    StarterLook('off_trench_orig', 'layered_ccurl', 'forties', 1, 1, glassesId: 'round_metal'),
    StarterLook('fem_knee_pleats', 'ccurl_bob', 'monolid', 1, 0),
    StarterLook('male_biz_sky', 'dandy_short', 'clean', 1, 0),
    StarterLook('male_cas_hoodie_sky', 'high_top', 'soft', 5, 0),
    StarterLook('male_dan_coat_camel', 'slick_back', 'forties', 0, 2, glassesId: 'square_acetate'),
    StarterLook('male_spt_varsity_navy', 'twists', 'sharp', 4, 0),
  ];
}

/// 지금 계절(한국·일본·미국·유럽 모두 북반구라 달로 정합니다).
DollSeason dollSeasonNow() => switch (DateTime.now().month) {
  3 || 4 || 5 => DollSeason.spring,
  6 || 7 || 8 => DollSeason.summer,
  9 || 10 || 11 => DollSeason.fall,
  _ => DollSeason.winter,
};

/// 이 룩의 옷이 [season]에 어울리는지(paper_doll_manifest의 계절 태그).
bool lookFitsSeason(WcStylePreset p, DollSeason season) =>
    dollGarments[p.layerSet.id]?.seasons.contains(season) ?? false;

/// 종이인형 얼굴(이목구비) 여성 7 · 남성 5. 그림은 assets/avatars/doll/faces.
class DollFaceStyle {
  const DollFaceStyle({
    required this.id,
    required this.labelKo,
    required this.labelEn,
    required this.labelJa,
  });

  final String id;
  final String labelKo;
  final String labelEn;
  final String labelJa;
  String get label => tr(labelKo, labelEn, labelJa);

  static const List<DollFaceStyle> female = [
    DollFaceStyle(id: 'classic', labelKo: '클래식', labelEn: 'Classic', labelJa: 'クラシック'),
    DollFaceStyle(id: 'chic', labelKo: '시크', labelEn: 'Chic', labelJa: 'シック'),
    DollFaceStyle(id: 'soft', labelKo: '소프트', labelEn: 'Soft', labelJa: 'ソフト'),
    DollFaceStyle(id: 'cute', labelKo: '러블리', labelEn: 'Lovely', labelJa: 'ラブリー'),
    DollFaceStyle(id: 'mature', labelKo: '카밍', labelEn: 'Calm', labelJa: 'カーム'),
    DollFaceStyle(id: 'monolid', labelKo: '모던', labelEn: 'Modern', labelJa: 'モダン'),
    DollFaceStyle(id: 'forties', labelKo: '그레이스', labelEn: 'Grace', labelJa: 'グレース'),
  ];

  static const List<DollFaceStyle> male = [
    DollFaceStyle(id: 'clean', labelKo: '클린', labelEn: 'Clean', labelJa: 'クリーン'),
    DollFaceStyle(id: 'soft', labelKo: '소프트', labelEn: 'Soft', labelJa: 'ソフト'),
    DollFaceStyle(id: 'sharp', labelKo: '샤프', labelEn: 'Sharp', labelJa: 'シャープ'),
    DollFaceStyle(id: 'monolid', labelKo: '모던', labelEn: 'Modern', labelJa: 'モダン'),
    DollFaceStyle(id: 'forties', labelKo: '젠틀', labelEn: 'Gentle', labelJa: 'ジェントル'),
  ];

  static List<DollFaceStyle> forGender({required bool male}) => male ? DollFaceStyle.male : female;
}
