import 'dart:async';
import 'dart:collection';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/avatar.dart';
import '../data/avatar_art.dart';
import '../data/avatar_art_types.dart';
import '../data/avatar_looks.dart';
import '../data/models.dart';
import 'avatar_compose.dart';

/// 구아슈 아바타: 옷 그림 한 장과 머리 그림(얼굴 + 머리 모양) 한 장을 합쳐 그립니다.
///
/// 색 바꾸기와 합치기는 lib/widgets/avatar_compose.dart가 다른 isolate에서 하고,
/// 여기서는 필요한 그림을 풀고 결과 한 장을 기억해 둡니다.

/// 그릴 그림을 정하는 데 필요한 값만 모은 것(같으면 같은 그림). 바꿀 필요가 없는 색은 null입니다.
@immutable
class AvatarSpec {
  const AvatarSpec._({
    required this.look,
    required this.head,
    required this.skin,
    this.hairColor,
    this.topColor,
    this.bottomColor,
    this.beard,
    this.glasses,
    this.frameColor,
    this.hat,
    this.hatColor = 0,
  });

  factory AvatarSpec.of(Avatar a, [BodyView view = BodyView.front]) {
    final worn = AvatarLook.of(a), face = FaceStyle.of(a);
    final (id: hairId, color: hairColor) = shownHeadOf(a);
    // 뒷모습은 분사 부위를 고를 때만 쓰는 편한 옷차림 한 벌이고, 색만 지금 입은 옷을 따릅니다.
    final behind = 'back_${worn.male ? 'm' : 'w'}${hairId == 'hijab' ? '_hijab' : ''}';
    final back = view == BodyView.back && avatarBackArt.containsKey(behind);
    final look = back ? behind : worn.id, head = back ? behind : headKey(face, hairId);
    final art = back ? avatarBackArt[behind]!.outfit : worn.art;
    final colors = back ? wornColorsOf(a) : (top: a.topColor, bottom: a.bottomColor);
    final drawn = _headArt(head);
    final hair = hairColor.clamp(0, avatarHairColors.length - 1);
    final glasses = !back && avatarGlasses.contains(a.glassesId) ? a.glassesId : null;
    final hat = HatStyle.byId(a.headwearId);
    int? dye(List<double>? region, int color) =>
        region == null || color < 0 ? null : color.clamp(0, avatarOutfitColors.length - 1);
    return AvatarSpec._(
      look: look,
      head: head,
      skin: a.skinTone.clamp(0, avatarToneArt.length - 1),
      hairColor: hair == drawn.hair ? null : hair,
      topColor: dye(art.topLab, colors.top),
      bottomColor: dye(art.bottomLab, colors.bottom),
      beard: !back && face.male && avatarBeards.contains(a.beardId)
          ? '${face.id}__${a.beardId}'
          : null,
      glasses: glasses,
      frameColor: glasses == null
          ? null
          : a.glassesColor.clamp(0, avatarFrameColors[glasses]!.length - 1),
      hat: hat == null ? null : '${hat.id}${back ? '_back' : ''}',
      hatColor: hat == null ? 0 : a.headwearColor.clamp(0, avatarOutfitColors.length - 1),
    );
  }

  final String look;
  final String head;
  final int skin;
  final int? hairColor;
  final int? topColor;
  final int? bottomColor;

  /// 수염 그림(얼굴__수염).
  final String? beard;
  final String? glasses;

  /// 안경테의 색 번호.
  final int? frameColor;

  /// 모자 그림(뒷모습이면 `_back`이 붙음)과 색 번호.
  final String? hat;
  final int hatColor;

  String get _key =>
      '$look/$head/$skin/$hairColor/$topColor/$bottomColor/$beard/$glasses/$frameColor/'
      '$hat/$hatColor';

  @override
  bool operator ==(Object other) => other is AvatarSpec && other._key == _key;

  @override
  int get hashCode => _key.hashCode;

  OutfitArt get _outfit => avatarOutfitArt[look] ?? avatarBackArt[look]!.outfit;

  static HeadArt _headArt(String key) => avatarHeadArt[key] ?? avatarBackArt[key]!.head;

  /// [parts](푼 그림)로 합치기 작업을 만듭니다.
  ComposeJob _job(List<RawArt?> parts) {
    final outfit = _outfit, drawn = _headArt(head);
    final native = skin == drawn.skin;
    final tone = avatarToneArt[skin];
    final ramp = native ? drawn.ramp : tone.ramp;
    final headTone = native ? null : ToneShift(drawn.ramp, tone.ramp);
    final hand = native ? drawn.hand : tone.hand;
    final neck = drawn.neck == null || native ? drawn.neck : tonePoint(headTone!, drawn.neck!);
    final bodyTone = ToneShift(outfit.ramp, ramp);
    // 얼굴에 맞춘 뒤에도 남는 손·목의 작은 차이.
    List<double>? rest(List<double>? want, List<double>? have) {
      if (want == null || have == null) return null;
      final now = tonePoint(bodyTone, have);
      return [for (var i = 0; i < 3; i++) (want[i] - now[i]).clamp(-9.0, 9.0)];
    }

    DyeShift? dye(List<double>? from, List<Color> colors, int? i, {bool hair = false}) =>
        from == null || i == null
        ? null
        : DyeShift(from, labOf(colors[i].toARGB32() & 0xFFFFFF), hair: hair);
    return ComposeJob(
      body: parts[0]!,
      bodyMask: parts[1]!,
      head: parts[2]!,
      headMask: parts[3]!,
      over: parts[4],
      beard: parts[5],
      beardMask: parts[6],
      bodyTone: bodyTone,
      handShift: rest(hand, outfit.hand),
      neckShift: rest(neck, outfit.neck),
      headTone: headTone,
      hair: dye(drawn.hairLab, avatarHairColors, hairColor, hair: true),
      top: dye(outfit.topLab, avatarOutfitColors, topColor),
      bottom: dye(outfit.bottomLab, avatarOutfitColors, bottomColor),
      glasses: glasses == null ? null : _glassesOf(drawn.eyes, glasses!, frameColor!),
      hat: parts[7],
      hatMask: parts[8],
      hatDye: dye(_hatLab, avatarOutfitColors, hatColor),
    );
  }

  /// 모자 그림 속 천의 가운데 색.
  List<double>? get _hatLab {
    final [id, ...back] = (hat ?? '').split('_');
    final style = HatStyle.byId(id);
    return back.isEmpty ? style?.lab : style?.backLab;
  }

  static Glasses _glassesOf(List<double> eyes, String id, int color) {
    final frame = avatarFrameColors[id]![color];
    int rgb(Color c) => c.toARGB32() & 0xFFFFFF;
    return Glasses(
      eyes,
      shape: glassesShapes[id]!,
      color: rgb(frame.color),
      spots: frame.spots == null ? null : rgb(frame.spots!),
      clear: frame.clear,
    );
  }

  /// 읽는 그림 파일(목도리·수염·모자가 없으면 그 자리는 null).
  List<String?> get assets => [
    '$_dir/outfits/$look.webp',
    '$_dir/outfits/${look}_m.webp',
    '$_dir/heads/$head.webp',
    '$_dir/heads/${head}_m.webp',
    _outfit.over ? '$_dir/outfits/${look}_o.webp' : null,
    beard == null ? null : '$_dir/beards/$beard.webp',
    beard == null ? null : '$_dir/beards/${beard}_m.webp',
    hat == null ? null : '$_dir/hats/$hat.webp',
    hat == null ? null : '$_dir/hats/${hat}_m.webp',
  ];

  static const _dir = 'assets/avatars';
}

/// 최근에 쓴 것부터 [limit]바이트까지 기억하는 상자.
class _Recent<T> {
  _Recent(this.limit, this.sizeOf);

  final int limit;
  final int Function(T value) sizeOf;
  final _items = <String, Future<T?>>{};
  final _sizes = <String, int>{};
  var _total = 0;

  Future<T?> get(String key, Future<T> Function() make) {
    final hit = _items.remove(key);
    if (hit != null) return _items[key] = hit;
    final future = () async {
      try {
        return await make();
      } catch (e) {
        debugPrint('아바타 그림을 만들지 못했습니다: ${e.runtimeType}');
        return null;
      }
    }();
    _items[key] = future;
    future.then((value) {
      if (!identical(_items[key], future)) return;
      if (value == null) {
        _items.remove(key);
        return;
      }
      _total += _sizes[key] = sizeOf(value);
      // 오래된 것부터 버립니다(지금 보이는 그림은 위젯이 들고 있어 그대로입니다).
      while (_total > limit && _items.length > 1) {
        final old = _items.keys.first;
        _items.remove(old);
        _total -= _sizes.remove(old) ?? 0;
      }
    });
    return future;
  }
}

abstract final class _AvatarImages {
  static final _parts = _Recent<RawArt>(20 << 20, (r) => r.rgba.length);
  static final _done = _Recent<ui.Image>(40 << 20, (i) => i.width * i.height * 4);

  /// [spec]을 폭 [width]로 그린 그림.
  static Future<ui.Image?> of(AvatarSpec spec, int width) =>
      _done.get('${spec._key}@$width', () => _make(spec, width));

  /// 목도리·수염 그림을 끝내 읽지 못할 때 그것만 뺀 모습. 다음에는 온전히 그리도록 기억해 두지 않습니다.
  static Future<ui.Image?> without(AvatarSpec spec, int width) async {
    try {
      return await _make(spec, width, needed: 4);
    } catch (_) {
      return null; // 옷이나 머리가 없으면 그릴 것이 없습니다.
    }
  }

  /// 앞에서부터 [needed]개는 꼭 있어야 합니다. 하나라도 빠진 채 합치면 앱을 끌 때까지 그 모습으로 남습니다.
  static Future<ui.Image> _make(AvatarSpec spec, int width, {int? needed}) async {
    final parts = await Future.wait([
      for (final a in spec.assets)
        a == null ? Future<RawArt?>.value() : _parts.get('$a@$width', () => _decode(a, width)),
    ]);
    for (final (i, asset) in spec.assets.take(needed ?? parts.length).indexed) {
      if (asset != null && parts[i] == null) throw StateError('missing art');
    }
    final job = spec._job(parts), w = parts[0]!.width, h = parts[0]!.height;
    final px = kIsWeb ? composeAvatar(job) : await _composeAway(job);
    return _image(px, w, h);
  }

  /// 한 번에 셋까지만 만듭니다. 옷 고르기 화면처럼 여러 장이 한꺼번에 필요할 때
  /// 휴대폰의 계산 칸과 메모리를 다 써 버리지 않게 합니다.
  static const _maxAtOnce = 3;
  static var _running = 0;
  static final _waiting = Queue<Completer<void>>();

  // 다른 isolate로 [job] 하나만 넘어가게 따로 둡니다.
  static Future<Uint8List> _run(ComposeJob job) => Isolate.run(() => composeAvatar(job));

  static Future<Uint8List> _composeAway(ComposeJob job) async {
    if (_running >= _maxAtOnce) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future; // 끝난 쪽이 자리를 그대로 넘겨줍니다.
    } else {
      _running++;
    }
    try {
      return await _run(job);
    } finally {
      if (_waiting.isEmpty) {
        _running--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }

  static Future<RawArt> _decode(String asset, int width) async {
    final data = await rootBundle.load(asset);
    final buffer = await ui.ImmutableBuffer.fromUint8List(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final head = !asset.contains('/outfits/'); // 수염과 모자도 머리와 같은 틀입니다.
    final codec = await ui.instantiateImageCodecFromBuffer(
      buffer,
      targetWidth: width == avatarArtWidth
          ? null
          : (head ? avatarHeadWidth : avatarArtWidth) * width ~/ avatarArtWidth,
    );
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
        return RawArt(bytes!.buffer.asUint8List(), image.width, image.height);
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  static Future<ui.Image> _image(Uint8List px, int width, int height) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(px);
    final descriptor = ui.ImageDescriptor.raw(
      buffer,
      width: width,
      height: height,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    final codec = await descriptor.instantiateCodec();
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
      descriptor.dispose();
      buffer.dispose();
    }
  }
}

/// 그린 그대로의 옷 색([lab]).
Color drawnClothColor(List<double>? lab) =>
    lab == null ? avatarOutfitColors.first : Color(0xFF000000 | rgbOf(lab));

/// 지금 입은 상의(원피스)의 색.
Color wornTopColor(Avatar a) => a.topColor < 0
    ? drawnClothColor(AvatarLook.of(a).art.topLab)
    : avatarOutfitColors[a.topColor.clamp(0, avatarOutfitColors.length - 1)];

/// 그릴 폭에 맞는 그림 폭. 머리와 옷이 어긋나지 않게 딱 나누어떨어지는 세 크기만 씁니다.
int _artWidth(double? logicalWidth, double dpr) {
  if (logicalWidth == null || !logicalWidth.isFinite) return avatarArtWidth;
  final px = logicalWidth * dpr;
  if (px <= 320) return avatarArtWidth ~/ 2;
  if (px <= 480) return avatarArtWidth * 3 ~/ 4;
  return avatarArtWidth;
}

/// 아바타 그림. 크기는 부모(또는 [width]·[height])를 가득 채웁니다(1:2 비율 그림).
class AvatarSprite extends StatefulWidget {
  const AvatarSprite({
    super.key,
    required this.avatar,
    this.view = BodyView.front,
    this.width,
    this.height,
  });

  final Avatar avatar;
  final BodyView view;
  final double? width;
  final double? height;

  /// 다음에 보여 줄 아바타 그림을 미리 만들어 둡니다.
  static Future<void> precache(Avatar avatar, {double? width, double dpr = 3}) =>
      _AvatarImages.of(AvatarSpec.of(avatar), _artWidth(width, dpr));

  @override
  State<AvatarSprite> createState() => _AvatarSpriteState();
}

class _AvatarSpriteState extends State<AvatarSprite> {
  // 새 화면의 첫 프레임에 같은 모습이 이미 그려져 있으면 바로 보여 줍니다.
  // 약한 참조라 화면과 상자가 놓은 그림을 따로 붙잡지 않습니다.
  static final _recent = <AvatarSpec, WeakReference<ui.Image>>{};

  AvatarSpec? _spec;
  int _width = 0;
  ui.Image? _image;

  void _resolve(double? logicalWidth) {
    final spec = AvatarSpec.of(widget.avatar, widget.view);
    final width = _artWidth(logicalWidth, MediaQuery.maybeDevicePixelRatioOf(context) ?? 2);
    if (spec == _spec && width == _width) return;
    _spec = spec;
    _width = width;
    _image ??= _recent[spec]?.target;
    unawaited(_load(spec, width));
  }

  // 그사이 다른 모습으로 바뀌었으면 버립니다. 바뀌는 동안은 앞 그림을 그대로 둡니다.
  bool _wants(AvatarSpec spec, int width) => mounted && spec == _spec && width == _width;

  Future<void> _load(AvatarSpec spec, int width) async {
    var image = await _AvatarImages.of(spec, width);
    // 메모리가 잠깐 모자라 못 읽은 그림은 조금 뒤 한 번만 다시 읽습니다.
    if (image == null && _wants(spec, width)) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (_wants(spec, width)) image = await _AvatarImages.of(spec, width);
      if (image == null && _wants(spec, width)) {
        final partly = await _AvatarImages.without(spec, width);
        if (partly != null && _wants(spec, width)) setState(() => _image = partly);
        return;
      }
    }
    if (image == null || !_wants(spec, width)) return;
    _recent.remove(spec);
    _recent[spec] = WeakReference(image);
    if (_recent.length > 8) _recent.remove(_recent.keys.first);
    setState(() => _image = image);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _resolve(widget.width ?? (constraints.hasBoundedWidth ? constraints.maxWidth : null));
          // 처음 그림이 나올 때만 짧게 나타납니다(바꿔 입힐 때는 앞 그림에서 바로 바뀜).
          return AnimatedOpacity(
            opacity: _image == null ? 0 : 1,
            duration: const Duration(milliseconds: 160),
            child: RepaintBoundary(
              child: CustomPaint(size: constraints.biggest, painter: _AvatarPainter(_image)),
            ),
          );
        },
      ),
    );
  }
}

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter(this.image);

  final ui.Image? image;

  @override
  void paint(Canvas canvas, Size size) {
    final image = this.image;
    if (image == null || size.isEmpty) return;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_AvatarPainter old) => old.image != image;
}
