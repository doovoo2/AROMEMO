import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/avatar.dart';
import '../data/models.dart';
import 'pixel_raster.dart';
import 'pixel_sprite.dart';

/// 가상 좌표(100×200) 1칸당 픽셀 수: 48×96 꼬마 도트.
const avatarPixelUnit = 0.48;

// 재질 번호
const _skin = 0;
const _hair = 1;
const _top = 2; // 메인 색
const _bottom = 3; // 포인트 색
const _ink = 4; // 먹색(구두·가죽 재킷·블랙진)
const _leather = 5; // 갈색 가죽
const _metal = 6; // 금색
const _cream = 7; // 아이보리
const _bottomDeep = 8; // 포인트 색을 진하게
const _steel = 9; // 은색(지퍼)
const _buzz = 10;
const _topDeep = 11; // 메인 색을 진하게
const _denim = 12; // 청
const _white = 13; // 흰색
const _camel = 14; // 카멜
const _khaki = 15; // 카키
const _heather = 16; // 회색 멜란지
const _lightDenim = 17; // 연청

/// 도트 아바타 한 장(가상 좌표 100×200 전체). 같은 아바타·시점이면 늘 같은 그림입니다.
PixelImage buildAvatarSprite(Avatar avatar, BodyView view) =>
    _SpriteBuilder(avatar, view == BodyView.back).build();

/// 그림 캐시 키(이름처럼 그림과 상관없는 값은 뺍니다).
String avatarSpriteKey(Avatar a, BodyView view) =>
    '${view == BodyView.back ? 'b' : 'f'}|${a.silhouette.index}|${a.build.index}|'
    '${a.skinTone}|${a.hair.index}|${a.hairColor}|${a.outfit.index}|${a.topColor}|${a.bottomColor}';

final _cache = PixelSpriteCache(64);

PixelSprite avatarSprite(Avatar a, BodyView view) =>
    _cache.get(avatarSpriteKey(a, view), () => buildAvatarSprite(a, view));

/// 100×200 가상 좌표 상자에 도트 아바타를 그립니다. [ground]면 발밑 잔디 타일도 깝니다.
void paintPixelAvatar(
  Canvas canvas,
  Avatar a,
  BodyView view, {
  bool ground = false,
  ColorFilter? colorFilter,
}) {
  const box = Rect.fromLTWH(0, 0, 100, 200);
  if (ground) _cache.get('ground', buildAvatarGround).paint(canvas, box);
  avatarSprite(a, view).paint(canvas, box, colorFilter: colorFilter);
}

/// 발밑 받침: 아이소메트릭 잔디 타일.
PixelImage buildAvatarGround() {
  const unit = avatarPixelUnit;
  final w = (100 * unit).round();
  final h = (200 * unit).round();
  final img = PixelImage(w, h);
  const cx = 50.0;
  const cy = 182.0;
  const hw = 34.0;
  const hh = 12.0;
  const depth = 5.0;
  final kind = Int8List(w * h); // 0 없음, 1 윗면, 2 왼쪽 옆면, 3 오른쪽 옆면
  for (var py = 0; py < h; py++) {
    for (var px = 0; px < w; px++) {
      final x = (px + 0.5) / unit;
      final y = (py + 0.5) / unit;
      final dx = (x - cx).abs() / hw;
      if (dx + (y - cy).abs() / hh <= 1) {
        kind[py * w + px] = 1;
        continue;
      }
      final edge = cy + hh * (1 - dx);
      if (dx <= 1 && y > edge && y <= edge + depth) kind[py * w + px] = x < cx ? 2 : 3;
    }
  }
  for (var py = 0; py < h; py++) {
    for (var px = 0; px < w; px++) {
      final i = py * w + px;
      final k = kind[i];
      if (k == 0) continue;
      int color;
      if (k == 1) {
        final rim = (px > 0 && kind[i - 1] == 0) || (py > 0 && kind[i - w] == 0);
        final tuft = (px * 7 + py * 3) % 11 == 0 || (px * 5 + py * 9) % 13 == 0;
        color = rim ? 0xFF9CB874 : (tuft ? 0xFF66834A : 0xFF7C9C5A);
      } else {
        final lip = py > 0 && kind[i - w] == 1;
        color = lip ? 0xFF66834A : (k == 2 ? 0xFF8B6A4B : 0xFF6E523A);
      }
      img.pixels[i] = color;
    }
  }
  for (var py = 0; py < h; py++) {
    for (var px = 0; px < w; px++) {
      final i = py * w + px;
      if (kind[i] != 0) continue;
      final near =
          (px > 0 && kind[i - 1] != 0) ||
          (px + 1 < w && kind[i + 1] != 0) ||
          (py > 0 && kind[i - w] != 0) ||
          (py + 1 < h && kind[i + w] != 0);
      if (near) img.pixels[i] = tacticsOutline;
    }
  }
  return img;
}

// ── 의상 부품 ─────────────────────────────────────────

/// 안에 입는 윗옷.
enum _Top { tee, shirt, blouse, knit, turtle, sweat, hoodie, cami, square }

/// 윗옷 기장: 크롭, 넣어 입기, 보통, 오버핏.
enum _Hem { crop, tucked, regular, long }

enum _Sleeve { none, short, puff, rolled, long }

/// 윗옷 무늬.
enum _Pattern { none, stripes, check, graphic, cable, dots, logo }

/// 아래옷: 바지 9가지와 치마 5가지.
enum _Bottom {
  slacks,
  jeans,
  skinny,
  wide,
  cargo,
  jogger,
  track,
  leggings,
  shorts,
  mini,
  pleats,
  midi,
  long,
  slip;

  bool get isSkirt => index >= mini.index;
}

/// 겉옷.
enum _Outer {
  none,
  blazer,
  trench,
  coat,
  shortCoat,
  denim,
  leather,
  varsity,
  puffer,
  longPuffer,
  cardigan,
  cropCardigan,
  windbreaker,
  track,
  coach,
  fleece,
  work,
  tweed,
  vest,
  overalls,
}

/// 겉옷 깃.
enum _Collar { none, notch, shirt, rider, stand, rib, round, vneck }

enum _Shoe { sneakers, chunky, runners, loafers, boots, longBoots, maryJanes, heels, slides }

enum _Bag { none, cross, tote, backpack }

enum _Neckwear { none, tie, scarf, chain, pearls }

/// 겉옷 모양: 기장, 어깨·몸판 부풀림, 밑단 퍼짐, 소매 여유, 깃, 앞트임, 립(시보리) 단.
typedef _OuterSpec = ({
  double hem,
  double puff,
  double flare,
  double sleeve,
  _Collar collar,
  bool open,
  bool rib,
});

_OuterSpec _specOf(_Outer o) => switch (o) {
  _Outer.blazer => (
    hem: 124,
    puff: 0.7,
    flare: 1.2,
    sleeve: 0.9,
    collar: _Collar.notch,
    open: true,
    rib: false,
  ),
  _Outer.trench => (
    hem: 160,
    puff: 0.8,
    flare: 6,
    sleeve: 1,
    collar: _Collar.notch,
    open: true,
    rib: false,
  ),
  _Outer.coat => (
    hem: 166,
    puff: 0.8,
    flare: 5,
    sleeve: 1,
    collar: _Collar.notch,
    open: true,
    rib: false,
  ),
  _Outer.shortCoat => (
    hem: 138,
    puff: 0.9,
    flare: 3,
    sleeve: 1,
    collar: _Collar.notch,
    open: true,
    rib: false,
  ),
  _Outer.denim => (
    hem: 110,
    puff: 0.6,
    flare: 0.3,
    sleeve: 0.8,
    collar: _Collar.shirt,
    open: true,
    rib: false,
  ),
  _Outer.leather => (
    hem: 112,
    puff: 0.6,
    flare: 0.3,
    sleeve: 0.8,
    collar: _Collar.rider,
    open: true,
    rib: false,
  ),
  _Outer.varsity => (
    hem: 116,
    puff: 1.2,
    flare: 0,
    sleeve: 1.2,
    collar: _Collar.rib,
    open: false,
    rib: true,
  ),
  _Outer.puffer => (
    hem: 117,
    puff: 3,
    flare: -1,
    sleeve: 2.4,
    collar: _Collar.stand,
    open: false,
    rib: false,
  ),
  _Outer.longPuffer => (
    hem: 172,
    puff: 2.6,
    flare: 2.5,
    sleeve: 2.2,
    collar: _Collar.stand,
    open: false,
    rib: false,
  ),
  _Outer.cardigan => (
    hem: 120,
    puff: 0.5,
    flare: 0.8,
    sleeve: 0.7,
    collar: _Collar.vneck,
    open: true,
    rib: true,
  ),
  _Outer.cropCardigan => (
    hem: 98,
    puff: 0.3,
    flare: 0,
    sleeve: 0.6,
    collar: _Collar.vneck,
    open: false,
    rib: true,
  ),
  _Outer.windbreaker => (
    hem: 124,
    puff: 1.6,
    flare: 1.2,
    sleeve: 1.4,
    collar: _Collar.stand,
    open: false,
    rib: true,
  ),
  _Outer.track => (
    hem: 116,
    puff: 0.6,
    flare: 0,
    sleeve: 0.8,
    collar: _Collar.stand,
    open: false,
    rib: true,
  ),
  _Outer.coach => (
    hem: 121,
    puff: 1.2,
    flare: 1,
    sleeve: 1.2,
    collar: _Collar.shirt,
    open: false,
    rib: false,
  ),
  _Outer.fleece => (
    hem: 119,
    puff: 1.8,
    flare: 1,
    sleeve: 1.6,
    collar: _Collar.stand,
    open: false,
    rib: false,
  ),
  _Outer.work => (
    hem: 121,
    puff: 0.9,
    flare: 1,
    sleeve: 1,
    collar: _Collar.shirt,
    open: true,
    rib: false,
  ),
  _Outer.tweed => (
    hem: 106,
    puff: 0.4,
    flare: 0,
    sleeve: 0.6,
    collar: _Collar.round,
    open: false,
    rib: false,
  ),
  _Outer.vest => (
    hem: 113,
    puff: 0,
    flare: 0.3,
    sleeve: 0,
    collar: _Collar.vneck,
    open: false,
    rib: true,
  ),
  _Outer.none || _Outer.overalls => (
    hem: 0,
    puff: 0,
    flare: 0,
    sleeve: 0,
    collar: _Collar.none,
    open: false,
    rib: false,
  ),
};

/// 의상 한 벌의 설계도. 재질 번호로 색을 고릅니다(메인 색 = _top, 포인트 색 = _bottom).
class _Look {
  const _Look({
    this.top = _Top.tee,
    this.topMat = _top,
    this.hem = _Hem.regular,
    this.sleeve = _Sleeve.long,
    this.pattern = _Pattern.none,
    this.patternMat = _cream,
    this.shirtCollar = false,
    this.bottom = _Bottom.slacks,
    this.bottomMat = _bottom,
    this.dress = false,
    this.pleated = false,
    this.outer = _Outer.none,
    this.outerMat = _top,
    this.sleeveMat,
    this.trimMat = _cream,
    this.closed = false,
    this.shoe = _Shoe.sneakers,
    this.shoeMat = _white,
    this.socks = false,
    this.belt = false,
    this.neckwear = _Neckwear.none,
    this.bag = _Bag.none,
    this.bagMat = _leather,
  });

  final _Top top;
  final int topMat;
  final _Hem hem;
  final _Sleeve sleeve;
  final _Pattern pattern;
  final int patternMat;

  /// 니트 위로 흰 셔츠 깃을 꺼냅니다.
  final bool shirtCollar;
  final _Bottom bottom;
  final int bottomMat;

  /// 윗옷과 치마가 한 벌(원피스).
  final bool dress;

  /// 치마 주름.
  final bool pleated;
  final _Outer outer;
  final int outerMat;
  final int? sleeveMat;

  /// 겉옷 배색: 립 단, 주머니, 테두리, 옆줄.
  final int trimMat;

  /// 단추를 채운 재킷(수트).
  final bool closed;
  final _Shoe shoe;
  final int shoeMat;
  final bool socks;
  final bool belt;
  final _Neckwear neckwear;
  int get neckMat => _bottom;
  final _Bag bag;
  final int bagMat;

  _OuterSpec get spec => _specOf(outer);
  bool get skirt => bottom.isSkirt;

  /// 겉옷이 소매까지 덮는지(조끼·멜빵은 안 덮음).
  bool get outerSleeves => outer != _Outer.none && outer != _Outer.vest && outer != _Outer.overalls;

  /// 긴 치마가 다리를 덮는지.
  bool get coversLegs => bottom == _Bottom.long;

  double get hemY => switch (hem) {
    _Hem.crop => 94,
    _Hem.tucked => 106,
    _Hem.regular => 119,
    _Hem.long => 127,
  };

  /// 모자 달린 옷이면 모자 재질.
  int? get hoodMat => outer == _Outer.windbreaker
      ? outerMat
      : (top == _Top.hoodie && !outerSleeves ? topMat : null);
}

_Look _lookOf(AvatarOutfit o) => switch (o) {
  // ── 여성형 ──
  AvatarOutfit.officeBlouse => const _Look(
    top: _Top.blouse,
    hem: _Hem.tucked,
    belt: true,
    shoe: _Shoe.heels,
    shoeMat: _ink,
  ),
  AvatarOutfit.knitDress => const _Look(
    top: _Top.knit,
    hem: _Hem.tucked,
    pattern: _Pattern.cable,
    dress: true,
    bottom: _Bottom.slip,
    shoe: _Shoe.boots,
    shoeMat: _ink,
    neckwear: _Neckwear.chain,
  ),
  AvatarOutfit.puffDress => const _Look(
    top: _Top.square,
    hem: _Hem.tucked,
    sleeve: _Sleeve.puff,
    pattern: _Pattern.dots,
    dress: true,
    bottom: _Bottom.midi,
    shoe: _Shoe.maryJanes,
    shoeMat: _ink,
    socks: true,
  ),
  AvatarOutfit.trenchJeans => const _Look(
    hem: _Hem.tucked,
    bottom: _Bottom.jeans,
    bottomMat: _denim,
    belt: true,
    outer: _Outer.trench,
    outerMat: _camel,
  ),
  AvatarOutfit.balletCore => const _Look(
    topMat: _cream,
    hem: _Hem.tucked,
    bottom: _Bottom.long,
    outer: _Outer.cropCardigan,
    shoe: _Shoe.maryJanes,
    shoeMat: _top,
  ),
  AvatarOutfit.athleisure => const _Look(
    top: _Top.sweat,
    hem: _Hem.crop,
    bottom: _Bottom.leggings,
    bottomMat: _ink,
    shoe: _Shoe.runners,
    shoeMat: _bottom,
  ),
  AvatarOutfit.preppyVest => const _Look(
    top: _Top.shirt,
    topMat: _white,
    hem: _Hem.tucked,
    bottom: _Bottom.pleats,
    outer: _Outer.vest,
    shoe: _Shoe.loafers,
    shoeMat: _ink,
    socks: true,
  ),
  AvatarOutfit.denimMini => const _Look(
    hem: _Hem.tucked,
    bottom: _Bottom.mini,
    outer: _Outer.denim,
    outerMat: _denim,
    shoe: _Shoe.longBoots,
    shoeMat: _ink,
  ),
  AvatarOutfit.slipCardigan => const _Look(
    top: _Top.cami,
    hem: _Hem.tucked,
    dress: true,
    bottom: _Bottom.slip,
    outer: _Outer.cardigan,
    outerMat: _bottom,
    shoe: _Shoe.heels,
    shoeMat: _ink,
    neckwear: _Neckwear.chain,
  ),
  AvatarOutfit.paddingWide => const _Look(
    bottom: _Bottom.wide,
    outer: _Outer.puffer,
    shoe: _Shoe.chunky,
  ),
  AvatarOutfit.tweedSet => const _Look(
    topMat: _cream,
    hem: _Hem.tucked,
    bottom: _Bottom.mini,
    bottomMat: _top,
    outer: _Outer.tweed,
    shoe: _Shoe.heels,
    shoeMat: _ink,
    neckwear: _Neckwear.pearls,
    bag: _Bag.cross,
    bagMat: _ink,
  ),
  AvatarOutfit.y2kCargo => const _Look(
    hem: _Hem.crop,
    sleeve: _Sleeve.short,
    pattern: _Pattern.logo,
    patternMat: _bottomDeep,
    bottom: _Bottom.cargo,
    shoe: _Shoe.chunky,
    neckwear: _Neckwear.chain,
  ),
  AvatarOutfit.oversizedShirt => const _Look(
    top: _Top.shirt,
    hem: _Hem.long,
    sleeve: _Sleeve.rolled,
    bottom: _Bottom.wide,
    bottomMat: _lightDenim,
    shoe: _Shoe.loafers,
    shoeMat: _ink,
    bag: _Bag.tote,
    bagMat: _cream,
  ),
  AvatarOutfit.sweatPleats => const _Look(
    top: _Top.sweat,
    bottom: _Bottom.midi,
    pleated: true,
    socks: true,
  ),
  AvatarOutfit.longCoat => const _Look(
    top: _Top.turtle,
    topMat: _bottom,
    hem: _Hem.tucked,
    bottomMat: _ink,
    outer: _Outer.coat,
    shoe: _Shoe.boots,
    shoeMat: _ink,
  ),
  // ── 남성형 ──
  AvatarOutfit.shirtSlacks => const _Look(
    top: _Top.shirt,
    hem: _Hem.tucked,
    belt: true,
    shoe: _Shoe.loafers,
    shoeMat: _ink,
  ),
  AvatarOutfit.suit => const _Look(
    top: _Top.shirt,
    topMat: _white,
    hem: _Hem.tucked,
    bottomMat: _top,
    outer: _Outer.blazer,
    closed: true,
    neckwear: _Neckwear.tie,
    shoe: _Shoe.loafers,
    shoeMat: _ink,
  ),
  AvatarOutfit.hoodieJogger => const _Look(top: _Top.hoodie, bottom: _Bottom.jogger),
  AvatarOutfit.sweatJeans => const _Look(
    top: _Top.sweat,
    pattern: _Pattern.logo,
    bottom: _Bottom.jeans,
    bottomMat: _denim,
    shoeMat: _ink,
  ),
  AvatarOutfit.denimJacket => const _Look(outer: _Outer.denim, outerMat: _denim),
  AvatarOutfit.leatherJacket => const _Look(
    hem: _Hem.tucked,
    bottom: _Bottom.jeans,
    bottomMat: _ink,
    outer: _Outer.leather,
    outerMat: _ink,
    shoe: _Shoe.boots,
    shoeMat: _ink,
  ),
  AvatarOutfit.cableKnit => const _Look(
    top: _Top.knit,
    pattern: _Pattern.cable,
    shirtCollar: true,
    shoe: _Shoe.loafers,
    shoeMat: _leather,
  ),
  AvatarOutfit.trenchCoat => const _Look(
    top: _Top.turtle,
    hem: _Hem.tucked,
    outer: _Outer.trench,
    outerMat: _camel,
    shoe: _Shoe.loafers,
    shoeMat: _ink,
  ),
  AvatarOutfit.gorpcore => const _Look(
    bottom: _Bottom.cargo,
    bottomMat: _khaki,
    outer: _Outer.puffer,
    shoe: _Shoe.chunky,
    shoeMat: _heather,
    bag: _Bag.cross,
    bagMat: _ink,
  ),
  AvatarOutfit.runningCrew => const _Look(
    bottom: _Bottom.shorts,
    bottomMat: _ink,
    outer: _Outer.windbreaker,
    trimMat: _bottom,
    shoe: _Shoe.runners,
    shoeMat: _bottom,
    socks: true,
  ),
  AvatarOutfit.teeShorts => const _Look(
    hem: _Hem.long,
    sleeve: _Sleeve.short,
    pattern: _Pattern.graphic,
    patternMat: _bottom,
    bottom: _Bottom.shorts,
    bottomMat: _denim,
    shoe: _Shoe.slides,
    shoeMat: _ink,
  ),
  AvatarOutfit.cityBoy => const _Look(
    top: _Top.shirt,
    topMat: _white,
    hem: _Hem.long,
    bottom: _Bottom.wide,
    outer: _Outer.cardigan,
    shoe: _Shoe.loafers,
    shoeMat: _ink,
    socks: true,
    bag: _Bag.tote,
    bagMat: _cream,
  ),
  AvatarOutfit.varsity => const _Look(
    topMat: _white,
    bottom: _Bottom.jeans,
    bottomMat: _denim,
    outer: _Outer.varsity,
    sleeveMat: _cream,
    trimMat: _bottom,
  ),
  AvatarOutfit.amekaji => const _Look(
    top: _Top.shirt,
    sleeve: _Sleeve.rolled,
    pattern: _Pattern.check,
    patternMat: _bottomDeep,
    bottom: _Bottom.jeans,
    bottomMat: _denim,
    shoe: _Shoe.boots,
    shoeMat: _leather,
  ),
  AvatarOutfit.longCoatKnit => const _Look(
    top: _Top.knit,
    topMat: _bottom,
    hem: _Hem.tucked,
    bottomMat: _ink,
    outer: _Outer.coat,
    shoe: _Shoe.boots,
    shoeMat: _ink,
  ),
  // ── 중성 ──
  AvatarOutfit.hoodieWide => const _Look(
    top: _Top.hoodie,
    hem: _Hem.long,
    bottom: _Bottom.wide,
    shoe: _Shoe.chunky,
  ),
  AvatarOutfit.sweatSet => const _Look(
    top: _Top.sweat,
    pattern: _Pattern.logo,
    bottom: _Bottom.jogger,
    bottomMat: _top,
  ),
  AvatarOutfit.denimSet => const _Look(
    hem: _Hem.tucked,
    bottom: _Bottom.jeans,
    bottomMat: _denim,
    belt: true,
    outer: _Outer.denim,
    outerMat: _denim,
  ),
  AvatarOutfit.graphicCargo => const _Look(
    hem: _Hem.long,
    sleeve: _Sleeve.short,
    pattern: _Pattern.graphic,
    patternMat: _bottom,
    bottom: _Bottom.cargo,
    bottomMat: _khaki,
    socks: true,
    bag: _Bag.backpack,
    bagMat: _ink,
  ),
  AvatarOutfit.blokecore => const _Look(
    bottom: _Bottom.track,
    bottomMat: _ink,
    outer: _Outer.track,
    trimMat: _white,
  ),
  AvatarOutfit.knitVest => const _Look(
    top: _Top.shirt,
    topMat: _white,
    hem: _Hem.tucked,
    outer: _Outer.vest,
    shoe: _Shoe.loafers,
    shoeMat: _leather,
  ),
  AvatarOutfit.coachJacket => const _Look(bottom: _Bottom.wide, outer: _Outer.coach, shoeMat: _ink),
  AvatarOutfit.fleeceCargo => const _Look(
    bottom: _Bottom.cargo,
    bottomMat: _ink,
    outer: _Outer.fleece,
    trimMat: _bottom,
    shoe: _Shoe.runners,
    shoeMat: _heather,
  ),
  AvatarOutfit.workJacket => const _Look(
    topMat: _cream,
    bottom: _Bottom.jeans,
    bottomMat: _denim,
    outer: _Outer.work,
    trimMat: _topDeep,
    shoe: _Shoe.boots,
    shoeMat: _leather,
  ),
  AvatarOutfit.longPadding => const _Look(
    bottom: _Bottom.jogger,
    bottomMat: _ink,
    outer: _Outer.longPuffer,
    shoe: _Shoe.chunky,
  ),
  AvatarOutfit.overalls => const _Look(
    hem: _Hem.tucked,
    sleeve: _Sleeve.short,
    bottom: _Bottom.jeans,
    bottomMat: _denim,
    outer: _Outer.overalls,
    outerMat: _denim,
    shoeMat: _cream,
  ),
  AvatarOutfit.stripeTee => const _Look(
    topMat: _cream,
    pattern: _Pattern.stripes,
    patternMat: _top,
    shoe: _Shoe.loafers,
    shoeMat: _ink,
  ),
  AvatarOutfit.oversizedBlazer => const _Look(
    topMat: _white,
    hem: _Hem.tucked,
    bottom: _Bottom.wide,
    outer: _Outer.blazer,
    shoe: _Shoe.loafers,
    shoeMat: _ink,
  ),
  AvatarOutfit.campShirt => const _Look(
    top: _Top.shirt,
    hem: _Hem.long,
    sleeve: _Sleeve.short,
    bottom: _Bottom.shorts,
    socks: true,
  ),
  AvatarOutfit.shortCoatMuffler => const _Look(
    top: _Top.knit,
    hem: _Hem.tucked,
    bottomMat: _ink,
    outer: _Outer.shortCoat,
    neckwear: _Neckwear.scarf,
    shoe: _Shoe.boots,
    shoeMat: _ink,
  ),
};

class _SpriteBuilder {
  _SpriteBuilder(this.a, this.back)
    : g = AvatarGeometry.pixelOf(a),
      look = _lookOf(a.outfit),
      r = PixelRaster(
        (100 * avatarPixelUnit).round(),
        (200 * avatarPixelUnit).round(),
        avatarPixelUnit,
      );

  final Avatar a;
  final bool back;
  final AvatarGeometry g;
  final _Look look;
  final PixelRaster r;

  // 무늬를 찍을 때 고르는 도형 번호
  final _torsoIds = <int>{};
  final _topSleeveIds = <int>{};
  final _outerIds = <int>{};
  final _outerSleeveIds = <int>{};
  final _legIds = <int>{};
  final _skirtIds = <int>{};

  double get unit => r.unit;
  double get cx => g.headCenter.dx;
  double get cy => g.headCenter.dy;
  double get rx => g.headRx;
  double get ry => g.headRy;
  double get sh => g.shoulderHalf;
  double get wa => g.waistHalf;
  double get hi => g.hipHalf;
  double get nh => g.neckHalf;
  double get aw => g.armWidth / 2;
  double get rr => g.legWidth / 2;
  double get legX => g.knee(1).dx - 50;
  bool get masc => a.silhouette == AvatarSilhouette.masculine;
  bool get fem => a.silhouette == AvatarSilhouette.feminine;

  double hx(double u) => cx + u * rx;
  double hy(double v) => cy + v * ry;

  /// 머리 기준 (u, v) 쌍을 가상 좌표로 바꿉니다.
  List<double> head(List<double> uv) => [
    for (var i = 0; i < uv.length; i += 2) ...[hx(uv[i]), hy(uv[i + 1])],
  ];

  /// 왼쪽 절반(위 가운데 → 아래 가운데)을 좌우 대칭으로 이어 닫힌 다각형을 만듭니다.
  List<double> sym(List<double> left) {
    final out = [...left];
    for (var i = left.length - 2; i >= 0; i -= 2) {
      out
        ..add(100 - left[i])
        ..add(left[i + 1]);
    }
    return out;
  }

  /// 위에서 아래로 가는 왼쪽 윤곽을 [endY]에서 자릅니다.
  List<double> cutAt(List<double> pts, double endY) {
    final out = <double>[];
    for (var i = 0; i < pts.length; i += 2) {
      final x = pts[i];
      final y = pts[i + 1];
      if (y <= endY) {
        out
          ..add(x)
          ..add(y);
        continue;
      }
      final px = pts[i - 2];
      final py = pts[i - 1];
      final t = (endY - py) / (y - py);
      out.addAll([px + (x - px) * t, endY, 50, endY]);
      break;
    }
    return out;
  }

  /// 위에서 아래로 가는 왼쪽 윤곽을 [startY]부터 시작하게 자릅니다.
  List<double> cutFrom(List<double> pts, double startY) {
    final out = <double>[50, startY];
    for (var i = 2; i < pts.length; i += 2) {
      final x = pts[i];
      final y = pts[i + 1];
      if (y < startY) continue;
      final py = pts[i - 1];
      if (py < startY) {
        final px = pts[i - 2];
        final t = (startY - py) / (y - py);
        out.addAll([px + (x - px) * t, startY]);
      }
      out.addAll([x, y]);
    }
    return out;
  }

  int e(
    double x,
    double y,
    double erx,
    double ery,
    int m, {
    double gain = 1,
    double bias = 0,
    double? flat,
    bool edge = true,
    bool same = false,
    double minY = -1e9,
  }) => r.add(
    PEllipse(
      x,
      y,
      erx,
      ery,
      m,
      gain: gain,
      bias: bias,
      flat: flat,
      edge: edge,
      edgeSame: same,
      minY: minY,
    ),
  );

  int c(
    double ax,
    double ay,
    double bx,
    double by,
    double ra,
    double rb,
    int m, {
    double bias = 0,
    bool same = false,
  }) => r.add(PCapsule(ax, ay, bx, by, ra, rb, m, bias: bias, edgeSame: same));

  int p(
    List<double> xy,
    int m, {
    List<double>? sphere,
    double tilt = 0,
    double gain = 1,
    double bias = 0,
    bool same = false,
  }) => r.add(PPoly(xy, m, sphere: sphere, tilt: tilt, gain: gain, bias: bias, edgeSame: same));

  List<double> get _hairSphere => [cx - rx * 0.05, cy - ry * 0.14, rx * 1.15, ry * 1.2];

  PixelImage build() {
    final l = look;
    // 빼 입은 윗옷은 치마 위로 덮습니다.
    final topOverSkirt = l.skirt && !l.dress && (l.hem == _Hem.regular || l.hem == _Hem.long);
    if (back) {
      _legs();
      _hips();
      if (topOverSkirt) _skirt();
      _torso();
      if (!topOverSkirt) _skirt();
      _waist();
      _outer();
      _arms();
      _neck();
      _head();
      _backLayer();
      _hairBack();
    } else {
      _hairBehind();
      _behind();
      _legs();
      _hips();
      if (topOverSkirt) _skirt();
      _torso();
      if (!topOverSkirt) _skirt();
      _waist();
      _neck();
      _outer();
      _arms();
      _front();
      _head();
      _hairFront();
    }
    final ramps = _ramps();
    final img = r.resolve(ramps, thresholds: const [0.44, 0.9]);
    _details(img, ramps);
    if (!back) _face(img, ramps);
    if (a.hair == HairStyle.buzz) _buzzTexture(img, ramps[_buzz]);
    return img;
  }

  List<PixelRamp> _ramps() {
    final hair = a.hairTone.toARGB32();
    final skin = a.skin.toARGB32();
    final top = a.top.toARGB32();
    final bottom = a.bottom.toARGB32();
    return [
      tacticsRamp(skin),
      tacticsRamp(hair),
      tacticsRamp(top),
      tacticsRamp(bottom),
      tacticsRamp(0xFF48454F),
      tacticsRamp(0xFF7B5638),
      tacticsRamp(0xFFD8B25A),
      tacticsRamp(0xFFF5EADB),
      tacticsRamp(mixArgb(bottom, 0xFF3A2E38, 0.38)),
      tacticsRamp(0xFFB9C3CE),
      tacticsRamp(mixArgb(hair, skin, 0.3)),
      tacticsRamp(mixArgb(top, 0xFF3A2E38, 0.4)),
      tacticsRamp(0xFF587AA6),
      tacticsRamp(0xFFFCFBF8),
      tacticsRamp(0xFFC9A06E),
      tacticsRamp(0xFF8E8C66),
      tacticsRamp(0xFFB7B6BC),
      tacticsRamp(0xFF97B6D3),
    ];
  }

  // ── 몸과 옷 ──────────────────────────────────────────

  /// 다리, 바지 아랫단, 신발. 바지는 (허벅지, 무릎, 밑단 여유, 밑단 높이)로 모양을 정합니다.
  void _legs() {
    final l = look;
    final pants = switch (l.bottom) {
      _Bottom.slacks => (1.1, 0.9, 0.8, 178.0),
      _Bottom.jeans => (1.0, 0.8, 0.8, 177.5),
      _Bottom.skinny => (0.5, 0.1, -0.3, 176.5),
      _Bottom.wide => (2.2, 2.8, 3.8, 181.5),
      _Bottom.cargo => (2.0, 2.0, 1.6, 178.5),
      _Bottom.jogger => (1.7, 1.1, 0.0, 175.5),
      _Bottom.track => (1.3, 1.1, 1.0, 178.0),
      _Bottom.leggings => (0.2, -0.2, -0.6, 176.0),
      _ => null,
    };
    final bootsOver =
        l.shoe == _Shoe.longBoots || l.bottom == _Bottom.skinny || l.bottom == _Bottom.leggings;
    for (final s in const [-1.0, 1.0]) {
      final hip = g.hipJoint(s);
      final knee = g.knee(s);
      final ankle = g.ankle(s);
      final foot = g.foot(s);
      if (pants == null && !l.coversLegs) {
        c(hip.dx, hip.dy - 3, knee.dx, knee.dy, rr + 0.3, rr - 0.4, _skin);
        c(knee.dx, knee.dy, ankle.dx, ankle.dy, rr - 0.4, rr - 0.9, _skin);
      }
      if (!bootsOver) _shoe(s, ankle, foot);
      if (pants != null) {
        final (t, k, f, end) = pants;
        final m = l.bottomMat;
        final out = s * 0.3 * f;
        _legIds
          ..add(c(hip.dx, hip.dy - 3, knee.dx, knee.dy, rr + t, rr + k, m))
          ..add(
            p([
              knee.dx - rr - k, knee.dy, //
              knee.dx + rr + k, knee.dy,
              ankle.dx + rr + f + out, end,
              ankle.dx - rr - f + out, end,
            ], m),
          );
        if (l.bottom == _Bottom.jogger) {
          c(ankle.dx, 170.5, ankle.dx, 174, rr + 0.2, rr + 0.2, m, same: true);
        }
        if (l.bottom == _Bottom.cargo) {
          final o = hip.dx + s * (rr + t + 0.3);
          final i = hip.dx + s * rr * 0.2;
          p([i, 131, o, 131, o + s * 0.2, 145, i, 145], m, same: true);
        }
      }
      if (bootsOver) _shoe(s, ankle, foot);
    }
  }

  void _shoe(double s, Offset ankle, Offset foot) {
    final l = look;
    final m = l.shoeMat;
    final t = foot.dx + s * 0.6;
    final y = foot.dy;
    List<double> sole(double w, double y0, double y1) => [
      t - w, y0, //
      t + w, y0,
      t + w - 0.3, y1,
      t - w + 0.3, y1,
    ];
    if (l.socks) c(ankle.dx, 165, ankle.dx, ankle.dy + 3, rr - 0.4, rr - 0.5, _white);
    switch (l.shoe) {
      case _Shoe.sneakers:
        e(t, y - 0.6, rr + 1.6, 4.2, m);
        p(sole(rr + 2.3, y + 1.6, y + 4.4), _white, same: true);
      case _Shoe.chunky:
        e(t, y - 1.2, rr + 2.1, 4.8, m);
        p(sole(rr + 3.0, y + 0.8, y + 5.2), _cream, same: true);
      case _Shoe.runners:
        e(t, y - 0.6, rr + 1.5, 4.0, m);
        p(sole(rr + 2.2, y + 1.8, y + 4.4), _white, same: true);
      case _Shoe.loafers:
        e(t, y + 0.6, rr + 1.3, 3.5, m);
      case _Shoe.boots:
        c(ankle.dx, 167, ankle.dx, ankle.dy + 3, rr + 0.6, rr + 0.5, m);
        e(t, y, rr + 1.6, 4.2, m, same: true);
      case _Shoe.longBoots:
        c(ankle.dx, 146, ankle.dx, ankle.dy + 3, rr + 0.9, rr + 0.5, m);
        e(ankle.dx, 146.5, rr + 1.5, 2.2, m, bias: 0.1, same: true);
        e(t, y, rr + 1.6, 4.2, m, same: true);
      case _Shoe.maryJanes:
        e(t, y + 0.6, rr + 1.3, 3.5, m);
        c(t - rr - 0.6, y - 3.0, t + rr + 0.6, y - 3.0, 0.9, 0.9, m, same: true);
      case _Shoe.heels:
        e(t, y + 1.0, rr + 0.8, 3.0, m);
        p([t - rr - 0.6, y + 0.4, t + rr + 0.6, y + 0.4, t + s * 0.6, y + 4.4], m, same: true);
      case _Shoe.slides:
        e(t, y + 0.6, rr + 1.1, 3.4, _skin);
        p(sole(rr + 1.8, y + 2.8, y + 4.6), m, same: true);
        c(t - rr - 0.4, y - 0.4, t + rr + 0.4, y - 0.4, 1.5, 1.5, m, same: true);
    }
  }

  /// 허리 아래: 크롭 맨살, 바지 엉덩이, 반바지.
  void _hips() {
    final l = look;
    if (l.hem == _Hem.crop) p(sym(cutAt(_torsoLeft(), 113)), _skin, gain: 0.95);
    if (l.skirt || l.dress) return;
    final m = l.bottomMat;
    final top = l.hem == _Hem.crop ? 104.0 : 100.0;
    if (l.bottom == _Bottom.shorts) {
      final out = math.max(hi + 1.4, legX + rr + 2.2);
      _legIds.add(
        p(
          sym([
            50, top, //
            50 - wa - 0.3, top,
            50 - hi - 0.8, 116,
            50 - out, 141,
            50 - 1.2, 142.5,
            50 - 0.6, 129,
            50, 128.5,
          ]),
          m,
        ),
      );
      return;
    }
    final wide = l.bottom == _Bottom.wide || l.bottom == _Bottom.cargo;
    final tight = l.bottom == _Bottom.skinny || l.bottom == _Bottom.leggings;
    final bot = wide ? 131.0 : 127.0;
    final flare = wide ? 2.8 : (tight ? 0.3 : 1.0);
    p([50 - wa - 0.3, top, 50 + wa + 0.3, top, 50 + hi + flare, bot, 50 - hi - flare, bot], m);
  }

  List<double> _torsoLeft({double loose = 0}) => [
    50, 69.5, //
    50 - nh - 1.0, 69.5,
    50 - sh * 0.62, 70.6,
    50 - sh + 1.2, 72.2,
    50 - sh, 75.5,
    50 - sh + 0.5 - loose * 0.3, 82,
    50 - wa - 0.8 - loose, 92,
    50 - wa - loose, 101,
    50 - wa - 0.6 - loose, 108,
    50 - hi - loose, 116,
    50 - hi - 0.3 - loose, 124,
    50 - hi - 0.5 - loose, 132,
    50, 132,
  ];

  void _torso() {
    final l = look;
    final m = l.topMat;
    final roomy = l.top == _Top.sweat || l.top == _Top.hoodie;
    final left = _torsoLeft(loose: l.hem == _Hem.long ? 2.0 : (roomy ? 0.8 : 0.0));
    final end = l.hemY;
    if (l.top == _Top.cami) {
      p(sym(cutAt(_torsoLeft(), 84)), _skin, gain: 0.95);
      _torsoIds.add(p(sym(cutAt(cutFrom(left, 79), end)), m, gain: 0.95));
      for (final s in const [-1.0, 1.0]) {
        c(50 + s * (nh + 2.2), 70, 50 + s * (nh + 3.0), 79.5, 0.9, 0.9, m, same: true);
      }
      return;
    }
    _torsoIds.add(p(sym(cutAt(left, end)), m, gain: 0.95));
    final ribbed = roomy || l.top == _Top.knit;
    if (ribbed && l.hem != _Hem.tucked) {
      _torsoIds.add(p(sym(cutFrom(cutAt(left, end), end - 3.6)), m, same: true));
    }
    if (l.top == _Top.hoodie && !back && l.hem != _Hem.crop) {
      final k = wa * 0.62;
      _torsoIds.add(
        p(
          [50 - k, 103, 50 + k, 103, 50 + k + 2.2, end - 4.2, 50 - k - 2.2, end - 4.2],
          m,
          same: true,
        ),
      );
    }
  }

  void _skirt() {
    final l = look;
    if (!l.skirt) return;
    final m = l.dress ? l.topMat : l.bottomMat;
    final List<double> left = switch (l.bottom) {
      _Bottom.mini => [
        50, 101, //
        50 - wa - 0.8, 101,
        50 - hi - 1.8, 120,
        50 - hi - 4.2, 139,
        50 - hi * 0.45, 140.5,
        50, 140,
      ],
      _Bottom.pleats => [
        50, 101, //
        50 - wa - 0.8, 101,
        50 - hi - 3, 118,
        50 - hi - 7, 137.5,
        50 - hi * 0.5, 139,
        50, 138.5,
      ],
      _Bottom.midi => [
        50, 101, //
        50 - wa - 0.8, 101,
        50 - hi - 2.5, 122,
        50 - hi - 6, 150,
        50 - hi - 7.5, 161,
        50 - hi * 0.5, 162.5,
        50, 162,
      ],
      _Bottom.long => [
        50, 101, //
        50 - wa - 0.8, 101,
        50 - hi - 3, 140,
        50 - hi - 6.5, 168,
        50 - hi - 8, 180.5,
        50 - hi * 0.55, 182,
        50, 181.5,
      ],
      _ => [
        50, 101, //
        50 - wa - 0.6, 101,
        50 - hi - 0.8, 120,
        50 - hi - 1.6, 148,
        50 - hi - 3.5, 166,
        50 - hi * 0.5, 167.5,
        50, 167,
      ],
    };
    _skirtIds.add(p(sym(left), m, tilt: -0.06));
  }

  /// 허리: 넣어 입은 윗옷 위 바지 허리단, 벨트.
  void _waist() {
    final l = look;
    final pants = !l.skirt && !l.dress;
    if (pants && l.hem == _Hem.tucked) {
      p(
        sym([50, 100, 50 - wa - 0.6, 100, 50 - wa - 0.9, 105.5, 50, 105.5]),
        l.bottomMat,
        same: true,
      );
    }
    if (pants && l.hem == _Hem.crop) {
      p(
        sym([50, 104, 50 - wa - 0.8, 104, 50 - wa - 1.1, 108.5, 50, 108.5]),
        l.bottomMat,
        same: true,
      );
    }
    if (l.belt && (l.hem == _Hem.tucked || l.dress)) {
      p(
        sym([50, 100.3, 50 - wa - 1.0, 100.3, 50 - wa - 1.2, 104.8, 50, 104.8]),
        _leather,
        same: true,
      );
      if (!back) p([47.6, 99.8, 52.4, 99.8, 52.4, 105.3, 47.6, 105.3], _metal, same: true);
    }
  }

  /// 목과 안에 입은 옷의 목둘레·깃.
  void _neck() {
    final l = look;
    final m = l.topMat;
    c(50, g.neckTop, 50, 71.5, nh, nh + 0.2, _skin, bias: -0.05);
    e(50, 65.5, nh + 0.4, 3.0, _skin, flat: 0.4, edge: false);
    switch (l.top) {
      case _Top.turtle:
        p(sym([50, 62.5, 50 - nh - 2.4, 62.5, 50 - nh - 3.6, 72.5, 50, 73.5]), m, same: true);
      case _ when back:
        if (l.top == _Top.shirt || l.shirtCollar) {
          p(
            sym([50, 66.8, 50 - nh - 1.4, 66.8, 50 - nh - 2.4, 72.4, 50, 72.8]),
            l.shirtCollar ? _white : m,
            same: true,
          );
        }
      case _Top.tee || _Top.sweat || _Top.knit || _Top.hoodie || _Top.blouse:
        e(50, 70.6, nh + 1.8, 3.2, m, minY: 70, same: true);
        e(50, 70.4, nh + 0.2, 2.0, _skin, minY: 70);
        if (l.shirtCollar) _shirtCollar(_white, open: false);
        if (l.top == _Top.blouse) {
          for (final s in const [-1.0, 1.0]) {
            e(50 + s * 2.6, 73.4, 2.7, 1.9, m, same: true);
            p(
              [50 + s * 0.6, 74.2, 50 + s * 2.2, 74.6, 50 + s * 3.2, 84.6, 50 + s * 1.2, 85.2],
              m,
              same: true,
            );
          }
          e(50, 73.4, 1.3, 1.5, m, same: true);
        }
      case _Top.shirt:
        final open = l.neckwear != _Neckwear.tie;
        if (open) p([50 - nh + 0.4, 69.5, 50 + nh - 0.4, 69.5, 50, 78], _skin);
        _shirtCollar(m, open: open);
      case _Top.cami:
        break;
      case _Top.square:
        p([50 - nh - 3, 69.4, 50 + nh + 3, 69.4, 50 + nh + 3, 78.5, 50 - nh - 3, 78.5], _skin);
    }
  }

  /// 셔츠 깃: 목 옆에서 가슴 쪽으로 뾰족하게.
  void _shirtCollar(int m, {required bool open}) {
    for (final s in const [-1.0, 1.0]) {
      double x(double d) => 50 + s * d;
      p(
        [
          x(nh - 0.2), 66.8, //
          x(nh + 2.6), 69.6,
          x(open ? 4.6 : 2.6), 78.6,
          x(open ? 2.4 : 0.4), 73.4,
        ],
        m,
        same: true,
      );
    }
  }

  /// 겉옷의 왼쪽 윤곽(위 가운데 → 밑단 가운데).
  List<double> _outerLeft(_OuterSpec sp) {
    final pf = sp.puff;
    final hipX = math.max(hi + 1.5, wa + 1.2) + pf * 0.6;
    return cutAt([
      50, 69.2, //
      50 - nh - 1.2, 69.2,
      50 - sh * 0.62 - pf * 0.3, 70.3,
      50 - sh + 1.2 - pf, 71.8,
      50 - sh - pf, 75.5,
      50 - sh + 0.5 - pf, 82,
      50 - wa - 1.2 - pf, 100,
      50 - hipX, 120,
      50 - hipX - sp.flare, 180,
      50, 180,
    ], sp.hem);
  }

  /// 민소매 조끼의 왼쪽 윤곽(V넥).
  List<double> _vestLeft({required bool vNeck}) => [
    50, vNeck ? 90 : 69.6, //
    50 - nh - 1.0, 69.6,
    50 - sh + 2.6, 71.8,
    50 - sh + 2.4, 79,
    50 - wa - 0.4, 91,
    50 - wa - 0.6, 104,
    50 - math.max(hi, wa) - 0.6, 112.5,
    50, 113.5,
  ];

  void _outer() {
    final l = look;
    final o = l.outer;
    if (o == _Outer.none) return;
    if (o == _Outer.overalls) {
      _overalls();
      return;
    }
    final sp = l.spec;
    final m = l.outerMat;
    final left = _outerLeft(sp);
    final band = o == _Outer.varsity ? l.trimMat : m;
    if (back) {
      _outerIds.add(p(sym(o == _Outer.vest ? _vestLeft(vNeck: false) : left), m, tilt: -0.03));
      if (o == _Outer.trench) {
        p(
          sym([50, 99.5, 50 - wa - 1.4 - sp.puff, 99.5, 50 - wa - 1.6 - sp.puff, 104.5, 50, 104.5]),
          m,
          same: true,
        );
      }
      if (sp.rib && o != _Outer.vest) p(sym(cutFrom(left, sp.hem - 3.4)), band, same: true);
      if (o == _Outer.tweed) p(sym(cutFrom(left, sp.hem - 2.4)), l.trimMat, same: true);
      return;
    }
    if (sp.open) {
      final (gh, gw, gc) = switch (sp.collar) {
        _Collar.notch => l.closed ? (3.0, 0.0, 1.0) : (4.5, 4.0, 3.2),
        _Collar.shirt => (6.0, 5.6, 5.0),
        _Collar.rider => (3.6, 3.2, 3.0),
        _ => (4.4, 3.6, 2.4),
      };
      for (final s in const [-1.0, 1.0]) {
        double x(double d) => 50 + s * d;
        final pts = <double>[
          for (var i = 2; i < left.length - 2; i += 2) ...[x(50 - left[i]), left[i + 1]],
          x(gh), sp.hem, //
          x(gw), 100,
          x(gc), 84,
          x(nh + 1.6), 71,
        ];
        _outerIds.add(p(pts, m, same: s > 0, tilt: -0.03));
      }
      _lapels(sp, gw, gc);
      switch (o) {
        case _Outer.trench:
          for (final s in const [-1.0, 1.0]) {
            double x(double d) => 50 + s * d;
            p(
              [
                x(gw),
                99.4,
                x(wa + 1.4 + sp.puff),
                99.4,
                x(wa + 1.6 + sp.puff),
                104.6,
                x(gw),
                104.6,
              ],
              m,
              same: true,
            );
          }
          p([54.6, 104.6, 57.0, 104.6, 56.4, 124, 54.2, 123.4], m, same: true);
        case _Outer.denim:
          for (final s in const [-1.0, 1.0]) {
            double x(double d) => 50 + s * d;
            p(
              [x(gc + 1.6), 81.5, x(gc + 6.4), 81.5, x(gc + 6.2), 87.5, x(gc + 1.8), 87.5],
              m,
              same: true,
            );
          }
        case _Outer.work:
          for (final s in const [-1.0, 1.0]) {
            double x(double d) => 50 + s * d;
            p(
              [x(gc + 1.4), 82, x(gc + 6.4), 82, x(gc + 6.4), 89.5, x(gc + 1.4), 89.5],
              m,
              same: true,
            );
            p(
              [x(gh + 1.2), 105, x(gh + 7.6), 105, x(gh + 7.8), 115, x(gh + 1.2), 115],
              m,
              same: true,
            );
          }
        default:
          break;
      }
      return;
    }
    final List<double> body = switch (sp.collar) {
      _ when o == _Outer.vest => _vestLeft(vNeck: true),
      _Collar.vneck => [50, 86, ...left.sublist(2)],
      _ => left,
    };
    _outerIds.add(p(sym(body), m, tilt: -0.03));
    switch (sp.collar) {
      case _Collar.stand:
        p(sym([50, 63.6, 50 - nh - 2.6, 63.6, 50 - nh - 3.8, 73.4, 50, 74.6]), m, same: true);
      case _Collar.shirt:
        _shirtCollar(m, open: false);
      case _Collar.rib:
        p([50 - nh - 2.8, 69.2, 50 + nh + 2.8, 69.2, 50, 83], l.trimMat, same: true);
        p([50 - nh - 0.6, 69.2, 50 + nh + 0.6, 69.2, 50, 78.5], l.topMat);
      case _Collar.round:
        e(50, 70.8, nh + 3.2, 3.8, l.trimMat, minY: 69.8, same: true);
        e(50, 70.4, nh + 0.6, 2.0, _skin, minY: 69.8);
      default:
        break;
    }
    if (sp.rib && o != _Outer.vest) p(sym(cutFrom(left, sp.hem - 3.4)), band, same: true);
    switch (o) {
      case _Outer.windbreaker:
        p(sym(cutAt(cutFrom(left, 82), 91)), l.trimMat, same: true);
      case _Outer.fleece:
        p([53.4, 80, 59.4, 80, 59.4, 89, 53.4, 89], l.trimMat, same: true);
      case _Outer.tweed:
        p([48.9, 73.5, 51.1, 73.5, 51.1, sp.hem, 48.9, sp.hem], l.trimMat, same: true);
        p(sym(cutFrom(left, sp.hem - 2.4)), l.trimMat, same: true);
      default:
        break;
    }
  }

  /// 열린 재킷의 깃: 테일러드 칼라, 셔츠 칼라, 라이더 칼라.
  void _lapels(_OuterSpec sp, double gw, double gc) {
    final l = look;
    final m = l.outer == _Outer.work ? l.trimMat : l.outerMat;
    for (final s in const [-1.0, 1.0]) {
      double x(double d) => 50 + s * d;
      switch (sp.collar) {
        case _Collar.notch:
          p(
            [
              x(nh + 1.2), 69.6, //
              x(nh + 6.0), 71.8,
              x(nh + 7.4), 77.5,
              x(nh + 5.2), 78.6,
              x(gw + 2.0), 97.5,
              x(gw), 100,
              x(gc), 84,
              x(nh + 1.6), 71,
            ],
            m,
            same: true,
            bias: 0.05,
          );
        case _Collar.shirt:
          p(
            [
              x(nh + 0.6), 67.6, //
              x(nh + 6.8), 70.6,
              x(nh + 5.4), 80,
              x(gc + 0.4), 84,
              x(nh + 1.6), 71,
            ],
            m,
            same: true,
            bias: 0.05,
          );
        case _Collar.rider:
          p(
            [
              x(nh + 1.0), 69.4, //
              x(sh * 0.86), 71.8,
              x(sh * 0.72), 82,
              x(gw + 1.8), 97,
              x(gw), 100,
              x(gc), 84,
              x(nh + 1.6), 71,
            ],
            m,
            same: true,
            bias: 0.06,
          );
        default:
          break;
      }
    }
  }

  void _overalls() {
    final m = look.outerMat;
    if (back) {
      c(50 - sh * 0.5, 72, 50 + 4, 104, 1.1, 1.1, m, same: true);
      c(50 + sh * 0.5, 72, 50 - 4, 104, 1.1, 1.1, m, same: true);
      return;
    }
    final k = math.min(7.5, wa - 0.5);
    _outerIds.add(
      p([
        50 - k, 86, //
        50 + k, 86,
        50 + wa + 0.5, 104,
        50 + wa + 0.5, 110,
        50 - wa - 0.5, 110,
        50 - wa - 0.5, 104,
      ], m),
    );
    for (final s in const [-1.0, 1.0]) {
      c(50 + s * (k - 1), 86.5, 50 + s * sh * 0.55, 71.5, 1.1, 1.1, m, same: true);
      e(50 + s * (k - 2), 88.5, 1.3, 1.3, _metal, same: true);
    }
  }

  void _arms() {
    final l = look;
    final sp = l.spec;
    final outer = l.outerSleeves;
    final sleeve = outer ? _Sleeve.long : l.sleeve;
    final sm = outer ? (l.sleeveMat ?? l.outerMat) : l.topMat;
    final extra = outer
        ? sp.sleeve
        : (l.hem == _Hem.long ? 1.0 : (l.top == _Top.sweat || l.top == _Top.hoodie ? 0.6 : 0.3));
    final rib = outer
        ? sp.rib
        : (l.top == _Top.sweat || l.top == _Top.hoodie || l.top == _Top.knit);
    final cuffMat = l.outer == _Outer.varsity ? l.trimMat : sm;
    final ids = outer ? _outerSleeveIds : _topSleeveIds;
    final bare = sleeve != _Sleeve.long;
    for (final s in const [-1.0, 1.0]) {
      final sj = g.shoulderJoint(s);
      final el = g.elbow(s);
      final wr = g.wrist(s);
      final hd = g.hand(s);
      final dx = s * extra * 0.5;
      if (bare) {
        c(sj.dx, sj.dy, el.dx, el.dy, aw + 0.2, aw - 0.2, _skin, same: true);
        c(el.dx, el.dy, wr.dx, wr.dy, aw - 0.2, aw - 0.6, _skin);
      }
      switch (sleeve) {
        case _Sleeve.none:
          break;
        case _Sleeve.short:
          ids.add(
            c(
              sj.dx,
              sj.dy - 0.5,
              sj.dx + s * 2.4 + dx,
              88 + extra,
              aw + 1.0 + extra * 0.5,
              aw + 1.2 + extra * 0.5,
              sm,
              same: true,
            ),
          );
        case _Sleeve.puff:
          ids.add(e(sj.dx + s * 1.2, sj.dy + 4, aw + 2.6, 6.2, sm, same: true));
        case _Sleeve.rolled:
          ids
            ..add(
              c(
                sj.dx,
                sj.dy,
                el.dx + dx,
                el.dy - 1,
                aw + 0.6 + extra,
                aw + 0.4 + extra,
                sm,
                same: true,
              ),
            )
            ..add(
              c(
                el.dx + dx - s * 0.3,
                el.dy - 3,
                el.dx + dx + s * 0.3,
                el.dy + 0.6,
                aw + 1.4 + extra * 0.5,
                aw + 1.4 + extra * 0.5,
                sm,
                same: true,
              ),
            );
        case _Sleeve.long:
          ids
            ..add(
              c(
                sj.dx,
                sj.dy,
                el.dx + dx,
                el.dy,
                aw + 0.4 + extra,
                aw + extra * 0.9,
                sm,
                same: true,
              ),
            )
            ..add(
              c(
                el.dx + dx,
                el.dy,
                wr.dx + dx * 0.6,
                wr.dy,
                aw + extra * 0.9,
                aw - 0.2 + extra * 0.7,
                sm,
              ),
            );
          if (rib) {
            final cr = aw - 0.1 + extra * 0.6;
            c(
              wr.dx + dx * 0.6,
              wr.dy - 3.4,
              wr.dx + dx * 0.6,
              wr.dy - 0.2,
              cr,
              cr,
              cuffMat,
              same: true,
            );
          }
      }
      e(hd.dx + dx * 0.6, hd.dy, _handRx, _handRy, _skin);
    }
  }

  double get _handRx => masc ? 5.0 : (fem ? 3.9 : 4.4);
  double get _handRy => masc ? 5.4 : (fem ? 4.4 : 4.8);

  void _scarfWrap() => e(50, 71.6, nh + 5.4, 5.0, look.neckMat);

  /// 앞모습에서 몸 앞에 거는 것: 넥타이, 머플러, 가방.
  void _front() {
    final l = look;
    final nm = l.neckMat;
    switch (l.neckwear) {
      case _Neckwear.tie:
        e(50, 72.6, 1.9, 1.7, nm);
        p([48.9, 73.8, 51.1, 73.8, 52.3, 94.5, 50, 97.2, 47.7, 94.5], nm, same: true);
      case _Neckwear.scarf:
        _scarfWrap();
        p([43, 73, 48.4, 73, 47.8, 103, 42.2, 102], nm, same: true);
      default:
        break;
    }
    final bm = l.bagMat;
    switch (l.bag) {
      case _Bag.cross:
        p(
          [50 - sh + 2.0, 71.4, 50 - sh + 4.6, 71.4, 50 + wa + 2.4, 105.5, 50 + wa - 0.2, 107],
          bm,
          same: true,
        );
        p(
          [50 + wa - 3.2, 103.5, 50 + wa + 6.4, 103.5, 50 + wa + 6.8, 115.5, 50 + wa - 3.6, 115.5],
          bm,
          same: true,
        );
        p(
          [50 + wa - 3.2, 103.5, 50 + wa + 6.4, 103.5, 50 + wa + 6.6, 108.6, 50 + wa - 3.4, 108.6],
          bm,
          same: true,
          bias: 0.08,
        );
      case _Bag.tote:
        final hd = g.hand(-1);
        p([hd.dx - 6.0, 121, hd.dx + 4.6, 121, hd.dx + 5.6, 141, hd.dx - 7.0, 141], bm, same: true);
        c(hd.dx - 2.6, 121.5, hd.dx - 0.4, 116.5, 0.9, 0.9, bm, same: true);
        e(hd.dx, hd.dy, _handRx, _handRy, _skin);
      case _Bag.backpack:
        for (final s in const [-1.0, 1.0]) {
          double x(double d) => 50 + s * d;
          p(
            [x(nh + 2.0), 70.8, x(nh + 5.2), 71.4, x(wa + 0.8), 103, x(wa - 2.4), 103.6],
            bm,
            same: true,
          );
        }
      case _Bag.none:
        break;
    }
  }

  /// 앞모습에서 몸 뒤로 보이는 것: 모자, 긴 코트 안자락.
  void _behind() {
    final l = look;
    final hm = l.hoodMat;
    if (hm != null) {
      p(
        [
          50 - rx * 0.78, 57, //
          50 + rx * 0.78, 57,
          50 + sh + 2.5, 74,
          50 + sh, 82,
          50 - sh, 82,
          50 - sh - 2.5, 74,
        ],
        hm,
        bias: -0.18,
      );
    }
    final sp = l.spec;
    if (sp.open && sp.hem > 130) {
      p(
        sym([50, 100, 50 - hi - 3, 104, 50 - hi - 1.5 - sp.flare, sp.hem - 0.5, 50, sp.hem]),
        l.outerMat,
        bias: -0.15,
      );
    }
  }

  /// 뒷모습에서 등 위로 보이는 것: 깃, 모자, 머플러, 가방.
  void _backLayer() {
    final l = look;
    final sp = l.spec;
    if (l.outerSleeves) {
      switch (sp.collar) {
        case _Collar.notch || _Collar.shirt || _Collar.rider:
          p(
            sym([50, 66.2, 50 - nh - 2.0, 66.2, 50 - nh - 3.4, 72.6, 50, 73.2]),
            l.outer == _Outer.work ? l.trimMat : l.outerMat,
            same: true,
          );
        case _Collar.stand:
          p(
            sym([50, 63.6, 50 - nh - 2.6, 63.6, 50 - nh - 3.8, 73.4, 50, 74.6]),
            l.outerMat,
            same: true,
          );
        case _Collar.rib:
          p(
            sym([50, 67.4, 50 - nh - 1.8, 67.4, 50 - nh - 2.6, 72.6, 50, 73]),
            l.trimMat,
            same: true,
          );
        default:
          break;
      }
    }
    final hm = l.hoodMat;
    if (hm != null) {
      p(
        [50 - 15, 63, 50 + 15, 63, 50 + 17, 74, 50 + 11, 90, 50, 95, 50 - 11, 90, 50 - 17, 74],
        hm,
        bias: -0.06,
        same: true,
      );
    }
    if (l.neckwear == _Neckwear.scarf) {
      _scarfWrap();
      p([51.4, 74, 56.6, 74, 57.2, 97, 52, 97.6], l.neckMat, same: true);
    }
    final bm = l.bagMat;
    switch (l.bag) {
      case _Bag.backpack:
        final k = sh * 0.78;
        p(sym([50, 73.5, 50 - k, 74.5, 50 - k - 0.4, 112, 50 - k + 2, 114.5, 50, 114.5]), bm);
        p(sym([50, 97, 50 - k + 3.6, 97, 50 - k + 3.6, 110.5, 50, 110.5]), bm, same: true);
      case _Bag.cross:
        p(
          [50 + sh - 4.6, 71.4, 50 + sh - 2.0, 71.4, 50 - wa + 0.2, 107, 50 - wa - 2.4, 105.5],
          bm,
          same: true,
        );
      default:
        break;
    }
  }

  /// 실루엣마다 턱선이 다릅니다: 여성형은 갸름하게, 남성형은 각지게.
  void _head() {
    final ex = rx - 0.6;
    for (final s in const [-1.0, 1.0]) {
      e(50 + s * ex, cy + 3.5, masc ? 3.6 : 3.2, masc ? 4.6 : 4.2, _skin);
    }
    final (jawY, jawX, chin) = switch (a.silhouette) {
      AvatarSilhouette.feminine => (0.74, 0.46, 0.99),
      AvatarSilhouette.neutral => (0.8, 0.56, 0.99),
      AvatarSilhouette.masculine => (0.9, 0.74, 0.985),
    };
    final pts = <double>[cx, cy - ry];
    cubicPoints(
      pts,
      cx,
      cy - ry,
      cx + rx * 0.92,
      cy - ry,
      cx + rx * 1.04,
      cy - ry * 0.25,
      cx + rx * 0.98,
      cy + ry * 0.24,
      7,
    );
    cubicPoints(
      pts,
      cx + rx * 0.98,
      cy + ry * 0.24,
      cx + rx * 0.92,
      cy + ry * jawY,
      cx + rx * jawX,
      cy + ry * chin,
      cx,
      cy + ry * chin,
      7,
    );
    cubicPoints(
      pts,
      cx,
      cy + ry * chin,
      cx - rx * jawX,
      cy + ry * chin,
      cx - rx * 0.92,
      cy + ry * jawY,
      cx - rx * 0.98,
      cy + ry * 0.24,
      7,
    );
    cubicPoints(
      pts,
      cx - rx * 0.98,
      cy + ry * 0.24,
      cx - rx * 1.04,
      cy - ry * 0.25,
      cx - rx * 0.92,
      cy - ry,
      cx,
      cy - ry,
      7,
    );
    // 얼굴이 커서 빛 중심을 조금 내려야 볼 아래가 덜 어둡습니다.
    p(
      pts,
      _skin,
      sphere: [cx - rx * 0.1, cy + ry * 0.15, rx * 1.12, ry * 1.12],
      gain: 0.7,
      bias: 0.3,
      same: true,
    );
  }

  // ── 머리카락 ──────────────────────────────────────

  List<double> _fringe() => switch (a.hair) {
    HairStyle.short => const [
      0.70, -0.30, 0.56, -0.46, 0.40, -0.26, 0.24, -0.48, 0.06, -0.28, //
      -0.12, -0.50, -0.34, -0.30, -0.52, -0.46, -0.70, -0.22, -0.80, -0.16,
    ],
    HairStyle.bob => const [
      0.70,
      -0.28,
      0.58,
      -0.12,
      0.44,
      -0.30,
      0.30,
      -0.10,
      0.14,
      -0.30,
      -0.02,
      -0.10, //
      -0.18, -0.30, -0.34, -0.10, -0.48, -0.30, -0.62, -0.12, -0.74, -0.26,
    ],
    _ => const [
      0.70,
      -0.32,
      0.60,
      -0.16,
      0.48,
      -0.36,
      0.34,
      -0.18,
      0.20,
      -0.40,
      0.04,
      -0.20, //
      -0.10,
      -0.42,
      -0.26,
      -0.20,
      -0.40,
      -0.38,
      -0.54,
      -0.16,
      -0.66,
      -0.34,
      -0.78,
      -0.18,
    ],
  };

  List<double> _capFront() {
    final buzz = a.hair == HairStyle.buzz;
    final sideV = switch (a.hair) {
      HairStyle.ponytail || HairStyle.twinBun => 0.45,
      HairStyle.bun => 0.35,
      HairStyle.short => 0.42,
      HairStyle.buzz => 0.05,
      _ => 0.2,
    };
    final su = buzz ? 1.03 : 1.1;
    final sv = buzz ? 1.07 : 1.12;
    final off = buzz ? -0.03 : -0.06;
    final pts = <double>[];
    for (var deg = 168; deg <= 372; deg += 12) {
      final t = deg * math.pi / 180;
      pts.addAll([hx(su * math.cos(t)), hy(off + sv * math.sin(t))]);
    }
    if (buzz) {
      pts.addAll(
        head([1.0, 0.05, 0.78, -0.3, 0.42, -0.5, 0.0, -0.53, -0.42, -0.5, -0.78, -0.3, -1.0, 0.05]),
      );
      return pts;
    }
    pts.addAll(head([1.1, sideV, 0.9, sideV, 0.86, 0.0, 0.8, -0.22]));
    pts.addAll(head(_fringe()));
    pts.addAll(head([-0.86, 0.0, -0.9, sideV, -1.1, sideV]));
    return pts;
  }

  List<double> _longBack({required bool wavy}) {
    final bottom = g.waistY - 8;
    final w = sh;
    final top = g.shoulderY + 2;
    final left = <double>[
      50,
      hy(-1.1),
      hx(-0.7),
      hy(-0.95),
      hx(-1.12),
      hy(-0.4),
      hx(-1.2),
      hy(0.5),
      50 - rx * 1.24,
      top,
    ];
    const n = 5;
    for (var k = 1; k <= n; k++) {
      final t = k / n;
      final wave = wavy ? math.sin(t * math.pi * 2.4) * 2.0 : 0.0;
      left.addAll([50 - (rx * 1.24 + (w - rx * 1.24) * t) - wave, top + (bottom - top) * t]);
    }
    left.addAll([50 - w * 0.62, bottom + 2, 50 - w * 0.3, bottom - 0.5, 50, bottom + 1.5]);
    return sym(left);
  }

  void _curlyMass({required double bias}) {
    final bottom = g.waistY - 14;
    // 컬 사이가 비어 보이지 않게 뒤에 머리 덩어리를 먼저 깝니다.
    p(
      sym([
        50,
        hy(-1.05),
        hx(-0.95),
        hy(-0.6),
        hx(-1.2),
        hy(0.4),
        50 - sh * 0.92 - rx * 0.2,
        bottom,
        50 - sh * 0.45,
        bottom + rx * 0.2,
        50,
        bottom + rx * 0.1,
      ]),
      _hair,
      bias: bias - 0.1,
    );
    final blobs = <(double, double, double)>[];
    for (var k = 0; k <= 6; k++) {
      final t = (160 + k * 36.67) * math.pi / 180;
      blobs.add((hx(1.06 * math.cos(t)), hy(-0.05 + 1.06 * math.sin(t)), rx * 0.36));
    }
    for (final s in const [-1.0, 1.0]) {
      for (var k = 0; k < 4; k++) {
        final t = k / 3;
        blobs.add((
          50 + s * (rx * 1.12 + (sh * 0.92 - rx * 1.12) * t),
          hy(0.45) + (bottom - hy(0.45)) * t,
          rx * (0.38 - 0.08 * t),
        ));
      }
    }
    for (final (x, y, rr) in blobs) {
      e(x, y, rr, rr * 0.95, _hair, bias: bias, same: true);
    }
  }

  void _hairBehind() {
    switch (a.hair) {
      case HairStyle.wave || HairStyle.long || HairStyle.halfUp:
        p(_longBack(wavy: a.hair == HairStyle.wave), _hair, bias: -0.24, gain: 0.9);
      case HairStyle.curly:
        _curlyMass(bias: -0.2);
      case HairStyle.bob:
        p(
          head([
            -1.12,
            -0.35,
            -1.22,
            0.4,
            -1.16,
            0.86,
            -0.96,
            1.06,
            0.96,
            1.06,
            1.16,
            0.86,
            1.22,
            0.4,
            1.12,
            -0.35,
            0,
            -1.0,
          ]),
          _hair,
          bias: -0.22,
        );
      case HairStyle.ponytail:
        c(hx(0.55), hy(-0.55), hx(1.02), g.shoulderY + 4, rx * 0.3, rx * 0.12, _hair, bias: -0.2);
      case HairStyle.bun:
        e(hx(0), hy(-1.08), rx * 0.44, ry * 0.36, _hair, same: true);
      case HairStyle.twinBun:
        for (final s in const [-1.0, 1.0]) {
          e(hx(s * 0.74), hy(-0.9), rx * 0.36, ry * 0.32, _hair);
        }
      case HairStyle.short || HairStyle.buzz:
        break;
    }
  }

  void _sideLocks({required bool wavy}) {
    for (final s in const [-1.0, 1.0]) {
      p(
        head([
          s * 0.84, -0.05, s * 1.13, -0.22, s * 1.2, 0.55, s * 1.12, 1.12, //
          s * 1.0, 1.42, s * 0.86, 1.12, s * 0.84, 0.5,
        ]),
        _hair,
        bias: -0.02,
        same: true,
      );
    }
  }

  void _hairFront() {
    final m = a.hair == HairStyle.buzz ? _buzz : _hair;
    p(_capFront(), m, sphere: _hairSphere, same: true);
    switch (a.hair) {
      case HairStyle.wave || HairStyle.long || HairStyle.halfUp:
        _sideLocks(wavy: a.hair == HairStyle.wave);
      case HairStyle.curly:
        for (final s in const [-1.0, 1.0]) {
          for (final (u, v, k) in const [
            (1.0, 0.3, 0.26),
            (1.06, 0.78, 0.25),
            (0.98, 1.22, 0.22),
          ]) {
            e(hx(s * u), hy(v), rx * k, rx * k * 0.95, _hair, same: true);
          }
        }
      case HairStyle.bob:
        for (final s in const [-1.0, 1.0]) {
          p(
            head([
              s * 0.84,
              -0.05,
              s * 1.13,
              -0.2,
              s * 1.2,
              0.5,
              s * 1.1,
              0.92,
              s * 0.88,
              1.04,
              s * 0.78,
              0.9,
              s * 0.84,
              0.5,
            ]),
            _hair,
            bias: -0.02,
            same: true,
          );
        }
      case HairStyle.ponytail:
        for (final s in const [-1.0, 1.0]) {
          p(head([s * 0.9, 0.1, s * 1.06, 0.2, s * 1.0, 0.75, s * 0.9, 0.62]), _hair, same: true);
        }
      default:
        break;
    }
  }

  void _hairBack() {
    final m = a.hair == HairStyle.buzz ? _buzz : _hair;
    final bottomV = switch (a.hair) {
      HairStyle.short => 0.8,
      HairStyle.buzz => 0.68,
      HairStyle.ponytail || HairStyle.bun || HairStyle.twinBun => 0.74,
      _ => 0.92,
    };
    final buzz = a.hair == HairStyle.buzz;
    final su = buzz ? 1.03 : 1.1;
    final sv = buzz ? 1.07 : 1.12;
    final arc = <double>[];
    for (var deg = 160; deg <= 380; deg += 12) {
      final t = deg * math.pi / 180;
      arc.addAll([hx(su * math.cos(t)), hy(-0.06 + sv * math.sin(t))]);
    }
    arc.addAll(
      head([
        1.04,
        bottomV - 0.12,
        0.5,
        bottomV,
        0,
        bottomV + 0.08,
        -0.5,
        bottomV,
        -1.04,
        bottomV - 0.12,
      ]),
    );
    p(arc, m, sphere: _hairSphere, same: true);
    switch (a.hair) {
      case HairStyle.wave || HairStyle.long || HairStyle.halfUp:
        p(_longBack(wavy: a.hair == HairStyle.wave), _hair, bias: -0.02, same: true);
        if (a.hair == HairStyle.halfUp) {
          final y = hy(-0.3);
          e(50, y, rx * 0.2, ry * 0.16, _hair, same: true);
          p(
            [49.4, y, 50 - rx * 0.44, y - ry * 0.17, 50 - rx * 0.42, y + ry * 0.15],
            _top,
            same: true,
          );
          p(
            [50.6, y, 50 + rx * 0.44, y - ry * 0.17, 50 + rx * 0.42, y + ry * 0.15],
            _top,
            same: true,
          );
          e(50, y, rx * 0.1, ry * 0.09, _top, same: true);
        }
      case HairStyle.curly:
        _curlyMass(bias: 0);
      case HairStyle.bob:
        p(
          head([
            -1.12,
            -0.35,
            -1.24,
            0.45,
            -1.16,
            0.9,
            -0.92,
            1.08,
            -0.4,
            1.12,
            0.0,
            1.06,
            0.4,
            1.12, //
            0.92,
            1.08,
            1.16,
            0.9,
            1.24,
            0.45,
            1.12,
            -0.35,
            0.6,
            -0.95,
            0,
            -1.12,
            -0.6,
            -0.95,
          ]),
          _hair,
          sphere: _hairSphere,
          same: true,
        );
      case HairStyle.ponytail:
        final end = g.shoulderY + 12;
        final mid = (hy(-0.4) + end) / 2;
        c(50, hy(-0.42), 51.5, mid, rx * 0.34, rx * 0.26, _hair, same: true);
        c(51.5, mid, 49.5, end, rx * 0.26, rx * 0.1, _hair, same: true);
        e(50, hy(-0.42), rx * 0.2, ry * 0.11, _top, same: true);
      case HairStyle.bun:
        e(50, hy(-0.72), rx * 0.44, ry * 0.38, _hair, same: true);
        e(50, hy(-0.38), rx * 0.24, ry * 0.07, _top, same: true);
      case HairStyle.twinBun:
        for (final s in const [-1.0, 1.0]) {
          e(hx(s * 0.72), hy(-0.74), rx * 0.36, ry * 0.32, _hair, same: true);
        }
      case HairStyle.short || HairStyle.buzz:
        break;
    }
  }

  // ── 세부 도트 ─────────────────────────────────────

  /// 얼굴: 여성형은 큰 눈·속눈썹·볼터치, 남성형은 가는 눈·굵은 눈썹, 중성은 그 사이.
  void _face(PixelImage img, List<PixelRamp> ramps) {
    final w = r.width;
    final x0 = (cx * unit).round();
    final skin = a.skin.toARGB32();
    final hairTone = a.hairTone.toARGB32();
    void put(int x, int y, int color) {
      if (x < 0 || y < 0 || x >= w || y >= r.height) return;
      if (r.mat[y * w + x] != _skin) return;
      img.pixels[y * w + x] = color;
    }

    const lash = 0xFF3A2620;
    const shine = 0xFFF2EADC;
    final brow = mixArgb(ramps[_hair].shades[0], tacticsOutline, 0.3);
    final iris = muteArgb(mixArgb(0xFF3A2830, hairTone, 0.2));
    final ey = (hy(0.08) * unit).floor();
    final my = (hy(0.56) * unit).floor();
    switch (a.silhouette) {
      case AvatarSilhouette.feminine:
        final soft = mixArgb(brow, skin, 0.35);
        final lip = mixArgb(skin, 0xFFD9506A, 0.62);
        final blush = mixArgb(skin, 0xFFFF7A92, 0.32);
        for (final (left, outer) in [(x0 - 5, x0 - 6), (x0 + 3, x0 + 5)]) {
          put(left, ey, lash);
          put(left + 1, ey, lash);
          put(outer, ey, lash);
          put(outer, ey - 1, lash);
          put(left, ey + 1, shine);
          put(left + 1, ey + 1, iris);
          put(left, ey + 2, iris);
          put(left + 1, ey + 2, iris);
          put(left, ey - 3, soft);
          put(left + 1, ey - 3, soft);
        }
        put(x0 - 1, my, lip);
        put(x0, my, lip);
        for (final bx in [x0 - 7, x0 - 6, x0 + 5, x0 + 6]) {
          put(bx, my - 1, blush);
        }
      case AvatarSilhouette.neutral:
        final lip = mixArgb(skin, 0xFFB0605E, 0.45);
        for (final left in [x0 - 5, x0 + 3]) {
          put(left, ey, lash);
          put(left + 1, ey, lash);
          put(left, ey + 1, shine);
          put(left + 1, ey + 1, iris);
          put(left, ey + 2, iris);
          put(left + 1, ey + 2, iris);
          put(left, ey - 2, brow);
          put(left + 1, ey - 2, brow);
        }
        put(x0 - 1, my, lip);
        put(x0, my, lip);
        final blush = mixArgb(skin, 0xFFFF8A92, 0.16);
        put(x0 - 6, my - 1, blush);
        put(x0 + 5, my - 1, blush);
      case AvatarSilhouette.masculine:
        final thick = mixArgb(brow, tacticsOutline, 0.35);
        final lip = mixArgb(skin, 0xFF7A4038, 0.42);
        for (final left in [x0 - 5, x0 + 3]) {
          put(left, ey + 1, lash);
          put(left + 1, ey + 1, lash);
          put(left, ey + 2, iris);
          put(left + 1, ey + 2, iris);
          final bx = left < x0 ? left - 1 : left;
          for (var k = 0; k < 3; k++) {
            put(bx + k, ey - 1, thick);
          }
        }
        put(x0 - 1, my, lip);
        put(x0, my, lip);
        put(x0 + 1, my, lip);
    }
  }

  /// 그린 뒤 찍는 무늬: 윗옷 무늬, 셔츠 단추선, 치마 주름, 패딩 퀼팅·니트 결, 지퍼·단추, 옆줄, 목걸이.
  void _details(PixelImage img, List<PixelRamp> ramps) {
    final l = look;
    final w = r.width;
    final h = r.height;
    final mid = w ~/ 2;
    int px(double v) => (v * unit).floor();
    bool plain(int i, int m) {
      if (r.mat[i] != m) return false;
      final c = img.pixels[i];
      return c != ramps[m].outline && c != ramps[m].line;
    }

    /// 같은 밝기 단계의 다른 재질 색.
    int tone(int i, int from, int to) {
      final k = ramps[from].shades.indexOf(img.pixels[i]);
      return ramps[to].shades[k < 0 ? 1 : k];
    }

    void each(void Function(int x, int y, int i) f) {
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          f(x, y, y * w + x);
        }
      }
    }

    // 윗옷 무늬
    final tm = l.topMat;
    final pm = l.patternMat;
    final topIds = {..._torsoIds, ..._topSleeveIds, if (l.dress) ..._skirtIds};
    bool onTop(int i) => topIds.contains(r.obj[i]) && plain(i, tm);
    switch (l.pattern) {
      case _Pattern.none:
        break;
      case _Pattern.stripes:
        each((x, y, i) {
          if (y % 3 == 0 && onTop(i)) img.pixels[i] = tone(i, tm, pm);
        });
      case _Pattern.check:
        each((x, y, i) {
          if (!onTop(i)) return;
          final a = x % 4 == 1;
          final b = y % 4 == 1;
          if (a && b) {
            img.pixels[i] = ramps[pm].shades[0];
          } else if (a || b) {
            img.pixels[i] = tone(i, tm, pm);
          }
        });
      case _Pattern.cable:
        each((x, y, i) {
          if ((x - mid) % 3 == 1 && y.isEven && onTop(i)) img.pixels[i] = ramps[tm].shades[0];
        });
      case _Pattern.dots:
        each((x, y, i) {
          if (y % 3 == 1 && (x + y ~/ 3 * 2) % 4 == 0 && onTop(i)) {
            img.pixels[i] = ramps[pm].shades[2];
          }
        });
      case _Pattern.graphic:
        if (back) break;
        final gx = 50 * unit;
        final gy = 84 * unit;
        each((x, y, i) {
          final dx = x + 0.5 - gx;
          final dy = y + 0.5 - gy;
          final d = dx * dx + dy * dy;
          if (d > 7.3 || !onTop(i)) return;
          img.pixels[i] = d < 2.6 ? ramps[pm].shades[2] : ramps[pm].shades[1];
        });
      case _Pattern.logo:
        if (back) break;
        for (final x in [px(43), px(43) + 1]) {
          final i = px(81) * w + x;
          if (onTop(i)) img.pixels[i] = ramps[pm].shades[2];
        }
    }

    // 셔츠 단추선
    if (!back && l.top == _Top.shirt && l.neckwear != _Neckwear.tie) {
      final x = mid - 1;
      for (var y = px(79); y < px(l.hemY); y++) {
        final i = y * w + x;
        if (!onTop(i)) continue;
        img.pixels[i] = (y - px(79)) % 4 == 2 ? ramps[_white].shades[2] : ramps[tm].shades[0];
      }
    }

    // 치마 주름
    if (l.pleated || l.bottom == _Bottom.pleats) {
      final sm = l.dress ? tm : l.bottomMat;
      final top = px(110);
      each((x, y, i) {
        if (y >= top && (x - mid) % 3 == 1 && _skirtIds.contains(r.obj[i]) && plain(i, sm)) {
          img.pixels[i] = ramps[sm].shades[0];
        }
      });
    }

    // 겉옷 결: 패딩 퀼팅, 플리스 털, 니트 결
    final om = l.outerMat;
    final tr = l.trimMat;
    final outerAll = {..._outerIds, ..._outerSleeveIds};
    bool onOuter(int i) => outerAll.contains(r.obj[i]) && plain(i, om);
    switch (l.outer) {
      case _Outer.puffer || _Outer.longPuffer:
        final y0 = px(78);
        each((x, y, i) {
          if (y > y0 && (y - y0) % 5 == 0 && onOuter(i)) img.pixels[i] = ramps[om].shades[0];
        });
      case _Outer.fleece:
        each((x, y, i) {
          if ((x * 7 + y * 5) % 9 == 0 && onOuter(i)) img.pixels[i] = ramps[om].shades[2];
        });
      case _Outer.vest || _Outer.cardigan || _Outer.cropCardigan:
        each((x, y, i) {
          if ((x - mid) % 3 == 1 && y.isEven && onOuter(i)) img.pixels[i] = ramps[om].shades[0];
        });
      default:
        break;
    }

    if (!back) {
      // 지퍼
      final zipEnd = switch (l.outer) {
        _Outer.puffer || _Outer.longPuffer || _Outer.track || _Outer.fleece => l.spec.hem - 0.5,
        _Outer.windbreaker => 91.0,
        _ => 0.0,
      };
      for (var y = px(64); y < px(zipEnd); y++) {
        final i = y * w + mid - 1;
        if (plain(i, om) || plain(i, tr)) img.pixels[i] = ramps[_steel].shades[1];
      }

      // 단추
      var buttons = const <(double, double)>[];
      var bc = _white;
      switch (l.outer) {
        case _Outer.varsity || _Outer.coach:
          buttons = const [(50, 88), (50, 96), (50, 104), (50, 111)];
        case _Outer.cardigan:
          buttons = const [(45, 90), (45, 98), (45, 106), (45, 114)];
          bc = _cream;
        case _Outer.cropCardigan:
          buttons = const [(50, 89), (50, 94)];
          bc = _cream;
        case _Outer.trench || _Outer.shortCoat:
          buttons = const [(42.5, 86), (57.5, 86), (42.5, 94), (57.5, 94)];
          bc = _leather;
        case _Outer.tweed:
          buttons = const [(46.6, 80), (53.4, 80), (46.6, 92), (53.4, 92)];
          bc = _metal;
        case _Outer.denim:
          buttons = const [(42.8, 92), (57.2, 92), (42.8, 100), (57.2, 100)];
          bc = _metal;
        case _Outer.blazer when l.closed:
          buttons = const [(50, 101)];
          bc = _ink;
        default:
          break;
      }
      for (final (bx, by) in buttons) {
        final x = bx == 50 ? mid - 1 : px(bx);
        final i = px(by) * w + x;
        if (plain(i, om) || plain(i, tr)) img.pixels[i] = ramps[bc].shades[bc == _ink ? 0 : 2];
      }

      // 바시티 가슴 글자
      if (l.outer == _Outer.varsity) {
        for (var y = px(81); y < px(81) + 3; y++) {
          for (var x = px(40); x < px(40) + 2; x++) {
            final i = y * w + x;
            if (plain(i, om)) img.pixels[i] = ramps[tr].shades[1];
          }
        }
      }

      // 목걸이
      if (l.neckwear == _Neckwear.chain || l.neckwear == _Neckwear.pearls) {
        final pearls = l.neckwear == _Neckwear.pearls;
        final color = pearls ? ramps[_cream].shades[2] : ramps[_metal].shades[2];
        final x0 = px(50 - nh - 1.4);
        final y0 = px(71);
        final y1 = px(pearls ? 78 : 80.5);
        bool where(int x, int y) {
          final m = r.mat[y * w + x];
          return (m == _skin || m == tm) && (!pearls || y.isEven);
        }

        stampLine(img, x0, y0, mid - 1, y1, color, where: where);
        stampLine(img, w - 1 - x0, y0, mid, y1, color, where: where);
        if (!pearls && where(mid - 1, y1 + 1)) img.pixels[(y1 + 1) * w + mid - 1] = color;
      }
    }

    // 트랙 옆줄
    if (l.outer == _Outer.track) _sideStripe(img, _outerSleeveIds, ramps[tr].shades[2]);
    if (l.bottom == _Bottom.track) _sideStripe(img, _legIds, ramps[_white].shades[2]);
  }

  /// 소매·바짓단 바깥쪽을 따라 한 줄을 긋습니다.
  void _sideStripe(PixelImage img, Set<int> ids, int color) {
    final w = r.width;
    final half = w ~/ 2;
    for (var y = 0; y < r.height; y++) {
      for (var x = 0; x < half; x++) {
        if (!ids.contains(r.obj[y * w + x])) continue;
        if (ids.contains(r.obj[y * w + x + 1])) img.pixels[y * w + x + 1] = color;
        break;
      }
      for (var x = w - 1; x >= half; x--) {
        if (!ids.contains(r.obj[y * w + x])) continue;
        if (ids.contains(r.obj[y * w + x - 1])) img.pixels[y * w + x - 1] = color;
        break;
      }
    }
  }

  void _buzzTexture(PixelImage img, PixelRamp ramp) {
    for (var y = 0; y < r.height; y++) {
      for (var x = 0; x < r.width; x++) {
        final i = y * r.width + x;
        if (r.mat[i] == _buzz &&
            img.pixels[i] == ramp.shades[ramp.shades.length - 2] &&
            (x + 2 * y) % 3 == 0) {
          img.pixels[i] = ramp.shades[ramp.shades.length - 3];
        }
      }
    }
  }
}
