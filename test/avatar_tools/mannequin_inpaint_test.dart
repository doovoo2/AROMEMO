import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../avatar_check/avatar_checks.dart';
import '../avatar_check/mannequin_spec.dart';

/// 기준 마네킹에서 머리카락·흰 속옷(과 그 자국)만 다시 그리기 위한 준비와 합성.
///
/// 1) 준비: `MANNEQUIN_STEP=prep MANNEQUIN_WORK=<폴더> flutter test test/avatar_tools/mannequin_inpaint_test.dart`
///    → 부위별로 확대한 그림과 마스크(흰색 = 다시 그릴 곳), 자른 위치(json)를 만듭니다.
/// 2) ComfyUI로 마스크 안만 다시 그립니다(`tool/avatar/mannequin_inpaint.sh`).
/// 3) 합성: `MANNEQUIN_STEP=compose ...` → 결과를 원래 크기로 줄여 마스크 안에만 붙입니다.
///    몸 윤곽은 절대 넓어지지 않습니다(머리는 머리카락이 빠진 만큼 줄어들 수만 있음).
final _step = Platform.environment['MANNEQUIN_STEP'];
final _work = Platform.environment['MANNEQUIN_WORK'];

/// 마네킹별 손볼 곳: 얼굴(지우지 않을 타원)과 몸통에서 자국이 남은 줄 범위.
class _Plan {
  const _Plan(
    this.m, {
    this.face,
    required this.streakTop,
    required this.streakBottom,
    this.bangsBottom = 0,
    this.skull,
  });
  final Mannequin m;

  /// (중심 x, 중심 y, 반지름 x, 반지름 y). 뒷모습은 얼굴이 없어 null.
  final (double, double, double, double)? face;
  final int streakTop;
  final int streakBottom;

  /// 얼굴 타원 안이라도 이 줄보다 위의 어두운 픽셀은 앞머리입니다.
  final int bangsBottom;

  /// 뒷모습 민머리 모양: (중심 x, 중심 y, 반지름 x, 반지름 y, 턱 높이, 목 반폭).
  /// 앞모습에서 다시 그린 민머리의 치수에 맞췄습니다.
  final (double, double, double, double, double, double)? skull;
}

const _plans = [
  _Plan(Mannequin.femaleFront, face: (256, 128, 40, 42), streakTop: 248, streakBottom: 300),
  _Plan(
    Mannequin.femaleBack,
    streakTop: 245,
    streakBottom: 355,
    skull: (256, 107, 44, 44, 165, 26),
  ),
  _Plan(
    Mannequin.maleFront,
    face: (256, 125, 42, 46),
    streakTop: 0,
    streakBottom: 0,
    bangsBottom: 116,
  ),
  _Plan(Mannequin.maleBack, streakTop: 0, streakBottom: 0, skull: (256, 104, 43, 47, 170, 28)),
];

Future<Rgba> _read(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  return Rgba(image.width, image.height, data!.buffer.asUint8List());
}

Future<ui.Image> _toImage(Rgba img) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(premultiplied(img.bytes));
  final desc = ui.ImageDescriptor.raw(
    buffer,
    width: img.width,
    height: img.height,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  return (await (await desc.instantiateCodec()).getNextFrame()).image;
}

Future<void> _writePng(String path, ui.Image image) async {
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

/// [src]의 [box] 부분을 흰 배경 위에 [w]×[h]로 확대한 그림.
Future<ui.Image> _crop(ui.Image src, Rect box, int w, int h, {bool white = true}) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  if (white) {
    c.drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }
  c.drawImageRect(
    src,
    box,
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    Paint()..filterQuality = FilterQuality.high,
  );
  return rec.endRecording().toImage(w, h);
}

bool _skin(int r, int g, int b) => r >= 140 && r - b >= 22 && r >= g;

Uint8List _dilate(Uint8List m, int w, int h, int radius) {
  var cur = m;
  for (var k = 0; k < radius; k++) {
    final next = Uint8List.fromList(cur);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        if (cur[i] == 0 && (cur[i - 1] | cur[i + 1] | cur[i - w] | cur[i + w]) != 0) next[i] = 1;
      }
    }
    cur = next;
  }
  return cur;
}

/// 머리카락 마스크와 몸(속옷·자국) 마스크.
(Uint8List, Uint8List) _masks(Rgba body, _Plan p) {
  final w = body.width, h = body.height;
  final zones = zoneMap(body, p.m);
  final hair = Uint8List(w * h);
  final cloth = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (!body.on(x, y, 20)) continue;
      final r = body.r(x, y), g = body.g(x, y), b = body.b(x, y);
      final z = zones[i];
      // 뒷모습은 목덜미까지 내려온 머리카락도 지웁니다.
      final s = p.skull;
      final napeHair =
          s != null &&
          z == Zone.neck.code &&
          (x - s.$1).abs() < s.$6 + 6 &&
          y < s.$5 + 30 &&
          !_skin(r, g, b);
      if (napeHair) hair[i] = 1;
      if (z == Zone.head.code) {
        final f = p.face;
        final inFace =
            f != null && math.pow((x - f.$1) / f.$3, 2) + math.pow((y - f.$2) / f.$4, 2) <= 1;
        // 이마 위는 피부색처럼 보이는 밝은 머리카락도 모두 머리카락입니다.
        final aboveForehead = f != null && y < f.$2 - f.$4 + 4;
        final bangs = y < p.bangsBottom && !_skin(r, g, b);
        if (bangs || (!inFace && (aboveForehead || !_skin(r, g, b)))) hair[i] = 1;
      }
      // 흰 천은 밝고 색이 거의 없습니다. 피부 하이라이트는 밝아도 붉은 기가 남습니다.
      final white = math.min(r, math.min(g, b)) >= 215 && r - b <= 14;
      final torsoLike = z == Zone.torso.code || z == Zone.pelvis.code || z == Zone.thigh.code;
      if (torsoLike && white) cloth[i] = 1;
    }
  }
  _dropSmall(cloth, w, h, 400);
  // 속옷 안쪽 그림자(흰색이 아닌 곳)도 같이 지우도록, 줄마다 마스크 양 끝 사이의 몸을 채웁니다.
  for (var y = 0; y < h; y++) {
    var first = -1, last = -1;
    for (var x = 0; x < w; x++) {
      if (cloth[y * w + x] == 1) {
        if (first < 0) first = x;
        last = x;
      }
    }
    for (var x = first + 1; first >= 0 && x < last; x++) {
      final z = zones[y * w + x];
      final bodyZone = z == Zone.torso.code || z == Zone.pelvis.code || z == Zone.thigh.code;
      if (bodyZone && body.on(x, y, 20)) cloth[y * w + x] = 1;
    }
  }
  for (var y = p.streakTop; y < p.streakBottom; y++) {
    for (var x = 0; x < w; x++) {
      if (zones[y * w + x] == Zone.torso.code) cloth[y * w + x] = 1;
    }
  }
  return (_dilate(hair, w, h, 5), _dilate(cloth, w, h, 9));
}

/// [min]px보다 작은 덩어리를 지웁니다(피부 하이라이트 점들).
void _dropSmall(Uint8List m, int w, int h, int min) {
  final seen = Uint8List(m.length);
  for (var s = 0; s < m.length; s++) {
    if (m[s] == 0 || seen[s] == 1) continue;
    final group = <int>[s];
    seen[s] = 1;
    for (var k = 0; k < group.length; k++) {
      final i = group[k], x = i % w;
      for (final n in [i - w, i + w, if (x > 0) i - 1, if (x < w - 1) i + 1]) {
        if (n >= 0 && n < m.length && m[n] == 1 && seen[n] == 0) {
          seen[n] = 1;
          group.add(n);
        }
      }
    }
    if (group.length < min) {
      for (final i in group) {
        m[i] = 0;
      }
    }
  }
}

/// 속옷 자리를 주변 피부로 메웁니다: 같은 세로줄의 위·아래 피부 색을 이어 붙이고,
/// 몸 윤곽 바로 안쪽 1px은 윤곽선 색으로 칠합니다. ComfyUI는 이 위에 결만 입힙니다.
Rgba _skinFill(Rgba body, Uint8List mask) {
  final w = body.width, h = body.height;
  final out = Uint8List.fromList(body.bytes);
  bool clean(int x, int y) =>
      x >= 0 &&
      x < w &&
      y >= 0 &&
      y < h &&
      mask[y * w + x] == 0 &&
      body.on(x, y) &&
      _skin(body.r(x, y), body.g(x, y), body.b(x, y));
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (mask[i] == 0 || !body.on(x, y, 20)) continue;
      int? up, down;
      for (var d = 1; d < 260 && (up == null || down == null); d++) {
        if (up == null && clean(x, y - d)) up = y - d;
        if (down == null && clean(x, y + d)) down = y + d;
      }
      // 경계 바로 옆은 옷 그림자라 어둡습니다. 6px 더 가서 5px을 평균합니다.
      List<int> rgb(int sx, int sy) {
        final dir = sy < y ? -1 : 1;
        final acc = [0, 0, 0];
        var n = 0;
        for (var k = 6; k < 11; k++) {
          final yy = sy + dir * k;
          if (!clean(sx, yy)) continue;
          acc[0] += body.r(sx, yy);
          acc[1] += body.g(sx, yy);
          acc[2] += body.b(sx, yy);
          n++;
        }
        if (n == 0) return [body.r(sx, sy), body.g(sx, sy), body.b(sx, sy)];
        return [for (final v in acc) v ~/ n];
      }

      List<int> c;
      if (up != null && down != null) {
        final t = (y - up) / (down - up);
        final a = rgb(x, up), b = rgb(x, down);
        c = [for (var k = 0; k < 3; k++) (a[k] + (b[k] - a[k]) * t).round()];
      } else if (up != null || down != null) {
        c = rgb(x, up ?? down!);
      } else {
        c = [236, 200, 176];
      }
      final edge =
          !body.on(x - 1, y, 20) ||
          !body.on(x + 1, y, 20) ||
          !body.on(x, y - 1, 20) ||
          !body.on(x, y + 1, 20);
      if (edge) c = [140, 100, 82];
      out
        ..[i * 4] = c[0]
        ..[i * 4 + 1] = c[1]
        ..[i * 4 + 2] = c[2];
    }
  }
  // 세로줄 무늬가 남지 않게 마스크 안만 여러 번 흐립니다.
  for (var pass = 0; pass < 6; pass++) {
    final src = Uint8List.fromList(out);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        if (mask[i] == 0 || !body.on(x, y, 20)) continue;
        final edge =
            !body.on(x - 1, y, 20) ||
            !body.on(x + 1, y, 20) ||
            !body.on(x, y - 1, 20) ||
            !body.on(x, y + 1, 20);
        if (edge) continue;
        for (var k = 0; k < 3; k++) {
          var sum = 0, n = 0;
          for (var d = -4; d <= 4; d++) {
            final j = y * w + (x + d).clamp(0, w - 1);
            if (body.on(j % w, y, 20)) {
              sum += src[j * 4 + k];
              n++;
            }
          }
          out[i * 4 + k] = sum ~/ n;
        }
      }
    }
  }
  // 메운 색이 주변보다 어둡거나 회색이면 사각형이 비칩니다. 마스크 안쪽 가장자리와
  // 바깥 맨살의 평균 색 차이만큼 메운 부분 전체를 옮깁니다.
  {
    final inside = [0, 0, 0], outside = [0, 0, 0];
    var ni = 0, no = 0;
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        if (!body.on(x, y, 20)) continue;
        final border =
            mask[i - 1] != mask[i] ||
            mask[i + 1] != mask[i] ||
            mask[i - w] != mask[i] ||
            mask[i + w] != mask[i];
        if (!border) continue;
        if (mask[i] == 1) {
          for (var k = 0; k < 3; k++) {
            inside[k] += out[i * 4 + k];
          }
          ni++;
        } else if (clean(x, y)) {
          for (var k = 0; k < 3; k++) {
            outside[k] += body.bytes[i * 4 + k];
          }
          no++;
        }
      }
    }
    if (ni > 0 && no > 0) {
      final shift = [for (var k = 0; k < 3; k++) outside[k] ~/ no - inside[k] ~/ ni];
      for (var i = 0; i < w * h; i++) {
        if (mask[i] == 0 || body.bytes[i * 4 + 3] < 20) continue;
        for (var k = 0; k < 3; k++) {
          out[i * 4 + k] = (out[i * 4 + k] + shift[k]).clamp(0, 255);
        }
      }
    }
  }
  // 흐리기만 하면 평평해 보여서, 아래쪽 맨살의 잔무늬(픽셀 - 주변 평균)를 얹습니다.
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (mask[i] == 0 || !body.on(x, y, 20)) continue;
      var donor = -1;
      for (var d = 1; d < 260; d++) {
        if (clean(x, y + d)) {
          donor = y + d + 8 + (y % 40);
          break;
        }
      }
      if (donor < 0 || !clean(x, donor)) continue;
      for (var k = 0; k < 3; k++) {
        var sum = 0, n = 0;
        for (var dy = -3; dy <= 3; dy++) {
          for (var dx = -3; dx <= 3; dx++) {
            if (!clean(x + dx, donor + dy)) continue;
            sum += body.bytes[((donor + dy) * w + x + dx) * 4 + k];
            n++;
          }
        }
        final detail = body.bytes[(donor * w + x) * 4 + k] - sum ~/ n;
        // 윤곽선 같은 큰 무늬는 빼고 잔결만 옮깁니다.
        final grain = detail.clamp(-6, 6);
        out[i * 4 + k] = (out[i * 4 + k] + grain).clamp(0, 255);
      }
    }
  }
  return Rgba(w, h, out);
}

/// 뒤통수: 머리카락 자리에 민머리 모양(타원 + 목으로 좁아지는 선)을 직접 칠합니다.
/// 모양 밖은 흰 배경. ComfyUI는 이 위에 결만 입히고, 합성 때 모양 밖은 투명이 됩니다.
bool _inSkull(_Plan p, int x, int y) {
  final s = p.skull!;
  final (cx, cy, rx, ry, chin, neckHalf) = s;
  if (y < cy) return ((x - cx) / rx) * ((x - cx) / rx) + ((y - cy) / ry) * ((y - cy) / ry) <= 1;
  // 턱 아래는 목: 어깨 쪽으로 갈수록 넓어집니다(원래 윤곽 밖으로는 합성 때 안 나감).
  if (y > chin) return (x - cx).abs() <= neckHalf + math.max(0, y - chin - 20) * 0.8;
  final t = (y - cy) / (chin - cy);
  final half = rx + (neckHalf - rx) * t * t;
  return (x - cx).abs() <= half;
}

Rgba _skullFill(Rgba body, Uint8List mask, _Plan p) {
  final w = body.width, h = body.height;
  final out = Uint8List.fromList(body.bytes);
  // 목 맨살 평균색
  final acc = [0, 0, 0];
  var n = 0;
  final neckY = p.skull!.$5.round() + 50; // 머리카락 그림자가 없는 등 위쪽
  for (var y = neckY; y < neckY + 10; y++) {
    for (var x = 236; x < 276; x++) {
      if (!body.on(x, y) || !_skin(body.r(x, y), body.g(x, y), body.b(x, y))) continue;
      acc[0] += body.r(x, y);
      acc[1] += body.g(x, y);
      acc[2] += body.b(x, y);
      n++;
    }
  }
  final skin = [for (final v in acc) v ~/ math.max(1, n)];
  final (cx, cy, rx, ry, _, _) = p.skull!;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (mask[i] == 0) continue;
      List<int> c;
      if (!_inSkull(p, x, y)) {
        c = [255, 255, 255];
      } else {
        final edge = !_inSkull(p, x - 2, y) || !_inSkull(p, x + 2, y) || !_inSkull(p, x, y - 2);
        // 가장자리로 갈수록 살짝 어둡게(둥근 느낌)
        final dx = (x - cx) / rx, dy = math.min(0.0, (y - cy) / ry);
        final shade = 1 - 0.10 * (dx * dx + dy * dy);
        c = edge ? [140, 100, 82] : [for (final v in skin) (v * shade).round().clamp(0, 255)];
      }
      out
        ..[i * 4] = c[0]
        ..[i * 4 + 1] = c[1]
        ..[i * 4 + 2] = c[2]
        ..[i * 4 + 3] = 255;
    }
  }
  return Rgba(w, h, out);
}

/// 마스크 안쪽 픽셀이 가장자리에서 몇 px 들어와 있는지(최대 [max]).
Uint8List _insideDistance(Uint8List m, int w, int h, int max) {
  final d = Uint8List(m.length);
  var cur = Uint8List.fromList(m);
  for (var step = 1; step <= max; step++) {
    final next = Uint8List(m.length);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        if (cur[i] == 0) continue;
        d[i] = step;
        if (cur[i - 1] == 1 && cur[i + 1] == 1 && cur[i - w] == 1 && cur[i + w] == 1) next[i] = 1;
      }
    }
    cur = next;
  }
  for (var i = 0; i < m.length; i++) {
    if (cur[i] == 1) d[i] = max;
  }
  return d;
}

Rect _bbox(Uint8List m, int w, {int margin = 36}) {
  var x0 = w, y0 = m.length ~/ w, x1 = 0, y1 = 0;
  for (var i = 0; i < m.length; i++) {
    if (m[i] == 0) continue;
    final x = i % w, y = i ~/ w;
    x0 = math.min(x0, x);
    y0 = math.min(y0, y);
    x1 = math.max(x1, x);
    y1 = math.max(y1, y);
  }
  return Rect.fromLTRB(
    math.max(0, x0 - margin).toDouble(),
    math.max(0, y0 - margin).toDouble(),
    math.min(w, x1 + margin + 1).toDouble(),
    math.min(m.length ~/ w, y1 + margin + 1).toDouble(),
  );
}

/// 긴 쪽이 1024가 되게 확대한 크기(8의 배수).
(int, int) _scaled(Rect box) {
  final s = 1024 / math.max(box.width, box.height);
  int r8(double v) => (v * s / 8).round() * 8;
  return (r8(box.width), r8(box.height));
}

Rgba _maskImage(Uint8List m, int w, int h) {
  final bytes = Uint8List(w * h * 4);
  for (var i = 0; i < m.length; i++) {
    final v = m[i] == 0 ? 0 : 255;
    bytes
      ..[i * 4] = v
      ..[i * 4 + 1] = v
      ..[i * 4 + 2] = v
      ..[i * 4 + 3] = 255;
  }
  return Rgba(w, h, bytes);
}

void main() {
  test('준비: 마스크와 확대 그림', () async {
    final work = Directory(_work!)..createSync(recursive: true);
    final jobs = <Map<String, Object>>[];
    for (final p in _plans) {
      final body = await _read('tool/avatar/mannequin/source_${p.m.id}.png');
      final src = await _toImage(body);
      final (hair, cloth) = _masks(body, p);
      for (final (part, mask) in [('head', hair), ('body', cloth)]) {
        if (!mask.contains(1)) continue;
        final box = _bbox(mask, 512);
        final (w, h) = _scaled(box);
        final name = 'mq_${p.m.id}_$part';
        final filled = part == 'body'
            ? await _toImage(_skinFill(body, mask))
            : (p.skull != null ? await _toImage(_skullFill(body, mask, p)) : src);
        await _writePng('${work.path}/$name.png', await _crop(filled, box, w, h));
        final maskFull = await _toImage(_maskImage(mask, 512, 1024));
        await _writePng(
          '${work.path}/${name}_mask.png',
          await _crop(maskFull, box, w, h, white: false),
        );
        jobs.add({
          'name': name,
          'mannequin': p.m.id,
          'part': part,
          'box': [box.left, box.top, box.width, box.height],
          'size': [w, h],
        });
      }
      // 확인용: 원본 위에 마스크를 빨강(머리)·파랑(몸)으로.
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(const Rect.fromLTWH(0, 0, 512, 1024), Paint()..color = const Color(0xFFFFFFFF));
      c.drawImage(src, Offset.zero, Paint());
      for (var i = 0; i < hair.length; i++) {
        final x = (i % 512).toDouble(), y = (i ~/ 512).toDouble();
        if (hair[i] == 1)
          c.drawRect(Rect.fromLTWH(x, y, 1, 1), Paint()..color = const Color(0x88FF0000));
        if (cloth[i] == 1)
          c.drawRect(Rect.fromLTWH(x, y, 1, 1), Paint()..color = const Color(0x880044FF));
      }
      await _writePng(
        '${work.path}/preview_masks_${p.m.id}.png',
        await rec.endRecording().toImage(512, 1024),
      );
    }
    File('${work.path}/jobs.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(jobs));
  }, skip: _step != 'prep' || _work == null);

  test('합성: 다시 그린 부분을 원본에 붙이기', () async {
    final work = Directory(_work!);
    final jobs = (jsonDecode(File('${work.path}/jobs.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();
    final results = Directory('${work.path}/results');
    final seeds = {
      for (final f in results.listSync().whereType<File>())
        if (RegExp(r'_s(\d+)\.png$').firstMatch(f.path) case final m?) int.parse(m[1]!),
    }.toList()..sort();
    final out = Directory('${work.path}/composed')..createSync(recursive: true);
    for (final p in _plans) {
      final body = await _read('tool/avatar/mannequin/source_${p.m.id}.png');
      final (hair, cloth) = _masks(body, p);
      if (Platform.environment['MANNEQUIN_DEBUG'] != null) {
        await _writePng(
          '${out.path}/${p.m.id}_clothmask.png',
          await _toImage(_maskImage(cloth, 512, 1024)),
        );
      }
      for (final seed in seeds) {
        final px = Uint8List.fromList(body.bytes);
        for (final job in jobs.where((j) => j['mannequin'] == p.m.id)) {
          final f = File('${results.path}/${job['name']}_s$seed.png');
          if (!f.existsSync()) continue;
          final box = (job['box'] as List).cast<num>();
          final rect = Rect.fromLTWH(
            box[0].toDouble(),
            box[1].toDouble(),
            box[2].toDouble(),
            box[3].toDouble(),
          );
          final gen = await _toImage(await _read(f.path));
          final small = await _crop(
            gen,
            Rect.fromLTWH(0, 0, gen.width.toDouble(), gen.height.toDouble()),
            rect.width.round(),
            rect.height.round(),
          );
          final sd = (await small.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer
              .asUint8List();
          final mask = job['part'] == 'head' ? hair : cloth;
          final edgeDist = job['part'] == 'body' ? _insideDistance(mask, 512, 1024, 6) : null;
          for (var y = 0; y < rect.height.round(); y++) {
            for (var x = 0; x < rect.width.round(); x++) {
              final gx = rect.left.round() + x, gy = rect.top.round() + y;
              final gi = gy * 512 + gx;
              if (mask[gi] == 0) continue;
              final si = (y * rect.width.round() + x) * 4;
              final r = sd[si], g = sd[si + 1], b = sd[si + 2];
              final wasOn = body.bytes[gi * 4 + 3] > 0;
              // 윤곽은 넓어지지 않습니다: 원래 투명하던 곳은 투명 그대로.
              // 머리는 머리카락이 빠진 자리(흰 배경으로 그려진 곳)가 투명해집니다.
              final background = math.min(r, math.min(g, b)) >= 246;
              final isHead = job['part'] == 'head';
              final on = isHead && p.skull != null
                  ? wasOn && _inSkull(p, gx, gy)
                  : wasOn && !(isHead && background);
              // 몸: 마스크 가장자리 6px은 원본 맨살과 서서히 섞어 경계선이 안 보이게 합니다.
              final t = edgeDist == null ? 1.0 : edgeDist[gi] / 6;
              int mix(int gen, int k) =>
                  (body.bytes[gi * 4 + k] + (gen - body.bytes[gi * 4 + k]) * t).round();
              px
                ..[gi * 4] = mix(r, 0)
                ..[gi * 4 + 1] = mix(g, 1)
                ..[gi * 4 + 2] = mix(b, 2)
                ..[gi * 4 + 3] = on ? body.bytes[gi * 4 + 3] : 0;
            }
          }
        }
        _harmonize(px, cloth);
        _defringeWhite(px);
        await _writePng('${out.path}/${p.m.id}_s$seed.png', await _toImage(Rgba(512, 1024, px)));
      }
    }
  }, skip: _step != 'compose' || _work == null);
}

/// 반투명 가장자리 픽셀이 흰색(생성 그림의 흰 배경)이면 가장 가까운 꽉 찬 이웃 색으로 바꿉니다.
/// 알파는 그대로라 윤곽은 바뀌지 않습니다.
void _defringeWhite(Uint8List px) {
  final src = Uint8List.fromList(px);
  bool white(int i) => src[i] > 240 && src[i + 1] > 235 && src[i + 2] > 228;
  for (var y = 1; y < 1023; y++) {
    for (var x = 1; x < 511; x++) {
      final i = (y * 512 + x) * 4;
      final a = src[i + 3];
      if (a == 0 || a >= 250 || !white(i)) continue;
      for (var d = 1; d <= 4; d++) {
        int? from;
        for (final (dx, dy) in [
          (-d, 0),
          (d, 0),
          (0, -d),
          (0, d),
          (-d, -d),
          (d, -d),
          (-d, d),
          (d, d),
        ]) {
          final j = ((y + dy) * 512 + x + dx) * 4;
          if (j >= 0 && j < src.length && src[j + 3] == 255 && !white(j)) {
            from = j;
            break;
          }
        }
        if (from != null) {
          px
            ..[i] = src[from]
            ..[i + 1] = src[from + 1]
            ..[i + 2] = src[from + 2];
          break;
        }
      }
    }
  }
}

/// 속옷을 지운 자리(몸 마스크)를 둘레 맨살에 자연스럽게 맞춥니다.
/// ① 가로로 살짝 흐리게 해 세로 줄무늬를 없애고 종이 결(±4)을 다시 입힙니다.
/// ② 경계마다 바깥 맨살(1~5px)과 안쪽 채운 색(경계에서 8~14px, 원본과 섞는 6px 띠 너머)의 차이를 재서
/// 거리 가중(1/d³)으로 안쪽 전체에 퍼뜨려 더합니다. 섞는 띠(0~6px)에서는 깊이에 비례해 서서히.
/// 윤곽(알파)은 건드리지 않습니다.
void _harmonize(Uint8List px, Uint8List mask) {
  const w = 512, h = 1024;
  bool on(int i) => px[i * 4 + 3] == 255;
  bool inM(int i) => mask[i] == 1 && px[i * 4 + 3] > 0;
  final depth = _insideDistance(mask, w, h, 16);
  // ① 가로 흐림 + 결
  final src = Uint8List.fromList(px);
  final rnd = math.Random(7);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (!inM(i) || !on(i) || depth[i] < 6) continue;
      final acc = [0.0, 0.0, 0.0];
      var n = 0;
      for (var dx = -4; dx <= 4; dx++) {
        final nx = x + dx;
        if (nx < 0 || nx >= w) continue;
        final j = y * w + nx;
        if (src[j * 4 + 3] != 255) continue;
        for (var k = 0; k < 3; k++) {
          acc[k] += src[j * 4 + k];
        }
        n++;
      }
      final grain = rnd.nextInt(9) - 4;
      for (var k = 0; k < 3; k++) {
        px[i * 4 + k] = (acc[k] / n + grain).round().clamp(0, 255);
      }
    }
  }
  // ② 경계 표본(3px 간격)
  List<double>? avg(int x, int y, int r, bool Function(int j) take) {
    final acc = [0.0, 0.0, 0.0];
    var n = 0;
    for (var dy = -r; dy <= r; dy++) {
      for (var dx = -r; dx <= r; dx++) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
        final j = ny * w + nx;
        if (!on(j) || !take(j)) continue;
        for (var k = 0; k < 3; k++) {
          acc[k] += px[j * 4 + k];
        }
        n++;
      }
    }
    return n < 6 ? null : [for (final a in acc) a / n];
  }

  final samples = <(int, int, List<double>)>[];
  var nth = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (!inM(i) || !on(i) || depth[i] != 1) continue;
      if (nth++ % 3 != 0) continue;
      final outside = avg(x, y, 5, (j) {
        if (mask[j] == 1) return false;
        return (px[j * 4] + px[j * 4 + 1] + px[j * 4 + 2]) / 3 >= 120; // 윤곽선 제외
      });
      final inside = avg(x, y, 14, (j) => mask[j] == 1 && depth[j] >= 8 && depth[j] <= 14);
      if (outside == null || inside == null) continue;
      samples.add((x, y, [for (var k = 0; k < 3; k++) outside[k] - inside[k]]));
    }
  }
  if (Platform.environment['MANNEQUIN_DEBUG'] != null && samples.isNotEmpty) {
    final mean = [
      for (var k = 0; k < 3; k++)
        samples.map((s) => s.$3[k]).reduce((a, b) => a + b) / samples.length,
    ];
    // ignore: avoid_print
    print('harmonize 표본 ${samples.length}개, 평균 차이 $mean');
  }
  if (samples.isEmpty) return;
  // ③ 퍼뜨리기
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (!inM(i)) continue;
      final acc = [0.0, 0.0, 0.0];
      var ws = 0.0;
      for (final (sx, sy, o) in samples) {
        final d2 = ((x - sx) * (x - sx) + (y - sy) * (y - sy)).toDouble() + 1;
        final wgt = 1 / (d2 * math.sqrt(d2));
        ws += wgt;
        for (var k = 0; k < 3; k++) {
          acc[k] += o[k] * wgt;
        }
      }
      final ramp = (depth[i] / 6).clamp(0.0, 1.0);
      for (var k = 0; k < 3; k++) {
        px[i * 4 + k] = (px[i * 4 + k] + acc[k] / ws * ramp).round().clamp(0, 255);
      }
    }
  }
}
