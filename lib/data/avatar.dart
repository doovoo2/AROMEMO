import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import 'models.dart';

/// 아바타 그림체 모드:
/// - [watercolor]: FFT 수채화 커스텀(실루엣·피부·헤어·의상·컬러 전부 자유롭게 꾸미기)
/// - [preset]: 나노바나나 고화질 시그니처 캐릭터 4종(FFT 수채화 2종 + HD 픽셀 2종)
/// - [pixel]: 도트 직접 꾸미기(48×96 꼬마 도트 + 의상 45종)
enum AvatarStyle {
  watercolor('FFT 수채화', 'Watercolor'),
  preset('시그니처', 'Signature'),
  pixel('도트 꾸미기', 'Pixel dress-up');

  const AvatarStyle(this.labelKo, this.labelEn);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
}

/// 나노바나나로 제작한 고화질 일러스트·픽셀 아바타 프리셋(앞/뒤 페어).
enum AvatarPreset {
  roseBlossom(
    label: '로즈 블로섬',
    caption: '긴 웨이브 · 로즈 원피스',
    styleTag: 'FFT 수채화',
    isWatercolor: true,
    frontAsset: 'assets/avatars/rose_front.webp',
    backAsset: 'assets/avatars/rose_back.webp',
    accentColor: Color(0xFFD88FA0),
  ),
  lavenderMist(
    label: '라벤더 미스트',
    caption: '반묶음 · 크림 블라우스',
    styleTag: 'FFT 수채화',
    isWatercolor: true,
    frontAsset: 'assets/avatars/lavender_front.webp',
    backAsset: 'assets/avatars/lavender_back.webp',
    accentColor: Color(0xFFB39AD8),
  ),
  honeyBob(
    label: '허니 단발',
    caption: 'C컬 단발 · 세이지 스커트',
    styleTag: 'HD 픽셀',
    isWatercolor: false,
    frontAsset: 'assets/avatars/honey_front.webp',
    backAsset: 'assets/avatars/honey_back.webp',
    accentColor: Color(0xFFD49D6A),
  ),
  midnightChic(
    label: '미드나잇 시크',
    caption: '포니테일 · 네이비 슬랙스',
    styleTag: 'HD 픽셀',
    isWatercolor: false,
    frontAsset: 'assets/avatars/chic_front.webp',
    backAsset: 'assets/avatars/chic_back.webp',
    accentColor: Color(0xFF56688A),
  );

  const AvatarPreset({
    required this.label,
    required this.caption,
    required this.styleTag,
    required this.isWatercolor,
    required this.frontAsset,
    required this.backAsset,
    required this.accentColor,
  });

  final String label;
  final String caption;
  final String styleTag;
  final bool isWatercolor;
  final String frontAsset;
  final String backAsset;
  final Color accentColor;

  String assetFor(BodyView view) => view == BodyView.back ? backAsset : frontAsset;
}

enum AvatarSilhouette {
  feminine('여성형', 'Feminine'),
  neutral('중성', 'Neutral'),
  masculine('남성형', 'Masculine');

  const AvatarSilhouette(this.labelKo, this.labelEn);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
}

enum AvatarBuild {
  slim('슬림', 'Slim'),
  regular('보통', 'Regular'),
  sturdy('탄탄', 'Athletic');

  const AvatarBuild(this.labelKo, this.labelEn);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
}

/// 액세서리 장착 부위 슬롯(같은 슬롯은 자동 교체, 다른 슬롯끼리는 자유롭게 중복 착용!).
enum AccessorySlot {
  audio('오디오', 'Audio'),
  ear('귀걸이', 'Earrings'),
  neck('목·넥', 'Neck'),
  hand('손', 'Hands'),
  headwear('모자', 'Hat'),
  eyewear('안경', 'Glasses');

  const AccessorySlot(this.labelKo, this.labelEn);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
}

/// FFT 수채화 아바타에 얹을 수 있는 감성 수채화 액세서리 9종.
enum AvatarAccessory {
  headphones('헤드폰', 'Headphones', '🎧', AccessorySlot.audio),
  airpods('에어팟', 'AirPods', '🤍', AccessorySlot.audio),
  wiredEarphones('줄이어폰', 'Wired earphones', '🎵', AccessorySlot.audio),
  earrings('드롭 귀걸이', 'Drop earrings', '✨', AccessorySlot.ear),
  necklace('진주 목걸이', 'Pearl necklace', '🫧', AccessorySlot.neck),
  scarf('겨울 목도리', 'Winter scarf', '🧣', AccessorySlot.neck),
  gloves('겨울 장갑', 'Winter gloves', '🧤', AccessorySlot.hand),
  beret('울 베레모', 'Wool beret', '🎨', AccessorySlot.headwear),
  glasses('골드 안경', 'Gold glasses', '👓', AccessorySlot.eyewear);

  const AvatarAccessory(this.labelKo, this.labelEn, this.emoji, this.slot);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final String emoji;
  final AccessorySlot slot;
}

/// 직접 꾸미기(수채화·도트 공용) 의상 45종(여성형 15 · 남성형 15 · 중성 15).
enum AvatarOutfit {
  // ── 여성형 15 ──
  officeBlouse('오피스 블라우스', 'Office blouse', AvatarSilhouette.feminine),
  knitDress('니트 원피스', 'Knit dress', AvatarSilhouette.feminine),
  puffDress('퍼프 원피스', 'Puff dress', AvatarSilhouette.feminine),
  trenchJeans('트렌치 데님', 'Trench and denim', AvatarSilhouette.feminine),
  balletCore('발레코어', 'Balletcore', AvatarSilhouette.feminine),
  athleisure('애슬레저', 'Athleisure', AvatarSilhouette.feminine),
  preppyVest('프레피 베스트', 'Preppy vest', AvatarSilhouette.feminine),
  denimMini('데님 미니스커트', 'Denim miniskirt', AvatarSilhouette.feminine),
  slipCardigan('슬립 카디건', 'Slip and cardigan', AvatarSilhouette.feminine),
  paddingWide('숏패딩 와이드', 'Short puffer, wide pants', AvatarSilhouette.feminine),
  tweedSet('트위드 셋업', 'Tweed set', AvatarSilhouette.feminine),
  y2kCargo('Y2K 카고', 'Y2K cargo', AvatarSilhouette.feminine),
  oversizedShirt('오버핏 셔츠', 'Oversized shirt', AvatarSilhouette.feminine),
  sweatPleats('맨투맨 플리츠', 'Sweatshirt and pleats', AvatarSilhouette.feminine),
  longCoat('롱코트', 'Long coat', AvatarSilhouette.feminine),
  // ── 남성형 15 ──
  shirtSlacks('셔츠 슬랙스', 'Shirt and slacks', AvatarSilhouette.masculine),
  suit('수트', 'Suit', AvatarSilhouette.masculine),
  hoodieJogger('후드 조거', 'Hoodie and joggers', AvatarSilhouette.masculine),
  sweatJeans('맨투맨 데님', 'Sweatshirt and denim', AvatarSilhouette.masculine),
  denimJacket('청재킷', 'Denim jacket', AvatarSilhouette.masculine),
  leatherJacket('레더 재킷', 'Leather jacket', AvatarSilhouette.masculine),
  cableKnit('케이블 니트', 'Cable knit', AvatarSilhouette.masculine),
  trenchCoat('트렌치 코트', 'Trench coat', AvatarSilhouette.masculine),
  gorpcore('고프코어', 'Gorpcore', AvatarSilhouette.masculine),
  runningCrew('러닝 크루', 'Running crew', AvatarSilhouette.masculine),
  teeShorts('티셔츠 쇼츠', 'Tee and shorts', AvatarSilhouette.masculine),
  cityBoy('시티보이', 'City boy', AvatarSilhouette.masculine),
  varsity('바시티', 'Varsity', AvatarSilhouette.masculine),
  amekaji('아메카지', 'Amekaji', AvatarSilhouette.masculine),
  longCoatKnit('롱코트 니트', 'Long coat and knit', AvatarSilhouette.masculine),
  // ── 중성 15 ──
  hoodieWide('후드 와이드', 'Hoodie, wide pants', AvatarSilhouette.neutral),
  sweatSet('스웨트 셋업', 'Sweat set', AvatarSilhouette.neutral),
  denimSet('청청 셋업', 'Double denim', AvatarSilhouette.neutral),
  graphicCargo('그래픽 카고', 'Graphic cargo', AvatarSilhouette.neutral),
  blokecore('블록코어', 'Blokecore', AvatarSilhouette.neutral),
  knitVest('니트 베스트', 'Knit vest', AvatarSilhouette.neutral),
  coachJacket('코치 재킷', 'Coach jacket', AvatarSilhouette.neutral),
  fleeceCargo('플리스 카고', 'Fleece and cargo', AvatarSilhouette.neutral),
  workJacket('워크 재킷', 'Work jacket', AvatarSilhouette.neutral),
  longPadding('롱패딩', 'Long puffer', AvatarSilhouette.neutral),
  overalls('오버롤', 'Overalls', AvatarSilhouette.neutral),
  stripeTee('스트라이프 티', 'Striped tee', AvatarSilhouette.neutral),
  oversizedBlazer('오버핏 블레이저', 'Oversized blazer', AvatarSilhouette.neutral),
  campShirt('캠프 셔츠', 'Camp shirt', AvatarSilhouette.neutral),
  shortCoatMuffler('숏코트 머플러', 'Short coat and muffler', AvatarSilhouette.neutral);

  const AvatarOutfit(this.labelKo, this.labelEn, this.silhouette);

  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final AvatarSilhouette silhouette;

  static List<AvatarOutfit> of(AvatarSilhouette s) => [
    for (final o in values)
      if (o.silhouette == s) o,
  ];

  /// 다른 실루엣으로 바꿀 때 같은 순번의 의상으로 대응합니다.
  AvatarOutfit forSilhouette(AvatarSilhouette target) {
    if (silhouette == target) return this;
    final from = of(silhouette);
    final to = of(target);
    final idx = from.indexOf(this);
    return to[idx < 0 || idx >= to.length ? 0 : idx];
  }

  /// 예전 버전 저장본의 의상 이름을 현재 실루엣에 맞는 의상으로 옮깁니다.
  static AvatarOutfit fromLegacyName(String? raw, AvatarSilhouette s) {
    final exact = values.asNameMap()[raw];
    if (exact != null) return exact;
    final list = of(s);
    final idx = switch (raw) {
      'onePiece' => 2,
      'blouseSkirt' => 0,
      'knitPants' => 6,
      'petalRobe' => 0,
      'mageCoat' => 4,
      'seer' => 9,
      _ => 0,
    };
    return list[idx < list.length ? idx : 0];
  }
}

enum HairStyle {
  wave('긴 웨이브', 'Long waves'),
  long('긴 생머리', 'Long straight'),
  halfUp('반묶음', 'Half-up'),
  bob('C컬 단발', 'C-curl bob'),
  ponytail('포니테일', 'Ponytail'),
  bun('올림머리', 'Updo'),
  twinBun('양갈래 번', 'Space buns'),
  short('숏컷', 'Short cut'),
  curly('히피펌', 'Hippie perm'),
  buzz('버즈컷', 'Buzz cut');

  const HairStyle(this.labelKo, this.labelEn);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
}

const avatarSkinTones = <Color>[
  Color(0xFFFFEFE6),
  Color(0xFFFDE0CE),
  Color(0xFFF2C6A7),
  Color(0xFFD9A07D),
  Color(0xFFB07554),
  Color(0xFF7C503A),
];

const avatarHairColors = <Color>[
  Color(0xFF2E2428),
  Color(0xFF5B3D30),
  Color(0xFF8C5F48),
  Color(0xFFC99B72),
  Color(0xFFE0C58E),
  Color(0xFFBC7986),
  Color(0xFF7B659F),
  Color(0xFF4B607D),
  Color(0xFFA9514C),
  Color(0xFFB9B6C6),
];

const avatarOutfitColors = <Color>[
  Color(0xFFFAF5F0),
  Color(0xFFF2C4D4),
  Color(0xFFD88FA8),
  Color(0xFFC9B4E4),
  Color(0xFF9EC0DB),
  Color(0xFFA4C4AC),
  Color(0xFFF3DB98),
  Color(0xFFC69473),
  Color(0xFF3E475D),
  Color(0xFF3A353E),
];

const Object _sentinel = Object();

/// 새 사용자의 기본 룩(종이인형 "로즈 퍼프 원피스"). 편집기에서 처음 보이는 모습과 같습니다.
const defaultWcStyleId = 'fem_rose_orig';

/// 뿌리기 기록에 쓰는 '나만의 아바타'.
/// 체형은 슬림을 기본으로 하며, FFT 수채화 커스텀 · 나노바나나 시그니처 · 도트 직접 꾸미기를 지원합니다.
class Avatar {
  const Avatar({
    this.nickname = '나',
    this.style = AvatarStyle.watercolor,
    this.preset = AvatarPreset.roseBlossom,
    this.silhouette = AvatarSilhouette.feminine,
    this.build = AvatarBuild.slim,
    this.skinTone = 1,
    this.hair = HairStyle.wave,
    this.hairColor = 1,
    this.outfit = AvatarOutfit.puffDress,
    this.topColor = 2,
    this.bottomColor = 0,
    this.accessories = const {},
    this.wcStyleId = defaultWcStyleId,
    this.wcHairId,
    this.faceId,
    this.glassesId,
  });

  final String nickname;
  final AvatarStyle style;
  final AvatarPreset? preset;
  final AvatarSilhouette silhouette;
  final AvatarBuild build;
  final int skinTone;
  final HairStyle hair;
  final int hairColor;
  final AvatarOutfit outfit;
  final int topColor;
  final int bottomColor;
  final Set<AvatarAccessory> accessories;
  final String? wcStyleId;
  final String? wcHairId;

  /// 종이인형 얼굴(이목구비) id. null이면 성별 기본 얼굴(paper_doll_manifest의 dollFaces*).
  final String? faceId;

  /// 종이인형 안경 id(paper_doll_manifest의 dollGlasses). null이면 안경 없음. 앞모습에만 보입니다.
  final String? glassesId;

  /// 실제 렌더링되는 스타일 (`style == preset`인데 `preset == null`이면 도트 꾸미기로 간주).
  AvatarStyle get effectiveStyle =>
      (style == AvatarStyle.preset && preset == null) ? AvatarStyle.pixel : style;

  /// 프리셋 모드일 때만 실제 나노바나나 이미지 프리셋을 씁니다.
  AvatarPreset? get activePreset => effectiveStyle == AvatarStyle.preset ? preset : null;

  /// FFT 수채화 그림체인지(기록 다이어리·배경 장면 스타일을 맞추는 기준).
  bool get usesWatercolorScene =>
      effectiveStyle == AvatarStyle.watercolor ||
      (effectiveStyle == AvatarStyle.preset && (preset?.isWatercolor ?? true));

  Color get skin => avatarSkinTones[_clampIndex(skinTone, avatarSkinTones.length)];
  Color get hairTone => avatarHairColors[_clampIndex(hairColor, avatarHairColors.length)];
  Color get top => avatarOutfitColors[_clampIndex(topColor, avatarOutfitColors.length)];
  Color get bottom => avatarOutfitColors[_clampIndex(bottomColor, avatarOutfitColors.length)];
  Color get themeTint => activePreset?.accentColor ?? top;

  static int _clampIndex(int i, int length) => i < 0 ? 0 : (i >= length ? length - 1 : i);

  /// 같은 부위 슬롯의 기존 액세서리는 교체하고, 이미 착용 중이면 벗깁니다.
  Avatar toggleAccessory(AvatarAccessory item) {
    final next = Set<AvatarAccessory>.from(accessories);
    if (next.contains(item)) {
      next.remove(item);
    } else {
      next.removeWhere((a) => a.slot == item.slot);
      next.add(item);
    }
    return copyWith(accessories: next);
  }

  Avatar copyWith({
    String? nickname,
    AvatarStyle? style,
    Object? preset = _sentinel,
    AvatarSilhouette? silhouette,
    AvatarBuild? build,
    int? skinTone,
    HairStyle? hair,
    int? hairColor,
    AvatarOutfit? outfit,
    int? topColor,
    int? bottomColor,
    Set<AvatarAccessory>? accessories,
    Object? wcStyleId = _sentinel,
    Object? wcHairId = _sentinel,
    Object? faceId = _sentinel,
    Object? glassesId = _sentinel,
  }) {
    final nextPreset = identical(preset, _sentinel) ? this.preset : preset as AvatarPreset?;
    final nextStyle =
        style ??
        (identical(preset, _sentinel)
            ? this.style
            : (nextPreset == null ? AvatarStyle.pixel : AvatarStyle.preset));
    final nextWcStyleId = identical(wcStyleId, _sentinel) ? this.wcStyleId : wcStyleId as String?;
    final nextWcHairId = identical(wcHairId, _sentinel) ? this.wcHairId : wcHairId as String?;
    return Avatar(
      nickname: nickname ?? this.nickname,
      style: nextStyle,
      preset: nextPreset,
      silhouette: silhouette ?? this.silhouette,
      build: build ?? this.build,
      skinTone: skinTone ?? this.skinTone,
      hair: hair ?? this.hair,
      hairColor: hairColor ?? this.hairColor,
      outfit: outfit ?? this.outfit,
      topColor: topColor ?? this.topColor,
      bottomColor: bottomColor ?? this.bottomColor,
      accessories: accessories ?? this.accessories,
      wcStyleId: nextWcStyleId,
      wcHairId: nextWcHairId,
      faceId: identical(faceId, _sentinel) ? this.faceId : faceId as String?,
      glassesId: identical(glassesId, _sentinel) ? this.glassesId : glassesId as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'nickname': nickname,
    'avatar_style': effectiveStyle.name,
    'preset': effectiveStyle == AvatarStyle.pixel
        ? 'custom'
        : (preset?.name ?? AvatarPreset.roseBlossom.name),
    'silhouette': silhouette.name,
    'build': build.name,
    'skin_tone': skinTone,
    'hair': hair.name,
    'hair_color': hairColor,
    'outfit': outfit.name,
    'top_color': topColor,
    'bottom_color': bottomColor,
    'accessories': accessories.map((a) => a.name).toList()..sort(),
    if (wcStyleId != null) 'wc_style_id': wcStyleId,
    if (wcHairId != null) 'wc_hair_id': wcHairId,
    if (faceId != null) 'doll_face': faceId,
    if (glassesId != null) 'doll_glasses': glassesId,
  };

  factory Avatar.fromJson(Map<String, dynamic> json) {
    int number(String key, int fallback) => (json[key] as num?)?.toInt() ?? fallback;
    final silhouette =
        AvatarSilhouette.values.asNameMap()[json['silhouette']] ?? AvatarSilhouette.feminine;
    final rawPreset = json['preset'] as String?;
    final rawStyle = json['avatar_style'] as String?;
    final parsedStyle = AvatarStyle.values.asNameMap()[rawStyle];

    final AvatarPreset? preset = rawPreset == 'custom'
        ? null
        : (AvatarPreset.values.asNameMap()[rawPreset] ?? AvatarPreset.roseBlossom);

    final AvatarStyle style = (parsedStyle == AvatarStyle.preset && rawPreset == 'custom')
        ? AvatarStyle.pixel
        : (parsedStyle ?? (rawPreset == 'custom' ? AvatarStyle.pixel : AvatarStyle.preset));

    final rawAcc = json['accessories'] as List<dynamic>?;
    final accMap = AvatarAccessory.values.asNameMap();
    final accessories = <AvatarAccessory>{
      if (rawAcc != null)
        for (final item in rawAcc)
          if (item is String && accMap.containsKey(item)) accMap[item]!,
    };

    return Avatar(
      nickname: json['nickname'] as String? ?? '나',
      style: style,
      preset: style == AvatarStyle.preset ? (preset ?? AvatarPreset.roseBlossom) : preset,
      silhouette: silhouette,
      build: AvatarBuild.values.asNameMap()[json['build']] ?? AvatarBuild.slim,
      skinTone: number('skin_tone', 1),
      hair: HairStyle.values.asNameMap()[json['hair']] ?? HairStyle.wave,
      hairColor: number('hair_color', 1),
      outfit: AvatarOutfit.fromLegacyName(json['outfit'] as String?, silhouette),
      topColor: number('top_color', 1),
      bottomColor: number('bottom_color', 0),
      accessories: accessories,
      wcStyleId: json['wc_style_id'] as String?,
      wcHairId: json['wc_hair_id'] as String?,
      faceId: json['doll_face'] as String?,
      glassesId: json['doll_glasses'] as String?,
    );
  }

  static bool _sameAccessories(Set<AvatarAccessory> a, Set<AvatarAccessory> b) =>
      a.length == b.length && a.containsAll(b);

  @override
  bool operator ==(Object other) =>
      other is Avatar &&
      other.nickname == nickname &&
      other.effectiveStyle == effectiveStyle &&
      (effectiveStyle == AvatarStyle.pixel
          ? other.activePreset == activePreset
          : other.preset == preset) &&
      other.silhouette == silhouette &&
      other.build == build &&
      other.skinTone == skinTone &&
      other.hair == hair &&
      other.hairColor == hairColor &&
      other.outfit == outfit &&
      other.topColor == topColor &&
      other.bottomColor == bottomColor &&
      other.wcStyleId == wcStyleId &&
      other.wcHairId == wcHairId &&
      other.faceId == faceId &&
      other.glassesId == glassesId &&
      _sameAccessories(other.accessories, accessories);

  @override
  int get hashCode => Object.hash(
    nickname,
    effectiveStyle,
    effectiveStyle == AvatarStyle.pixel ? activePreset : preset,
    silhouette,
    build,
    skinTone,
    hair,
    hairColor,
    outfit,
    topColor,
    bottomColor,
    wcStyleId,
    wcHairId,
    faceId,
    glassesId,
    Object.hashAllUnordered(accessories),
  );
}

/// 아바타 몸의 치수(100×200 가상 캔버스). 그림과 분사 부위 좌표가 같은 값을 씁니다.
/// side −1은 화면 왼쪽(= 거울 앞모습·뒷모습 모두 '내 왼쪽'), +1은 화면 오른쪽입니다.
class AvatarGeometry {
  const AvatarGeometry._({
    required this.style,
    required this.preset,
    required this.buildShift,
    required this.headCenter,
    required this.headRx,
    required this.headRy,
    required this.neckTop,
    required this.neckBottom,
    required this.shoulderY,
    required this.waistY,
    required this.hipY,
    required this.shoulderHalf,
    required this.waistHalf,
    required this.hipHalf,
    required this.legX,
    required this.neckHalf,
    required this.armWidth,
    required this.legWidth,
    this.male = false,
  });

  /// 도트 직접 꾸미기(48×96 꼬마 체형) 전용 치수: 머리(y≈41, r≈22)와 몸통(y=69.5)이 자연스럽게 이어집니다.
  factory AvatarGeometry.pixelOf(Avatar a) => _build(a, AvatarStyle.pixel, null);

  /// FFT 수채화 커스텀(5.5등신) 전용 치수.
  factory AvatarGeometry.watercolorOf(Avatar a) => _build(a, AvatarStyle.watercolor, null);

  factory AvatarGeometry.of(Avatar a) => _build(a, a.effectiveStyle, a.activePreset);

  static AvatarGeometry _build(Avatar a, AvatarStyle style, AvatarPreset? preset) {
    final b = switch (a.build) {
      AvatarBuild.slim => 0.0,
      AvatarBuild.regular => 1.2,
      AvatarBuild.sturdy => 2.8,
    };
    final buildShift = switch (a.build) {
      AvatarBuild.slim => 0.0,
      AvatarBuild.regular => 0.5,
      AvatarBuild.sturdy => 1.2,
    };

    // 여성형 vs 중성 vs 남성형 실루엣 차이를 확실하게 구분합니다.
    final (sh, wa, hi, lx, nh, aw, lw) = switch (a.silhouette) {
      AvatarSilhouette.feminine => (
        14.2 + b,
        10.0 + b * 0.6,
        17.8 + b * 0.6,
        6.8 + b * 0.2,
        3.8 + b * 0.1,
        6.2 + b * 0.25,
        8.6 + b * 0.3,
      ),
      AvatarSilhouette.neutral => (
        17.8 + b,
        14.0 + b * 0.7,
        16.8 + b * 0.6,
        8.2 + b * 0.2,
        4.7 + b * 0.12,
        7.4 + b * 0.28,
        9.6 + b * 0.32,
      ),
      AvatarSilhouette.masculine => (
        22.6 + b,
        17.2 + b * 0.7,
        17.5 + b * 0.6,
        9.8 + b * 0.25,
        5.7 + b * 0.15,
        9.0 + b * 0.3,
        10.6 + b * 0.35,
      ),
    };

    if (style == AvatarStyle.pixel) {
      // 꼬마 도트(48×96): 큰 머리가 y=41.5에 놓이고 목이 60.5→71.5로 짧고 귀엽게 이어짐!
      final (hrx, hry) = switch (a.silhouette) {
        AvatarSilhouette.feminine => (21.2, 21.6),
        AvatarSilhouette.neutral => (21.8, 21.8),
        AvatarSilhouette.masculine => (22.2, 22.0),
      };
      return AvatarGeometry._(
        style: style,
        preset: null,
        buildShift: buildShift,
        headCenter: const Offset(50, 41.5),
        headRx: hrx,
        headRy: hry,
        neckTop: 60.5,
        neckBottom: 71.5,
        shoulderY: 72.0,
        waistY: 101.0,
        hipY: 120.0,
        shoulderHalf: sh,
        waistHalf: wa,
        hipHalf: hi,
        legX: lx,
        neckHalf: nh,
        armWidth: aw,
        legWidth: lw,
      );
    }

    // FFT 수채화 커스텀 및 프리셋(우아한 5.5등신)
    final (hrx, hry) = switch (a.silhouette) {
      AvatarSilhouette.feminine => (12.8, 13.6),
      AvatarSilhouette.neutral => (13.2, 13.8),
      AvatarSilhouette.masculine => (13.6, 14.2),
    };
    return AvatarGeometry._(
      style: style,
      preset: preset,
      buildShift: buildShift,
      headCenter: const Offset(50, 23.5),
      headRx: hrx,
      headRy: hry,
      neckTop: 35.5,
      neckBottom: 46.5,
      shoulderY: 48.0,
      waistY: 86.0,
      hipY: 109.0,
      shoulderHalf: sh,
      waistHalf: wa,
      hipHalf: hi,
      legX: lx,
      neckHalf: nh,
      armWidth: aw,
      legWidth: lw,
      male: a.silhouette == AvatarSilhouette.masculine,
    );
  }

  final AvatarStyle style;

  /// 종이인형 남성 마네킹인지(분사 부위 실측 좌표를 고를 때).
  final bool male;
  final AvatarPreset? preset;
  final double buildShift;
  final Offset headCenter;
  final double headRx;
  final double headRy;
  final double neckTop;
  final double neckBottom;
  final double shoulderY;
  final double waistY;
  final double hipY;
  final double shoulderHalf;
  final double waistHalf;
  final double hipHalf;
  final double legX;
  final double neckHalf;
  final double armWidth;
  final double legWidth;

  bool get _isPixel => style == AvatarStyle.pixel;

  Offset shoulderJoint(double side) => _isPixel
      ? Offset(50 + side * (shoulderHalf - 1.5), 76.5)
      : Offset(50 + side * (shoulderHalf - 1.4), 51.0);

  Offset elbow(double side) => _isPixel
      ? Offset(50 + side * (shoulderHalf + 4.5), 96.5)
      : Offset(50 + side * (shoulderHalf + 5.2), 77.0);

  Offset wrist(double side) => _isPixel
      ? Offset(50 + side * (shoulderHalf + 7.4), 114.5)
      : Offset(50 + side * (shoulderHalf + 11.2), 98.5);

  Offset hand(double side) => _isPixel
      ? Offset(50 + side * (shoulderHalf + 8.0), 119.0)
      : Offset(50 + side * (shoulderHalf + 12.2), 103.5);

  Offset hipJoint(double side) =>
      _isPixel ? Offset(50 + side * legX, 124.0) : Offset(50 + side * legX, 110.0);

  Offset knee(double side) =>
      _isPixel ? Offset(50 + side * legX, 152.0) : Offset(50 + side * (legX - 0.3), 144.0);

  Offset ankle(double side) =>
      _isPixel ? Offset(50 + side * legX, 179.0) : Offset(50 + side * (legX - 0.5), 176.5);

  Offset foot(double side) =>
      _isPixel ? Offset(50 + side * legX, 184.5) : Offset(50 + side * (legX - 0.3), 184.5);

  /// 분사 부위가 아바타 위에 놓이는 자리(100×200 기준).
  Offset anchorOf(BodyPart p) {
    final pr = preset;
    if (pr != null) return _presetAnchorOf(pr, p);
    if (_isPixel) {
      return switch (p) {
        BodyPart.earL => Offset(50 - headRx - 1.0, 44.5),
        BodyPart.earR => Offset(50 + headRx + 1.0, 44.5),
        BodyPart.neckL => Offset(50 - neckHalf - 1.4, 65.5),
        BodyPart.neckR => Offset(50 + neckHalf + 1.4, 65.5),
        BodyPart.collarboneL => Offset(50 - mathMax(11.6, shoulderHalf * 0.62), 74.0),
        BodyPart.collarboneR => Offset(50 + mathMax(11.6, shoulderHalf * 0.62), 74.0),
        BodyPart.chest => const Offset(50, 84.5),
        BodyPart.abdomen => const Offset(50, 99.0),
        BodyPart.elbowL => elbow(-1),
        BodyPart.elbowR => elbow(1),
        BodyPart.wristL => wrist(-1),
        BodyPart.wristR => wrist(1),
        BodyPart.hair => const Offset(50, 26.0),
        BodyPart.nape => const Offset(50, 66.0),
        BodyPart.lowerBack => const Offset(50, 102.0),
        BodyPart.kneeBackL => knee(-1),
        BodyPart.kneeBackR => knee(1),
        BodyPart.ankleL => ankle(-1),
        BodyPart.ankleR => ankle(1),
        BodyPart.clothes || BodyPart.mist => const Offset(50, 100),
      };
    }
    // 종이인형 마네킹에서 실측한 자리(팔·다리·귀·머리·등). 나머지는 아래 공식.
    final measured = (male ? _dollMale : _dollFemale)[p];
    if (measured != null) return measured;
    // FFT 수채화 커스텀(5.5등신)
    return switch (p) {
      BodyPart.earL => Offset(50 - headRx - 0.8, 27.5),
      BodyPart.earR => Offset(50 + headRx + 0.8, 27.5),
      BodyPart.neckL => Offset(50 - neckHalf - 1.2, 40.5),
      BodyPart.neckR => Offset(50 + neckHalf + 1.2, 40.5),
      BodyPart.collarboneL => Offset(50 - mathMax(11.2, shoulderHalf * 0.64), 48.5),
      BodyPart.collarboneR => Offset(50 + mathMax(11.2, shoulderHalf * 0.64), 48.5),
      BodyPart.chest => const Offset(50, 59.5),
      BodyPart.abdomen => Offset(50, waistY - 6.0),
      BodyPart.elbowL => elbow(-1),
      BodyPart.elbowR => elbow(1),
      BodyPart.wristL => wrist(-1),
      BodyPart.wristR => wrist(1),
      BodyPart.hair => const Offset(50, 14.0),
      BodyPart.nape => const Offset(50, 41.0),
      BodyPart.lowerBack => Offset(50, waistY + 2.0),
      BodyPart.kneeBackL => knee(-1),
      BodyPart.kneeBackR => knee(1),
      BodyPart.ankleL => ankle(-1),
      BodyPart.ankleR => ankle(1),
      BodyPart.clothes || BodyPart.mist => const Offset(50, 100),
    };
  }

  /// 종이인형 v2 마네킹(512×1024, 아바타 v2 작업 폴더 masters/out/zones_*.png)에서 잰 분사 부위(100×200 좌표).
  /// 귀: 머리 구역 좌우 끝, 머리 위끝~턱의 68% 높이. 팔꿈치·손목: 그 높이에서 팔 구역 가운데.
  /// 무릎 뒤·발목: 다리 구역 가운데(발목은 발목선 12px 위). 머리카락·목 뒤·허리 뒤: 가운데.
  /// 좌우는 잰 값의 가운데(50)를 기준으로 맞춰 대칭으로 둡니다(차이 0.2 이하).
  static const _dollFemale = <BodyPart, Offset>{
    BodyPart.earL: Offset(50 - 9.2, 27.9),
    BodyPart.earR: Offset(50 + 9.2, 27.9),
    BodyPart.elbowL: Offset(50 - 22.5, 83.2),
    BodyPart.elbowR: Offset(50 + 22.5, 83.2),
    BodyPart.wristL: Offset(50 - 30.1, 102.9),
    BodyPart.wristR: Offset(50 + 30.1, 102.9),
    BodyPart.hair: Offset(50, 21.2),
    BodyPart.nape: Offset(50, 40.6),
    BodyPart.lowerBack: Offset(50, 75.2),
    BodyPart.kneeBackL: Offset(50 - 6.9, 138.1),
    BodyPart.kneeBackR: Offset(50 + 6.9, 138.1),
    BodyPart.ankleL: Offset(50 - 5.6, 167.8),
    BodyPart.ankleR: Offset(50 + 5.6, 167.8),
  };
  static const _dollMale = <BodyPart, Offset>{
    BodyPart.earL: Offset(50 - 8.6, 28.1),
    BodyPart.earR: Offset(50 + 8.6, 28.1),
    BodyPart.elbowL: Offset(50 - 21.6, 79.5),
    BodyPart.elbowR: Offset(50 + 21.6, 79.5),
    BodyPart.wristL: Offset(50 - 22.2, 94.3),
    BodyPart.wristR: Offset(50 + 22.2, 94.3),
    BodyPart.hair: Offset(50, 21.6),
    BodyPart.nape: Offset(50, 38.9),
    BodyPart.lowerBack: Offset(50, 77.1),
    BodyPart.kneeBackL: Offset(50 - 8.9, 140.0),
    BodyPart.kneeBackR: Offset(50 + 8.9, 140.0),
    BodyPart.ankleL: Offset(50 - 8.6, 169.7),
    BodyPart.ankleR: Offset(50 + 8.6, 169.7),
  };

  static double mathMax(double a, double b) => a > b ? a : b;

  /// 512×1024 투명 스프라이트 캘리브레이션 시트에서 실측한 캐릭터별 정밀 대칭 좌표.
  Offset _presetAnchorOf(AvatarPreset pr, BodyPart p) {
    final (
      earDx,
      earY,
      neckDx,
      neckY,
      collarDx,
      collarY,
      chestY,
      abdomenY,
      elbowDx,
      elbowY,
      wristDx,
      wristY,
      hairY,
      napeY,
      lowerBackY,
      kneeDx,
      kneeY,
      ankleDx,
      ankleY,
    ) = switch (pr) {
      AvatarPreset.roseBlossom => (
        13.5,
        29.5,
        5.0,
        40.5,
        11.2,
        48.5,
        59.0,
        74.0,
        22.5,
        76.0,
        31.2,
        96.5,
        23.0,
        42.0,
        75.0,
        7.8,
        136.0,
        6.8,
        174.0,
      ),
      AvatarPreset.lavenderMist => (
        12.8,
        28.5,
        4.8,
        39.5,
        11.2,
        47.5,
        58.5,
        73.0,
        23.2,
        76.0,
        33.0,
        96.5,
        21.0,
        41.0,
        74.0,
        7.4,
        140.0,
        6.4,
        175.0,
      ),
      AvatarPreset.honeyBob => (
        16.0,
        33.0,
        5.4,
        46.5,
        11.8,
        54.5,
        65.5,
        80.5,
        22.2,
        82.0,
        30.2,
        101.5,
        24.0,
        47.0,
        82.0,
        7.8,
        140.0,
        6.8,
        175.0,
      ),
      AvatarPreset.midnightChic => (
        13.2,
        33.0,
        5.2,
        45.5,
        11.4,
        53.5,
        64.5,
        81.0,
        22.2,
        80.0,
        28.2,
        99.5,
        24.0,
        47.0,
        82.0,
        7.8,
        140.0,
        6.8,
        177.0,
      ),
    };

    return switch (p) {
      BodyPart.earL => Offset(50 - earDx, earY),
      BodyPart.earR => Offset(50 + earDx, earY),
      BodyPart.neckL => Offset(50 - neckDx, neckY),
      BodyPart.neckR => Offset(50 + neckDx, neckY),
      BodyPart.collarboneL => Offset(50 - collarDx, collarY),
      BodyPart.collarboneR => Offset(50 + collarDx, collarY),
      BodyPart.chest => Offset(50, chestY),
      BodyPart.abdomen => Offset(50, abdomenY),
      BodyPart.elbowL => Offset(50 - (elbowDx + buildShift), elbowY),
      BodyPart.elbowR => Offset(50 + (elbowDx + buildShift), elbowY),
      BodyPart.wristL => Offset(50 - (wristDx + buildShift), wristY),
      BodyPart.wristR => Offset(50 + (wristDx + buildShift), wristY),
      BodyPart.hair => Offset(50, hairY),
      BodyPart.nape => Offset(50, napeY),
      BodyPart.lowerBack => Offset(50, lowerBackY),
      BodyPart.kneeBackL => Offset(50 - kneeDx, kneeY),
      BodyPart.kneeBackR => Offset(50 + kneeDx, kneeY),
      BodyPart.ankleL => Offset(50 - ankleDx, ankleY),
      BodyPart.ankleR => Offset(50 + ankleDx, ankleY),
      BodyPart.clothes || BodyPart.mist => const Offset(50, 100),
    };
  }
}
