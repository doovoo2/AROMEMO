import 'package:material_ui/material_ui.dart' show Color;

import '../core/i18n.dart';
import 'avatar.dart';
import 'avatar_art.dart';
import 'avatar_art_types.dart';
import 'avatar_legacy.dart';

/// 옷 갈래 10종(여성 6 · 남성 4). 꾸미기 화면에서 이 순서로 보입니다.
enum LookCategory {
  feminine('페미닌', '🌸'),
  office('출근룩', '💼'),
  athleisure('애슬레저', '🧘'),
  boyish('보이쉬', '🧢'),
  guest('하객룩', '💐'),
  date('데이트룩', '💕'),
  maleBizCasual('비즈니스 캐주얼', '👔', isMale: true),
  maleCasual('캐주얼', '👕', isMale: true),
  maleSporty('스포티', '🏃', isMale: true),
  maleDandy('댄디', '🧥', isMale: true);

  const LookCategory(this._label, this.emoji, {this.isMale = false});
  final String _label;
  String get label => trData(_label);
  final String emoji;
  final bool isMale;

  static List<LookCategory> forGender({required bool male}) => [
    for (final c in values)
      if (c.isMale == male) c,
  ];
}

/// 옷 한 벌. 그림은 `assets/avatars/outfits/[id].webp`, 딸린 숫자는 [art]입니다.
///
/// 그림이 아직 없는 옷은 목록([all])에 나오지 않습니다. 이름에는 색을 넣지 않습니다(색은 바꿀 수 있음).
class AvatarLook {
  const AvatarLook._(this.id, this.category, this._ko, this._en, this._ja);

  final String id;
  final LookCategory category;
  final String _ko;
  final String _en;
  final String _ja;
  String get label => tr(_ko, _en, _ja);

  bool get male => category.isMale;
  OutfitArt get art => avatarOutfitArt[id]!;
  bool fitsSeason(LookSeason season) => art.seasons.contains(season);

  /// 처음 아바타의 옷. 꾸미기 화면에서 처음 보이는 모습과 같습니다.
  static const defaultId = 'w_rose_puff';

  /// 옷 전부(아직 그림이 없는 것까지).
  static const planned = [
    // 페미닌
    AvatarLook._(defaultId, LookCategory.feminine, '퍼프소매 원피스', 'Puff-sleeve dress', 'パフスリーブワンピース'),
    AvatarLook._(
      'w_butter_pleats',
      LookCategory.feminine,
      '반팔 니트·플리츠',
      'Knit top, pleated skirt',
      '半袖ニット×プリーツ',
    ),
    AvatarLook._(
      'w_lav_blouse',
      LookCategory.feminine,
      '블라우스·롱스커트',
      'Blouse, tiered skirt',
      'ブラウス×ロングスカート',
    ),
    AvatarLook._(
      'w_sky_floral',
      LookCategory.feminine,
      '플라워 롱원피스',
      'Floral maxi dress',
      'フラワーロングワンピース',
    ),
    AvatarLook._(
      'w_cable_skirt',
      LookCategory.feminine,
      '케이블 니트·코듀로이',
      'Cable knit, cord skirt',
      'ケーブルニット×コーデュロイ',
    ),
    // 출근룩
    AvatarLook._('w_beige_blazer', LookCategory.office, '블레이저 셋업', 'Blazer set', 'ブレザーセットアップ'),
    AvatarLook._(
      'w_stripe_shirt',
      LookCategory.office,
      '셔츠·펜슬 스커트',
      'Shirt, pencil skirt',
      'シャツ×ペンシルスカート',
    ),
    AvatarLook._(
      'w_white_tank',
      LookCategory.office,
      '민소매 톱·슬랙스',
      'Tank top, slacks',
      'タンクトップ×スラックス',
    ),
    AvatarLook._('w_trench', LookCategory.office, '트렌치코트', 'Trench coat', 'トレンチコート'),
    AvatarLook._(
      'w_camel_scarf',
      LookCategory.office,
      '롱코트·머플러',
      'Long coat, scarf',
      'ロングコート×マフラー',
    ),
    // 애슬레저
    AvatarLook._(
      'w_lilac_zip',
      LookCategory.athleisure,
      '집업·요가 팬츠',
      'Zip-up, yoga pants',
      'ジップアップ×ヨガパンツ',
    ),
    AvatarLook._('w_grey_sweats', LookCategory.athleisure, '스웨트 셋업', 'Sweat set', 'スウェットセットアップ'),
    AvatarLook._(
      'w_tennis',
      LookCategory.athleisure,
      '폴로·테니스 스커트',
      'Polo, tennis skirt',
      'ポロ×テニススカート',
    ),
    AvatarLook._(
      'w_windbreaker',
      LookCategory.athleisure,
      '바람막이·조거',
      'Windbreaker, joggers',
      'ウインドブレーカー×ジョガー',
    ),
    AvatarLook._('w_pajama', LookCategory.athleisure, '파자마', 'Pajama set', 'パジャマ'),
    // 보이쉬
    AvatarLook._(
      'w_cardigan_jeans',
      LookCategory.boyish,
      '가디건·데님',
      'Cardigan, jeans',
      'カーディガン×デニム',
    ),
    AvatarLook._(
      'w_navy_vneck',
      LookCategory.boyish,
      '브이넥 니트·데님',
      'V-neck knit, jeans',
      'Vネックニット×デニム',
    ),
    AvatarLook._(
      'w_lav_hoodie',
      LookCategory.boyish,
      '후드집업·반바지',
      'Zip hoodie, shorts',
      'ジップパーカー×ショートパンツ',
    ),
    AvatarLook._('w_varsity', LookCategory.boyish, '바시티·카고', 'Varsity jacket, cargos', 'スタジャン×カーゴ'),
    AvatarLook._('w_overalls', LookCategory.boyish, '오버롤', 'Overalls', 'オーバーオール'),
    // 하객룩
    AvatarLook._(
      'w_beige_satin',
      LookCategory.guest,
      '니트·새틴 스커트',
      'Knit, satin skirt',
      'ニット×サテンスカート',
    ),
    AvatarLook._('w_navy_midi', LookCategory.guest, '플레어 미디 원피스', 'Flared midi dress', 'フレアワンピース'),
    AvatarLook._(
      'w_pink_tweed',
      LookCategory.guest,
      '트위드 재킷·스커트',
      'Tweed jacket, skirt',
      'ツイードジャケット×スカート',
    ),
    // 데이트룩
    AvatarLook._('w_burgundy_dress', LookCategory.date, '브이넥 원피스', 'V-neck dress', 'Vネックワンピース'),
    AvatarLook._(
      'w_lace_denim',
      LookCategory.date,
      '레이스 블라우스·데님',
      'Lace blouse, denim skirt',
      'レースブラウス×デニムスカート',
    ),
    AvatarLook._(
      'w_black_knit',
      LookCategory.date,
      '니트 원피스·부츠',
      'Knit dress, boots',
      'ニットワンピース×ブーツ',
    ),
    AvatarLook._(
      'w_pink_cardigan',
      LookCategory.date,
      '가디건·와이드 팬츠',
      'Cardigan, wide pants',
      'カーディガン×ワイドパンツ',
    ),
    // 비즈니스 캐주얼
    AvatarLook._('m_sky_shirt', LookCategory.maleBizCasual, '셔츠·치노', 'Shirt, chinos', 'シャツ×チノ'),
    AvatarLook._(
      'm_grey_blazer',
      LookCategory.maleBizCasual,
      '블레이저·슬랙스',
      'Blazer, slacks',
      'ブレザー×スラックス',
    ),
    AvatarLook._(
      'm_knit_polo',
      LookCategory.maleBizCasual,
      '니트 폴로·슬랙스',
      'Knit polo, slacks',
      'ニットポロ×スラックス',
    ),
    AvatarLook._(
      'm_mac_coat',
      LookCategory.maleBizCasual,
      '맥코트·셔츠',
      'Mac coat, shirt',
      'マックコート×シャツ',
    ),
    // 캐주얼
    AvatarLook._(
      'm_white_tee',
      LookCategory.maleCasual,
      '티셔츠·반바지',
      'T-shirt, shorts',
      'Tシャツ×ショートパンツ',
    ),
    AvatarLook._(
      'm_stripe_tee',
      LookCategory.maleCasual,
      '스트라이프 티·데님',
      'Striped tee, jeans',
      'ボーダーTシャツ×デニム',
    ),
    AvatarLook._(
      'm_denim_jacket',
      LookCategory.maleCasual,
      '데님 재킷·면바지',
      'Denim jacket, chinos',
      'デニムジャケット×チノ',
    ),
    AvatarLook._(
      'm_cable_knit',
      LookCategory.maleCasual,
      '케이블 니트·데님',
      'Cable knit, jeans',
      'ケーブルニット×デニム',
    ),
    AvatarLook._(
      'm_padded',
      LookCategory.maleCasual,
      '숏패딩·스웨트팬츠',
      'Puffer, sweatpants',
      'ショートダウン×スウェットパンツ',
    ),
    AvatarLook._('m_pajama', LookCategory.maleCasual, '파자마', 'Pajama set', 'パジャマ'),
    // 스포티
    AvatarLook._('m_grey_hoodie', LookCategory.maleSporty, '후디·조거', 'Hoodie, joggers', 'パーカー×ジョガー'),
    AvatarLook._('m_track', LookCategory.maleSporty, '트랙 셋업', 'Track suit', 'トラックセットアップ'),
    AvatarLook._(
      'm_running',
      LookCategory.maleSporty,
      '러닝 티·쇼츠',
      'Running tee, shorts',
      'ランニングTシャツ×ショートパンツ',
    ),
    AvatarLook._(
      'm_varsity',
      LookCategory.maleSporty,
      '바시티·데님',
      'Varsity jacket, jeans',
      'スタジャン×デニム',
    ),
    // 댄디
    AvatarLook._(
      'm_charcoal_coat',
      LookCategory.maleDandy,
      '코트·터틀넥',
      'Coat, turtleneck',
      'コート×タートルネック',
    ),
    AvatarLook._('m_navy_suit', LookCategory.maleDandy, '수트·넥타이', 'Suit and tie', 'スーツ×ネクタイ'),
    AvatarLook._(
      'm_camel_coat',
      LookCategory.maleDandy,
      '롱코트·부츠',
      'Long coat, boots',
      'ロングコート×ブーツ',
    ),
    AvatarLook._('m_navy_blazer', LookCategory.maleDandy, '더블 블레이저', 'Double blazer', 'ダブルブレザー'),
  ];

  /// 그림이 있는 옷 전부.
  static final List<AvatarLook> all = [
    for (final l in planned)
      if (avatarOutfitArt.containsKey(l.id)) l,
  ];

  static final Map<String, AvatarLook> _byId = {for (final l in all) l.id: l};
  static final Map<String, LookCategory> _plannedCategory = {
    for (final l in planned) l.id: l.category,
  };

  static AvatarLook? byId(String? id) => _byId[id];

  static List<AvatarLook> forCategory(LookCategory category) => [
    for (final l in all)
      if (l.category == category) l,
  ];

  /// [avatar]가 입은 옷. 옛 옷 id는 비슷한 지금 옷으로, 모르는 id는 같은 갈래(없으면 같은 성별)의 첫 옷으로 봅니다.
  static AvatarLook of(Avatar avatar) {
    final id = lookIdFromLegacy(avatar.lookId) ?? avatar.lookId;
    final exact = _byId[id];
    if (exact != null) return exact;
    final category = _plannedCategory[id];
    final male = category?.isMale ?? avatar.male;
    return all.firstWhere(
      (l) => l.category == category,
      orElse: () => all.firstWhere((l) => l.male == male),
    );
  }
}

/// 머리 모양. 얼굴마다 따로 그려서, 얼굴에 따라 고를 수 있는 것이 다릅니다([forFace]).
class HairStyle {
  const HairStyle._(this.id, this._label, this._kin);

  final String id;
  final String _label;
  String get label => trData(_label);

  /// 이 머리가 없는 얼굴에서 대신 쓸 비슷한 머리(가까운 것부터).
  final String _kin;

  static const women = [
    HairStyle._('long_straight', '긴 생머리', 'half_up long_scurl layered_ccurl'),
    HairStyle._('long_scurl', '긴 S컬', 'half_up layered_ccurl hush_medium long_straight'),
    HairStyle._('layered_ccurl', '레이어드 C컬', 'hush_medium long_scurl half_up'),
    HairStyle._('hush_medium', '허쉬컷 미디엄', 'layered_ccurl ccurl_bob long_scurl'),
    HairStyle._('half_up', '반묶음', 'long_straight long_scurl'),
    HairStyle._('short_straight', '태슬컷', 'ccurl_bob french_bob leaf_short'),
    HairStyle._('ccurl_bob', 'C컬 단발', 'short_straight french_bob hush_medium'),
    HairStyle._('french_bob', '프렌치 웨이브 단발', 'ccurl_bob short_straight leaf_short'),
    HairStyle._('leaf_short', '리프 숏컷', 'pixie french_bob short_straight ccurl_bob'),
    HairStyle._('pixie', '픽시컷', 'leaf_short french_bob short_straight ccurl_bob'),
    HairStyle._('hippie_perm', '히피펌', 'afro long_scurl hush_medium'),
    HairStyle._('high_ponytail', '포니테일', 'half_up high_bun low_bun'),
    HairStyle._('low_bun', '로우번', 'high_bun high_ponytail'),
    HairStyle._('high_bun', '하이번', 'low_bun high_ponytail'),
    HairStyle._('side_braid', '사이드 브레이드', 'twin_braids high_ponytail half_up'),
    HairStyle._('twin_braids', '양갈래 브레이드', 'side_braid high_ponytail half_up'),
    HairStyle._('afro', '아프로', 'hippie_perm french_bob'),
    HairStyle._('box_braids', '박스 브레이드', 'locs long_straight side_braid'),
    HairStyle._('locs', '로크스', 'box_braids hippie_perm long_scurl'),
    HairStyle._('hijab', '히잡', 'low_bun'),
  ];

  static const men = [
    HairStyle._('dandy_short', '댄디컷', 'two_block comma short_crop'),
    HairStyle._('comma', '쉼표머리', 'two_block dandy_short slick_back'),
    HairStyle._('two_block', '투블럭', 'comma dandy_short slick_back short_crop'),
    HairStyle._('soft_perm', '소프트 펌', 'wolf dandy_short two_block twists'),
    HairStyle._('wolf', '울프컷', 'medium_layered soft_perm man_bun'),
    HairStyle._('slick_back', '올백', 'comma two_block short_crop'),
    HairStyle._('short_crop', '크롭컷', 'buzz dandy_short two_block'),
    HairStyle._('buzz', '버즈컷', 'short_crop taper_coils'),
    HairStyle._('medium_layered', '중단발 레이어드', 'wolf man_bun soft_perm'),
    HairStyle._('man_bun', '맨번', 'medium_layered slick_back wolf'),
    HairStyle._('high_top', '하이탑 페이드', 'taper_coils soft_perm short_crop'),
    HairStyle._('taper_coils', '테이퍼 코일', 'short_crop soft_perm buzz'),
    HairStyle._('twists', '트위스트', 'taper_coils soft_perm'),
    HairStyle._('locs_short', '쇼트 로크스', 'twists medium_layered soft_perm'),
  ];

  static List<HairStyle> forGender({required bool male}) => male ? men : women;

  /// 이 얼굴로 그린 머리.
  static List<HairStyle> forFace(FaceStyle face) => [
    for (final h in forGender(male: face.male))
      if (avatarHeadArt.containsKey(headKey(face, h.id))) h,
  ];

  static final Map<String, HairStyle> _byId = {
    for (final h in [...men, ...women]) h.id: h,
  };
  static HairStyle? byId(String? id) => _byId[id];

  /// [face]에서 [id]에 가장 가까운 머리. 없거나 모르는 id면 그 얼굴의 첫 머리.
  static HairStyle nearest(FaceStyle face, String? id) {
    final have = {for (final h in forFace(face)) h.id: h};
    final wanted = _byId[id];
    if (wanted != null) {
      for (final k in [wanted.id, ...wanted._kin.split(' ')]) {
        if (have[k] case final hit?) return hit;
      }
    }
    return have[face.firstHair] ?? have.values.first;
  }
}

/// `avatarHeadArt`의 열쇠.
String headKey(FaceStyle face, String hairId) => '${face.male ? 'm' : 'w'}_${face.id}__$hairId';

/// 얼굴 13명(여성 8 · 남성 5). [firstHair]는 그 얼굴을 처음 고를 때의 머리입니다.
class FaceStyle {
  const FaceStyle._(this.id, this.firstHair, this._ko, this._en, this._ja, {this.male = false});

  final String id;
  final String firstHair;
  final String _ko;
  final String _en;
  final String _ja;
  final bool male;
  String get label => tr(_ko, _en, _ja);

  /// 그린 그대로의 피부 단계.
  int get skin => avatarHeadArt[headKey(this, HairStyle.forFace(this).first.id)]!.skin;

  static const women = [
    FaceStyle._('classic', 'long_scurl', '클래식', 'Classic', 'クラシック'),
    FaceStyle._('monolid', 'short_straight', '모던', 'Modern', 'モダン'),
    FaceStyle._('forties', 'hush_medium', '그레이스', 'Grace', 'グレース'),
    FaceStyle._('soft', 'long_straight', '소프트', 'Soft', 'ソフト'),
    FaceStyle._('cute', 'hippie_perm', '러블리', 'Lovely', 'ラブリー'),
    FaceStyle._('mature', 'long_scurl', '카밍', 'Calm', 'カーム'),
    FaceStyle._('chic', 'box_braids', '시크', 'Chic', 'シック'),
    FaceStyle._('warm', 'hijab', '웜', 'Warm', 'ウォーム'),
  ];

  static const men = [
    FaceStyle._('clean', 'soft_perm', '클린', 'Clean', 'クリーン', male: true),
    FaceStyle._('forties', 'buzz', '젠틀', 'Gentle', 'ジェントル', male: true),
    FaceStyle._('soft', 'two_block', '소프트', 'Soft', 'ソフト', male: true),
    FaceStyle._('sharp', 'medium_layered', '샤프', 'Sharp', 'シャープ', male: true),
    FaceStyle._('bold', 'taper_coils', '볼드', 'Bold', 'ボールド', male: true),
  ];

  static List<FaceStyle> forGender({required bool male}) => male ? men : women;

  /// [avatar]의 얼굴(모르는 얼굴이면 그 성별의 첫 얼굴).
  static FaceStyle of(Avatar avatar) {
    final faces = forGender(male: AvatarLook.of(avatar).male);
    return faces.firstWhere((f) => f.id == avatar.faceId, orElse: () => faces.first);
  }
}

/// 수염 네 가지(수염 없음은 null). 남성 얼굴마다 따로 그려 두었고, 머리 모양과는 상관없이 얹힙니다.
const avatarBeards = ['stubble', 'moustache', 'goatee', 'full'];

/// 안경 네 가지: 클래식 뿔테 · 오벌 뿔테 · 보스턴 금속테 · 사각 금속테. 모양은 `glassesShapes`에 있습니다.
const avatarGlasses = ['square_acetate', 'oval_acetate', 'round_metal', 'square_metal'];

/// 안경테의 색. [spots]가 있으면 두 색이 섞인 호피이고, [clear]가 클수록 비칩니다.
typedef FrameColor = ({Color color, Color? spots, double clear});

/// 안경마다 고를 수 있는 테의 색(맨 앞이 처음 색). 번호로 저장하므로 뒤에만 더합니다.
const avatarFrameColors = <String, List<FrameColor>>{
  'square_acetate': _acetateColors,
  'oval_acetate': _acetateColors,
  'round_metal': _metalColors,
  'square_metal': _metalColors,
};

/// 블랙 · 호피 · 다크 브라운 · 투명 · 스모크 그레이 · 체리
const _acetateColors = <FrameColor>[
  (color: Color(0xFF232024), spots: null, clear: 0),
  (color: Color(0xFFB06A34), spots: Color(0xFF3A2018), clear: 0),
  (color: Color(0xFF5A3626), spots: null, clear: 0),
  (color: Color(0xFFDCCDB2), spots: null, clear: 0.62),
  (color: Color(0xFF6B6A70), spots: null, clear: 0.45),
  (color: Color(0xFF8A2432), spots: null, clear: 0.3),
];

/// 골드 · 실버 · 로즈골드 · 건메탈 · 블랙 · 와인
const _metalColors = <FrameColor>[
  (color: Color(0xFFA87C36), spots: null, clear: 0),
  (color: Color(0xFF85888F), spots: null, clear: 0),
  (color: Color(0xFFB56F62), spots: null, clear: 0),
  (color: Color(0xFF4F5258), spots: null, clear: 0),
  (color: Color(0xFF2B282B), spots: null, clear: 0),
  (color: Color(0xFF7E3440), spots: null, clear: 0),
];

/// 처음 시작할 때 고르는 완성 룩. 옷·머리·얼굴·피부·머리색을 한 번에 입힙니다.
/// 여러 피부색·머리 질감·나이·머리 가리개가 고루 보이도록 골랐습니다.
class StarterLook {
  const StarterLook._(
    this.lookId,
    this.faceId,
    this.hairId,
    this.skinTone,
    this.hairColor, {
    this.beardId,
    this.glassesId,
  });

  final String lookId;
  final String faceId;
  final String hairId;
  final int skinTone;
  final int hairColor;
  final String? beardId;
  final String? glassesId;

  AvatarLook get look => AvatarLook.byId(lookId)!;

  /// [base](이름 등)에 이 룩을 입힌 아바타.
  Avatar applyTo(Avatar base) => base.copyWith(
    male: look.male,
    lookId: lookId,
    topColor: Avatar.asDrawn,
    bottomColor: Avatar.asDrawn,
    faceId: faceId,
    hairId: hairId,
    skinTone: skinTone,
    hairColor: hairColor,
    beardId: beardId,
    glassesId: glassesId,
    glassesColor: 0,
  );

  static const planned = [
    StarterLook._('w_rose_puff', 'classic', 'long_scurl', 1, 1),
    StarterLook._('w_cardigan_jeans', 'monolid', 'short_straight', 0, 0),
    StarterLook._('w_navy_midi', 'soft', 'long_straight', 0, 3),
    StarterLook._('w_lav_hoodie', 'chic', 'box_braids', 5, 0),
    StarterLook._('w_trench', 'forties', 'hush_medium', 1, 1, glassesId: 'round_metal'),
    StarterLook._('w_burgundy_dress', 'warm', 'hijab', 2, 5),
    StarterLook._('w_white_tank', 'mature', 'long_scurl', 3, 0),
    StarterLook._('w_navy_vneck', 'cute', 'hippie_perm', 3, 0),
    StarterLook._('m_sky_shirt', 'clean', 'soft_perm', 1, 0),
    StarterLook._('m_grey_hoodie', 'bold', 'taper_coils', 5, 0),
    StarterLook._('m_navy_suit', 'soft', 'two_block', 2, 2),
    StarterLook._(
      'm_charcoal_coat',
      'forties',
      'buzz',
      2,
      0,
      beardId: 'stubble',
      glassesId: 'square_acetate',
    ),
  ];

  static final List<StarterLook> all = [
    for (final s in planned)
      if (AvatarLook.byId(s.lookId) != null) s,
  ];
}

/// 지금 계절(한국·일본·미국·유럽 모두 북반구라 달로 정합니다).
LookSeason lookSeasonNow() => switch (DateTime.now().month) {
  3 || 4 || 5 => LookSeason.spring,
  6 || 7 || 8 => LookSeason.summer,
  9 || 10 || 11 => LookSeason.fall,
  _ => LookSeason.winter,
};

/// 입은 옷의 상의·하의 색 번호(그린 그대로면 그 그림에 가장 가까운 번호).
({int top, int bottom}) wornColorsOf(Avatar avatar) {
  final art = AvatarLook.of(avatar).art;
  return (
    top: art.topLab == null || avatar.topColor < 0 ? art.top : avatar.topColor,
    bottom: art.bottomLab == null || avatar.bottomColor < 0 ? art.bottom : avatar.bottomColor,
  );
}
