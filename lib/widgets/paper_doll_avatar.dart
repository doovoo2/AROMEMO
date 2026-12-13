import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/avatar.dart';
import '../data/models.dart';
import '../data/paper_doll_manifest.dart';
import 'signature_watercolor_avatar.dart';

/// 종이인형 아바타(v2): 한 장의 베이스를 고른 피부톤으로 물들이고 이목구비·의상·헤어 레이어를 겹쳐 그립니다.
///
/// 모든 레이어는 같은 512×1024 틀, 같은 마네킹 위치에 맞춰져 있습니다(아바타 v2 작업 폴더 masters).
/// 그리는 순서(검수 시트 v2_review_sheet.compose와 같음):
/// - 앞모습: 몸 뒤로 흐르는 머리 → 피부톤 베이스(가림 마스크로 신발 옆 발·소매 위 어깨 윤곽 지움, 옷 아래 옅은 그림자)
///   → 얼굴 음영(곱하기) → 입술 → 흰자·하이라이트 → 눈썹(머리색) → 이목구비 선 → 의상 → 상의·하의 색 → 앞머리
/// - 뒷모습: 베이스 → 의상 → 색 → 머리(옷 위)
///
/// 의상·헤어의 색 바꾸기 레이어는 회색 명도입니다. 기준 밝기 m(목록에 적힘)이 고른 색 C가 되도록
/// 어두운 곳은 같은 비율로 어둡게(주름·선), 밝은 곳은 흰색 쪽으로 올립니다.

/// 색의 밝기(검수 시트와 같은 가중치).
double _lum(double r, double g, double b) => 0.3 * r + 0.59 * g + 0.11 * b;

/// 피부톤에 따라 바뀌는 얼굴 값: 흰자·하이라이트 밝기 배율과 입술색.
/// 밝은 피부는 얼굴 그림의 입술색 그대로, 중간(#C68E6A)·어두운(#804B2F) 피부로 갈수록 정해 둔 색으로 옮깁니다.
({double lightScale, Color lip}) faceToneFor(Color skin, Color faceLip, Color baseSkin) {
  const medium = Color(0xFFC68E6A), dark = Color(0xFF804B2F);
  const lipMedium = Color(0xFFA86258), lipDark = Color(0xFF7A3E38);
  double l(Color c) => _lum(c.r, c.g, c.b);
  final ls = l(skin), l0 = l(baseSkin), l1 = l(medium), l2 = l(dark);
  if (ls >= l0) return (lightScale: 1.0, lip: faceLip);
  if (ls >= l1) {
    final t = (l0 - ls) / (l0 - l1);
    return (lightScale: 1 - 0.04 * t, lip: Color.lerp(faceLip, lipMedium, t)!);
  }
  final t = ((l1 - ls) / (l1 - l2)).clamp(0.0, 1.0);
  return (lightScale: 0.96 - 0.04 * t, lip: Color.lerp(lipMedium, lipDark, t)!);
}

/// 눈썹 색: 밝은 머리는 더 어둡고 따뜻하게(금발 눈썹이 어두운 피부에서 초록빛으로 보이지 않게).
Color browColorFor(Color hair) {
  if (_lum(hair.r, hair.g, hair.b) > 0.4) return Color.lerp(hair, const Color(0xFF4A3426), 0.5)!;
  return Color.from(
    alpha: 1,
    red: (hair.r * 0.9 + 0.03).clamp(0, 1),
    green: (hair.g * 0.9 + 0.03).clamp(0, 1),
    blue: (hair.b * 0.9 + 0.03).clamp(0, 1),
  );
}

/// 그릴 레이어를 정하는 데 필요한 값만 모은 것(같으면 같은 그림).
@immutable
class PaperDollSpec {
  const PaperDollSpec({
    required this.garment,
    required this.male,
    required this.skin,
    required this.hair,
    required this.face,
    this.glasses,
    required this.view,
    required this.top,
    required this.bottom,
    required this.hairColor,
  });

  final String garment;
  final bool male;
  final Color skin;
  final String hair;
  final String face;

  /// 안경 id(없으면 null). 앞모습에만 그립니다.
  final String? glasses;
  final BodyView view;

  /// 상의·하의 색(그 레이어가 없으면 쓰지 않음).
  final Color top;
  final Color bottom;
  final Color hairColor;

  static const _dir = 'assets/avatars/doll';

  /// 남성 실루엣 기본 헤어(남성 전용 댄디컷).
  static const maleDefaultHair = 'dandy_short';

  /// 여성 실루엣 기본 헤어(목록에 기본값이 없을 때).
  static const femaleDefaultHair = 'layered_ccurl';
  static const femaleDefaultFace = 'classic';
  static const maleDefaultFace = 'clean';

  /// 예전(v1) 남성 헤어 id → v2 id.
  static const _maleHairAlias = {'leaf_short': 'wolf'};

  factory PaperDollSpec.of(Avatar a, BodyView view) {
    final preset = WcStylePreset.byId(a.wcStyleId);
    final set = SignatureWatercolorLayerSet.of(a);
    final id = dollGarments.containsKey(set.id) ? set.id : 'rose';
    final g = dollGarments[id]!;
    final hairs = g.male ? dollHairsMale : dollHairsFemale;
    String? pick(String? h) {
      if (h == null) return null;
      final v = g.male ? (_maleHairAlias[h] ?? h) : h;
      return hairs.containsKey(v) ? v : null;
    }

    final hair =
        pick(a.wcHairId) ??
        pick(preset?.pairedHairId) ??
        pick(set.defaultHairId) ??
        pick(dollDefaultHairs[id]) ??
        (g.male ? maleDefaultHair : femaleDefaultHair);
    final faces = g.male ? dollFacesMale : dollFacesFemale;
    final face = faces.containsKey(a.faceId)
        ? a.faceId!
        : (g.male ? maleDefaultFace : femaleDefaultFace);
    return PaperDollSpec(
      garment: id,
      male: g.male,
      skin: a.skin,
      hair: hair,
      face: face,
      glasses: dollGlasses.contains(a.glassesId) ? a.glassesId : null,
      view: view == BodyView.back ? BodyView.back : BodyView.front,
      top: a.top,
      bottom: a.bottom,
      hairColor: a.hairTone,
    );
  }

  bool get back => view == BodyView.back;
  String get gender => male ? 'male' : 'female';
  String get _v => back ? 'back' : 'front';
  DollGarmentView get layers => back ? dollGarments[garment]!.back : dollGarments[garment]!.front;
  DollHair get _hairInfo => (male ? dollHairsMale : dollHairsFemale)[hair]!;

  String get baseAsset => '$_dir/bases/${gender}_$_v.webp';
  Color get baseSkin => Color(dollBaseSkin['${gender}_$_v']!);
  String get garmentAsset => '$_dir/garments/${garment}_$_v.webp';
  String? get hideAsset => layers.hide ? '$_dir/garments/${garment}_${_v}_hide.webp' : null;
  String get topAsset => '$_dir/garments/${garment}_${_v}_top.webp';
  String get bottomAsset => '$_dir/garments/${garment}_${_v}_bottom.webp';

  /// 앞모습에서 몸 뒤로 보이는 머리(없는 스타일은 null).
  String? get hairBehindAsset => back || _hairInfo.behindMid == null
      ? null
      : '$_dir/hairs/$gender/${hair}_front_behind_mask.webp';
  double get hairBehindMid => _hairInfo.behindMid ?? 0.5;
  String get hairOverAsset =>
      '$_dir/hairs/$gender/${hair}_${back ? 'back' : 'front_over'}_mask.webp';
  double get hairOverMid => back ? _hairInfo.backMid : _hairInfo.overMid;

  String faceAsset(String part) => '$_dir/faces/$gender/${face}_$part.webp';
  String? get glassesAsset =>
      back || glasses == null ? null : '$_dir/glasses/$gender/$glasses.webp';
  Color get faceLip => Color((male ? dollFacesMale : dollFacesFemale)[face]!);

  @override
  bool operator ==(Object other) =>
      other is PaperDollSpec &&
      other.garment == garment &&
      other.male == male &&
      other.skin == skin &&
      other.hair == hair &&
      other.face == face &&
      other.glasses == glasses &&
      other.view == view &&
      other.top == top &&
      other.bottom == bottom &&
      other.hairColor == hairColor;

  @override
  int get hashCode =>
      Object.hash(garment, male, skin, hair, face, glasses, view, top, bottom, hairColor);
}

/// 한 번에 그릴 레이어 묶음.
class _DollFrame {
  const _DollFrame({
    required this.spec,
    required this.base,
    required this.garment,
    this.hide,
    this.hairBehind,
    this.faceTone,
    this.faceLip,
    this.faceLight,
    this.faceBrow,
    this.faceInk,
    this.glasses,
    this.top,
    this.bottom,
    this.hairOver,
  });

  final PaperDollSpec spec;
  final ui.Image base;
  final ui.Image garment;
  final ui.Image? hide;
  final ui.Image? hairBehind;
  final ui.Image? faceTone;
  final ui.Image? faceLip;
  final ui.Image? faceLight;
  final ui.Image? faceBrow;
  final ui.Image? faceInk;
  final ui.Image? glasses;
  final ui.Image? top;
  final ui.Image? bottom;
  final ui.Image? hairOver;
}

/// 디코딩한 레이어와 물들인 레이어를 기억해 둡니다(최근 것 위주로 [_maxBytes]까지).
abstract final class _DollImages {
  /// 풀어 둔 레이어의 메모리 상한(대략 RGBA 바이트). 512×1024 한 장이 2MB라 큰 그림 24장 정도입니다.
  static const _maxBytes = 48 << 20;
  static final _cache = <String, Future<ui.Image?>>{};
  static final _bytes = <String, int>{};
  static var _total = 0;

  static Future<ui.Image?> _remember(String key, Future<ui.Image?> Function() make) {
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit; // 최근에 쓴 것으로
      return hit;
    }
    final future = () async {
      try {
        return await make();
      } catch (_) {
        return null; // 없는 레이어
      }
    }();
    _cache[key] = future;
    future.then((img) {
      if (img == null) {
        if (identical(_cache[key], future)) _cache.remove(key);
        return;
      }
      if (!identical(_cache[key], future)) return;
      final b = img.width * img.height * 4;
      _bytes[key] = b;
      _total += b;
      // 오래된 것부터 버립니다(지금 그리는 그림은 위젯이 들고 있어서 그대로 보입니다).
      while (_total > _maxBytes && _cache.length > 1) {
        final old = _cache.keys.first;
        _cache.remove(old);
        _total -= _bytes.remove(old) ?? 0;
      }
    });
    return future;
  }

  static Future<ui.Image> _decode(String asset, int width) async {
    final data = await rootBundle.load(asset);
    final buffer = await ui.ImmutableBuffer.fromUint8List(data.buffer.asUint8List());
    // instantiateImageCodecFromBuffer가 내부에서 buffer.dispose()를 호출하므로 여기서는 codec만 해제합니다.
    final codec = await ui.instantiateImageCodecFromBuffer(
      buffer,
      targetWidth: width >= 512 ? null : width,
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  static Future<ui.Image> _fromPremultiplied(Uint8List px, int width, int height) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(px);
    ui.ImageDescriptor? desc;
    ui.Codec? codec;
    try {
      desc = ui.ImageDescriptor.raw(
        buffer,
        width: width,
        height: height,
        pixelFormat: ui.PixelFormat.rgba8888,
      );
      codec = await desc.instantiateCodec();
      return (await codec.getNextFrame()).image;
    } finally {
      codec?.dispose();
      desc?.dispose();
      buffer.dispose();
    }
  }

  /// 에셋을 디코딩해 straight RGBA 바이트와 크기를 꺼내고 원본 GPU 이미지는 즉시 해제합니다.
  /// (`Isolate.run` 클로저 스코프에 `ui.Image` 네이티브 객체가 섞여 들어가지 않도록 분리합니다.)
  static Future<(Uint8List, int, int)> _decodeStraightRgba(String asset, int width) async {
    final src = await _decode(asset, width);
    try {
      final data = await src.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
      return (data!.buffer.asUint8List(), src.width, src.height);
    } finally {
      src.dispose();
    }
  }

  static Future<ui.Image?> plain(String asset, int width) =>
      _remember('$asset@$width', () => _decode(asset, width));

  static Future<ui.Image?> recolored(String asset, Color color, double mid, int width) =>
      _remember('$asset@$width#${color.toARGB32()}', () async {
        final (raw, w, h) = await _decodeStraightRgba(asset, width);
        final px = kIsWeb || w < 384
            ? recolorLayer(raw, color, mid: mid)
            : await Isolate.run(() => recolorLayer(raw, color, mid: mid));
        return _fromPremultiplied(px, w, h);
      });

  static Future<ui.Image?> skinned(String asset, Color skin, Color baseSkin, int width) =>
      _remember('$asset@$width~${skin.toARGB32()}', () async {
        final (raw, w, h) = await _decodeStraightRgba(asset, width);
        final px = kIsWeb || w < 384
            ? tintSkin(raw, skin, baseSkin)
            : await Isolate.run(() => tintSkin(raw, skin, baseSkin));
        return _fromPremultiplied(px, w, h);
      });
}

/// 회색 명도 레이어(straight RGBA)를 [color]로 물들여 premultiplied RGBA로 돌려줍니다.
///
/// 기준 밝기 m([mid], 없으면 불투명 픽셀 평균)이 고른 색 C가 되도록:
/// - g ≤ m: C × g/m (주름·잉크 선은 같은 비율로 어둡게)
/// - g > m: C에서 흰색 쪽으로 (g − m)/(1 − m) × lift. 어두운 색일수록 하이라이트를 덜 올려 물빠짐을 막습니다.
@visibleForTesting
Uint8List recolorLayer(Uint8List straight, Color color, {double? mid}) {
  final n = straight.length ~/ 4;
  var m = mid;
  if (m == null) {
    var sum = 0.0, count = 0;
    for (var i = 0; i < n; i++) {
      if (straight[i * 4 + 3] < 200) continue;
      sum += straight[i * 4];
      count++;
    }
    m = count == 0 ? 0.5 : sum / count / 255;
  }
  m = m.clamp(0.05, 0.95);
  final cr = color.r, cg = color.g, cb = color.b;
  final lift = 0.35 + 0.5 * _lum(cr, cg, cb);
  // 명도(0~255)마다 결과 색을 미리 계산해 둡니다(픽셀마다 계산할 때보다 약 4.5배 빠르고 결과는 같음).
  final lr = Float64List(256), lg = Float64List(256), lb = Float64List(256);
  for (var v = 0; v < 256; v++) {
    final g = v / 255;
    if (g <= m) {
      final f = g / m;
      lr[v] = cr * f;
      lg[v] = cg * f;
      lb[v] = cb * f;
    } else {
      final t = math.min(1.0, (g - m) / (1 - m)) * lift;
      lr[v] = cr + (1 - cr) * t;
      lg[v] = cg + (1 - cg) * t;
      lb[v] = cb + (1 - cb) * t;
    }
  }
  final out = Uint8List(straight.length);
  for (var i = 0; i < straight.length; i += 4) {
    final a = straight[i + 3];
    if (a == 0) continue;
    final g = straight[i];
    final k = a / 255;
    out[i] = (lr[g] * k * 255 + 0.5).toInt();
    out[i + 1] = (lg[g] * k * 255 + 0.5).toInt();
    out[i + 2] = (lb[g] * k * 255 + 0.5).toInt();
    out[i + 3] = a;
  }
  return out;
}

/// 베이스(밝은 마스터 피부, straight RGBA)를 [skin] 톤으로 옮겨 premultiplied RGBA로 돌려줍니다.
/// 피부 대비 비율(base/baseSkin)을 [skin]에 곱합니다. 어두운 피부일수록 감마를 올려 음영·선이 묻히지 않게 합니다.
@visibleForTesting
Uint8List tintSkin(Uint8List straight, Color skin, Color baseSkin) {
  final lt = _lum(skin.r, skin.g, skin.b), ls = _lum(baseSkin.r, baseSkin.g, baseSkin.b);
  final gamma = 1 + 0.6 * math.max(0.0, 1 - lt / ls);
  final tr = skin.r, tg = skin.g, tb = skin.b;
  final sr = baseSkin.r, sg = baseSkin.g, sb = baseSkin.b;
  // 채널 값(0~255)마다 미리 계산해 둡니다.
  final lr = Float64List(256), lg = Float64List(256), lb = Float64List(256);
  for (var v = 0; v < 256; v++) {
    final x = v / 255;
    lr[v] = (math.pow((x / sr).clamp(0.0, 1.2), gamma) * tr).clamp(0.0, 1.0);
    lg[v] = (math.pow((x / sg).clamp(0.0, 1.2), gamma) * tg).clamp(0.0, 1.0);
    lb[v] = (math.pow((x / sb).clamp(0.0, 1.2), gamma) * tb).clamp(0.0, 1.0);
  }
  final out = Uint8List(straight.length);
  for (var i = 0; i < straight.length; i += 4) {
    final a = straight[i + 3];
    if (a == 0) continue;
    final k = a.toDouble();
    out[i] = (lr[straight[i]] * k).round();
    out[i + 1] = (lg[straight[i + 1]] * k).round();
    out[i + 2] = (lb[straight[i + 2]] * k).round();
    out[i + 3] = a;
  }
  return out;
}

Future<_DollFrame?> _loadFrame(PaperDollSpec s, int width) async {
  Future<ui.Image?> plain(String? asset) =>
      asset == null ? Future.value() : _DollImages.plain(asset, width);
  Future<ui.Image?> tinted(String? asset, Color color, double? mid) => asset == null || mid == null
      ? Future.value()
      : _DollImages.recolored(asset, color, mid, width);
  final front = !s.back;
  final images = await Future.wait([
    _DollImages.skinned(s.baseAsset, s.skin, s.baseSkin, width),
    plain(s.garmentAsset),
    plain(s.hideAsset),
    tinted(s.hairBehindAsset, s.hairColor, s.hairBehindMid),
    plain(front ? s.faceAsset('tone') : null),
    plain(front ? s.faceAsset('lip') : null),
    plain(front ? s.faceAsset('light') : null),
    plain(front ? s.faceAsset('brow') : null),
    plain(front ? s.faceAsset('ink') : null),
    tinted(s.topAsset, s.top, s.layers.topMid),
    tinted(s.bottomAsset, s.bottom, s.layers.bottomMid),
    tinted(s.hairOverAsset, s.hairColor, s.hairOverMid),
    plain(s.glassesAsset),
  ]);
  final base = images[0], garment = images[1];
  if (base == null || garment == null) return null;
  return _DollFrame(
    spec: s,
    base: base,
    garment: garment,
    hide: images[2],
    hairBehind: images[3],
    faceTone: images[4],
    faceLip: images[5],
    faceLight: images[6],
    faceBrow: images[7],
    faceInk: images[8],
    top: images[9],
    bottom: images[10],
    hairOver: images[11],
    glasses: images[12],
  );
}

/// 화면 폭에 맞는 디코딩 폭(작은 썸네일은 작게 풀어 메모리를 아낍니다).
int _decodeWidth(double? logicalWidth, double dpr) {
  if (logicalWidth == null || !logicalWidth.isFinite) return 512;
  final px = logicalWidth * dpr;
  for (final w in const [128, 192, 256, 384]) {
    if (px <= w) return w;
  }
  return 512;
}

/// 종이인형 아바타 그림. 크기는 부모(또는 [width]·[height])를 가득 채웁니다(1:2 비율 그림).
class PaperDollSprite extends StatefulWidget {
  const PaperDollSprite({
    super.key,
    required this.avatar,
    required this.view,
    this.width,
    this.height,
  });

  final Avatar avatar;
  final BodyView view;
  final double? width;
  final double? height;

  /// 다음에 보여 줄 아바타 그림을 미리 풀어 둡니다.
  static Future<void> precache(Avatar avatar, {double? width, double dpr = 3}) async {
    final w = _decodeWidth(width, dpr);
    await Future.wait([
      _loadFrame(PaperDollSpec.of(avatar, BodyView.front), w),
      _loadFrame(PaperDollSpec.of(avatar, BodyView.back), w),
    ]);
  }

  @override
  State<PaperDollSprite> createState() => _PaperDollSpriteState();
}

class _PaperDollSpriteState extends State<PaperDollSprite> {
  // 새 페이지의 첫 프레임에 같은 모습의 아바타가 이미 그려져 있으면 바로 보여 준다.
  // 약한 참조라 화면과 레이어 캐시가 해제한 이미지를 별도로 붙잡지 않는다.
  static final _recent = <PaperDollSpec, WeakReference<_DollFrame>>{};

  PaperDollSpec? _spec;
  int _width = 0;
  _DollFrame? _frame;

  /// [logicalWidth]: 그릴 폭(지정이 없으면 부모가 준 폭). 같은 그림·같은 디코딩 폭이면 아무것도 안 합니다.
  void _resolve(double? logicalWidth) {
    final spec = PaperDollSpec.of(widget.avatar, widget.view);
    final width = _decodeWidth(logicalWidth, MediaQuery.maybeDevicePixelRatioOf(context) ?? 2);
    if (spec == _spec && width == _width) return;
    _spec = spec;
    _width = width;
    // 장마다 높이가 다를 수 있으므로 현재 크기에 맞는 그림은 그대로 요청한다.
    _frame ??= _recent[spec]?.target;
    _loadFrame(spec, width).then((frame) {
      // 그사이 다른 아바타로 바뀌었으면 버립니다. 바뀌는 동안은 앞 그림을 그대로 둡니다.
      if (!mounted || spec != _spec || width != _width || frame == null) return;
      _recent.remove(spec);
      _recent[spec] = WeakReference(frame);
      if (_recent.length > 8) _recent.remove(_recent.keys.first);
      setState(() => _frame = frame);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 폭이 정해지지 않은 자리(편집기 카드 등)도 실제 그려지는 폭에 맞춰 작게 풉니다.
          _resolve(widget.width ?? (constraints.hasBoundedWidth ? constraints.maxWidth : null));
          // 처음 그림이 풀릴 때만 짧게 페이드인(바꿔 입힐 때는 앞 그림을 두었다가 바로 바꿉니다).
          return AnimatedOpacity(
            opacity: _frame == null ? 0 : 1,
            duration: const Duration(milliseconds: 160),
            child: RepaintBoundary(
              child: CustomPaint(size: constraints.biggest, painter: _DollPainter(_frame)),
            ),
          );
        },
      ),
    );
  }
}

class _DollPainter extends CustomPainter {
  _DollPainter(this.frame);

  final _DollFrame? frame;

  @override
  void paint(Canvas canvas, Size size) {
    final f = frame;
    if (f == null || size.isEmpty) return;
    final s = f.spec;
    final dst = Offset.zero & size;
    final paint = Paint()..filterQuality = FilterQuality.high;
    void draw(ui.Image? img, [Paint? p]) {
      if (img == null) return;
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        dst,
        p ?? paint,
      );
    }

    Paint colored(Color c) => Paint()
      ..filterQuality = FilterQuality.high
      ..colorFilter = ColorFilter.mode(c, BlendMode.srcIn);

    draw(f.hairBehind);

    // 베이스 + 가림 + 옷 아래 그림자(맨살 위에만)
    canvas.saveLayer(dst, Paint());
    draw(f.base);
    if (f.hide != null) {
      draw(f.hide, Paint()..blendMode = BlendMode.dstOut);
    }
    final unit = size.width / 512;
    canvas.saveLayer(
      dst,
      Paint()
        ..blendMode = BlendMode.srcATop
        ..imageFilter = ui.ImageFilter.blur(sigmaX: 3 * unit, sigmaY: 3 * unit),
    );
    canvas.translate(0, 1.5 * unit);
    draw(
      f.garment,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = const ColorFilter.mode(Color(0x30503228), BlendMode.srcIn),
    );
    canvas.restore();
    canvas.restore();

    // 이목구비(앞모습)
    if (f.faceTone != null) {
      final tone = faceToneFor(s.skin, s.faceLip, s.baseSkin);
      draw(
        f.faceTone,
        Paint()
          ..filterQuality = FilterQuality.high
          ..blendMode = BlendMode.multiply,
      );
      // 입술 그림은 윗입술·아랫입술 명암이 담긴 회색이라 입술색을 곱합니다.
      draw(
        f.faceLip,
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = ColorFilter.mode(tone.lip, BlendMode.modulate),
      );
      final k = tone.lightScale;
      draw(
        f.faceLight,
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = ColorFilter.matrix(<double>[
            k, 0, 0, 0, 0, //
            0, k, 0, 0, 0, //
            0, 0, k, 0, 0, //
            0, 0, 0, 1, 0, //
          ]),
      );
      draw(f.faceBrow, colored(browColorFor(s.hairColor)));
      draw(f.faceInk);
      // 안경: 얼굴 위, 앞머리 아래(옆머리가 안경다리를 덮도록)
      draw(f.glasses);
    }

    draw(f.garment);
    draw(f.top);
    draw(f.bottom);
    draw(f.hairOver);
  }

  @override
  bool shouldRepaint(covariant _DollPainter old) => old.frame != frame;
}

/// 테스트·도구용: 남은 레이어 캐시 개수.
@visibleForTesting
int get paperDollCacheSize => _DollImages._cache.length;
