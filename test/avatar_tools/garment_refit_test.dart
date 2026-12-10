import 'dart:math' as math;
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
int _widen(Uint8List px, Rgba body) {
  const w = 512, h = 1024;
  var fixed = 0;
  bool skin(int i) => body.bytes[i * 4 + 3] > 128 && !_on(px, i);
  final before = Uint8List.fromList(px);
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
      // 왼쪽 끝 띠: a부터 첫 옷 픽셀 전까지
      var l = a;
      while (l <= b && !_on(src, y * w + l)) {
        l++;
      }
      if (l > a && l <= b) {
        final run = l - a;
        if (run <= 32 && run <= span * (span <= 60 ? 0.7 : 0.45)) {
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
      // 안쪽 틈: 양쪽이 옷인 10px 이하 맨살 틈은 양쪽 옷을 반씩 늘려 가운데서 만나게.
      if (l <= b) {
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
          if (kl < 4 || kr < 4) continue;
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
        if (run <= 32 && run <= span * (span <= 60 ? 0.7 : 0.45)) {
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
      if (run > _maxRun || s == 0 || e == h - 1) continue;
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

void main() {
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
      final bodies = <String, Rgba>{}, under = <String, Rgba>{};
      for (final m in Mannequin.all) {
        bodies[m.id] = await _read('tool/avatar/mannequin/bald_${m.id}.png');
        under[m.id] = _underwear(await _read('tool/avatar/mannequin/source_${m.id}.png'), m);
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
          final widened = _env['GARMENT_NO_WIDEN'] != null
              ? 0
              : _widen(px, body) + _widen(px, body);
          final laid = _env['GARMENT_NO_UNDERLAY'] != null ? 0 : _underlay(px, under[m.id]!);
          final result = Rgba(512, 1024, px);
          final after = slivers(body, result);
          report.writeln('$id $view: 맨살 띠 $before → $after px (넓힘 $widened, 속옷 받침 $laid)');
          await _png('${out.path}/${id}_$view.png', await _image(result));
          final base = await _read('tool/avatar/mannequin/base_asian_${m.id}.png');
          await _png('${preview.path}/${id}_$view.png', await _stack([base, result]));
        }
      }
      // ignore: avoid_print
      print(report);
    },
    skip: _src == null || _out == null,
    timeout: const Timeout(Duration(minutes: 20)),
  );
}
