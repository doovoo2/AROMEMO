import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// 피부 여섯 단계의 견본색(그림에서 잰 밝은 살색). 실제로 옮기는 색 표는 `avatarToneArt`에 있습니다.
const avatarSkinTones = <Color>[
  Color(0xFFF6C8A8),
  Color(0xFFEFBB98),
  Color(0xFFE3AC82),
  Color(0xFFD9946A),
  Color(0xFFC57E5A),
  Color(0xFFAB6849),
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

/// 뿌리기 기록에 쓰는 '나만의 아바타'. 그림은 lib/widgets/avatar_sprite.dart가 그리고,
/// 옷·머리·얼굴 목록은 lib/data/avatar_looks.dart에 있습니다.
class Avatar {
  const Avatar({
    this.nickname = '나',
    this.male = false,
    this.lookId,
    this.topColor = asDrawn,
    this.bottomColor = asDrawn,
    this.faceId,
    this.hairId,
    this.skinTone = 1,
    this.hairColor = 1,
    this.beardId,
    this.glassesId,
    this.glassesColor = 0,
    this.headwearId,
    this.headwearColor = hijabDrawnColor,
    this.filledIn = false,
  });

  /// 옷 색 번호 대신 쓰는 값: 그린 그대로의 색.
  static const asDrawn = -1;

  /// 히잡을 그린 그대로의 색([avatarHairColors]의 번호).
  static const hijabDrawnColor = 5;

  final String nickname;

  /// 남성 옷을 입었는지. 옷을 모를 때(아주 옛 기록) 어느 쪽 옷을 입힐지도 이 값으로 정합니다.
  final bool male;

  /// 옷 id. null이거나 모르는 값이면 [AvatarLook.of]가 비슷한 옷을 고릅니다.
  final String? lookId;

  /// 상의(원피스면 옷 전체)·하의 색: [asDrawn] 또는 [avatarOutfitColors]의 번호.
  final int topColor;
  final int bottomColor;

  /// 얼굴 id. null이면 성별의 첫 얼굴.
  final String? faceId;

  /// 머리 모양 id. 그 얼굴에 없는 머리면 비슷한 것으로 그립니다.
  final String? hairId;
  final int skinTone;
  final int hairColor;

  /// 수염 id. null이면 수염 없음. 남성 얼굴의 앞모습에만 보입니다.
  final String? beardId;

  /// 안경 id. null이면 안경 없음. 앞모습에만 보입니다.
  final String? glassesId;

  /// 안경테의 색(`avatarFrameColors`에서 그 안경의 몇 번째 색인지).
  final int glassesColor;

  /// 머리에 쓴 것(`headwearFor`). 모자는 머리 모양 위에 겹치고, 히잡은 [hairId] 대신 보입니다.
  /// 벗으면(null) 원래 머리로 돌아갑니다.
  final String? headwearId;

  /// 머리에 쓴 것의 색(히잡은 [avatarHairColors], 모자는 [avatarOutfitColors]의 번호). 머리색과 따로 기억합니다.
  final int headwearColor;

  /// 아바타를 꾸미기 전에 쓴 기록에 나중에 채운 모습인지. 그날 입은 옷이 아니라 스티커에서 세지 않습니다.
  /// 보이는 모습과는 상관없어 같은 아바타인지 견줄 때는 보지 않습니다.
  final bool filledIn;

  Avatar copyWith({
    String? nickname,
    bool? male,
    String? lookId,
    int? topColor,
    int? bottomColor,
    Object? faceId = _sentinel,
    Object? hairId = _sentinel,
    int? skinTone,
    int? hairColor,
    Object? beardId = _sentinel,
    Object? glassesId = _sentinel,
    int? glassesColor,
    Object? headwearId = _sentinel,
    int? headwearColor,
    bool? filledIn,
  }) => Avatar(
    nickname: nickname ?? this.nickname,
    male: male ?? this.male,
    lookId: lookId ?? this.lookId,
    topColor: topColor ?? this.topColor,
    bottomColor: bottomColor ?? this.bottomColor,
    faceId: identical(faceId, _sentinel) ? this.faceId : faceId as String?,
    hairId: identical(hairId, _sentinel) ? this.hairId : hairId as String?,
    skinTone: skinTone ?? this.skinTone,
    hairColor: hairColor ?? this.hairColor,
    beardId: identical(beardId, _sentinel) ? this.beardId : beardId as String?,
    glassesId: identical(glassesId, _sentinel) ? this.glassesId : glassesId as String?,
    glassesColor: glassesColor ?? this.glassesColor,
    headwearId: identical(headwearId, _sentinel) ? this.headwearId : headwearId as String?,
    headwearColor: headwearColor ?? this.headwearColor,
    filledIn: filledIn ?? this.filledIn,
  );

  /// 열쇠 이름은 예전 저장본·백업과 같습니다(옛 아바타도 그대로 읽습니다).
  Map<String, Object?> toJson() => {
    'nickname': nickname,
    'silhouette': male ? 'masculine' : 'feminine',
    'wc_style_id': ?lookId,
    'top_color': topColor,
    'bottom_color': bottomColor,
    'doll_face': ?faceId,
    'wc_hair_id': ?hairId,
    'skin_tone': skinTone,
    'hair_color': hairColor,
    'beard': ?beardId,
    'doll_glasses': ?glassesId,
    'glasses_color': glassesColor,
    'headwear': ?headwearId,
    'headwear_color': headwearColor,
    if (filledIn) 'filled_in': true,
  };

  factory Avatar.fromJson(Map<String, dynamic> json) {
    int number(String key, int fallback) => (json[key] as num?)?.toInt() ?? fallback;
    // 2026-12-30까지는 히잡을 머리 모양의 하나로, 그 색을 머리색으로 저장했습니다.
    final hair = json['wc_hair_id'] as String?, covered = hair == 'hijab';
    return Avatar(
      nickname: json['nickname'] as String? ?? '나',
      male: json['silhouette'] == 'masculine',
      lookId: json['wc_style_id'] as String?,
      topColor: number('top_color', asDrawn),
      bottomColor: number('bottom_color', asDrawn),
      faceId: json['doll_face'] as String?,
      hairId: covered ? null : hair,
      skinTone: number('skin_tone', 1),
      hairColor: covered ? 1 : number('hair_color', 1),
      beardId: json['beard'] as String?,
      glassesId: json['doll_glasses'] as String?,
      glassesColor: number('glasses_color', 0),
      headwearId: covered ? hair : json['headwear'] as String?,
      headwearColor: number(covered ? 'hair_color' : 'headwear_color', hijabDrawnColor),
      filledIn: json['filled_in'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Avatar &&
      other.nickname == nickname &&
      other.male == male &&
      other.lookId == lookId &&
      other.topColor == topColor &&
      other.bottomColor == bottomColor &&
      other.faceId == faceId &&
      other.hairId == hairId &&
      other.skinTone == skinTone &&
      other.hairColor == hairColor &&
      other.beardId == beardId &&
      other.glassesId == glassesId &&
      other.glassesColor == glassesColor &&
      other.headwearId == headwearId &&
      other.headwearColor == headwearColor;

  @override
  int get hashCode => Object.hash(
    nickname,
    male,
    lookId,
    topColor,
    bottomColor,
    faceId,
    hairId,
    skinTone,
    hairColor,
    beardId,
    glassesId,
    glassesColor,
    headwearId,
    headwearColor,
  );
}

/// 아바타(100×200 가상 캔버스)에서 분사 부위가 놓이는 자리. 인체 맵과 분사 안내 그림이 같은 값을 씁니다.
///
/// 옷 그림은 모두 같은 자세라 옷이 바뀌어도 자리는 같습니다. 값은 그림(608×1216)에서 잰 것이고, 머리카락부터 발목까지는 뒷모습 그림의 자리입니다.
class AvatarGeometry {
  AvatarGeometry.of(Avatar a) : male = a.male;

  final bool male;

  Offset anchorOf(BodyPart p) => (male ? _man : _woman)[p] ?? const Offset(50, 100);

  static const _woman = <BodyPart, Offset>{
    BodyPart.earL: Offset(41.6, 23.2),
    BodyPart.earR: Offset(58, 23.2),
    BodyPart.neckL: Offset(45.3, 33.4),
    BodyPart.neckR: Offset(54.3, 33.4),
    BodyPart.collarboneL: Offset(41, 39.4),
    BodyPart.collarboneR: Offset(59, 39.4),
    BodyPart.chest: Offset(49.4, 50.6),
    BodyPart.abdomen: Offset(48.6, 73.4),
    BodyPart.elbowL: Offset(30.4, 69.6),
    BodyPart.elbowR: Offset(70, 69.6),
    BodyPart.wristL: Offset(27.4, 96.6),
    BodyPart.wristR: Offset(68.8, 96.6),
    BodyPart.hair: Offset(50, 14),
    BodyPart.nape: Offset(50, 33.4),
    BodyPart.lowerBack: Offset(50, 75),
    BodyPart.kneeBackL: Offset(41.2, 140.6),
    BodyPart.kneeBackR: Offset(58.8, 140.6),
    BodyPart.ankleL: Offset(42.2, 178),
    BodyPart.ankleR: Offset(57.6, 178),
  };

  static const _man = <BodyPart, Offset>{
    BodyPart.earL: Offset(41, 23),
    BodyPart.earR: Offset(59, 23),
    BodyPart.neckL: Offset(45.4, 33.6),
    BodyPart.neckR: Offset(54.6, 33.6),
    BodyPart.collarboneL: Offset(40, 39.6),
    BodyPart.collarboneR: Offset(59.6, 39.6),
    BodyPart.chest: Offset(49.8, 51.4),
    BodyPart.abdomen: Offset(49.4, 76),
    BodyPart.elbowL: Offset(28.8, 71),
    BodyPart.elbowR: Offset(72, 71),
    BodyPart.wristL: Offset(25.4, 96.4),
    BodyPart.wristR: Offset(70, 96.4),
    BodyPart.hair: Offset(50, 13.6),
    BodyPart.nape: Offset(50, 33.6),
    BodyPart.lowerBack: Offset(50, 77),
    BodyPart.kneeBackL: Offset(40, 140.6),
    BodyPart.kneeBackR: Offset(60.2, 140.6),
    BodyPart.ankleL: Offset(40.2, 178),
    BodyPart.ankleR: Offset(59.8, 178),
  };
}
