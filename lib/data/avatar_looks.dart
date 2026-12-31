import 'package:material_ui/material_ui.dart' show Color;

import '../core/i18n.dart';
import '../core/i18n_outfits_en.dart';
import 'avatar.dart';
import 'avatar_art.dart';
import 'avatar_art_types.dart';
import 'avatar_legacy.dart';

/// 옷 갈래 13종(여성 8 · 남성 5). 꾸미기 화면에서 이 순서로 보입니다.
enum LookCategory {
  daily('데일리', '👖'),
  minimal('미니멀', '🤍'),
  office('출근룩', '💼'),
  date('데이트룩', '💕'),
  street('스트릿', '🧢'),
  athletic('애슬레틱', '🧘'),
  guest('하객룩', '💐'),
  rest('휴식·여행', '🏖️'),
  maleBizCasual('비즈니스 캐주얼', '👔', isMale: true),
  maleCasual('캐주얼', '👕', isMale: true),
  maleStreet('스트릿', '🧢', isMale: true),
  maleAthletic('애슬레틱', '🏃', isMale: true),
  maleDandy('댄디', '🧥', isMale: true);

  const LookCategory(this._label, this.emoji, {this.isMale = false});
  final String _label;

  /// '미니멀'은 향수 해시태그에도 있어(영어 'minimal') 옷 이름 사전을 먼저 봅니다.
  String get label => L.isEn ? kOutfitsEn[_label] ?? _label : trData(_label);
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
  static const defaultId = 'w_cardigan_jeans';

  /// 옷 전부(아직 그림이 없는 것까지).
  static const planned = [
    // 데일리
    AvatarLook._(defaultId, LookCategory.daily, '가디건·데님', 'Cardigan, jeans', 'カーディガン×デニム'),
    AvatarLook._(
      'w_balloon_tee',
      LookCategory.daily,
      '박시 티·벌룬 데님',
      'Boxy tee, balloon jeans',
      'ボックスTシャツ×バルーンデニム',
    ),
    AvatarLook._(
      'w_stripe_wide',
      LookCategory.daily,
      '스트라이프 티·와이드 데님',
      'Striped tee, wide jeans',
      'ボーダーTシャツ×ワイドデニム',
    ),
    AvatarLook._(
      'w_denim_maxi',
      LookCategory.daily,
      '크롭 스웨트·데님 맥시',
      'Crop sweatshirt, denim maxi',
      'クロップスウェット×デニムマキシ',
    ),
    AvatarLook._(
      'w_half_zip_knit',
      LookCategory.daily,
      '하프집업 니트·데님',
      'Half-zip knit, jeans',
      'ハーフジップニット×デニム',
    ),
    AvatarLook._('w_knit_polo', LookCategory.daily, '크롭 니트 폴로', 'Crop knit polo', 'クロップニットポロ'),
    AvatarLook._(
      'w_barn_jacket',
      LookCategory.daily,
      '반 재킷·데님',
      'Barn jacket, jeans',
      'バーンジャケット×デニム',
    ),
    AvatarLook._(
      'w_rugby',
      LookCategory.daily,
      '럭비 셔츠·버뮤다',
      'Rugby shirt, bermudas',
      'ラガーシャツ×バミューダ',
    ),
    AvatarLook._(
      'w_navy_vneck',
      LookCategory.daily,
      '브이넥 니트·데님',
      'V-neck knit, jeans',
      'Vネックニット×デニム',
    ),
    AvatarLook._(
      'w_shirt_jorts',
      LookCategory.daily,
      '오버 셔츠·버뮤다 데님',
      'Big shirt, denim bermudas',
      'オーバーシャツ×デニムバミューダ',
    ),
    AvatarLook._(
      'w_parachute',
      LookCategory.daily,
      '슬림 티·파라슈트 팬츠',
      'Slim tee, parachute pants',
      'スリムTシャツ×パラシュートパンツ',
    ),
    AvatarLook._(
      'w_lav_hoodie',
      LookCategory.daily,
      '후드집업·반바지',
      'Zip hoodie, shorts',
      'ジップパーカー×ショートパンツ',
    ),
    AvatarLook._('w_knit_vest', LookCategory.daily, '니트 베스트·셔츠', 'Knit vest, shirt', 'ニットベスト×シャツ'),
    AvatarLook._('w_fleece', LookCategory.daily, '플리스·코듀로이', 'Fleece, cord pants', 'フリース×コーデュロイ'),
    AvatarLook._(
      'w_crop_puffer',
      LookCategory.daily,
      '크롭 패딩·와이드 데님',
      'Crop puffer, wide jeans',
      'クロップダウン×ワイドデニム',
    ),
    AvatarLook._(
      'w_duffle',
      LookCategory.daily,
      '더플코트·와이드 팬츠',
      'Duffle coat, wide pants',
      'ダッフルコート×ワイドパンツ',
    ),
    // 미니멀
    AvatarLook._(
      'w_grey_pleats',
      LookCategory.minimal,
      '슬림 톱·와이드 슬랙스',
      'Slim top, wide slacks',
      'スリムトップス×ワイドスラックス',
    ),
    AvatarLook._(
      'w_slip_tee',
      LookCategory.minimal,
      '티셔츠·슬립 스커트',
      'Tee, slip skirt',
      'Tシャツ×スリップスカート',
    ),
    AvatarLook._(
      'w_white_tank',
      LookCategory.minimal,
      '민소매 톱·슬랙스',
      'Tank top, slacks',
      'タンクトップ×スラックス',
    ),
    AvatarLook._(
      'w_ivory_setup',
      LookCategory.minimal,
      '셔츠 재킷 셋업',
      'Shirt-jacket set',
      'シャツジャケットセットアップ',
    ),
    AvatarLook._(
      'w_big_shirt',
      LookCategory.minimal,
      '오버 셔츠·맥시 스커트',
      'Big shirt, maxi skirt',
      'オーバーシャツ×マキシスカート',
    ),
    AvatarLook._(
      'w_barrel_knit',
      LookCategory.minimal,
      '터틀넥·배럴 팬츠',
      'Turtleneck, barrel pants',
      'タートルネック×バレルパンツ',
    ),
    AvatarLook._(
      'w_capri_slim',
      LookCategory.minimal,
      '슬리브리스·슬림 카프리',
      'Sleeveless knit, slim capris',
      'ノースリーブニット×スリムカプリ',
    ),
    AvatarLook._('w_knit_maxi', LookCategory.minimal, '니트 맥시 셋업', 'Knit maxi set', 'ニットマキシセットアップ'),
    AvatarLook._(
      'w_oat_knitset',
      LookCategory.minimal,
      '보트넥 니트 셋업',
      'Boat-neck knit set',
      'ボートネックニットセットアップ',
    ),
    AvatarLook._(
      'w_black_knit',
      LookCategory.minimal,
      '니트 원피스·부츠',
      'Knit dress, boots',
      'ニットワンピース×ブーツ',
    ),
    AvatarLook._(
      'w_suede_mini',
      LookCategory.minimal,
      '목폴라·울 미니',
      'Mock neck, wool mini',
      'モックネック×ウールミニ',
    ),
    AvatarLook._(
      'w_camel_scarf',
      LookCategory.minimal,
      '롱코트·머플러',
      'Long coat, scarf',
      'ロングコート×マフラー',
    ),
    AvatarLook._(
      'w_mono_coat',
      LookCategory.minimal,
      '오버 울코트·터틀넥',
      'Wool coat, turtleneck',
      'ウールコート×タートルネック',
    ),
    // 출근룩
    AvatarLook._('w_beige_blazer', LookCategory.office, '블레이저 셋업', 'Blazer set', 'ブレザーセットアップ'),
    AvatarLook._(
      'w_poplin_tuck',
      LookCategory.office,
      '포플린 셔츠·와이드 팬츠',
      'Poplin shirt, wide pants',
      'ポプリンシャツ×ワイドパンツ',
    ),
    AvatarLook._(
      'w_crop_blazer',
      LookCategory.office,
      '크롭 블레이저·슬랙스',
      'Crop blazer, slacks',
      'クロップブレザー×スラックス',
    ),
    AvatarLook._(
      'w_vest_slacks',
      LookCategory.office,
      '테일러드 베스트 셋업',
      'Tailored vest set',
      'テーラードベストセットアップ',
    ),
    AvatarLook._(
      'w_boxy_crop',
      LookCategory.office,
      '박시 재킷·와이드 슬랙스',
      'Boxy jacket, wide slacks',
      'ボックスジャケット×ワイドスラックス',
    ),
    AvatarLook._(
      'w_knit_pencil',
      LookCategory.office,
      '반팔 니트·H라인 스커트',
      'Knit tee, straight skirt',
      '半袖ニット×Iラインスカート',
    ),
    AvatarLook._(
      'w_grey_suit',
      LookCategory.office,
      '오버핏 수트·스니커즈',
      'Oversized suit, sneakers',
      'オーバーサイズスーツ×スニーカー',
    ),
    AvatarLook._('w_blazer_denim', LookCategory.office, '블레이저·데님', 'Blazer, jeans', 'ブレザー×デニム'),
    AvatarLook._(
      'w_pinstripe',
      LookCategory.office,
      '숏 가디건·핀스트라이프',
      'Short cardigan, pinstripes',
      'ショートカーディガン×ピンストライプ',
    ),
    AvatarLook._(
      'w_sweater_shirt',
      LookCategory.office,
      '셔츠 레이어드 니트',
      'Sweater over shirt',
      'シャツレイヤードニット',
    ),
    AvatarLook._('w_trench', LookCategory.office, '트렌치코트', 'Trench coat', 'トレンチコート'),
    AvatarLook._(
      'w_crop_trench',
      LookCategory.office,
      '크롭 트렌치·와이드 팬츠',
      'Crop trench, wide pants',
      'クロップトレンチ×ワイドパンツ',
    ),
    // 데이트룩
    AvatarLook._(
      'w_cable_mini',
      LookCategory.date,
      '케이블 가디건·롱부츠',
      'Cable cardigan, tall boots',
      'ケーブルカーディガン×ロングブーツ',
    ),
    AvatarLook._(
      'w_twin_knit',
      LookCategory.date,
      '트윈 니트·와이드 팬츠',
      'Twin knit, wide pants',
      'ツインニット×ワイドパンツ',
    ),
    AvatarLook._(
      'w_cami_layer',
      LookCategory.date,
      '캐미솔 레이어드·데님',
      'Layered camisole, jeans',
      'キャミレイヤード×デニム',
    ),
    AvatarLook._('w_polka', LookCategory.date, '도트 새틴 스커트', 'Polka-dot satin skirt', 'ドットサテンスカート'),
    AvatarLook._(
      'w_square_denim',
      LookCategory.date,
      '스퀘어넥 니트·데님',
      'Square-neck knit, jeans',
      'スクエアネックニット×デニム',
    ),
    AvatarLook._(
      'w_bubble',
      LookCategory.date,
      '스퀘어넥·벌룬 스커트',
      'Square neck, bubble skirt',
      'スクエアネック×バルーンスカート',
    ),
    AvatarLook._('w_peplum', LookCategory.date, '페플럼 톱·데님', 'Peplum top, jeans', 'ペプラムトップス×デニム'),
    AvatarLook._(
      'w_rib_maxi',
      LookCategory.date,
      '슬리브리스 니트 맥시',
      'Sleeveless knit maxi',
      'ノースリーブニットマキシ',
    ),
    AvatarLook._(
      'w_off_shoulder',
      LookCategory.date,
      '오프숄더 니트·와이드 데님',
      'Off-shoulder knit, wide jeans',
      'オフショルニット×ワイドデニム',
    ),
    AvatarLook._(
      'w_beige_satin',
      LookCategory.date,
      '니트·새틴 스커트',
      'Knit, satin skirt',
      'ニット×サテンスカート',
    ),
    AvatarLook._(
      'w_suede_slip',
      LookCategory.date,
      '스웨이드 재킷·새틴 스커트',
      'Suede jacket, satin skirt',
      'スエードジャケット×サテンスカート',
    ),
    AvatarLook._(
      'w_cable_skirt',
      LookCategory.date,
      '케이블 니트·코듀로이',
      'Cable knit, cord skirt',
      'ケーブルニット×コーデュロイ',
    ),
    AvatarLook._(
      'w_leather_mini',
      LookCategory.date,
      '오버 니트·레더 스커트',
      'Big knit, leather skirt',
      'オーバーニット×レザースカート',
    ),
    AvatarLook._(
      'w_mini_boots',
      LookCategory.date,
      '미니 원피스·롱부츠',
      'Mini dress, tall boots',
      'ミニワンピース×ロングブーツ',
    ),
    // 스트릿
    AvatarLook._(
      'w_track_jacket',
      LookCategory.street,
      '트랙 재킷·배기 데님',
      'Track jacket, baggy jeans',
      'トラックジャケット×バギーデニム',
    ),
    AvatarLook._('w_denim_set', LookCategory.street, '데님 셋업', 'Denim set', 'デニムセットアップ'),
    AvatarLook._(
      'w_hoodie_biker',
      LookCategory.street,
      '오버 후디·바이커 쇼츠',
      'Big hoodie, biker shorts',
      'オーバーパーカー×バイカーショーツ',
    ),
    AvatarLook._(
      'w_jersey_skirt',
      LookCategory.street,
      '저지 티·새틴 스커트',
      'Jersey tee, satin skirt',
      'ジャージーTシャツ×サテンスカート',
    ),
    AvatarLook._(
      'w_cargo_skirt',
      LookCategory.street,
      '크롭 후디·카고 스커트',
      'Crop hoodie, cargo skirt',
      'クロップパーカー×カーゴスカート',
    ),
    AvatarLook._('w_varsity', LookCategory.street, '바시티·카고', 'Varsity jacket, cargos', 'スタジャン×カーゴ'),
    AvatarLook._(
      'w_raglan',
      LookCategory.street,
      '래글런 티·카펜터 데님',
      'Raglan tee, carpenter jeans',
      'ラグランTシャツ×ペインターデニム',
    ),
    AvatarLook._(
      'w_ringer',
      LookCategory.street,
      '링거 티·버뮤다 데님',
      'Ringer tee, denim bermudas',
      'リンガーTシャツ×デニムバミューダ',
    ),
    AvatarLook._(
      'w_layer_tee',
      LookCategory.street,
      '레이어드 티·카펜터 팬츠',
      'Layered tee, work pants',
      'レイヤードTシャツ×ペインターパンツ',
    ),
    AvatarLook._(
      'w_moto',
      LookCategory.street,
      '바이커 재킷·와이드 데님',
      'Biker jacket, wide jeans',
      'ライダースジャケット×ワイドデニム',
    ),
    AvatarLook._(
      'w_leather_blazer',
      LookCategory.street,
      '레더 블레이저·데님',
      'Leather blazer, jeans',
      'レザーブレザー×デニム',
    ),
    AvatarLook._(
      'w_bomber',
      LookCategory.street,
      '보머 재킷·플리츠 미니',
      'Bomber, pleated mini',
      'ボンバージャケット×プリーツミニ',
    ),
    AvatarLook._(
      'w_shell',
      LookCategory.street,
      '고프코어 셸 재킷',
      'Gorpcore shell jacket',
      'ゴープコアシェルジャケット',
    ),
    AvatarLook._(
      'w_puffer_vest',
      LookCategory.street,
      '패딩 베스트·후디',
      'Puffer vest, hoodie',
      'ダウンベスト×パーカー',
    ),
    AvatarLook._(
      'w_shearling',
      LookCategory.street,
      '무스탕·데님',
      'Shearling jacket, jeans',
      'ムートンジャケット×デニム',
    ),
    AvatarLook._(
      'w_long_puffer',
      LookCategory.street,
      '롱패딩·스웨트',
      'Long puffer, sweats',
      'ロングダウン×スウェット',
    ),
    // 애슬레틱
    AvatarLook._(
      'w_yoga_set',
      LookCategory.athletic,
      '요가 탱크·레깅스',
      'Yoga tank, leggings',
      'ヨガタンク×レギンス',
    ),
    AvatarLook._(
      'w_zip_leggings',
      LookCategory.athletic,
      '집업·레깅스',
      'Training zip, leggings',
      'ジップアップ×レギンス',
    ),
    AvatarLook._(
      'w_wrap_pilates',
      LookCategory.athletic,
      '필라테스 랩 가디건',
      'Pilates wrap cardigan',
      'ピラティスラップカーディガン',
    ),
    AvatarLook._(
      'w_flare_yoga',
      LookCategory.athletic,
      '트레이닝 톱·플레어 팬츠',
      'Training top, flare pants',
      'トレーニングトップス×フレアパンツ',
    ),
    AvatarLook._(
      'w_gym_mauve',
      LookCategory.athletic,
      '짐 티셔츠·레깅스',
      'Gym tee, leggings',
      'ジムTシャツ×レギンス',
    ),
    AvatarLook._(
      'w_biker_set',
      LookCategory.athletic,
      '탱크·바이커 쇼츠',
      'Tank, biker shorts',
      'タンク×バイカーショーツ',
    ),
    AvatarLook._(
      'w_run_set',
      LookCategory.athletic,
      '러닝 티·쇼츠',
      'Running tee, shorts',
      'ランニングTシャツ×ショートパンツ',
    ),
    AvatarLook._(
      'w_run_tights',
      LookCategory.athletic,
      '하프집업·러닝 타이츠',
      'Half-zip, running tights',
      'ハーフジップ×ランニングタイツ',
    ),
    AvatarLook._(
      'w_sweat_leggings',
      LookCategory.athletic,
      '오버 스웨트·레깅스',
      'Big sweatshirt, leggings',
      'オーバースウェット×レギンス',
    ),
    AvatarLook._(
      'w_tennis',
      LookCategory.athletic,
      '폴로·테니스 스커트',
      'Polo, tennis skirt',
      'ポロ×テニススカート',
    ),
    AvatarLook._('w_golf', LookCategory.athletic, '골프 톱·스커트', 'Golf top, skirt', 'ゴルフトップス×スカート'),
    AvatarLook._(
      'w_windbreaker',
      LookCategory.athletic,
      '바람막이·조거',
      'Windbreaker, joggers',
      'ウインドブレーカー×ジョガー',
    ),
    AvatarLook._(
      'w_anorak',
      LookCategory.athletic,
      '아노락·바이커 쇼츠',
      'Anorak, bike shorts',
      'アノラック×バイカーショーツ',
    ),
    // 하객룩
    AvatarLook._(
      'w_silk_shirt',
      LookCategory.guest,
      '새틴 셔츠·와이드 슬랙스',
      'Satin shirt, wide slacks',
      'サテンシャツ×ワイドスラックス',
    ),
    AvatarLook._(
      'w_square_maxi',
      LookCategory.guest,
      '스퀘어넥 롱 원피스',
      'Square-neck long dress',
      'スクエアネックロングワンピース',
    ),
    AvatarLook._(
      'w_drape_top',
      LookCategory.guest,
      '드레이프 톱·롱스커트',
      'Drape top, long skirt',
      'ドレープトップス×ロングスカート',
    ),
    AvatarLook._(
      'w_crepe_satin',
      LookCategory.guest,
      '크롭 재킷·새틴 롱스커트',
      'Crop jacket, satin maxi',
      'クロップジャケット×サテンロング',
    ),
    AvatarLook._(
      'w_vest_skirt',
      LookCategory.guest,
      '베스트·롱스커트 투피스',
      'Vest, long skirt set',
      'ベスト×ロングスカート',
    ),
    AvatarLook._('w_jumpsuit', LookCategory.guest, '와이드 점프수트', 'Wide-leg jumpsuit', 'ワイドジャンプスーツ'),
    AvatarLook._('w_tweed_mini', LookCategory.guest, '트위드 미니 셋업', 'Tweed mini set', 'ツイードミニセットアップ'),
    AvatarLook._(
      'w_blazer_satin',
      LookCategory.guest,
      '블레이저·새틴 팬츠',
      'Blazer, satin pants',
      'ブレザー×サテンパンツ',
    ),
    // 휴식·여행
    AvatarLook._('w_waffle', LookCategory.rest, '와플 라운지웨어', 'Waffle lounge set', 'ワッフルラウンジウェア'),
    AvatarLook._(
      'w_travel_knit',
      LookCategory.rest,
      '니트 트래블 셋업',
      'Knit travel set',
      'ニットトラベルセットアップ',
    ),
    AvatarLook._('w_linen_resort', LookCategory.rest, '리넨 리조트룩', 'Linen resort look', 'リネンリゾートルック'),
    AvatarLook._(
      'w_gauze_dress',
      LookCategory.rest,
      '거즈 맥시 원피스',
      'Gauze maxi dress',
      'ガーゼマキシワンピース',
    ),
    AvatarLook._('w_grey_sweats', LookCategory.rest, '스웨트 셋업', 'Sweat set', 'スウェットセットアップ'),
    AvatarLook._(
      'w_sweat_shorts',
      LookCategory.rest,
      '스웨트·쇼츠 홈웨어',
      'Sweatshirt, sweat shorts',
      'スウェット×ショートパンツ',
    ),
    AvatarLook._('w_pajama', LookCategory.rest, '파자마', 'Pajama set', 'パジャマ'),
    AvatarLook._(
      'w_gingham',
      LookCategory.rest,
      '깅엄 반팔 파자마',
      'Gingham short pajamas',
      'ギンガム半袖パジャマ',
    ),
    // 비즈니스 캐주얼
    AvatarLook._('m_sky_shirt', LookCategory.maleBizCasual, '셔츠·치노', 'Shirt, chinos', 'シャツ×チノ'),
    AvatarLook._(
      'm_knit_slacks',
      LookCategory.maleBizCasual,
      '니트·와이드 슬랙스',
      'Knit, wide slacks',
      'ニット×ワイドスラックス',
    ),
    AvatarLook._(
      'm_vest_shirt',
      LookCategory.maleBizCasual,
      '니트 베스트·셔츠',
      'Knit vest, shirt',
      'ニットベスト×シャツ',
    ),
    AvatarLook._(
      'm_grey_blazer',
      LookCategory.maleBizCasual,
      '블레이저·슬랙스',
      'Blazer, slacks',
      'ブレザー×スラックス',
    ),
    AvatarLook._(
      'm_brown_setup',
      LookCategory.maleBizCasual,
      '릴랙스 셋업',
      'Relaxed suit set',
      'リラックスセットアップ',
    ),
    AvatarLook._(
      'm_camp_shirt',
      LookCategory.maleBizCasual,
      '반팔 셔츠·슬랙스',
      'Short-sleeve shirt, slacks',
      '半袖シャツ×スラックス',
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
      'm_big_tee',
      LookCategory.maleCasual,
      '오버핏 티·와이드 데님',
      'Oversized tee, wide jeans',
      'オーバーTシャツ×ワイドデニム',
    ),
    AvatarLook._(
      'm_cardigan',
      LookCategory.maleCasual,
      '청키 가디건·와이드 팬츠',
      'Chunky cardigan, wide pants',
      'チャンキーカーディガン×ワイドパンツ',
    ),
    AvatarLook._(
      'm_half_zip',
      LookCategory.maleCasual,
      '하프집업 니트·데님',
      'Half-zip knit, jeans',
      'ハーフジップニット×デニム',
    ),
    AvatarLook._(
      'm_denim_jacket',
      LookCategory.maleCasual,
      '데님 재킷·면바지',
      'Denim jacket, chinos',
      'デニムジャケット×チノ',
    ),
    AvatarLook._(
      'm_linen_bermuda',
      LookCategory.maleCasual,
      '리넨 셔츠·버뮤다',
      'Linen shirt, bermudas',
      'リネンシャツ×バミューダ',
    ),
    AvatarLook._(
      'm_white_tee',
      LookCategory.maleCasual,
      '티셔츠·반바지',
      'T-shirt, shorts',
      'Tシャツ×ショートパンツ',
    ),
    AvatarLook._(
      'm_rugby',
      LookCategory.maleCasual,
      '럭비 셔츠·와이드 치노',
      'Rugby shirt, wide chinos',
      'ラガーシャツ×ワイドチノ',
    ),
    AvatarLook._(
      'm_fleece',
      LookCategory.maleCasual,
      '플리스·코듀로이',
      'Fleece, cord pants',
      'フリース×コーデュロイ',
    ),
    AvatarLook._(
      'm_padded',
      LookCategory.maleCasual,
      '숏패딩·스웨트팬츠',
      'Puffer, sweatpants',
      'ショートダウン×スウェットパンツ',
    ),
    AvatarLook._(
      'm_long_puffer',
      LookCategory.maleCasual,
      '롱패딩·후디',
      'Long puffer, hoodie',
      'ロングダウン×パーカー',
    ),
    AvatarLook._('m_pajama', LookCategory.maleCasual, '파자마', 'Pajama set', 'パジャマ'),
    // 스트릿
    AvatarLook._(
      'm_cargo_hoodie',
      LookCategory.maleStreet,
      '오버 후디·카고',
      'Big hoodie, cargos',
      'オーバーパーカー×カーゴ',
    ),
    AvatarLook._(
      'm_track_retro',
      LookCategory.maleStreet,
      '레트로 트랙·데님',
      'Retro track top, jeans',
      'レトロトラック×デニム',
    ),
    AvatarLook._(
      'm_layer_tee',
      LookCategory.maleStreet,
      '레이어드 티·카펜터 데님',
      'Layered tee, carpenter jeans',
      'レイヤードTシャツ×ペインターデニム',
    ),
    AvatarLook._(
      'm_work_jacket',
      LookCategory.maleStreet,
      '워크 재킷·와이드 팬츠',
      'Work jacket, wide pants',
      'ワークジャケット×ワイドパンツ',
    ),
    AvatarLook._(
      'm_jorts',
      LookCategory.maleStreet,
      '박시 티·롱 데님 쇼츠',
      'Boxy tee, long jorts',
      'ボックスTシャツ×デニムバミューダ',
    ),
    AvatarLook._(
      'm_leather',
      LookCategory.maleStreet,
      '레더 재킷·데님',
      'Leather jacket, jeans',
      'レザージャケット×デニム',
    ),
    AvatarLook._(
      'm_shell',
      LookCategory.maleStreet,
      '셸 재킷·파라슈트 팬츠',
      'Shell jacket, parachute pants',
      'シェルジャケット×パラシュートパンツ',
    ),
    AvatarLook._(
      'm_varsity',
      LookCategory.maleStreet,
      '바시티·데님',
      'Varsity jacket, jeans',
      'スタジャン×デニム',
    ),
    // 애슬레틱
    AvatarLook._(
      'm_gym',
      LookCategory.maleAthletic,
      '짐 슬리브리스·타이츠',
      'Gym tank, tights',
      'ジムタンク×タイツ',
    ),
    AvatarLook._(
      'm_running',
      LookCategory.maleAthletic,
      '러닝 티·쇼츠',
      'Running tee, shorts',
      'ランニングTシャツ×ショートパンツ',
    ),
    AvatarLook._(
      'm_yoga',
      LookCategory.maleAthletic,
      '요가 티·테이퍼드 팬츠',
      'Yoga tee, tapered pants',
      'ヨガTシャツ×テーパードパンツ',
    ),
    AvatarLook._(
      'm_tennis',
      LookCategory.maleAthletic,
      '테니스 폴로·쇼츠',
      'Tennis polo, shorts',
      'テニスポロ×ショートパンツ',
    ),
    AvatarLook._(
      'm_run_half',
      LookCategory.maleAthletic,
      '하프집업·러닝 타이츠',
      'Half-zip, running tights',
      'ハーフジップ×ランニングタイツ',
    ),
    AvatarLook._(
      'm_grey_hoodie',
      LookCategory.maleAthletic,
      '후디·조거',
      'Hoodie, joggers',
      'パーカー×ジョガー',
    ),
    AvatarLook._('m_track', LookCategory.maleAthletic, '트랙 셋업', 'Track suit', 'トラックセットアップ'),
    // 댄디
    AvatarLook._('m_navy_suit', LookCategory.maleDandy, '수트·넥타이', 'Suit and tie', 'スーツ×ネクタイ'),
    AvatarLook._(
      'm_suede_trucker',
      LookCategory.maleDandy,
      '스웨이드 재킷·슬랙스',
      'Suede jacket, slacks',
      'スエードジャケット×スラックス',
    ),
    AvatarLook._(
      'm_turtle_wool',
      LookCategory.maleDandy,
      '터틀넥·울 팬츠',
      'Turtleneck, wool pants',
      'タートルネック×ウールパンツ',
    ),
    AvatarLook._('m_black_suit', LookCategory.maleDandy, '노타이 수트', 'Suit, no tie', 'ノータイスーツ'),
    AvatarLook._(
      'm_charcoal_coat',
      LookCategory.maleDandy,
      '코트·터틀넥',
      'Coat, turtleneck',
      'コート×タートルネック',
    ),
    AvatarLook._(
      'm_camel_coat',
      LookCategory.maleDandy,
      '롱코트·부츠',
      'Long coat, boots',
      'ロングコート×ブーツ',
    ),
    AvatarLook._(
      'm_peacoat',
      LookCategory.maleDandy,
      '피코트·터틀넥',
      'Pea coat, turtleneck',
      'ピーコート×タートルネック',
    ),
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

/// 모자. 그림 한 장(`assets/avatars/hats`)을 모든 얼굴의 머리 모양 위에 겹쳐 그립니다.
class HatStyle {
  const HatStyle._(this.id, this._ko, this._en, this._ja, this.color, this.lab, this.backLab);

  final String id;
  final String _ko;
  final String _en;
  final String _ja;
  String get label => tr(_ko, _en, _ja);

  /// 처음 쓸 때의 색([avatarOutfitColors]의 번호).
  final int color;

  /// 그림 속 천의 가운데 색(Lab). 앞모습과 뒷모습입니다.
  final List<double> lab;
  final List<double> backLab;

  static const all = [
    HatStyle._('cap', '볼캡', 'Ball cap', 'キャップ', 8, [61.6, -1.5, -18.8], [59, -0.9, -18.3]),
    HatStyle._('beanie', '비니', 'Beanie', 'ニット帽', 7, [57.9, -0.6, -19.6], [56.5, -0.7, -18.9]),
    HatStyle._(
      'bucket',
      '버킷햇',
      'Bucket hat',
      'バケットハット',
      0,
      [62.2, -1.9, -18.8],
      [61.6, -1.4, -18.3],
    ),
  ];

  static HatStyle? byId(String? id) {
    for (final h in all) {
      if (h.id == id) return h;
    }
    return null;
  }
}

/// 머리에 쓰는 것. 모자는 모두에게 있고, 히잡은 머리 그림(얼굴 + 천)을 통째로 바꾸므로 여성 얼굴에만 있습니다.
List<String> headwearFor({required bool male}) => [
  for (final h in HatStyle.all) h.id,
  if (!male) 'hijab',
];

String headwearLabel(String? id) => switch (id) {
  'hijab' => trData('히잡'),
  _ => HatStyle.byId(id)?.label ?? tr('없음', 'None', 'なし'),
};

/// 랜덤이 모자를 씌워도 되는 옷: 편한 차림만, 잠옷은 빼고.
bool suitsHat(AvatarLook look) =>
    const {
      LookCategory.daily,
      LookCategory.street,
      LookCategory.athletic,
      LookCategory.rest,
      LookCategory.maleCasual,
      LookCategory.maleStreet,
      LookCategory.maleAthletic,
    }.contains(look.category) &&
    !const {'w_pajama', 'w_gingham', 'm_pajama'}.contains(look.id);

/// [id]를 처음 쓸 때의 색 번호.
int firstHeadwearColor(String? id) => HatStyle.byId(id)?.color ?? Avatar.hijabDrawnColor;

/// 지금 보이는 머리와 그 색: 히잡을 썼으면 히잡, 아니면 머리 모양(모자를 써도 머리는 보입니다).
({String id, int color}) shownHeadOf(Avatar a) {
  final face = FaceStyle.of(a);
  if (a.headwearId == 'hijab' && !face.male) return (id: 'hijab', color: a.headwearColor);
  return (id: HairStyle.nearest(face, a.hairId).id, color: a.hairColor);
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
    FaceStyle._('warm', 'long_straight', '웜', 'Warm', 'ウォーム'),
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
    this.headwearId,
  });

  final String lookId;
  final String faceId;
  final String hairId;
  final int skinTone;
  final int hairColor;
  final String? beardId;
  final String? glassesId;
  final String? headwearId;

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
    headwearId: headwearId,
    headwearColor: Avatar.hijabDrawnColor,
  );

  static const planned = [
    StarterLook._('w_cardigan_jeans', 'classic', 'long_scurl', 1, 1),
    StarterLook._('w_cable_mini', 'monolid', 'short_straight', 0, 0),
    StarterLook._('w_twin_knit', 'soft', 'long_straight', 0, 3),
    StarterLook._('w_lav_hoodie', 'chic', 'box_braids', 5, 0),
    StarterLook._('w_trench', 'forties', 'hush_medium', 1, 1, glassesId: 'round_metal'),
    StarterLook._('w_knit_maxi', 'warm', 'long_straight', 2, 1, headwearId: 'hijab'),
    StarterLook._('w_white_tank', 'mature', 'long_scurl', 3, 0),
    StarterLook._('w_yoga_set', 'cute', 'hippie_perm', 3, 0),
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
