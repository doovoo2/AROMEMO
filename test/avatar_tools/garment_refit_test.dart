import 'dart:math' as math;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../avatar_check/avatar_checks.dart';
import '../avatar_check/mannequin_spec.dart';

/// 예전 의상을 민머리 마네킹(속옷 없음)에 맞추는 도구.
///
/// 실행: `GARMENT_SRC=<예전 garments 폴더> GARMENT_OUT=<결과 폴더> [GARMENT_IDS=a,b]
/// flutter test test/avatar_tools/garment_refit_test.dart`
/// 결과: `<GARMENT_OUT>/garments/<id>_<front|back>.png`, 미리보기 `<GARMENT_OUT>/preview/`.
///
/// ① 넓히기: 옷 가장자리와 배경 사이에 낀 맨살 띠(가로·세로 [_maxRun]px 이하)를 덮도록, 그 줄의
///    옷 가장자리 구간(윤곽선 포함)을 늘려 맨살 띠까지 덮습니다. 윤곽선은 새 가장자리에 그대로 남습니다.
/// ② 속옷 받치기: 베이스에 속옷이 없으므로, 옷이 덮는 범위(줄마다 옷의 왼끝~오른끝) 안에 예전
///    마네킹의 흰 속옷을 옷 아래에 깔아 둡니다. 앞이 트인 옷은 예전과 똑같이 보이고, 다 덮는 옷은
///    아무 변화가 없습니다.
final _env = Platform.environment;
final _src = _env['GARMENT_SRC'];
final _out = _env['GARMENT_OUT'];

/// 맨살 띠로 보고 메우는 최대 폭(px). 이보다 넓으면 원래 드러나도록 디자인된 맨살로 봅니다.
const _maxRun = 16;

Future<Rgba> _read(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  final img = (await codec.getNextFrame()).image;
  final data = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  return Rgba(img.width, img.height, data!.buffer.asUint8List());
}

Future<ui.Image> _image(Rgba img) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(premultiplied(img.bytes));
  final desc = ui.ImageDescriptor.raw(
    buffer,
    width: img.width,
    height: img.height,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  return (await (await desc.instantiateCodec()).getNextFrame()).image;
}

Future<void> _png(String path, ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
}

Future<ui.Image> _stack(List<Rgba> layers) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(const Rect.fromLTWH(0, 0, 512, 1024), Paint()..color = const Color(0xFFFFFFFF));
  for (final l in layers) {
    c.drawImage(await _image(l), Offset.zero, Paint());
  }
  return rec.endRecording().toImage(512, 1024);
}

bool _on(Uint8List px, int i) => px[i * 4 + 3] > 128;

/// 한 줄(또는 한 열)을 늘리기. [idx]는 위치 t → 픽셀 번호, [n]은 줄 길이.
/// [from]~[to] 구간을 [from]~[to2]로 늘립니다(선형, 미리 곱한 값으로 섞기).
void _stretch(Uint8List px, Uint8List src, int Function(int t) idx, int from, int to, int to2) {
  // from < to < to2 이거나 from > to > to2 (방향 무관)
  final len = (to - from).abs(), len2 = (to2 - from).abs();
  final dir = to2 > from ? 1 : -1;
  for (var k = 0; k <= len2; k++) {
    final s = k * len / len2;
    final s0 = s.floor(), f = s - s0;
    final a = idx(from + dir * s0), b = idx(from + dir * (s0 + 1 > len ? len : s0 + 1));
    final wa = src[a * 4 + 3] * (1 - f), wb = src[b * 4 + 3] * f;
    final o = idx(from + dir * k);
    final alpha = wa + wb;
    if (alpha < 0.5) {
      px.fillRange(o * 4, o * 4 + 4, 0);
      continue;
    }
    for (var c = 0; c < 3; c++) {
      px[o * 4 + c] = ((src[a * 4 + c] * wa + src[b * 4 + c] * wb) / alpha).round();
    }
    px[o * 4 + 3] = alpha.round().clamp(0, 255);
  }
}

/// 늘릴 옷 구간 길이: 가장자리 [edge]에서 [dir] 방향(옷 안쪽)으로 이어진 옷 픽셀 수(최대 [want]).
/// 구간에 투명한 곳이 끼면 늘렸을 때 옷에 구멍이 생기므로, 이어진 만큼만 씁니다.
/// 늘릴 구간은 띠 폭의 1.5배(12~24px)로 잡아, 많이 늘어나 보이지 않게 합니다.
int _want(int run) => (run * 1.5).round().clamp(12, 24);
int _solid(
  Uint8List src,
  int Function(int t) idx,
  int edge,
  int dir, {
  int limit = 0,
  int want = 12,
}) {
  var n = 0;
  for (var t = edge; n < want; t += dir) {
    if (dir < 0 ? t < limit : t > limit) break;
    if (!_on(src, idx(t))) break;
    n++;
  }
  return n;
}

/// ① 넓히기. 고친 맨살 픽셀 수를 돌려줍니다.
int _widen(Uint8List px, Rgba body, Mannequin m) {
  // 발목 − 30 아래(신발)는 늘이지 않습니다(굽·리본·샌들 끈이 번짐). 신발 옆으로 나온 발은 _hideMask로 가립니다. 끈 사이 틈 메우기와 세로 늘리기는 하지 않습니다(샌들·리본 끈 사이 맨살은 디자인).
  final footTop = m.ankle - 30;
  // 겨드랑이 + 8 위(어깨)는 4px 이하 틈만 메웁니다. 민소매 옷의 드러난 어깨는 디자인이라, 늘리면 없던 소매 조각이 생깁니다.
  final capBottom = m.armpit + 8;
  const w = 512, h = 1024;
  var fixed = 0;
  bool skin(int i) => body.bytes[i * 4 + 3] > 128 && !_on(px, i);
  final before = Uint8List.fromList(px);
  // 그 줄과 위아래 3줄에서 [c]가 든 몸 구간을 원래 옷이 절반 이상 덮는지(소매·바지·몸판처럼 감싸는 옷).
  // 다리를 감은 리본·끈처럼 군데군데 덮는 옷은 늘이면 번지므로 건드리지 않습니다.
  bool steady(int y, int c) {
    for (var k = -3; k <= 3; k++) {
      final yy = y + k;
      if (yy < 0 || yy >= h || body.bytes[(yy * w + c) * 4 + 3] <= 128) continue;
      var l2 = c, r2 = c, n2 = 0;
      while (l2 > 0 && body.bytes[(yy * w + l2 - 1) * 4 + 3] > 128) {
        l2--;
      }
      while (r2 < w - 1 && body.bytes[(yy * w + r2 + 1) * 4 + 3] > 128) {
        r2++;
      }
      for (var xx = l2; xx <= r2; xx++) {
        if (_on(before, yy * w + xx)) n2++;
      }
      if (n2 < (r2 - l2 + 1) * 0.5) return false;
    }
    return true;
  }

  // 가로: 줄마다 몸이 이어진 구간(팔·몸통·다리) 안에서, 구간 끝(배경 쪽)에 남은 맨살 띠가
  // 구간 폭의 45% 이하·32px 이하이면 옷이 그 팔다리를 덮어야 하는데 좁게 그려진 것으로 봅니다.
  // (끈 옆 어깨처럼 원래 드러나는 맨살은 옷이 구간의 작은 부분만 덮으므로 건드리지 않습니다.)
  for (var y = 0; y < h; y++) {
    final src = Uint8List.fromList(px);
    var x = 0;
    while (x < w) {
      if (body.bytes[(y * w + x) * 4 + 3] <= 128) {
        x++;
        continue;
      }
      final a = x;
      while (x < w && body.bytes[(y * w + x) * 4 + 3] > 128) {
        x++;
      }
      final b = x - 1, span = b - a + 1;
      if (!steady(y, (a + b) ~/ 2)) continue;
      // 왼쪽 끝 띠: a부터 첫 옷 픽셀 전까지
      var l = a;
      while (l <= b && !_on(src, y * w + l)) {
        l++;
      }
      if (l > a && l <= b) {
        final run = l - a;
        if (y < footTop &&
            run <= (y <= capBottom ? 4 : 32) &&
            run <= span * (span <= 60 ? 0.7 : 0.45)) {
          final k = _solid(src, (t) => y * w + t, l, 1, limit: w - 1, want: _want(run));
          if (k >= 4) {
            _stretch(
              px,
              src,
              (t) => y * w + t,
              l + k - 1,
              (l - 2).clamp(0, w - 1),
              (a - 2).clamp(0, w - 1),
            );
            fixed += run;
          }
        }
      }
      // 안쪽 틈: 양쪽이 옷인 10px 이하 맨살 틈은 양쪽 옷을 반씩 늘려 가운데서 만나게(발 쪽은 끈 사이라 제외).
      if (l <= b && y < footTop) {
        var t = l;
        while (t <= b) {
          if (_on(src, y * w + t) || body.bytes[(y * w + t) * 4 + 3] <= 128) {
            t++;
            continue;
          }
          final gs = t;
          while (t <= b && !_on(src, y * w + t)) {
            t++;
          }
          final ge = t - 1, gap = ge - gs + 1;
          if (t > b || gap > 10) continue;
          final mid = gs + gap ~/ 2;
          final kl = _solid(src, (u) => y * w + u, gs - 1, -1, want: 12);
          final kr = _solid(src, (u) => y * w + u, ge + 1, 1, limit: w - 1, want: 12);
          if (kl < 8 || kr < 8) continue; // 레이스처럼 실이 가는 곳의 틈은 디자인
          _stretch(px, src, (u) => y * w + u, gs - kl, gs - 1, mid);
          _stretch(px, src, (u) => y * w + u, ge + kr, ge + 1, mid + 1);
          fixed += gap;
        }
      }
      // 오른쪽 끝 띠
      var r = b;
      while (r >= a && !_on(src, y * w + r)) {
        r--;
      }
      if (r < b && r >= a && r > l) {
        final run = b - r;
        if (y < footTop &&
            run <= (y <= capBottom ? 4 : 32) &&
            run <= span * (span <= 60 ? 0.7 : 0.45)) {
          final k = _solid(src, (t) => y * w + t, r, -1, want: _want(run));
          if (k >= 4) {
            _stretch(
              px,
              src,
              (t) => y * w + t,
              r - k + 1,
              (r + 2).clamp(0, w - 1),
              (b + 2).clamp(0, w - 1),
            );
            fixed += run;
          }
        }
      }
    }
  }
  _smoothChanged(px, before);
  // 세로(옷 아래로 나온 맨살 끝: 발가락 등)
  if (Platform.environment['GARMENT_NO_VERTICAL'] != null) return fixed;
  for (var x = 0; x < w; x++) {
    final src = Uint8List.fromList(px);
    var y = 0;
    while (y < h) {
      if (!skin(y * w + x)) {
        y++;
        continue;
      }
      final s = y;
      while (y < h && skin(y * w + x)) {
        y++;
      }
      final e = y - 1, run = e - s + 1;
      if (run > _maxRun || s == 0 || e == h - 1 || e >= footTop) continue;
      final topG = _on(src, (s - 1) * w + x);
      final bottomBg = body.bytes[((e + 1) * w + x) * 4 + 3] <= 128;
      if (!topG || !bottomBg) continue;
      final k = _solid(src, (t) => t * w + x, s - 1, -1, want: _want(run));
      if (k < 4) continue;
      final from = s - k, to = s + 1, to2 = (e + 2).clamp(0, h - 1);
      if (from < 0) continue;
      _stretch(px, src, (t) => t * w + x, from, to, to2);
      fixed += run;
    }
  }
  return fixed;
}

/// 늘린 픽셀만 세로로 ±2줄 평균(미리 곱한 값)해 줄마다 들쭉날쭉한 가장자리를 고릅니다.
void _smoothChanged(Uint8List px, Uint8List before) {
  const w = 512, h = 1024;
  final src = Uint8List.fromList(px);
  for (var y = 2; y < h - 2; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      var changed = false;
      for (var c = 0; c < 4 && !changed; c++) {
        if (src[i + c] != before[i + c]) changed = true;
      }
      if (!changed) continue;
      final acc = [0.0, 0.0, 0.0];
      var a = 0.0;
      for (var dy = -2; dy <= 2; dy++) {
        final j = i + dy * w * 4;
        final al = src[j + 3].toDouble();
        a += al;
        for (var c = 0; c < 3; c++) {
          acc[c] += src[j + c] * al;
        }
      }
      if (a < 1) {
        px.fillRange(i, i + 4, 0);
        continue;
      }
      for (var c = 0; c < 3; c++) {
        px[i + c] = (acc[c] / a).round();
      }
      px[i + 3] = math.max(src[i + 3], (a / 5).round());
    }
  }
}

/// 가림 마스크: 신발 밖으로 나온 베이스 발을 앱이 베이스를 그릴 때 가리도록 표시합니다.
/// 신발 그림을 늘이면 굽·리본·끈이 번지므로 신발은 그대로 두고 발을 신발 윤곽에 맞춥니다.
/// ① 가로: 발 높이(발목 + 35 아래) 줄마다 몸 구간 끝의 16px 이하 맨살 띠(흐린 윤곽선 포함).
///    신발 윗부분 높이는 건드리지 않습니다(굽 높은 구두 뒷모습에서 발목 양옆이 잘려 보임).
/// ② 세로: 열마다 신발(발목 아래 옷)의 가장 아래 픽셀보다 아래에 있는 맨살(굽 옆·밑창 밑으로 나온 발바닥, 앞코 밑 발가락).
///    바지 밑단처럼 발목 위에서 끝나는 옷은 기준으로 삼지 않습니다(밑단과 신발 사이 발목은 디자인).
/// ③ 신발이 없는 열: 발 높이에서 10px 안에 신발이 있으면 그 열의 발(신발 옆으로 나온 발가락 끝).
/// ④ 발목 − 60 ~ 발 높이: 옷이 그 줄의 다리 폭을 70% 이상 덮으면(양말·부츠·바지 밑단) 옆의 16px 이하 맨살 띠.
///    양말·부츠가 다리보다 좁게 그려져 맨다리가 비치는 자리입니다. 구두 입구처럼 일부만 덮는 줄은 두어
///    발목이 자연스럽게 이어지게 합니다.
/// 샌들 끈 사이 맨살(위아래·양쪽이 신발)은 가리지 않습니다.
Rgba _hideMask(Uint8List g, Rgba body, Mannequin m) {
  const w = 512, h = 1024;
  final out = Uint8List(w * h * 4);
  bool solid(int x, int y) => body.bytes[(y * w + x) * 4 + 3] > 128;
  bool any(int x, int y) => body.bytes[(y * w + x) * 4 + 3] > 0;
  bool shoe(int x, int y) => _on(g, y * w + x);
  void hide(int x, int y) {
    if (!shoe(x, y)) out.fillRange((y * w + x) * 4, (y * w + x) * 4 + 4, 255);
  }

  final foot = m.ankle + 35;
  // ①
  for (var y = foot; y < h; y++) {
    var x = 0;
    while (x < w) {
      if (!solid(x, y)) {
        x++;
        continue;
      }
      final a = x;
      while (x < w && solid(x, y)) {
        x++;
      }
      final b = x - 1;
      var l = a;
      while (l <= b && !shoe(l, y)) {
        l++;
      }
      if (l > b) continue; // 이 줄엔 신발이 없음(맨발 디자인이거나 발목 위)
      var r = b;
      while (r >= a && !shoe(r, y)) {
        r--;
      }
      if (l > a && l - a <= 16) {
        for (var k = l - 1; k >= 0 && any(k, y) && !shoe(k, y); k--) {
          hide(k, y);
        }
      }
      if (r < b && b - r <= 16) {
        for (var k = r + 1; k < w && any(k, y) && !shoe(k, y); k++) {
          hide(k, y);
        }
      }
    }
  }
  // ④
  for (var y = m.ankle - 60; y < foot; y++) {
    var x = 0;
    while (x < w) {
      if (!solid(x, y)) {
        x++;
        continue;
      }
      final a = x;
      var n = 0;
      while (x < w && solid(x, y)) {
        if (shoe(x, y)) n++;
        x++;
      }
      final b = x - 1;
      if (n < (b - a + 1) * 0.7) continue;
      // 위아래 3줄도 같은 자리를 70% 이상 덮어야 양말·부츠로 봅니다(발목을 감은 리본·끈은 제외).
      final c = (a + b) ~/ 2;
      var steady = true;
      for (var k = -3; k <= 3 && steady; k++) {
        final yy = y + k;
        var l2 = c, r2 = c, n2 = 0;
        while (l2 > 0 && solid(l2 - 1, yy)) {
          l2--;
        }
        while (r2 < w - 1 && solid(r2 + 1, yy)) {
          r2++;
        }
        for (var xx = l2; xx <= r2; xx++) {
          if (shoe(xx, yy)) n2++;
        }
        steady = solid(c, yy) && n2 >= (r2 - l2 + 1) * 0.7;
      }
      if (!steady) continue;
      var l = a;
      while (l <= b && !shoe(l, y)) {
        l++;
      }
      var r = b;
      while (r >= a && !shoe(r, y)) {
        r--;
      }
      if (l > a && l - a <= 16) {
        for (var k = l - 1; k >= 0 && any(k, y) && !shoe(k, y); k--) {
          hide(k, y);
        }
      }
      if (r < b && b - r <= 16) {
        for (var k = r + 1; k < w && any(k, y) && !shoe(k, y); k++) {
          hide(k, y);
        }
      }
    }
  }
  // ②·③
  final lowest = List<int>.filled(w, -1);
  for (var x = 0; x < w; x++) {
    for (var y = h - 1; y >= m.ankle; y--) {
      if (shoe(x, y)) {
        lowest[x] = y;
        break;
      }
    }
  }
  for (var x = 0; x < w; x++) {
    var from = lowest[x] + 1;
    if (lowest[x] < 0) {
      var near = false;
      for (var d = 1; d <= 10 && !near; d++) {
        near = (x - d >= 0 && lowest[x - d] >= m.ankle) || (x + d < w && lowest[x + d] >= m.ankle);
      }
      if (!near) continue;
      from = foot;
    }
    for (var y = from; y < h; y++) {
      if (any(x, y)) hide(x, y);
    }
  }
  return Rgba(w, h, out);
}

/// 예전 마네킹의 흰 속옷 레이어(윤곽선 포함): 반드시 가려야 할 자리를 5px 넓힌 범위의 원본 픽셀,
/// 단 몸 윤곽에서 6px 안쪽만.
Rgba _underwear(Rgba source, Mannequin m) {
  const w = 512, h = 1024;
  var mask = Uint8List(w * h);
  for (final i in modestyPixels(source, m)) {
    mask[i] = 1;
  }
  for (var step = 0; step < 5; step++) {
    final next = Uint8List.fromList(mask);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        if (mask[i] == 0 &&
            (mask[i - 1] == 1 || mask[i + 1] == 1 || mask[i - w] == 1 || mask[i + w] == 1)) {
          next[i] = 1;
        }
      }
    }
    mask = next;
  }
  // 몸 윤곽에서 6px 안쪽만: 옆구리처럼 몸 가장자리에 걸친 속옷은 옷 옆으로 삐져나와 보이므로 뺍니다.
  var inner = Uint8List(w * h);
  for (var i = 0; i < w * h; i++) {
    if (source.bytes[i * 4 + 3] > 128) inner[i] = 1;
  }
  for (var step = 0; step < 6; step++) {
    final next = Uint8List.fromList(inner);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        if (inner[i] == 1 &&
            (inner[i - 1] == 0 || inner[i + 1] == 0 || inner[i - w] == 0 || inner[i + w] == 0)) {
          next[i] = 0;
        }
      }
    }
    inner = next;
  }
  final px = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    if (mask[i] == 1 && inner[i] == 1) px.setRange(i * 4, i * 4 + 4, source.bytes, i * 4);
  }
  return Rgba(w, h, px);
}

/// 발목 날개 지우기: 예전 그림을 오려낼 때 신발 위·발목 양옆에 남은 단색 채움(회색·갈색 날개)을 지웁니다.
/// 치마 끝단 아래, 다리가 맨살로 드러난 줄(옷이 그 다리 폭의 35% 미만을 덮는 줄)에서만,
/// 다리(정강이 구역) 윤곽 바로 바깥에 붙어 있는 옷 픽셀을 바깥으로 이어진 만큼(최대 16px) 지웁니다.
/// 윤곽 위 2px에 걸친 부분도 함께 지웁니다. 끈·양말·부츠·바지처럼 다리를 덮는 줄은 건드리지 않습니다.
/// 지운 픽셀 수를 돌려줍니다.
int _dropAnkleWings(Uint8List px, Uint8List zones, Mannequin m) {
  const w = 512;
  var dropped = 0;
  void clear(int i) {
    if (!_on(px, i)) return;
    px.fillRange(i * 4, i * 4 + 4, 0);
    dropped++;
  }

  // 다리마다(왼쪽·오른쪽) 끝단 아래 첫 맨살 줄을 찾습니다.
  final legs = <(int, int)>[]; // 무릎 높이의 정강이 구간
  {
    final y = m.knee + 20;
    var x = 0;
    while (x < w) {
      if (zones[y * w + x] != Zone.shin.code) {
        x++;
        continue;
      }
      final a = x;
      while (x < w && zones[y * w + x] == Zone.shin.code) {
        x++;
      }
      if (x - a >= 8) legs.add((a, x - 1));
    }
  }
  for (final (la, lb) in legs) {
    final mid = (la + lb) ~/ 2;
    var bare = false;
    for (var y = m.knee - 60; y <= m.ankle + 12; y++) {
      // 이 줄에서 mid를 지나는 정강이 구간
      if (zones[y * w + mid] != Zone.shin.code) continue;
      var a = mid, b = mid;
      while (a > 0 && zones[y * w + a - 1] == Zone.shin.code) {
        a--;
      }
      while (b < w - 1 && zones[y * w + b + 1] == Zone.shin.code) {
        b++;
      }
      var covered = 0;
      for (var x = a; x <= b; x++) {
        if (_on(px, y * w + x)) covered++;
      }
      final ratio = covered / (b - a + 1);
      if (!bare) {
        // 끝단을 지나 6줄 이상 맨살이 이어져야 시작합니다.
        if (ratio < 0.05) {
          var ok = true;
          for (var k = 1; k <= 6 && ok; k++) {
            final yy = y + k;
            var c = 0, n = 0;
            for (var x = a; x <= b; x++) {
              if (zones[yy * w + x] != Zone.shin.code) continue;
              n++;
              if (_on(px, yy * w + x)) c++;
            }
            ok = n > 0 && c / n < 0.05;
          }
          bare = ok;
        }
        continue;
      }
      if (ratio >= 0.35) continue;
      // 왼쪽 바깥
      if (a > 0 && _on(px, y * w + a - 1)) {
        for (var x = a - 1, n = 0; x >= 0 && n < 16 && _on(px, y * w + x); x--, n++) {
          if (zones[y * w + x] == Zone.shin.code) break; // 다른 다리
          clear(y * w + x);
        }
        for (var x = a; x <= a + 2 && x <= b; x++) {
          clear(y * w + x);
        }
      }
      // 오른쪽 바깥
      if (b < w - 1 && _on(px, y * w + b + 1)) {
        for (var x = b + 1, n = 0; x < w && n < 16 && _on(px, y * w + x); x++, n++) {
          if (zones[y * w + x] == Zone.shin.code) break;
          clear(y * w + x);
        }
        for (var x = b; x >= b - 2 && x >= a; x--) {
          clear(y * w + x);
        }
      }
    }
  }
  return dropped;
}

/// 몸 밖(배경 위)에 남은 평평한 흰 덩어리(예전 그림의 배경 찌꺼기, 예: 다리 사이 흰 띠)를 지웁니다.
// 거의 흰(≥240) 픽셀끼리 이은 덩어리 가운데, 200px 이상이고 40% 이상이 "5×5가 모두 순백(≥248)"인
/// 평평한 것이면서 절반 이상이 몸 밖에 있는 것만 지웁니다(다리 사이 흰 띠는 허벅지 위까지 이어져 있음). 레이스·튤처럼 결이 있는 흰 천과 신발(발목 − 20 아래)은 건드리지 않습니다.
/// 몸 위의 흰 덩어리는 지우면 맨살이 드러나므로 두고, 검사기에 맡깁니다. 지운 픽셀 수를 돌려줍니다.
int _dropFlatWhite(Uint8List px, Rgba body, Mannequin m) {
  const w = 512, h = 1024;
  bool white(int i) =>
      px[i * 4 + 3] > 0 && px[i * 4] >= 240 && px[i * 4 + 1] >= 240 && px[i * 4 + 2] >= 240;
  bool pure(int i) =>
      px[i * 4 + 3] == 255 && px[i * 4] >= 248 && px[i * 4 + 1] >= 248 && px[i * 4 + 2] >= 248;
  bool cand(int i) => i ~/ w < m.ankle - 20 && white(i);
  bool outside(int i) => body.bytes[i * 4 + 3] <= 128;
  bool flat(int i) {
    final x = i % w, y = i ~/ w;
    if (x < 2 || y < 2 || x >= w - 2 || y >= h - 2) return false;
    for (var dy = -2; dy <= 2; dy++) {
      for (var dx = -2; dx <= 2; dx++) {
        final j = i + dy * w + dx;
        if (!pure(j)) return false;
      }
    }
    return true;
  }

  final seen = Uint8List(w * h);
  final drop = <int>[];
  for (var s = 0; s < w * h; s++) {
    if (seen[s] == 1 || !cand(s)) continue;
    final comp = [s];
    seen[s] = 1;
    for (var k = 0; k < comp.length; k++) {
      final x = comp[k] % w, y = comp[k] ~/ w;
      for (final (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]) {
        if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
        final j = ny * w + nx;
        if (seen[j] == 1 || !cand(j)) continue;
        seen[j] = 1;
        comp.add(j);
      }
    }
    if (comp.length < 200) continue;
    final flats = comp.where(flat).length;
    final out = comp.where(outside).length;
    if (flats >= comp.length * 0.4 && out >= comp.length * 0.5) drop.addAll(comp);
  }
  for (final i in drop) {
    px.fillRange(i * 4, i * 4 + 4, 0);
  }
  return drop.length;
}

/// ② 옷이 덮는 범위(줄마다 왼끝~오른끝) 안에서 속옷을 옷 아래에 깝니다. 바뀐 픽셀 수를 돌려줍니다.
int _underlay(Uint8List px, Rgba under) {
  const w = 512, h = 1024;
  var n = 0;
  for (var y = 0; y < h; y++) {
    int? a, b;
    for (var x = 0; x < w; x++) {
      if (_on(px, y * w + x)) {
        a ??= x;
        b = x;
      }
    }
    if (a == null) continue;
    for (var x = a; x <= b!; x++) {
      final i = y * w + x;
      final ua = under.bytes[i * 4 + 3] / 255;
      final ga = px[i * 4 + 3] / 255;
      if (ua == 0 || ga >= 1) continue;
      final oa = ga + ua * (1 - ga);
      for (var c = 0; c < 3; c++) {
        px[i * 4 + c] = ((px[i * 4 + c] * ga + under.bytes[i * 4 + c] * ua * (1 - ga)) / oa)
            .round();
      }
      px[i * 4 + 3] = (oa * 255).round();
      n++;
    }
  }
  return n;
}

// ── 색 바꾸기 레이어 ──────────────────────────────────────────────────────────
// 예전 wc/ 레이어(384×768 통짜 아바타용)는 새 512×1024 의상과 맞지 않아, 고친 의상 그림에서 직접 뽑습니다.
// 레이어 = 영역 마스크(알파) + 의상 밝기(회색). 앱은 이 영역의 픽셀을 명암은 그대로 두고 색상만 바꿉니다.

/// sRGB → CIE Lab.
List<double> _lab(int r, int g, int b) {
  double lin(int c) {
    final v = c / 255;
    return v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  final rl = lin(r), gl = lin(g), bl = lin(b);
  final x = (0.4124 * rl + 0.3576 * gl + 0.1805 * bl) / 0.95047;
  final y = 0.2126 * rl + 0.7152 * gl + 0.0722 * bl;
  final z = (0.0193 * rl + 0.1192 * gl + 0.9505 * bl) / 1.08883;
  double f(double t) => t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
  return [116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z))];
}

double _de(List<double> a, List<double> b) =>
    math.sqrt(math.pow(a[0] - b[0], 2) + math.pow(a[1] - b[1], 2) + math.pow(a[2] - b[2], 2));

List<double> _mean(Iterable<List<double>> xs) {
  final s = [0.0, 0.0, 0.0];
  var n = 0;
  for (final x in xs) {
    for (var k = 0; k < 3; k++) {
      s[k] += x[k];
    }
    n++;
  }
  return n == 0 ? s : [for (final v in s) v / n];
}

/// 여러 색이 섞인 무늬인지: 색이 있는 픽셀(채도 > 15)이 영역의 20% 이상이고, 그중 주된 색상각에서 40° 넘게
/// 떨어진 픽셀이 15%를 넘으면 여러 색 디자인(체크·배색 등)으로 봅니다. 회색 옷에 갈색 벨트·구두만 있는
/// 경우는 색 있는 픽셀이 적어서 해당하지 않습니다.
bool _multiColor(List<List<double>> labs) {
  final chroma = [
    for (final l in labs)
      if (math.sqrt(l[1] * l[1] + l[2] * l[2]) > 15) math.atan2(l[2], l[1]),
  ];
  if (labs.isEmpty || chroma.length < labs.length * 0.2 || chroma.length < 200) return false;
  var sx = 0.0, sy = 0.0;
  for (final a in chroma) {
    sx += math.cos(a);
    sy += math.sin(a);
  }
  final main = math.atan2(sy, sx);
  var far = 0;
  for (final a in chroma) {
    var d = (a - main).abs();
    if (d > math.pi) d = 2 * math.pi - d;
    if (d > 40 * math.pi / 180) far++;
  }
  return far > chroma.length * 0.15;
}

/// 몸 밖(배경) 픽셀에 가장 가까운 몸 구역을 줍니다(60px까지). 엉덩이 옆으로 늘어진 소매가 팔 구역,
/// 퍼진 치마 자락이 다리 구역으로 잡히게.
Uint8List _spreadZones(Uint8List zones) {
  const w = 512, h = 1024;
  final out = Uint8List.fromList(zones);
  var frontier = [
    for (var i = 0; i < w * h; i++)
      if (zones[i] != 0) i,
  ];
  for (var step = 0; step < 60 && frontier.isNotEmpty; step++) {
    final next = <int>[];
    for (final i in frontier) {
      final x = i % w, y = i ~/ w;
      for (final (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]) {
        if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
        final j = ny * w + nx;
        if (out[j] != 0) continue;
        out[j] = out[i];
        next.add(j);
      }
    }
    frontier = next;
  }
  return out;
}

void _keepMain(Set<int> region) {
  const w = 512, h = 1024;
  final seen = <int>{};
  final comps = <List<int>>[];
  for (final s in region) {
    if (seen.contains(s)) continue;
    final comp = [s];
    seen.add(s);
    for (var k = 0; k < comp.length; k++) {
      final x = comp[k] % w, y = comp[k] ~/ w;
      for (final (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]) {
        if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
        final j = ny * w + nx;
        if (!region.contains(j) || seen.contains(j)) continue;
        seen.add(j);
        comp.add(j);
      }
    }
    comps.add(comp);
  }
  if (comps.isEmpty) return;
  comps.sort((a, b) => b.length - a.length);
  final main = comps.first;
  final mainBottom = main.map((i) => i ~/ w).reduce(math.max);
  for (final c in comps.skip(1)) {
    final top = c.map((i) => i ~/ w).reduce(math.min);
    // 작은 조각, 또는 큰 덩어리 아래 끝보다 완전히 아래에 떨어진 조각(치마 아래 양말 등)
    if (c.length < main.length * 0.3 || top > mainBottom) region.removeAll(c);
  }
}

class _TintPlan {
  _TintPlan(this.split, this.onePiece, this.top, this.bottom, this.fixedTop, this.fixedBottom);
  final int split;
  final bool onePiece;
  final Set<int> top, bottom;
  final bool fixedTop, fixedBottom;
}

const _armZones = {Zone.upperArm, Zone.forearm, Zone.hand};

/// 8-이웃 연결 덩어리 번호(0 = 없음)와 덩어리별 크기.
(Int32List, List<int>) _components(Uint8List rgba) {
  const w = 512, h = 1024;
  final lab = Int32List(w * h);
  final sizes = <int>[0];
  final stack = <int>[];
  for (var s = 0; s < w * h; s++) {
    if (lab[s] != 0 || rgba[s * 4 + 3] == 0) continue;
    final n = sizes.length;
    var count = 0;
    lab[s] = n;
    stack.add(s);
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      count++;
      final x = i % w, y = i ~/ w;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx, yy = y + dy;
          if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
          final j = yy * w + xx;
          if (lab[j] == 0 && rgba[j * 4 + 3] != 0) {
            lab[j] = n;
            stack.add(j);
          }
        }
      }
    }
    sizes.add(count);
  }
  return (lab, sizes);
}

/// 다듬다가 큰 옷 덩어리에서 떨어져 나온 작은 조각(40px 미만)을 지웁니다(발목 날개·손 구역 되돌리기의
/// 남은 자투리 등). 원래 그림에서도 따로 떨어진 작은 조각(진주·단추·레이스 무늬)과, 큰 덩어리에서 3px 안에 있는
/// 조각(잘린 끈·리본 끝), 절반 이상이 몸 위에 있는 조각(발목 끈 등 맨살을 가리는 것)도 둡니다.
/// 지우는 것은 몸 밖 배경에 떠 있는 점뿐입니다.
int _dropFragments(Uint8List px, Uint8List original, Uint8List body) {
  const minPart = 40;
  final (lab, sizes) = _components(px);
  final (srcLab, srcSizes) = _components(original);
  final drop = List<bool>.filled(sizes.length, false);
  for (var n = 1; n < sizes.length; n++) {
    drop[n] = sizes[n] < minPart;
  }
  // 원래 그림에서 작은 덩어리였던 픽셀이 하나라도 있으면 디자인 조각으로 보고 둡니다.
  for (var i = 0; i < lab.length; i++) {
    final n = lab[i];
    if (n != 0 && drop[n] && srcLab[i] != 0 && srcSizes[srcLab[i]] < minPart) drop[n] = false;
  }
  final onBody = List<int>.filled(sizes.length, 0);
  for (var i = 0; i < lab.length; i++) {
    if (lab[i] != 0 && body[i * 4 + 3] > 128) onBody[lab[i]]++;
  }
  for (var n = 1; n < sizes.length; n++) {
    if (drop[n] && onBody[n] * 2 >= sizes[n]) drop[n] = false;
  }
  const w = 512, h = 1024, near = 3;
  for (var i = 0; i < lab.length; i++) {
    final n = lab[i];
    if (n == 0 || !drop[n]) continue;
    final x = i % w, y = i ~/ w;
    for (var dy = -near; dy <= near && drop[n]; dy++) {
      for (var dx = -near; dx <= near; dx++) {
        final xx = x + dx, yy = y + dy;
        if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
        final m = lab[yy * w + xx];
        if (m != 0 && m != n && sizes[m] >= minPart) {
          drop[n] = false;
          break;
        }
      }
    }
  }
  var removed = 0;
  for (var i = 0; i < lab.length; i++) {
    if (lab[i] != 0 && drop[lab[i]]) {
      px.fillRange(i * 4, i * 4 + 4, 0);
      removed++;
    }
  }
  return removed;
}

/// 상의·하의 영역 나누기. [forceOnePiece]가 있으면 앞모습의 판정을 뒷모습에도 씁니다.
_TintPlan _tintPlan(
  Rgba g,
  Rgba original,
  Rgba under,
  Uint8List zones,
  Mannequin m, {
  bool? forceOnePiece,
  int? forceSplit,
  int? maxRow,
}) {
  const w = 512, h = 1024;
  zones = _spreadZones(zones);
  final labs = <int, List<double>>{};
  final skip = <int>{}; // 받친 속옷
  for (var i = 0; i < w * h; i++) {
    if (g.bytes[i * 4 + 3] <= 128) continue;
    if (original.bytes[i * 4 + 3] <= 128 && under.bytes[i * 4 + 3] > 0) {
      skip.add(i);
      continue;
    }
    labs[i] = _lab(g.bytes[i * 4], g.bytes[i * 4 + 1], g.bytes[i * 4 + 2]);
  }
  bool body(int i) {
    final z = zones[i];
    return z != 0 && !_armZones.any((a) => a.code == z);
  }

  // 나눌 줄: 겨드랑이~사타구니+40 사이에서 위(겨드랑이−40부터)·아래(120줄) 평균 색(팔 제외) 차이가 가장 큰 줄.
  final rs = List.generate(h + 1, (_) => [0.0, 0.0, 0.0, 0.0]); // 줄까지 누적 L,a,b,개수
  final rowSum = List.generate(h, (_) => [0.0, 0.0, 0.0, 0.0]);
  for (final e in labs.entries) {
    if (!body(e.key)) continue;
    final r = rowSum[e.key ~/ w];
    for (var k = 0; k < 3; k++) {
      r[k] += e.value[k];
    }
    r[3] += 1;
  }
  for (var y = 0; y < h; y++) {
    for (var k = 0; k < 4; k++) {
      rs[y + 1][k] = rs[y][k] + rowSum[y][k];
    }
  }
  List<double> range(int a, int b) => [for (var k = 0; k < 4; k++) rs[b][k] - rs[a][k]];
  var best = 0.0, split = m.waist;
  for (var y = m.armpit; y <= m.crotch + 40; y += 2) {
    final above = range(m.armpit - 40, y), below = range(y, math.min(h, y + 120));
    if (above[3] < 300 || below[3] < 300) continue;
    final d = _de(
      [for (var k = 0; k < 3; k++) above[k] / above[3]],
      [for (var k = 0; k < 3; k++) below[k] / below[3]],
    );
    if (d > best) {
      best = d;
      split = y;
    }
  }
  if (forceSplit != null) split = forceSplit;
  final onePiece = forceOnePiece ?? best < 12;
  if (maxRow != null) labs.removeWhere((i, _) => i ~/ w >= maxRow);
  final top = <int>{}, bottom = <int>{};
  for (final i in labs.keys) {
    final isArm = !body(i) && zones[i] != 0;
    if (onePiece || isArm || i ~/ w < split || zones[i] == 0 && i ~/ w < split) {
      top.add(i);
    } else {
      bottom.add(i);
    }
  }
  // (e) 위아래 색이 뚜렷이 다른 두 벌이면, 나눌 줄 아래라도 상의 색에 확실히 가까운 픽셀은 상의로
  // (엉덩이 위로 늘어진 소매 등).
  if (!onePiece) {
    final tm = _mean([for (final i in top) labs[i]!]);
    final bm = _mean([for (final i in bottom) labs[i]!]);
    if (_de(tm, bm) >= 20) {
      for (final i in [...bottom]) {
        if (_de(labs[i]!, tm) + 10 < _de(labs[i]!, bm)) {
          bottom.remove(i);
          top.add(i);
        }
      }
    }
  }
  // (d) 영역마다 가장 큰 덩어리의 30%보다 작은 따로 떨어진 조각(양말·신발 등)은 빼기.
  _keepMain(top);
  _keepMain(bottom);
  // 신발·양말: 발목 − 15 아래는 바지 끝이 이어진 것(바로 위 40줄의 같은 영역 평균 색과 ΔE < 12)만 바꿉니다.
  final mainSet = onePiece ? top : bottom;
  final legMean = _mean([
    for (final i in mainSet)
      if (i ~/ w >= m.ankle - 60 && i ~/ w < m.ankle - 20) labs[i]!,
  ]);
  final hasLeg = mainSet.any((i) => i ~/ w >= m.ankle - 60 && i ~/ w < m.ankle - 20);
  for (final i in [...mainSet]) {
    if (i ~/ w >= m.ankle - 15 && (!hasLeg || _de(labs[i]!, legMean) > 12)) mainSet.remove(i);
  }
  // 자리 밖(배경 위로 나온 옷)은 위치로: 나눌 줄 위는 상의.
  final fixedTop = _multiColor([for (final i in top) labs[i]!]);
  final fixedBottom = _multiColor([for (final i in bottom) labs[i]!]);
  return _TintPlan(split, onePiece, top, bottom, fixedTop, fixedBottom);
}

/// [shine]이 있으면 진주·흰 장식(밝기 200 이상)을 뺀 원단 밝기를 중앙값 쪽으로 그 비율만큼 모으고(광택과 짙은 주름 모두),
/// 중앙값을 [target](앞모습 원단의 중앙값)으로 옮깁니다.
/// 앱의 색 바꾸기는 평균 밝기를 고른 색에 맞추고, 그보다 밝은 곳은 흰색 쪽으로, 어두운 곳은 같은 비율로 어둡게 합니다.
/// 그래서 광택이 강한 검은 옷을 밝은 색으로 바꾸면 은색처럼 번쩍이고 주름이 얼룩처럼 짙어지며, 앞뒤 원단 밝기가 다르면
/// 같은 색을 골라도 앞뒤가 다르게 보입니다(gst_mini_pearl 뒷모습).
/// 진주·흰 장식(밝기 200 이상)을 뺀 원단 밝기의 중앙값.
int _fabricMedian(Rgba g, Set<int> region) {
  final ls = [
    for (final i in region)
      (0.3 * g.bytes[i * 4] + 0.59 * g.bytes[i * 4 + 1] + 0.11 * g.bytes[i * 4 + 2]).round(),
  ]..removeWhere((l) => l >= 200);
  if (ls.isEmpty) return 0;
  ls.sort();
  return ls[ls.length ~/ 2];
}

Rgba _tintLayer(Rgba g, Set<int> region, {double? shine, int? target}) {
  final px = Uint8List(g.bytes.length);
  int lum(int i) =>
      (0.3 * g.bytes[i * 4] + 0.59 * g.bytes[i * 4 + 1] + 0.11 * g.bytes[i * 4 + 2]).round();
  final median = shine == null ? 0 : _fabricMedian(g, region);
  for (final i in region) {
    var l = lum(i);
    if (shine != null && l < 200) {
      // 밝기를 옮기면 같은 차이도 상대 대비가 달라지므로, 대비는 중앙값에 대한 비율로 줄입니다.
      final t = target ?? median;
      l = (t + (l - median) * shine * (median == 0 ? 1 : t / median)).round().clamp(0, 199);
    }
    px
      ..[i * 4] = l
      ..[i * 4 + 1] = l
      ..[i * 4 + 2] = l
      ..[i * 4 + 3] = g.bytes[i * 4 + 3];
  }
  return Rgba(512, 1024, px);
}

void main() {
  test(
    '색 바꾸기 레이어 만들기',
    () async {
      // 고친 의상(<GARMENT_OUT>/garments)에서 <GARMENT_OUT>/wc/<id>_<view>_top|bottom.png와
      // 판정 요약(<GARMENT_OUT>/tint_report.json), 확인용 모음 그림(<GARMENT_OUT>/tint_sheet_*.png)을 만듭니다.
      final dir = Directory('$_out/garments');
      final wc = Directory('$_out/wc')..createSync(recursive: true);
      final ids = {
        for (final f in dir.listSync())
          if (f.path.endsWith('_front.png')) f.uri.pathSegments.last.replaceAll('_front.png', ''),
      }.toList()..sort();
      final zoneMaps = <String, Uint8List>{}, under = <String, Rgba>{};
      for (final m in Mannequin.all) {
        final src = await _read('tool/avatar/mannequin/source_${m.id}.png');
        zoneMaps[m.id] = zoneMap(src, m);
        under[m.id] = _underwear(src, m);
      }
      // 의상별로 정한 나누기(tool/avatar/garment_tint_overrides.json). 없으면 자동 판정.
      final overrides = File(garmentTintOverridesPath).existsSync()
          ? jsonDecode(File(garmentTintOverridesPath).readAsStringSync()) as Map<String, dynamic>
          : const <String, dynamic>{};
      final report = <String, Map<String, Object>>{};
      final previews = <String, ui.Image>{};
      for (final id in ids) {
        final male = id.startsWith('masc_');
        final o = (overrides[id] ?? const <String, dynamic>{}) as Map<String, dynamic>;
        // 앞뒤는 같은 옷이라 뒷모습도 앞모습의 한 벌 여부를 따르고, 원래 색 고정(여러 색 무늬)은 한쪽이라도
        // 그러면 둘 다 고정합니다. 나눌 줄은 뒷모습 기장이 앞과 다르게 그려진 옷이 많아 각자 찾습니다.
        bool? onePiece = o['onePiece'] as bool?;
        final plans = <bool, (_TintPlan, Rgba)>{};
        for (final back in [false, true]) {
          final m = Mannequin.of(male: male, back: back);
          final view = back ? 'back' : 'front';
          final g = await _read('${dir.path}/${id}_$view.png');
          final original = await _read('$_src/${id}_$view.png');
          final plan = _tintPlan(
            g,
            original,
            under[m.id]!,
            zoneMaps[m.id]!,
            m,
            forceOnePiece: onePiece,
            forceSplit: o[back ? 'backSplit' : 'split'] as int?,
            maxRow: o[back ? 'backMaxRow' : 'maxRow'] as int?,
          );
          onePiece ??= plan.onePiece;
          plans[back] = (plan, g);
        }
        final fixedTop = plans.values.any((p) => p.$1.fixedTop);
        final fixedBottom = plans.values.any((p) => p.$1.fixedBottom);
        for (final back in [false, true]) {
          final view = back ? 'back' : 'front';
          final (plan, g) = plans[back]!;
          final topSet = fixedTop ? <int>{} : plan.top;
          final bottomSet = fixedBottom ? <int>{} : plan.bottom;
          // backShine: 뒷모습 원단의 광택·주름을 줄이고 밝기를 앞모습 원단에 맞춤(_tintLayer).
          final shine = back ? (o['backShine'] as num?)?.toDouble() : null;
          final (front, frontG) = plans[false]!;
          int? target(Set<int> Function(_TintPlan) part) => shine == null
              ? null
              : _fabricMedian(frontG, (fixedTop || fixedBottom) ? <int>{} : part(front));
          await _png(
            '${wc.path}/${id}_${view}_top.png',
            await _image(_tintLayer(g, topSet, shine: shine, target: target((p) => p.top))),
          );
          await _png(
            '${wc.path}/${id}_${view}_bottom.png',
            await _image(_tintLayer(g, bottomSet, shine: shine, target: target((p) => p.bottom))),
          );
          report['${id}_$view'] = {
            'split': plan.split,
            'onePiece': plan.onePiece,
            'fixedTop': fixedTop,
            'fixedBottom': fixedBottom,
          };
          if (!back) {
            // 확인용: 상의 영역은 빨강, 하의는 파랑으로 살짝 물들이고, 색을 안 바꾸는 곳은 그대로.
            final px = Uint8List.fromList(g.bytes);
            void tint(Set<int> set, List<int> c) {
              for (final i in set) {
                for (var k = 0; k < 3; k++) {
                  px[i * 4 + k] = (px[i * 4 + k] * 0.6 + c[k] * 0.4).round();
                }
              }
            }

            tint(topSet, [255, 32, 64]);
            tint(bottomSet, [32, 80, 255]);
            previews[id] = await _stack([Rgba(512, 1024, px)]);
          }
        }
      }
      File('$_out/tint_report.json')
          .writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(report)}\n');
      // 모음 그림: 한 장에 14벌(7×2), 몸통 부분만.
      final keys = previews.keys.toList();
      for (var p = 0; p * 14 < keys.length; p++) {
        final rec = ui.PictureRecorder();
        final c = Canvas(rec);
        c.drawRect(const Rect.fromLTWH(0, 0, 1400, 760), Paint()..color = const Color(0xFFFFFFFF));
        for (var k = 0; k < 14 && p * 14 + k < keys.length; k++) {
          final id = keys[p * 14 + k];
          final r = Rect.fromLTWH(200.0 * (k % 7), 380.0 * (k ~/ 7), 200, 380);
          c.drawImageRect(
            previews[id]!,
            const Rect.fromLTWH(96, 160, 320, 800),
            r.deflate(4),
            Paint()..filterQuality = FilterQuality.high,
          );
          final tp = TextPainter(
            text: TextSpan(
              text: id,
              style: const TextStyle(color: Color(0xFF000000), fontSize: 10),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(c, r.topLeft + const Offset(4, 2));
        }
        await _png('$_out/tint_sheet_${p + 1}.png', await rec.endRecording().toImage(1400, 760));
      }
    },
    skip: _env['GARMENT_STEP'] != 'tint' || _out == null || _src == null,
    timeout: const Timeout(Duration(minutes: 20)),
  );

  test('덮는 구역 규칙 뽑기', () async {
    // 고친 의상이 앞·뒤 모두에서 95% 이상 덮는 구역을, 지금 덮는 비율 − 0.2%를 최소치로 저장합니다.
    // 나중에 옷을 다시 그리거나 고쳐서 덮는 범위가 조금이라도 줄면 검사기가 잡습니다.
    final dir = Directory('$_out/garments');
    final zoneMaps = {
      for (final m in Mannequin.all)
        m.id: zoneMap(await _read('tool/avatar/mannequin/source_${m.id}.png'), m),
    };
    const candidates = [
      Zone.neck,
      Zone.torso,
      Zone.pelvis,
      Zone.upperArm,
      Zone.forearm,
      Zone.thigh,
      Zone.shin,
      Zone.foot,
    ];
    final ids = {
      for (final f in dir.listSync())
        if (f.path.endsWith('_front.png')) f.uri.pathSegments.last.replaceAll('_front.png', ''),
    }.toList()..sort();
    final rules = <String, Map<String, double>>{};
    for (final id in ids) {
      final male = id.startsWith('masc_');
      final low = {for (final z in candidates) z: 1.0};
      for (final back in [false, true]) {
        final m = Mannequin.of(male: male, back: back);
        final g = await _read('${dir.path}/${id}_${back ? 'back' : 'front'}.png');
        for (final z in candidates) {
          final cov = zoneCoverage(zoneMaps[m.id]!, g, z);
          if (cov < low[z]!) low[z] = cov;
        }
      }
      rules[id] = {
        for (final z in candidates)
          if (low[z]! >= 0.95) z.name: ((low[z]! - 0.002) * 1000).floor() / 1000,
      };
    }
    File('tool/avatar/garment_covers.json')
        .writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(rules)}\n');
  }, skip: _env['GARMENT_STEP'] != 'covers' || _out == null);

  test(
    '의상을 민머리 마네킹에 맞추기',
    () async {
      final out = Directory('$_out/garments')..createSync(recursive: true);
      final preview = Directory('$_out/preview')..createSync(recursive: true);
      final ids =
          _env['GARMENT_IDS']?.split(',') ??
          ({
            for (final f in Directory(_src!).listSync())
              if (f.path.endsWith('_front.png'))
                f.uri.pathSegments.last.replaceAll('_front.png', ''),
          }.toList()..sort());
      final bodies = <String, Rgba>{}, under = <String, Rgba>{}, zones = <String, Uint8List>{};
      for (final m in Mannequin.all) {
        bodies[m.id] = await _read('tool/avatar/mannequin/bald_${m.id}.png');
        final source = await _read('tool/avatar/mannequin/source_${m.id}.png');
        under[m.id] = _underwear(source, m);
        zones[m.id] = zoneMap(source, m);
      }
      final report = StringBuffer();
      for (final id in ids) {
        final male = id.startsWith('masc_');
        for (final back in [false, true]) {
          final m = Mannequin.of(male: male, back: back);
          final view = back ? 'back' : 'front';
          final g = await _read('$_src/${id}_$view.png');
          final body = bodies[m.id]!;
          final before = slivers(body, g);
          final px = Uint8List.fromList(g.bytes);
          // 두 번: 넓힌 뒤 새로 생긴 짧은 띠까지
          final dropped = _dropFlatWhite(px, body, m);
          final wings = _dropAnkleWings(px, zones[m.id]!, m);
          final widened = _env['GARMENT_NO_WIDEN'] != null
              ? 0
              : _widen(px, body, m) + _widen(px, body, m);
          final laid = _env['GARMENT_NO_UNDERLAY'] != null ? 0 : _underlay(px, under[m.id]!);
          // 손 구역에는 새로 칠하지 않습니다(소매 끝을 늘리면 손등에 줄무늬가 생김). 원래 그림에 있던 것은 둡니다.
          final z = zones[m.id]!;
          for (var i = 0; i < z.length; i++) {
            if (z[i] == Zone.hand.code && !_on(g.bytes, i)) px.fillRange(i * 4, i * 4 + 4, 0);
          }
          final fragments = _env['GARMENT_NO_FRAGMENTS'] != null
              ? 0
              : _dropFragments(px, g.bytes, body.bytes);
          final result = Rgba(512, 1024, px);
          final hide = _hideMask(px, body, m);
          final hideDir = Directory('$_out/hide')..createSync(recursive: true);
          await _png('${hideDir.path}/${id}_$view.png', await _image(hide));
          final after = slivers(_applyHide(body, hide), result);
          report.writeln(
            '$id $view: 맨살 띠 $before → $after px (넓힘 $widened, 속옷 받침 $laid, 흰 덩어리 지움 $dropped, 발목 날개 지움 $wings, 떨어진 조각 지움 $fragments)',
          );
          await _png('${out.path}/${id}_$view.png', await _image(result));
          final base = await _read('tool/avatar/mannequin/base_asian_${m.id}.png');
          await _png(
            '${preview.path}/${id}_$view.png',
            await _stack([_applyHide(base, hide), result]),
          );
        }
      }
      // ignore: avoid_print
      print(report);
    },
    skip: _src == null || _out == null,
    timeout: const Timeout(Duration(minutes: 20)),
  );

  test('생성 도구 묶음 만들기(Nano Banana용 기준 그림·마스크)', () async {
    // tool/avatar/NANO_BANANA_GUIDE.md 참고. 결과: <GARMENT_OUT>/gen_kit/
    final dir = Directory('$_out/gen_kit')..createSync(recursive: true);
    for (final m in Mannequin.all) {
      final source = await _read('tool/avatar/mannequin/source_${m.id}.png');
      final base = await _read('tool/avatar/mannequin/base_asian_${m.id}.png');
      final zones = zoneMap(source, m);
      // 기준 그림: 민머리 베이스 + 예전 흰 속옷(맨몸을 보내지 않도록), 흰 배경, 2배 크기.
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(const Rect.fromLTWH(0, 0, 1024, 2048), Paint()..color = const Color(0xFFFFFFFF));
      c.scale(2);
      final hq = Paint()..filterQuality = FilterQuality.high;
      c.drawImage(await _image(base), Offset.zero, hq);
      c.drawImage(await _image(_underwear(source, m)), Offset.zero, hq);
      await _png('${dir.path}/base_${m.id}_2x.png', await rec.endRecording().toImage(1024, 2048));
      final masks = _genMasks(zones, m);
      for (final MapEntry(key: name, value: mask) in masks.entries) {
        await _png('${dir.path}/mask_${name}_${m.id}_2x.png', await _image(_mask2x(mask)));
        // 확인용: 베이스 위에 편집 가능 영역을 붉게
        final px = Uint8List.fromList(base.bytes);
        for (var i = 0; i < 512 * 1024; i++) {
          if (mask[i] == 0) continue;
          px[i * 4] = (px[i * 4] + 255) ~/ 2;
          px[i * 4 + 1] = px[i * 4 + 1] ~/ 2;
          px[i * 4 + 2] = px[i * 4 + 2] ~/ 2;
          px[i * 4 + 3] = math.max(px[i * 4 + 3], 140);
        }
        await _png('${dir.path}/check_${name}_${m.id}.png', await _image(Rgba(512, 1024, px)));
      }
    }
  }, skip: _env['GARMENT_STEP'] != 'kit' || _out == null);
}

/// 체스판 거리(8방향 BFS): 집합에서 각 픽셀까지의 거리, `limit`보다 멀면 255.
Uint8List _distance(bool Function(int i) inSet, int limit) {
  const w = 512, h = 1024;
  final d = Uint8List(w * h)..fillRange(0, w * h, 255);
  var frontier = <int>[];
  for (var i = 0; i < w * h; i++) {
    if (inSet(i)) {
      d[i] = 0;
      frontier.add(i);
    }
  }
  for (var step = 1; step <= limit && frontier.isNotEmpty; step++) {
    final next = <int>[];
    for (final i in frontier) {
      final x = i % w, y = i ~/ w;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx, ny = y + dy;
          if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
          final j = ny * w + nx;
          if (d[j] != 255) continue;
          d[j] = step;
          next.add(j);
        }
      }
    }
    frontier = next;
  }
  return d;
}

/// Nano Banana 마스크 편집용 영역(1 = 고쳐도 되는 곳). 512×1024 기준.
/// - garment: 머리를 뺀 몸에서 24px까지(딱 붙는 옷·보통 옷).
/// - garment_wide: 70px까지(코트·퍼지는 치마·볼륨 소매). 머리와 그 둘레 6px는 뺌.
/// - hair: 머리에서 70px까지 + 허리 위 몸 둘레 60px(어깨·등으로 내려오는 머리). 앞모습은 얼굴을 뺌.
Map<String, Uint8List> _genMasks(Uint8List zones, Mannequin m) {
  const w = 512, h = 1024;
  final head = Zone.head.code, neck = Zone.neck.code, torso = Zone.torso.code;
  final dBody = _distance((i) => zones[i] != 0 && zones[i] != head, 70);
  final dHead = _distance((i) => zones[i] == head, 70);
  final dUpper = _distance(
    (i) =>
        zones[i] == head || zones[i] == neck || zones[i] == torso || zones[i] == Zone.upperArm.code,
    60,
  );
  // 얼굴: 머리 위끝~턱의 아래 58%부터 턱 끝(chin + 18)까지, 가로 가운데 80% (앞모습만). 머리 구역은 턱 위에서
  // 끝나므로 구역과 상관없이 자릅니다.
  var top = h, left = w, right = 0;
  for (var i = 0; i < w * h; i++) {
    if (zones[i] != head) continue;
    top = math.min(top, i ~/ w);
    left = math.min(left, i % w);
    right = math.max(right, i % w);
  }
  final faceTop = top + ((m.chin - top) * 0.42).round();
  final cx = (left + right) / 2, faceHalf = (right - left) / 2 * 0.8;
  final front = m.id.endsWith('front');
  bool face(int i) =>
      front && i ~/ w >= faceTop && i ~/ w <= m.chin + 18 && (i % w - cx).abs() <= faceHalf;

  final garment = Uint8List(w * h), wide = Uint8List(w * h), hair = Uint8List(w * h);
  for (var i = 0; i < w * h; i++) {
    final y = i ~/ w;
    // m.chin은 턱 옆선 높이라 턱 끝은 약 16px 아래: 얼굴 폭 안쪽은 chin + 18부터.
    final jaw = (i % w - cx).abs() <= faceHalf;
    if (dHead[i] > 6 && y >= m.chin + (jaw ? 18 : 2)) {
      if (dBody[i] <= 24) garment[i] = 1;
      if (dBody[i] <= 70) wide[i] = 1;
    }
    if (!face(i) && (dHead[i] <= 70 || (y <= m.waist && dUpper[i] <= 60))) hair[i] = 1;
  }
  return {'garment': garment, 'garment_wide': wide, 'hair': hair};
}

/// 0/1 마스크를 1024×2048 흑백(흰색 = 고칠 곳) 그림으로.
Rgba _mask2x(Uint8List mask) {
  final px = Uint8List(1024 * 2048 * 4);
  for (var y = 0; y < 2048; y++) {
    for (var x = 0; x < 1024; x++) {
      final v = mask[(y ~/ 2) * 512 + x ~/ 2] == 1 ? 255 : 0;
      final o = (y * 1024 + x) * 4;
      px[o] = v;
      px[o + 1] = v;
      px[o + 2] = v;
      px[o + 3] = 255;
    }
  }
  return Rgba(1024, 2048, px);
}

/// 가림 마스크가 켜진 픽셀을 투명하게 한 베이스(앱이 베이스를 그릴 때와 같게).
Rgba _applyHide(Rgba base, Rgba hide) {
  final px = Uint8List.fromList(base.bytes);
  for (var i = 0; i < px.length; i += 4) {
    if (hide.bytes[i + 3] > 0) px.fillRange(i, i + 4, 0);
  }
  return Rgba(base.width, base.height, px);
}
