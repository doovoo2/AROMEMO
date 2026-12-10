import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/avatar.dart';
import '../data/models.dart';
import '../data/paper_doll_manifest.dart';
import 'signature_watercolor_avatar.dart';

/// 종이인형 아바타: 피부톤 베이스 위에 의상과 헤어 레이어를 겹쳐 그립니다.
///
/// 모든 레이어는 같은 512×1024 틀, 같은 마네킹 위치에 맞춰져 있어서(tool/avatar/MANNEQUIN_SPEC.md)
/// 어떤 피부톤·의상·헤어를 골라도 그대로 겹치면 맞습니다. 그리는 순서:
/// - 앞모습: 뒤로 흐르는 머리 → 베이스(신발 옆 발은 가림 마스크로 지움, 옷 아래 옅은 그림자)
///   → 의상 → 상의·하의 색 바꾸기 → 앞머리
/// - 뒷모습: 베이스 → 의상 → 색 바꾸기 → 뒷머리
///
/// 색 바꾸기: 색 레이어(회색 명도 + 알파)의 평균 밝기를 고른 색에 맞추고, 그보다 어두운 곳은 같은 비율로
/// 어둡게(주름·잉크 선), 밝은 곳은 흰색 쪽으로 올립니다. 천의 결과 음영은 그대로 남습니다.
enum DollTone {
  western('western', Color(0xFFFDF0EB)),
  asian('asian', Color(0xFFF9E6D6)),
  black('black', Color(0xFF814D31));

  const DollTone(this.file, this.swatch);
  final String file;

  /// 베이스의 실제 피부색(편집기 견본용).
  final Color swatch;

  /// 앱 피부색 6단계(`avatarSkinTones`)를 가장 가까운 베이스로.
  static DollTone of(int skinTone) => switch (skinTone) {
    <= 0 => western,
    >= 4 => black,
    _ => asian,
  };

  /// 이 베이스를 고를 때 저장할 `skinTone` 값.
  int get skinTone => switch (this) {
    western => 0,
    asian => 1,
    black => 5,
  };
}

/// 그릴 레이어를 정하는 데 필요한 값만 모은 것(같으면 같은 그림).
@immutable
class PaperDollSpec {
  const PaperDollSpec({
    required this.garment,
    required this.male,
    required this.tone,
    required this.hair,
    required this.view,
    this.top,
    this.bottom,
    this.hairColor,
  });

  final String garment;
  final bool male;
  final DollTone tone;
  final String hair;
  final BodyView view;

  /// null이면 원래 색.
  final Color? top;
  final Color? bottom;
  final Color? hairColor;

  static const _dir = 'assets/avatars/doll';

  /// 남성 실루엣 기본 헤어(남성 전용 댄디컷).
  static const maleDefaultHair = 'dandy_short';

  /// 여성 실루엣 기본 헤어(목록에 기본값이 없을 때).
  static const femaleDefaultHair = 'layered_ccurl';

  factory PaperDollSpec.of(Avatar a, BodyView view) {
    final preset = WcStylePreset.byId(a.wcStyleId);
    final set = SignatureWatercolorLayerSet.of(a);
    final id = dollGarments.containsKey(set.id) ? set.id : 'rose';
    final g = dollGarments[id]!;
    final hairs = g.male ? dollHairsMale : dollHairsFemale;
    String? pick(String? h) => h != null && hairs.contains(h) ? h : null;
    final hair =
        pick(a.wcHairId) ??
        pick(preset?.pairedHairId) ??
        pick(set.defaultHairId) ??
        pick(dollDefaultHairs[id]) ??
        (g.male ? maleDefaultHair : femaleDefaultHair);
    final v = view == BodyView.back ? g.back : g.front;
    return PaperDollSpec(
      garment: id,
      male: g.male,
      tone: DollTone.of(a.skinTone),
      hair: hair,
      view: view == BodyView.back ? BodyView.back : BodyView.front,
      top: _part(a.topColor != set.defaultTopColor, v.top, v.fixedTop, a.top, v.unifyTop),
      bottom: _part(
        a.bottomColor != set.defaultBottomColor,
        v.bottom,
        v.fixedBottom,
        a.bottom,
        v.unifyBottom,
      ),
      // 헤어는 늘 고른 색으로 물들입니다: 원본 그림은 앞뒤 머리색이 조금씩 달라서(앞은 회갈색, 뒤는 주황빛 등)
      // 그대로 쓰면 돌려 볼 때 색이 바뀌어 보입니다.
      hairColor: a.hairTone,
    );
  }

  /// 한 부분(상의·하의)을 물들일 색. 고른 색이 있으면 그 색, 없으면 앞뒤 색을 맞추는 색(뒷모습만), 아니면 원본.
  static Color? _part(bool custom, bool has, bool fixed, Color chosen, int? unify) {
    if (!has || fixed) return null;
    if (custom) return chosen;
    return unify == null ? null : Color(unify);
  }

  bool get back => view == BodyView.back;
  String get gender => male ? 'male' : 'female';
  String get _v => back ? 'back' : 'front';
  DollGarmentView get _layers => back ? dollGarments[garment]!.back : dollGarments[garment]!.front;

  String get baseAsset => '$_dir/bases/${tone.file}_${gender}_$_v.webp';
  String get garmentAsset => '$_dir/garments/${garment}_$_v.webp';
  String? get hideAsset => _layers.hide ? '$_dir/garments/${garment}_${_v}_hide.webp' : null;
  String get topAsset => '$_dir/garments/${garment}_${_v}_top.webp';
  String get bottomAsset => '$_dir/garments/${garment}_${_v}_bottom.webp';

  /// 앞모습에서 몸 뒤로 보이는 머리(없는 스타일도 있음 → 불러오기 실패 시 건너뜀).
  String? get hairBehindAsset => back ? null : _hair('front_behind');
  String get hairOverAsset => _hair(back ? 'back' : 'front_over');
  String _hair(String part) =>
      '$_dir/hairs/$gender/${hair}_$part${hairColor == null ? '' : '_mask'}.webp';

  @override
  bool operator ==(Object other) =>
      other is PaperDollSpec &&
      other.garment == garment &&
      other.male == male &&
      other.tone == tone &&
      other.hair == hair &&
      other.view == view &&
      other.top == top &&
      other.bottom == bottom &&
      other.hairColor == hairColor;

  @override
  int get hashCode => Object.hash(garment, male, tone, hair, view, top, bottom, hairColor);
}

/// 한 번에 그릴 레이어 묶음.
class _DollFrame {
  const _DollFrame({
    required this.base,
    required this.garment,
    this.hide,
    this.hairBehind,
    this.top,
    this.bottom,
    this.hairOver,
  });

  final ui.Image base;
  final ui.Image garment;
  final ui.Image? hide;
  final ui.Image? hairBehind;
  final ui.Image? top;
  final ui.Image? bottom;
  final ui.Image? hairOver;
}

/// 디코딩한 레이어와 색 바꾼 레이어를 기억해 둡니다(최근 것 위주로 [_max]개).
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
        return null; // 없는 레이어(예: 뒤로 흐르는 머리가 없는 스타일)
      }
    }();
    _cache[key] = future;
    future.then((img) {
      if (img == null || !_cache.containsKey(key)) return;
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
    final codec = await ui.instantiateImageCodecFromBuffer(
      buffer,
      targetWidth: width >= 512 ? null : width,
    );
    return (await codec.getNextFrame()).image;
  }

  static Future<ui.Image?> plain(String asset, int width) =>
      _remember('$asset@$width', () => _decode(asset, width));

  static Future<ui.Image?> recolored(String asset, Color color, int width) =>
      _remember('$asset@$width#${color.toARGB32()}', () async {
        final src = await _decode(asset, width);
        final data = await src.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
        final px = recolorLayer(data!.buffer.asUint8List(), color);
        final buffer = await ui.ImmutableBuffer.fromUint8List(px);
        final desc = ui.ImageDescriptor.raw(
          buffer,
          width: src.width,
          height: src.height,
          pixelFormat: ui.PixelFormat.rgba8888,
        );
        return (await (await desc.instantiateCodec()).getNextFrame()).image;
      });
}

/// 회색 명도 레이어(straight RGBA)를 [color]로 물들여 premultiplied RGBA로 돌려줍니다.
///
/// 레이어의 평균 밝기 m이 고른 색 C가 되도록:
/// - g ≤ m: C × g/m (주름·잉크 선은 같은 비율로 어둡게)
/// - g > m: C에서 흰색 쪽으로 (g − m)/(1 − m) × lift. 어두운 색일수록 하이라이트를 덜 올려 물빠짐을 막습니다.
@visibleForTesting
Uint8List recolorLayer(Uint8List straight, Color color) {
  final n = straight.length ~/ 4;
  var sum = 0.0, count = 0;
  for (var i = 0; i < n; i++) {
    if (straight[i * 4 + 3] < 200) continue;
    sum += straight[i * 4];
    count++;
  }
  final m = count == 0 ? 0.5 : (sum / count / 255).clamp(0.05, 0.95);
  final cr = color.r, cg = color.g, cb = color.b;
  final lum = 0.2126 * cr + 0.7152 * cg + 0.0722 * cb;
  final lift = 0.35 + 0.5 * lum;
  final out = Uint8List(straight.length);
  for (var i = 0; i < n; i++) {
    final a = straight[i * 4 + 3];
    if (a == 0) continue;
    final g = straight[i * 4] / 255;
    double r, gg, b;
    if (g <= m) {
      final f = g / m;
      r = cr * f;
      gg = cg * f;
      b = cb * f;
    } else {
      final t = (g - m) / (1 - m) * lift;
      r = cr + (1 - cr) * t;
      gg = cg + (1 - cg) * t;
      b = cb + (1 - cb) * t;
    }
    final k = a / 255;
    out[i * 4] = (r * k * 255).round().clamp(0, 255);
    out[i * 4 + 1] = (gg * k * 255).round().clamp(0, 255);
    out[i * 4 + 2] = (b * k * 255).round().clamp(0, 255);
    out[i * 4 + 3] = a;
  }
  return out;
}

Future<_DollFrame?> _loadFrame(PaperDollSpec s, int width) async {
  Future<ui.Image?> layer(String? asset, [Color? color]) {
    if (asset == null) return Future.value();
    return color == null
        ? _DollImages.plain(asset, width)
        : _DollImages.recolored(asset, color, width);
  }

  final images = await Future.wait([
    layer(s.baseAsset),
    layer(s.garmentAsset),
    layer(s.hideAsset),
    layer(s.hairBehindAsset, s.hairColor),
    s.top == null ? Future<ui.Image?>.value() : layer(s.topAsset, s.top),
    s.bottom == null ? Future<ui.Image?>.value() : layer(s.bottomAsset, s.bottom),
    layer(s.hairOverAsset, s.hairColor),
  ]);
  final base = images[0], garment = images[1];
  if (base == null || garment == null) return null;
  return _DollFrame(
    base: base,
    garment: garment,
    hide: images[2],
    hairBehind: images[3],
    top: images[4],
    bottom: images[5],
    hairOver: images[6],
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
    _loadFrame(spec, width).then((frame) {
      // 그사이 다른 아바타로 바뀌었으면 버립니다. 바뀌는 동안은 앞 그림을 그대로 둡니다.
      if (!mounted || spec != _spec || width != _width || frame == null) return;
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
            child: CustomPaint(size: constraints.biggest, painter: _DollPainter(_frame)),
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

    draw(f.hairBehind);

    // 베이스 + 발 가림 + 옷 아래 그림자(맨살 위에만)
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
