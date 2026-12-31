import 'dart:math' as math;
import 'dart:typed_data';

import 'avatar_hat_hair.dart';

/// 아바타 그림 합치기: 옷 그림 위에 머리 그림을 얹고, 고른 피부·머리·옷 색을 입힙니다.
///
/// 계산은 Lab 색 공간에서 합니다. 밝기 차이(주름·붓 자국·선)는 남기고 색만 옮기므로 새 그림이 필요 없습니다.
/// 아바타 작업 폴더의 `app/engine.py`와 같은 식이고, 거기서 고친 값은 여기에도 옮겨야 합니다.

/// 옷 그림의 크기(1:2). 줄인 그림도 이 비율을 지킵니다.
const avatarArtWidth = 608;

/// 옷 그림 안에서 머리 그림이 놓이는 왼쪽 자리와 머리 그림의 폭(위쪽은 같은 줄에서 시작).
const avatarHeadLeft = 136;
const avatarHeadWidth = 336;

/// 풀어 놓은 그림(straight RGBA).
class RawArt {
  const RawArt(this.rgba, this.width, this.height);
  final Uint8List rgba;
  final int width;
  final int height;
}

/// 피부색 옮기기: [from] 표의 색을 [to] 표의 색으로.
class ToneShift {
  const ToneShift(this.from, this.to);
  final List<double> from;
  final List<double> to;
}

/// 색 바꾸기: 가운데 색이 [from]인 곳을 [to]로(둘 다 Lab).
class DyeShift {
  const DyeShift(this.from, this.to, {this.hair = false});
  final List<double> from;
  final List<double> to;
  final bool hair;
}

/// 안경 모양. 길이는 모두 mm이고, 그릴 때 두 눈 사이에 맞춰 키웁니다.
///
/// 렌즈는 귀퉁이마다 둥근 정도가 다른 타원입니다. 값을 고칠 때는 아바타 작업 폴더의
/// `app/glasses.py`에서 먼저 그려 보고 여기에 옮깁니다.
class GlassesShape {
  const GlassesShape({
    required this.halfWidth,
    required this.halfHeight,
    required this.corners,
    required this.taper,
    required this.lift,
    required this.rim,
    required this.bridge,
    required this.drop,
    this.metal = false,
  });

  final double halfWidth;
  final double halfHeight;

  /// 귀퉁이의 네모난 정도(위 바깥, 위 안쪽, 아래 바깥, 아래 안쪽). 2면 타원입니다.
  final List<double> corners;

  /// 아래로 갈수록 좁아지는 정도.
  final double taper;

  /// 위 바깥 귀퉁이를 올리는 길이.
  final double lift;

  /// 테 두께(위, 바깥, 아래, 안쪽).
  final List<double> rim;

  /// 두 렌즈 사이.
  final double bridge;

  /// 렌즈 가운데가 눈보다 내려온 길이.
  final double drop;
  final bool metal;
}

const glassesShapes = <String, GlassesShape>{
  // 위는 평평하고 아래는 둥근 보스턴·웰링턴 뿔테
  'square_acetate': GlassesShape(
    halfWidth: 23.5,
    halfHeight: 19,
    corners: [3.4, 2.7, 2.3, 2.3],
    taper: 0.07,
    lift: 0.8,
    rim: [4.6, 3.9, 3.1, 2.8],
    bridge: 20,
    drop: 2.2,
  ),
  // 가로로 긴 오벌 뿔테
  'oval_acetate': GlassesShape(
    halfWidth: 25,
    halfHeight: 14,
    corners: [2.3, 2.2, 2.2, 2.2],
    taper: 0.02,
    lift: 0.8,
    rim: [3.6, 3.6, 2.9, 2.6],
    bridge: 18.5,
    drop: 1.4,
  ),
  // 가는 보스턴 금속테
  'round_metal': GlassesShape(
    halfWidth: 23.5,
    halfHeight: 20.5,
    corners: [2.5, 2.4, 2.1, 2.1],
    taper: 0.09,
    lift: 0.3,
    rim: [2, 1.8, 1.7, 1.7],
    bridge: 20,
    drop: 2.8,
    metal: true,
  ),
  // 귀퉁이가 둥근 사각 금속테
  'square_metal': GlassesShape(
    halfWidth: 24.5,
    halfHeight: 18.5,
    corners: [3.3, 3, 2.9, 2.7],
    taper: 0.04,
    lift: 0.3,
    rim: [2, 1.8, 1.7, 1.7],
    bridge: 18.5,
    drop: 2.4,
    metal: true,
  ),
};

/// 안경. [eyes]는 머리 그림 위 두 눈의 가운데(왼쪽 x, y, 오른쪽 x, y).
class Glasses {
  const Glasses(this.eyes, {required this.shape, required this.color, this.spots, this.clear = 0});
  final List<double> eyes;
  final GlassesShape shape;

  /// 테의 색(0xRRGGBB). [spots]가 있으면 두 색이 섞인 호피입니다.
  final int color;
  final int? spots;

  /// 테가 비치는 정도(0이면 비치지 않음).
  final double clear;
}

/// 한 장을 만드는 데 필요한 모든 것(다른 isolate로 보낼 수 있는 값만).
class ComposeJob {
  const ComposeJob({
    required this.body,
    required this.bodyMask,
    this.over,
    required this.head,
    required this.headMask,
    this.beard,
    this.beardMask,
    required this.bodyTone,
    this.handShift,
    this.neckShift,
    this.headTone,
    this.hair,
    this.top,
    this.bottom,
    this.glasses,
    this.hat,
    this.hatMask,
    this.hatDye,
  });

  final RawArt body;

  /// R 살, G 상의, B 하의.
  final RawArt bodyMask;

  /// 턱 앞의 목도리.
  final RawArt? over;
  final RawArt head;

  /// R 옷 위에 보이는 곳, G 머리카락, B 얼굴 살.
  final RawArt headMask;

  /// 머리 그림과 같은 틀의 수염(alpha가 세기)과, 그 자리에서 R이 살인 정도.
  final RawArt? beard;
  final RawArt? beardMask;

  final ToneShift bodyTone;

  /// 피부 표로 옮긴 뒤 손·가슴에 더하는 작은 차이(Lab).
  final List<double>? handShift;
  final List<double>? neckShift;
  final ToneShift? headTone;
  final DyeShift? hair;
  final DyeShift? top;
  final DyeShift? bottom;
  final Glasses? glasses;

  /// 머리 그림과 같은 틀의 모자(드리운 그늘 포함)와 색. [hatMask]의 R은 모자 천(아니면 그늘),
  /// G는 모자 속으로 들어가 보이지 않는 머리카락입니다.
  final RawArt? hat;
  final RawArt? hatMask;
  final DyeShift? hatDye;
}

/// [job]을 그려 premultiplied RGBA로 돌려줍니다(옷 그림과 같은 크기).
Uint8List composeAvatar(ComposeJob job) {
  final body = job.body, w = body.width, h = body.height, scale = w / avatarArtWidth;
  final px = Uint8List.fromList(body.rgba), mask = job.bodyMask.rgba;
  final lab = _Lab();
  final skin = _ToneTable(job.bodyTone);
  final top = job.top == null ? null : _DyeTable(job.top!);
  final bottom = job.bottom == null ? null : _DyeTable(job.bottom!);
  final hand = job.handShift, neck = job.neckShift;

  for (var y = 0, i = 0; y < h; y++) {
    // 손은 팔꿈치부터 서서히, 목은 가슴까지 서서히 맞춥니다(원본 그림의 줄 번호).
    final row = y / scale + 20;
    final handK = hand == null || row >= 720 ? 0.0 : _smooth(row, 430, 600);
    final neckK = neck == null ? 0.0 : 1 - _smooth(row, 300, 430);
    final dl = (hand?[0] ?? 0) * handK + (neck?[0] ?? 0) * neckK;
    final da = (hand?[1] ?? 0) * handK + (neck?[1] ?? 0) * neckK;
    final db = (hand?[2] ?? 0) * handK + (neck?[2] ?? 0) * neckK;
    for (var x = 0; x < w; x++, i += 4) {
      if (px[i + 3] == 0) continue;
      final ms = mask[i], mt = mask[i + 1], mb = mask[i + 2];
      if (top != null && mt > 7) top.apply(lab, px, i, mt / 255);
      if (bottom != null && mb > 7) bottom.apply(lab, px, i, mb / 255);
      if (ms > 7) skin.apply(lab, px, i, ms / 255, dl, da, db);
    }
  }

  final head = Uint8List.fromList(job.head.rgba);
  var headMask = job.headMask.rgba;
  if (job.beard != null || job.hat != null) headMask = Uint8List.fromList(headMask);
  if (job.beard case final beard? when job.beardMask != null) {
    _putBeard(beard.rgba, job.beardMask!.rgba, head, headMask);
  }
  final tone = job.headTone == null ? null : _ToneTable(job.headTone!);
  final hair = job.hair == null ? null : _DyeTable(job.hair!);
  if (tone != null || hair != null) {
    for (var i = 0; i < head.length; i += 4) {
      if (head[i + 3] == 0) continue;
      final mh = headMask[i + 1], mk = headMask[i + 2];
      if (tone != null && mk > 7) tone.apply(lab, head, i, mk / 255, 0, 0, 0);
      if (hair != null && mh > 7) hair.apply(lab, head, i, mh / 255);
    }
  }

  if (job.glasses != null) _putGlasses(job.glasses!, head, headMask, job.head.width, scale);
  if (job.hat case final hat? when job.hatMask != null) {
    final dye = job.hatDye == null ? null : _DyeTable(job.hatDye!);
    fitHairUnderHat(hat.rgba, job.hatMask!.rgba, head, headMask, job.head.width);
    _dimForehead(hat.rgba, job.hatMask!.rgba, head, headMask, job.head.width, scale);
    _putHat(hat.rgba, job.hatMask!.rgba, dye, lab, head, headMask);
  }

  // 머리를 얹습니다. 옷이 있는 곳에서는 머리 그림의 앞쪽(얼굴·앞머리)만 옷 위로 올라옵니다.
  final out = Uint8List(px.length), over = job.over?.rgba;
  final hw = job.head.width, hh = job.head.height, left = (avatarHeadLeft * scale).round();
  for (var y = 0, i = 0; y < h; y++) {
    for (var x = 0; x < w; x++, i += 4) {
      final ab = px[i + 3] / 255;
      final hx = x - left;
      var ah = 0.0, j = 0;
      if (y < hh && hx >= 0 && hx < hw) {
        j = (y * hw + hx) * 4;
        ah = head[j + 3] / 255;
        if (ah > 0) {
          final cloth = ab * (1 - math.min(1.0, mask[i] / 255 * 1.3));
          var room = math.max(headMask[j] / 255, 1 - cloth);
          if (over != null) room *= 1 - over[i] / 255 * (1 - headMask[j + 1] / 255);
          ah *= room;
        }
      }
      final kb = ab * (1 - ah), a = ah + kb;
      if (a <= 0) continue;
      if (ah <= 0) {
        out[i] = (px[i] * kb + 0.5).toInt();
        out[i + 1] = (px[i + 1] * kb + 0.5).toInt();
        out[i + 2] = (px[i + 2] * kb + 0.5).toInt();
      } else {
        out[i] = (head[j] * ah + px[i] * kb + 0.5).toInt();
        out[i + 1] = (head[j + 1] * ah + px[i + 1] * kb + 0.5).toInt();
        out[i + 2] = (head[j + 2] * ah + px[i + 2] * kb + 0.5).toInt();
      }
      out[i + 3] = (a * 255 + 0.5).toInt();
    }
  }
  return out;
}

/// 턱에 수염을 얹습니다. 머리카락이 덮은 곳은 그대로 두고, 피부색이 수염까지 물들이지 않게 살 표시도 바꿉니다.
void _putBeard(Uint8List beard, Uint8List beardMask, Uint8List head, Uint8List mask) {
  for (var i = 0; i < head.length; i += 4) {
    if (beard[i + 3] == 0) continue;
    final k = beard[i + 3] / 255 * (1 - mask[i + 1] / 255);
    for (var c = 0; c < 3; c++) {
      head[i + c] = (head[i + c] + (beard[i + c] - head[i + c]) * k + 0.5).toInt();
    }
    mask[i + 2] = (mask[i + 2] + (beardMask[i] - mask[i + 2]) * k + 0.5).toInt();
  }
}

/// 모자 바로 아래 이마에 남은 그림의 광택을 얼굴 살색으로 가라앉힙니다. 그대로 두면 그늘 속에서 희끗하게 뜹니다.
void _dimForehead(
  Uint8List hat,
  Uint8List hatMask,
  Uint8List head,
  Uint8List mask,
  int width,
  double scale,
) {
  bool skin(int i) => head[i + 3] > 250 && mask[i + 2] > 200 && mask[i + 1] < 30;
  double light(int i) => head[i] * 0.3 + head[i + 1] * 0.59 + head[i + 2] * 0.11;
  final sum = [0.0, 0.0, 0.0];
  var count = 0;
  for (var i = 0; i < head.length; i += 4) {
    if (hat[i + 3] > 0 || !skin(i)) continue;
    for (var c = 0; c < 3; c++) {
      sum[c] += head[i + c];
    }
    count++;
  }
  if (count == 0) return;
  final face = [for (final v in sum) v / count];
  final faceLight = face[0] * 0.3 + face[1] * 0.59 + face[2] * 0.11;
  // 가운데에서 모자와 그늘이 끝나는 줄. 거기서 조금 더 내려간 눈썹 위까지만 만집니다.
  var edge = -1;
  for (var i = (width ~/ 2) * 4, y = 0; i < head.length; i += width * 4, y++) {
    if (hat[i + 3] > 0 && hatMask[i + 2] < 128) edge = y;
  }
  final reach = 14 * scale;
  for (var y = 0, i = 0; y < edge + reach; y++) {
    final fade = 0.75 * math.min(1.0, 1 - (y - edge) / reach);
    for (var x = 0; x < width; x++, i += 4) {
      final over = light(i) - faceLight;
      if (over <= 0 || !skin(i)) continue;
      final k = fade * math.min(1.0, over / 14);
      for (var c = 0; c < 3; c++) {
        head[i + c] = (head[i + c] + (face[c] - head[i + c]) * k + 0.5).toInt();
      }
    }
  }
}

/// 머리 위에 모자를 얹습니다. 모자 속으로 들어간 머리카락을 지우고, 그늘은 머리가 있는 곳에만 드리웁니다.
/// 챙 안쪽과 귀에 닿는 옆면(지도의 B)은 머리 뒤에 놓여, 얼굴·머리카락 사이나 귀 위로만 보입니다.
void _putHat(
  Uint8List hat,
  Uint8List hatMask,
  _DyeTable? dye,
  _Lab lab,
  Uint8List head,
  Uint8List mask,
) {
  final cloth = dye == null ? hat : Uint8List.fromList(hat);
  for (var i = 0; i < head.length; i += 4) {
    final behind = hatMask[i + 2] > 127;
    if (hatMask[i + 1] > 0 && !behind) {
      // 모자 밖에서는 머리카락만 지웁니다.
      final hair = hat[i + 3] > 127 ? 1.0 : hairShare(mask[i + 1]);
      head[i + 3] = (head[i + 3] * (1 - hatMask[i + 1] / 255 * hair) + 0.5).toInt();
    }
    if (hat[i + 3] == 0) continue;
    if (behind) {
      if (dye != null) dye.apply(lab, cloth, i, 1);
      // 앞에서부터 얼굴과 귀, 모자 천, 모자 속으로 들어간 머리카락 순서로 놓입니다.
      final all = head[i + 3] / 255, shade = hatMask[i] / 255;
      final tucked = all * hatMask[i + 1] / 255 * hairShare(mask[i + 1]), front = all - tucked;
      final on = hat[i + 3] / 255 * (1 - front), under = tucked * (1 - hat[i + 3] / 255);
      final have = front + under, a = have + on;
      if (a <= 0) continue;
      for (var c = 0; c < 3; c++) {
        final v = head[i + c] + (_hatShade[c] - head[i + c]) * shade;
        head[i + c] = ((v * have + cloth[i + c] * on) / a + 0.5).toInt();
      }
      head[i + 3] = (a * 255 + 0.5).toInt();
      mask[i] = math.max(mask[i], (on * 255 + 0.5).toInt());
      mask[i + 1] = (mask[i + 1] * have / a + 0.5).toInt();
      continue;
    }
    final solid = hatMask[i] / 255;
    if (dye != null && hatMask[i] > 7) dye.apply(lab, cloth, i, solid);
    final have = head[i + 3] / 255;
    final on = hat[i + 3] / 255 * (solid + (1 - solid) * have);
    final under = have * (1 - hat[i + 3] / 255), a = on + under;
    if (a <= 0) continue;
    for (var c = 0; c < 3; c++) {
      head[i + c] = ((cloth[i + c] * on + head[i + c] * under) / a + 0.5).toInt();
    }
    head[i + 3] = (a * 255 + 0.5).toInt();
    // 모자는 옷보다 앞에 보입니다.
    mask[i] = math.max(mask[i], (on * solid * 255 + 0.5).toInt());
    mask[i + 1] = (mask[i + 1] * under / a + 0.5).toInt();
  }
}

/// 챙 아래 드리운 그늘의 색. 그림에 든 그늘의 색(app/hats.py의 SHADE)과 같습니다.
const _hatShade = [70, 40, 38];

/// 두 눈에 맞춰 안경을 그립니다. 얼굴 위, 앞머리 아래에 놓입니다.
void _putGlasses(Glasses g, Uint8List head, Uint8List mask, int width, double scale) {
  final [lx, ly, rx, ry] = g.eyes;
  final cx = (lx + rx) / 2, cy = (ly + ry) / 2, tilt = (ry - ly) / (rx - lx);
  final mm = (rx - lx) / 2 * 0.0345; // 1mm가 그림에서 차지하는 길이
  final shape = g.shape, metal = shape.metal, dot = mm * scale;
  final at = _FrameField(shape), below = _FrameField(shape);
  final spots = g.spots ?? g.color;
  double channel(int rgb, int c) => ((rgb >> (16 - c * 8)) & 255).toDouble();
  final dark = channel(g.color, 0) + channel(g.color, 1) + channel(g.color, 2) < 384;
  double cover(double distance) => (distance * dot + 0.5).clamp(0.0, 1.0);

  final wide = (shape.bridge / 2 + shape.halfWidth * 2 + 12) * mm;
  final up = (shape.halfHeight + 7) * mm, down = up + (shape.drop + 3) * mm;
  for (var py = ((cy - up) * scale).floor(); py <= ((cy + down) * scale).ceil(); py++) {
    for (var px = ((cx - wide) * scale).floor(); px <= ((cx + wide) * scale).ceil(); px++) {
      if (px < 0 || px >= width || py < 0) continue;
      final i = (py * width + px) * 4;
      if (i + 3 >= head.length || head[i + 3] == 0) continue;
      final free = 1 - mask[i + 1] / 255;
      if (free <= 0) continue;
      final dx = (px + 0.5) / scale - cx, dy = (py + 0.5) / scale - cy - dx * tilt;
      final x = dx / mm, y = dy / mm - shape.drop, side = x.abs();
      at.read(side, y);
      below.read(side, y - 2.2);

      // 테 아래 드리운 그늘 → 유리의 옅은 빛 → 귀로 가는 다리 → 테 순서로 칠합니다.
      final shade = (below.frame * dot * 0.7 + 0.6).clamp(0.0, 1.0) * (metal ? 0.10 : 0.17) * free;
      final u = side - shape.bridge / 2 - shape.halfWidth + y * 0.75;
      final glass = cover(at.lens) * (0.035 + _near(u + 7, 4.5) * 0.13 + _near(u - 1, 1.8) * 0.07);
      final top = math.max(-at.normalY, 0.0), under = math.max(at.normalY, 0.0);
      // 플라스틱은 가장자리가 조금 짙고, 위쪽 테에 가는 빛이 돕니다.
      final edge = metal || at.frame <= 0 ? 0.0 : (1 - at.frame * 1.1).clamp(0.0, 1.0);
      final shine = metal
          ? top * top * 0.30
          : _near(at.depth - 0.62, 0.22) *
                top *
                top *
                _near(side - shape.bridge / 2 - shape.halfWidth * 1.15, shape.halfWidth * 0.75) *
                (dark ? 0.42 : 0.55);
      final spot = g.spots == null ? 0.0 : _tortoise(x, y);
      final arm = cover(at.arm) * free * (metal ? 0.9 : 1);
      final pad = at.pad * 0.38 * free;
      final k = cover(at.frame) * free * (1 - g.clear * (1 - 0.75 * edge));
      for (var c = 0; c < 3; c++) {
        final base = channel(g.color, c) * (1 - spot) + channel(spots, c) * spot;
        var v = head[i + c] * (1 - shade);
        v += (255 - v) * glass * free;
        v += (base * (metal ? 0.8 : 0.72) - v) * arm;
        v += (const [237.0, 230.0, 219.0][c] - v) * pad;
        var rim = base * (1 - 0.22 * edge);
        rim += (255 - rim) * shine;
        if (metal) rim *= 1 - 0.18 * under;
        head[i + c] = (v + (rim - v) * k + 0.5).toInt().clamp(0, 255);
      }
    }
  }
}

/// 안경 위 한 점이 테·렌즈·다리에서 얼마나 떨어졌는지(안쪽이면 양수, mm). 좌우가 같아 바깥쪽 절반만 셈합니다.
class _FrameField {
  _FrameField(this.shape) {
    final [topOut, topIn, lowOut, lowIn] = shape.corners;
    for (var i = 0; i < _points; i++) {
      final turn = i / _points * 2 * math.pi, c = math.cos(turn), s = math.sin(turn);
      final n = s < 0 ? (c > 0 ? topOut : topIn) : (c > 0 ? lowOut : lowIn);
      final x = shape.halfWidth * c.sign * math.pow(c.abs(), 2 / n);
      final v = s.sign * math.pow(s.abs(), 2 / n).toDouble();
      _x[i] = x * (1 - shape.taper * v);
      _y[i] =
          shape.halfHeight * v -
          shape.lift * math.max(_x[i] / shape.halfWidth, 0) * math.max(-v, 0);
    }
  }

  static const _points = 72;
  final GlassesShape shape;
  final _x = Float64List(_points), _y = Float64List(_points);

  double frame = 0, lens = 0, arm = 0, pad = 0;

  /// 가장 가까운 렌즈 윤곽이 바라보는 쪽(위면 음수)과, 테 두께 안에서의 깊이(0 안쪽 ~ 1 바깥쪽).
  double normalY = 0, depth = 0;

  void read(double side, double y) {
    final half = shape.bridge / 2, cx = half + shape.halfWidth, x = side - cx, b = shape.halfHeight;
    var best = double.infinity, nx = 0.0, ny = 0.0, inside = false;
    for (var i = 0; i < _points; i++) {
      final j = i + 1 == _points ? 0 : i + 1;
      final ex = _x[j] - _x[i], ey = _y[j] - _y[i], length = ex * ex + ey * ey;
      if (length < 1e-9) continue;
      final px = x - _x[i], py = y - _y[i];
      final u = (px * ex + py * ey) / length, t = u < 0 ? 0.0 : (u > 1 ? 1.0 : u);
      final qx = px - t * ex, qy = py - t * ey, d = qx * qx + qy * qy;
      if (d < best) {
        best = d;
        final l = math.sqrt(length);
        nx = ey / l;
        ny = -ex / l;
      }
      if ((_y[i] <= y) != (_y[j] <= y) && px < py * ex / ey) inside = !inside;
    }
    final out = inside ? -math.sqrt(best) : math.sqrt(best);
    final [thickTop, thickOut, thickLow, thickIn] = shape.rim;
    final flank = nx > 0 ? thickOut : thickIn;
    final up = math.max(-ny, 0.0), down = math.max(ny, 0.0);
    final thick = flank + (thickTop - flank) * up * up + (thickLow - flank) * down * down;
    lens = -out;
    normalY = ny;
    depth = out / thick;
    frame = math.min(out, thick - out);

    final hinge = shape.metal ? y + 0.42 * b : y + 0.66 * b; // 다리가 달린 높이
    if (shape.metal) {
      // 가는 콧등 다리, 코받침, 테 끝.
      final w = half + 1, q = side / w;
      if (q < 1) frame = math.max(frame, 0.75 - (y + 0.42 * b + 2.2 * (1 - q * q)).abs());
      final ax = (side - half + 2.6) / 1.5, ay = (y - 0.16 * b) / 3;
      pad = ((1 - math.sqrt(ax * ax + ay * ay)) * 2.5).clamp(0.0, 1.0);
      final end = cx + shape.halfWidth + 0.6;
      frame = math.max(
        frame,
        math.min(math.min(side - end + 0.8, end + 3.2 - side), 1.05 - hinge.abs()),
      );
    } else {
      // 위쪽 테에서 이어지는 콧등 다리와 도톰한 테 끝.
      final q = side / (half + 1.2), line = -0.70 * b;
      if (q < 1) {
        final top = line - 1.3 + 1.8 * (1 - q * q), low = line + 5 + 1.2 * q * q;
        frame = _join(frame, math.min(y - top, low - y), 2.6);
      }
      final end = cx + shape.halfWidth + thickOut;
      frame = _join(
        frame,
        math.min(math.min(side - end + 4, end + 1.9 - side), 2.5 - hinge.abs()),
        1.4,
      );
    }
    final along = side - cx - shape.halfWidth - (shape.metal ? 3 : thickOut);
    arm = along > 0 && along < (shape.metal ? 5 : 6.5)
        ? (shape.metal ? 0.75 : 1.5) - (hinge - 0.10 * along).abs()
        : -9;
  }

  /// 두 모양을 이음매 없이 합칩니다.
  static double _join(double a, double b, double soft) {
    final h = (0.5 + 0.5 * (a - b) / soft).clamp(0.0, 1.0);
    return b + (a - b) * h + soft * h * (1 - h);
  }
}

/// 호피 무늬: 짙은 얼룩이 섞인 정도.
double _tortoise(double x, double y) {
  final v =
      math.sin(x * 0.27 + 1.5 * math.sin(y * 0.24 + 0.7)) +
      math.sin(y * 0.36 - x * 0.19 + 1.3 * math.sin(x * 0.21)) +
      0.5 * math.sin(x * 0.55 + y * 0.41 + 2);
  return 0.25 + 0.75 * (0.62 + v * 0.42).clamp(0.0, 1.0);
}

/// 0에 가까울수록 1, [width]만큼 떨어지면 0.
double _near(double x, double width) => math.max(0, 1 - x.abs() / width);

/// 살색 한 점([lab])을 피부 표로 옮긴 색.
List<double> tonePoint(ToneShift shift, List<double> lab) {
  final t = _ToneTable(shift), i = (lab[0] * _steps).round().clamp(0, _tableSize - 1);
  return [t.l[i], lab[1] + t.a[i], lab[2] + t.b[i]];
}

/// 화면 색(0xRRGGBB)의 Lab.
List<double> labOf(int rgb) {
  final lab = _Lab()..read((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255);
  return [lab.l, lab.a, lab.b];
}

/// Lab 색을 화면 색(0xRRGGBB)으로.
int rgbOf(List<double> lab) {
  final c = _Lab()..write(lab[0], lab[1], lab[2]);
  return (c.red.round() << 16) | (c.green.round() << 8) | c.blue.round();
}

double _smooth(double x, double a, double b) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// 밝기 표의 촘촘함: 밝기 1을 넷으로 나눕니다.
const _steps = 4;
const _tableSize = 100 * _steps + 1;

double _interp(double x, double Function(int) xs, double Function(int) ys, int n) {
  if (x <= xs(0)) return ys(0);
  for (var i = 1; i < n; i++) {
    if (x <= xs(i)) {
      final span = xs(i) - xs(i - 1);
      return span <= 0 ? ys(i) : ys(i - 1) + (ys(i) - ys(i - 1)) * (x - xs(i - 1)) / span;
    }
  }
  return ys(n - 1);
}

/// 밝기마다 "어떤 밝기로, a·b를 얼마나 더할지"를 미리 구해 둔 피부 표.
class _ToneTable {
  _ToneTable(ToneShift shift) {
    final s = shift.from, d = shift.to, n = s.length ~/ 3;
    double sl(int i) => s[i * 3];
    for (var i = 0; i < _tableSize; i++) {
      final v = i / _steps;
      l[i] = v < sl(0)
          ? d[0] * v / sl(0)
          : v > sl(n - 1)
          ? math.min(d[(n - 1) * 3] + (v - sl(n - 1)) * 0.6, 98)
          : _interp(v, sl, (k) => d[k * 3], n);
      a[i] = _interp(v, sl, (k) => d[k * 3 + 1] - s[k * 3 + 1], n);
      b[i] = _interp(v, sl, (k) => d[k * 3 + 2] - s[k * 3 + 2], n);
    }
  }

  final l = Float64List(_tableSize), a = Float64List(_tableSize), b = Float64List(_tableSize);

  void apply(_Lab lab, Uint8List px, int i, double k, double dl, double da, double db) {
    lab.read(px[i], px[i + 1], px[i + 2]);
    final t = (lab.l * _steps + 0.5).toInt();
    lab.write(l[t] + dl, lab.a + a[t] + da, lab.b + b[t] + db);
    lab.blend(px, i, k);
  }
}

/// 밝기마다 "어떤 밝기로, 색을 얼마나 진하게"를 미리 구해 둔 염색 표.
class _DyeTable {
  _DyeTable(DyeShift shift)
    : fromA = shift.from[1],
      fromB = shift.from[2],
      toA = shift.to[1],
      toB = shift.to[2] {
    final from = math.max(shift.from[0], 1.0), to = shift.to[0], up = to - from;
    double at(double low, double mid, double high) => up <= 0
        ? mid + (low - mid) * math.min(1.0, -up / 60)
        : mid + (high - mid) * math.min(1.0, up / 60);
    final gamma = at(1.15, 1, 0.5);
    final room = math.min((100 - to) / math.max(100 - from, 1), 1.6) * (shift.hair ? 0.85 : 0.7);
    final lift = at(math.max(room * 0.35, 0.5), 1, room);
    // 짙은 머리를 밝게 물들일 때는 검은 결까지 함께 밝히고, 그늘은 풀색이 아니라 갈색으로 둡니다.
    final light = shift.hair ? (up / 60).clamp(0.0, 1.0) : 0.0;
    final brown = shift.hair ? _smooth(toB, 6, 26) : 0.0;
    // 검정·남색 옷은 그늘과 바탕의 차이가 작아서, 밝게 물들일 때 비율대로 옮기면 그늘이 새까맣게 남습니다.
    // 이때는 그늘을 옅게 하고 윤곽선만 짙게 둡니다.
    final deep = shift.hair ? 0.0 : (1 - _smooth(from, 30, 56)) * _smooth(up, 12, 45);
    for (var i = 0; i < _tableSize; i++) {
      final v = i / _steps;
      if (v < from) {
        // 옅은 그늘은 부드럽게, 짙은 선은 선으로 남깁니다.
        final r = v / from;
        final plain =
            to * math.pow(r, 1 + (gamma - 1) * _smooth(r, 0.3 - 0.18 * light, 0.65 - 0.2 * light));
        final shade = to * (1 - 0.36 * math.pow(1 - r, 1.05));
        final soft = shade + (to * 0.3 - shade) * (1 - _smooth(r, 0.1, 0.36));
        l[i] = plain + (soft - plain) * deep;
      } else {
        l[i] = math.min(to + (v - from) * lift, 97);
      }
      final f = l[i] / math.max(to, 1);
      final s = to < 60 ? f.clamp(0.2, 1.2) : f.clamp(0.35, 1.1);
      strength[i] = s < 1 ? math.pow(s, 1 - 0.6 * deep).toDouble() : s;
      warm[i] = (1 - f).clamp(0.0, 0.7) * brown;
    }
  }

  final double fromA, fromB, toA, toB;
  final l = Float64List(_tableSize), strength = Float64List(_tableSize);
  final warm = Float64List(_tableSize);

  void apply(_Lab lab, Uint8List px, int i, double k) {
    lab.read(px[i], px[i + 1], px[i + 2]);
    final t = (lab.l * _steps + 0.5).toInt(), f = strength[t], w = warm[t];
    lab.write(
      l[t],
      toA * f + (lab.a - fromA) * 0.35 + w * 20,
      toB * f + (lab.b - fromB) * 0.35 + w * 14,
    );
    lab.blend(px, i, k);
  }
}

/// sRGB ↔ Lab(D65). 거듭제곱은 표로 미리 구해 둡니다.
class _Lab {
  static final Float64List _linear = Float64List.fromList([
    for (var i = 0; i < 256; i++)
      i / 255 <= 0.04045 ? i / 255 / 12.92 : math.pow((i / 255 + 0.055) / 1.055, 2.4).toDouble(),
  ]);
  static const _cubeSize = 8192;
  static final Float64List _cube = Float64List.fromList([
    for (var i = 0; i <= _cubeSize + 1; i++)
      i / _cubeSize > 0.008856
          ? math.pow(i / _cubeSize, 1 / 3).toDouble()
          : 7.787 * i / _cubeSize + 16 / 116,
  ]);
  static const _gammaSize = 4096;
  static final Float64List _gamma = Float64List.fromList([
    for (var i = 0; i <= _gammaSize; i++)
      255 *
          (i / _gammaSize <= 0.0031308
              ? 12.92 * i / _gammaSize
              : 1.055 * math.pow(i / _gammaSize, 1 / 2.4) - 0.055),
  ]);

  double l = 0, a = 0, b = 0;
  double red = 0, green = 0, blue = 0;

  static double _f(double t) {
    final v = t * _cubeSize, i = v.toInt();
    if (i >= _cubeSize) return _cube[_cubeSize];
    return _cube[i] + (_cube[i + 1] - _cube[i]) * (v - i);
  }

  void read(int r8, int g8, int b8) {
    final r = _linear[r8], g = _linear[g8], bl = _linear[b8];
    final y = 0.212671 * r + 0.715160 * g + 0.072169 * bl;
    final fx = _f((0.412453 * r + 0.357580 * g + 0.180423 * bl) / 0.950456);
    final fy = _f(y);
    final fz = _f((0.019334 * r + 0.119193 * g + 0.950227 * bl) / 1.088754);
    l = (116 * fy - 16).clamp(0.0, 100.0);
    a = 500 * (fx - fy);
    b = 200 * (fy - fz);
  }

  static double _inverse(double t) => t > 0.206893 ? t * t * t : (t - 16 / 116) / 7.787;

  static double _screen(double v) =>
      _gamma[(v <= 0 ? 0.0 : (v >= 1 ? 1.0 : v) * _gammaSize + 0.5).toInt()];

  void write(double l, double a, double b) {
    final fy = (l + 16) / 116;
    final x = _inverse(fy + a / 500) * 0.950456, y = _inverse(fy);
    final z = _inverse(fy - b / 200) * 1.088754;
    red = _screen(3.240479 * x - 1.537150 * y - 0.498535 * z);
    green = _screen(-0.969256 * x + 1.875991 * y + 0.041556 * z);
    blue = _screen(0.055648 * x - 0.204043 * y + 1.057311 * z);
  }

  /// 방금 구한 색을 [k]만큼 섞어 씁니다.
  void blend(Uint8List px, int i, double k) {
    px[i] = (px[i] + (red - px[i]) * k + 0.5).toInt();
    px[i + 1] = (px[i + 1] + (green - px[i + 1]) * k + 0.5).toInt();
    px[i + 2] = (px[i + 2] + (blue - px[i + 2]) * k + 0.5).toInt();
  }
}
