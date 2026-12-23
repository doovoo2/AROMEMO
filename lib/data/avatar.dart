import 'package:material_ui/material_ui.dart';

import 'models.dart';

enum AvatarSilhouette { feminine, neutral, masculine }

/// 의상 갈래 45종(여성형 15 · 남성형 15 · 중성 15). 저장된 룩 id가 없을 때 어떤 종이인형 옷을 입힐지 고르는 데 씁니다.
enum AvatarOutfit {
  // 여성형
  officeBlouse(AvatarSilhouette.feminine),
  knitDress(AvatarSilhouette.feminine),
  puffDress(AvatarSilhouette.feminine),
  trenchJeans(AvatarSilhouette.feminine),
  balletCore(AvatarSilhouette.feminine),
  athleisure(AvatarSilhouette.feminine),
  preppyVest(AvatarSilhouette.feminine),
  denimMini(AvatarSilhouette.feminine),
  slipCardigan(AvatarSilhouette.feminine),
  paddingWide(AvatarSilhouette.feminine),
  tweedSet(AvatarSilhouette.feminine),
  y2kCargo(AvatarSilhouette.feminine),
  oversizedShirt(AvatarSilhouette.feminine),
  sweatPleats(AvatarSilhouette.feminine),
  longCoat(AvatarSilhouette.feminine),
  // 남성형
  shirtSlacks(AvatarSilhouette.masculine),
  suit(AvatarSilhouette.masculine),
  hoodieJogger(AvatarSilhouette.masculine),
  sweatJeans(AvatarSilhouette.masculine),
  denimJacket(AvatarSilhouette.masculine),
  leatherJacket(AvatarSilhouette.masculine),
  cableKnit(AvatarSilhouette.masculine),
  trenchCoat(AvatarSilhouette.masculine),
  gorpcore(AvatarSilhouette.masculine),
  runningCrew(AvatarSilhouette.masculine),
  teeShorts(AvatarSilhouette.masculine),
  cityBoy(AvatarSilhouette.masculine),
  varsity(AvatarSilhouette.masculine),
  amekaji(AvatarSilhouette.masculine),
  longCoatKnit(AvatarSilhouette.masculine),
  // 중성
  hoodieWide(AvatarSilhouette.neutral),
  sweatSet(AvatarSilhouette.neutral),
  denimSet(AvatarSilhouette.neutral),
  graphicCargo(AvatarSilhouette.neutral),
  blokecore(AvatarSilhouette.neutral),
  knitVest(AvatarSilhouette.neutral),
  coachJacket(AvatarSilhouette.neutral),
  fleeceCargo(AvatarSilhouette.neutral),
  workJacket(AvatarSilhouette.neutral),
  longPadding(AvatarSilhouette.neutral),
  overalls(AvatarSilhouette.neutral),
  stripeTee(AvatarSilhouette.neutral),
  oversizedBlazer(AvatarSilhouette.neutral),
  campShirt(AvatarSilhouette.neutral),
  shortCoatMuffler(AvatarSilhouette.neutral);

  const AvatarOutfit(this.silhouette);

  final AvatarSilhouette silhouette;

  static List<AvatarOutfit> of(AvatarSilhouette s) => [
    for (final o in values)
      if (o.silhouette == s) o,
  ];

  /// 예전 버전 저장본의 의상 이름을 현재 실루엣에 맞는 의상으로 옮깁니다.
  static AvatarOutfit fromLegacyName(String? raw, AvatarSilhouette s) {
    final exact = values.asNameMap()[raw];
    if (exact != null) return exact;
    return of(s)[switch (raw) {
      'onePiece' => 2,
      'knitPants' => 6,
      'mageCoat' => 4,
      'seer' => 9,
      _ => 0,
    }];
  }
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

/// 뿌리기 기록에 쓰는 '나만의 아바타'(종이인형). 그림은 lib/widgets/paper_doll_avatar.dart가 그립니다.
class Avatar {
  const Avatar({
    this.nickname = '나',
    this.silhouette = AvatarSilhouette.feminine,
    this.skinTone = 1,
    this.hairColor = 1,
    this.outfit = AvatarOutfit.puffDress,
    this.topColor = 2,
    this.bottomColor = 0,
    this.wcStyleId = defaultWcStyleId,
    this.wcHairId,
    this.faceId,
    this.glassesId,
  });

  final String nickname;
  final AvatarSilhouette silhouette;
  final int skinTone;
  final int hairColor;
  final AvatarOutfit outfit;
  final int topColor;
  final int bottomColor;
  final String? wcStyleId;
  final String? wcHairId;

  /// 종이인형 얼굴(이목구비) id. null이면 성별 기본 얼굴(paper_doll_manifest의 dollFaces*).
  final String? faceId;

  /// 종이인형 안경 id(paper_doll_manifest의 dollGlasses). null이면 안경 없음. 앞모습에만 보입니다.
  final String? glassesId;

  Color get skin => _pick(avatarSkinTones, skinTone);
  Color get hairTone => _pick(avatarHairColors, hairColor);
  Color get top => _pick(avatarOutfitColors, topColor);
  Color get bottom => _pick(avatarOutfitColors, bottomColor);

  static Color _pick(List<Color> colors, int i) => colors[i.clamp(0, colors.length - 1)];

  Avatar copyWith({
    String? nickname,
    AvatarSilhouette? silhouette,
    int? skinTone,
    int? hairColor,
    AvatarOutfit? outfit,
    int? topColor,
    int? bottomColor,
    Object? wcStyleId = _sentinel,
    Object? wcHairId = _sentinel,
    Object? faceId = _sentinel,
    Object? glassesId = _sentinel,
  }) => Avatar(
    nickname: nickname ?? this.nickname,
    silhouette: silhouette ?? this.silhouette,
    skinTone: skinTone ?? this.skinTone,
    hairColor: hairColor ?? this.hairColor,
    outfit: outfit ?? this.outfit,
    topColor: topColor ?? this.topColor,
    bottomColor: bottomColor ?? this.bottomColor,
    wcStyleId: identical(wcStyleId, _sentinel) ? this.wcStyleId : wcStyleId as String?,
    wcHairId: identical(wcHairId, _sentinel) ? this.wcHairId : wcHairId as String?,
    faceId: identical(faceId, _sentinel) ? this.faceId : faceId as String?,
    glassesId: identical(glassesId, _sentinel) ? this.glassesId : glassesId as String?,
  );

  Map<String, Object?> toJson() => {
    'nickname': nickname,
    // 예전 버전 앱이 이 저장본이나 백업을 읽을 때 종이인형으로 그리게 하는 값입니다.
    'avatar_style': 'watercolor',
    'silhouette': silhouette.name,
    'skin_tone': skinTone,
    'hair_color': hairColor,
    'outfit': outfit.name,
    'top_color': topColor,
    'bottom_color': bottomColor,
    'wc_style_id': ?wcStyleId,
    'wc_hair_id': ?wcHairId,
    'doll_face': ?faceId,
    'doll_glasses': ?glassesId,
  };

  /// 도트·시그니처 그림체로 저장된 예전 아바타(2026-12-11 이전)도 읽습니다. 그림체·체형·액세서리 값은 버리고
  /// 의상 갈래에 맞는 종이인형 옷을 입힙니다.
  factory Avatar.fromJson(Map<String, dynamic> json) {
    int number(String key, int fallback) => (json[key] as num?)?.toInt() ?? fallback;
    final silhouette =
        AvatarSilhouette.values.asNameMap()[json['silhouette']] ?? AvatarSilhouette.feminine;
    return Avatar(
      nickname: json['nickname'] as String? ?? '나',
      silhouette: silhouette,
      skinTone: number('skin_tone', 1),
      hairColor: number('hair_color', 1),
      outfit: AvatarOutfit.fromLegacyName(json['outfit'] as String?, silhouette),
      topColor: number('top_color', 1),
      bottomColor: number('bottom_color', 0),
      wcStyleId: json['wc_style_id'] as String?,
      wcHairId: json['wc_hair_id'] as String?,
      faceId: json['doll_face'] as String?,
      glassesId: json['doll_glasses'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Avatar &&
      other.nickname == nickname &&
      other.silhouette == silhouette &&
      other.skinTone == skinTone &&
      other.hairColor == hairColor &&
      other.outfit == outfit &&
      other.topColor == topColor &&
      other.bottomColor == bottomColor &&
      other.wcStyleId == wcStyleId &&
      other.wcHairId == wcHairId &&
      other.faceId == faceId &&
      other.glassesId == glassesId;

  @override
  int get hashCode => Object.hash(
    nickname,
    silhouette,
    skinTone,
    hairColor,
    outfit,
    topColor,
    bottomColor,
    wcStyleId,
    wcHairId,
    faceId,
    glassesId,
  );
}

/// 아바타(100×200 가상 캔버스)에서 분사 부위가 놓이는 자리. 인체 맵과 분사 안내 그림이 같은 값을 씁니다.
class AvatarGeometry {
  AvatarGeometry.of(Avatar a) : silhouette = a.silhouette;

  final AvatarSilhouette silhouette;

  Offset anchorOf(BodyPart p) {
    final measured = (silhouette == AvatarSilhouette.masculine ? _dollMale : _dollFemale)[p];
    if (measured != null) return measured;
    // 목·쇄골은 어깨너비에 맞춰 벌어집니다.
    final (neck, collarbone) = switch (silhouette) {
      AvatarSilhouette.feminine => (5.0, 11.2),
      AvatarSilhouette.neutral => (5.9, 11.392),
      AvatarSilhouette.masculine => (6.9, 14.464),
    };
    return switch (p) {
      BodyPart.neckL => Offset(50 - neck, 40.5),
      BodyPart.neckR => Offset(50 + neck, 40.5),
      BodyPart.collarboneL => Offset(50 - collarbone, 48.5),
      BodyPart.collarboneR => Offset(50 + collarbone, 48.5),
      BodyPart.chest => const Offset(50, 59.5),
      BodyPart.abdomen => const Offset(50, 80),
      _ => const Offset(50, 100), // 옷·공중: 그림 위에 자리가 없습니다.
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
}
