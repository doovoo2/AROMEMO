import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../avatar_check/avatar_checks.dart';
import '../avatar_check/mannequin_spec.dart';

/// 예전 헤어(남녀 공용, 여자 얼굴에 맞춰 잘림)를 남녀 민머리 마네킹에 따로 맞춥니다.
/// 헤어 그림은 그대로 두고 두 가지만 고칩니다(생성 모델 없이, 결과가 매번 같음).
///  ① 틈 메우기: 두피를 못 덮은 곳과, 앞모습에서 헤어 안쪽인데 머리도 헤어도 없는 구멍
///     (남자 관자놀이 옆 흰 틈)을 가장 가까운 머리카락 색으로 채웁니다.
///  ② 초록·올리브 테두리 지우기: 예전 크로마키 번짐이 남은 가장자리 픽셀을 주변 머리카락 색으로.
/// 앞모습은 `front_over`, 뒷모습은 `back`을 고치고, `front_behind`는 ②만 합니다.
///
/// `HAIR_SRC=<예전 hairs 폴더> HAIR_OUT=<결과 폴더> [HAIR_IDS=a,b] flutter test test/avatar_tools/hair_refit_test.dart`
/// → `<결과>/<id>_<성별>_<레이어>.png`, `_mask.png`(색 바꾸기용 흑백), `preview/<id>_<성별>_<보기>.png`
final _env = Platform.environment;
final _src = _env['HAIR_SRC'];
final _out = _env['HAIR_OUT'];

Future<Rgba> _read(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  return Rgba(image.width, image.height, data!.buffer.asUint8List());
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
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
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

/// 초록·올리브 기운(예전 크로마키 번짐). 색상 방향 (g−b)/(r−b)로 가릅니다:
/// 갈색 머리 (157,117,74) 0.52 · 금발 (217,185,138) 0.59 · 번짐 (166,140,76) 0.71, (126,116,44) 0.88.
bool _greenish(int r, int g, int b) {
  if (g >= r - 8 && g - b > 12) return true;
  final s = r - b;
  return s > 25 && (g - b) / s > 0.66;
}

/// 머리카락 픽셀 중 색을 빌려 올 수 있는 깨끗한 픽셀.
bool _cleanHair(Rgba h, int x, int y) =>
    x >= 0 &&
    x < 512 &&
    y >= 0 &&
    y < 1024 &&
    h.a(x, y) >= 200 &&
    _hairColor(h.r(x, y), h.g(x, y), h.b(x, y));

/// 머리카락 색으로 쓸 수 있는 색: 초록 기운도 아니고, 예전 흰 배경이 섞인 옅은 색도 아님.
bool _hairColor(int r, int g, int b) => !_greenish(r, g, b) && 0.3 * r + 0.59 * g + 0.11 * b < 215;

/// (x, y)에서 가장 가까운 깨끗한 머리카락 색. 가로를 먼저(머리 결이 세로라 가로로 빌리면 결이 이어짐).
List<int>? _nearestHair(Rgba h, int x, int y, {int radius = 40}) {
  for (var d = 1; d <= radius; d++) {
    // 가로를 먼저 넓게(최대 반지름까지) 찾은 뒤 나머지 방향을 봅니다.
    for (final (dx, dy) in [(-d, 0), (d, 0)]) {
      if (_cleanHair(h, x + dx, y + dy)) {
        final i = ((y + dy) * 512 + x + dx) * 4;
        return [h.bytes[i], h.bytes[i + 1], h.bytes[i + 2]];
      }
    }
  }
  for (var d = 1; d <= radius; d++) {
    for (final (dx, dy) in [(0, -d), (0, d), (-d, -d), (d, -d), (-d, d), (d, d)]) {
      if (_cleanHair(h, x + dx, y + dy)) {
        final i = ((y + dy) * 512 + x + dx) * 4;
        return [h.bytes[i], h.bytes[i + 1], h.bytes[i + 2]];
      }
    }
  }
  return null;
}

/// 앞모습 구멍: 줄마다 헤어의 왼쪽 끝~오른쪽 끝 사이인데 헤어도 머리(몸)도 없는 픽셀(턱 위까지).
Set<int> _holes(Rgba hair, Rgba bald, Mannequin m) {
  final out = <int>{};
  for (var y = 0; y < m.chin; y++) {
    int? first, last;
    for (var x = 0; x < 512; x++) {
      if (hair.on(x, y, 40)) {
        first ??= x;
        last = x;
      }
    }
    if (first == null) continue;
    for (var x = first + 1; x < last!; x++) {
      if (!hair.on(x, y, 40) && !bald.on(x, y, 20)) out.add(y * 512 + x);
    }
  }
  return out;
}

class _Fix {
  _Fix(this.result, this.filled, this.despilled);
  final Rgba result;
  final int filled;
  final int despilled;
}

_Fix _fit(Rgba hair, Rgba bald, Mannequin m, {required bool fillGaps}) {
  final px = Uint8List.fromList(hair.bytes);
  var despilled = 0, filled = 0;
  // ② 테두리 색 고치기
  for (var y = 0; y < 1024; y++) {
    for (var x = 0; x < 512; x++) {
      final i = (y * 512 + x) * 4;
      if (px[i + 3] == 0 || !_greenish(px[i], px[i + 1], px[i + 2])) continue;
      final c = _nearestHair(hair, x, y, radius: 10);
      if (c == null) continue;
      px
        ..[i] = c[0]
        ..[i + 1] = c[1]
        ..[i + 2] = c[2];
      despilled++;
    }
  }
  // ②-2 가장자리 후광 지우기: 반투명하거나 투명과 맞닿은 가장자리 픽셀은 예전 배경색이 섞여 있어
  // 옅은 금빛 테두리로 보입니다. 바로 안쪽의 꽉 찬 머리카락 색으로 바꾸고 투명도는 그대로 둡니다.
  {
    final src = Rgba(512, 1024, Uint8List.fromList(px));
    bool solid(int x, int y) =>
        x > 0 &&
        x < 511 &&
        y > 0 &&
        y < 1023 &&
        src.a(x, y) == 255 &&
        _hairColor(src.r(x, y), src.g(x, y), src.b(x, y)) &&
        src.a(x - 1, y) > 0 &&
        src.a(x + 1, y) > 0 &&
        src.a(x, y - 1) > 0 &&
        src.a(x, y + 1) > 0;
    for (var y = 1; y < 1023; y++) {
      for (var x = 1; x < 511; x++) {
        final i = (y * 512 + x) * 4;
        if (px[i + 3] == 0 || solid(x, y)) continue;
        List<int>? c;
        for (var d = 1; d <= 10 && c == null; d++) {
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
            if (solid(x + dx, y + dy)) {
              final j = ((y + dy) * 512 + x + dx) * 4;
              c = [src.bytes[j], src.bytes[j + 1], src.bytes[j + 2]];
              break;
            }
          }
        }
        c ??= _nearestHair(src, x, y);
        if (c == null) continue;
        px
          ..[i] = c[0]
          ..[i + 1] = c[1]
          ..[i + 2] = c[2];
        despilled++;
      }
    }
  }
  if (fillGaps) {
    // ① 틈 메우기: 두피 틈 + (앞모습) 구멍
    final fixedHair = Rgba(512, 1024, px);
    final scalpGaps = {
      for (final i in scalpPixels(bald, m))
        if (!hair.on(i % 512, i ~/ 512)) i,
    };
    final gaps = {...scalpGaps, if (!m.id.endsWith('back')) ..._holes(hair, bald, m)};
    final copy = Uint8List.fromList(px);
    for (final i in gaps) {
      // 두피 틈은 바로 위 머리카락에서 빌려 결을 아래로 잇고(가로로 빌리면 줄무늬가 생김),
      // 관자놀이 구멍은 옆 머리카락에서 빌립니다.
      final x = i % 512, y = i ~/ 512;
      List<int>? c;
      if (scalpGaps.contains(i)) {
        for (var d = 1; d <= 40 && c == null; d++) {
          if (_cleanHair(fixedHair, x, y - d)) {
            final j = ((y - d) * 512 + x) * 4;
            c = [fixedHair.bytes[j], fixedHair.bytes[j + 1], fixedHair.bytes[j + 2]];
          }
        }
      }
      c ??= _nearestHair(fixedHair, x, y);
      if (c == null) continue;
      copy
        ..[i * 4] = c[0]
        ..[i * 4 + 1] = c[1]
        ..[i * 4 + 2] = c[2]
        ..[i * 4 + 3] = 255;
      filled++;
    }
    return _Fix(Rgba(512, 1024, copy), filled, despilled);
  }
  return _Fix(Rgba(512, 1024, px), filled, despilled);
}

Rgba _grayMask(Rgba hair) {
  final m = Uint8List.fromList(hair.bytes);
  for (var i = 0; i < m.length; i += 4) {
    final l = (0.3 * m[i] + 0.59 * m[i + 1] + 0.11 * m[i + 2]).round();
    m
      ..[i] = l
      ..[i + 1] = l
      ..[i + 2] = l;
  }
  return Rgba(512, 1024, m);
}

void main() {
  test('헤어를 남녀 마네킹에 맞추기', () async {
    final out = Directory(_out!)..createSync(recursive: true);
    final preview = Directory('${out.path}/preview')..createSync(recursive: true);
    final ids =
        _env['HAIR_IDS']?.split(',') ??
        ({
          for (final f in Directory(_src!).listSync())
            if (f.path.endsWith('_front_over.png'))
              f.uri.pathSegments.last.replaceAll('_front_over.png', ''),
        }.toList()..sort());
    final report = StringBuffer();
    for (final id in ids) {
      for (final male in [false, true]) {
        final gender = male ? 'male' : 'female';
        final layers = <String, Rgba>{};
        for (final layer in ['front_behind', 'front_over', 'back']) {
          final m = Mannequin.of(male: male, back: layer == 'back');
          final bald = await _read('tool/avatar/mannequin/bald_${m.id}.png');
          final fix = _fit(
            await _read('$_src/${id}_$layer.png'),
            bald,
            m,
            fillGaps: layer != 'front_behind',
          );
          layers[layer] = fix.result;
          await _png('${out.path}/${id}_${gender}_$layer.png', await _image(fix.result));
          await _png(
            '${out.path}/${id}_${gender}_${layer}_mask.png',
            await _image(_grayMask(fix.result)),
          );
          if (layer != 'front_behind') {
            final scalp = scalpPixels(bald, m);
            final covered = scalp.where((i) => fix.result.on(i % 512, i ~/ 512)).length;
            final ratio = covered / scalp.length;
            report.writeln(
              '$id $gender $layer: 메움 ${fix.filled}px, 테두리 ${fix.despilled}px, '
              '두피 ${(ratio * 100).toStringAsFixed(1)}%',
            );
            expect(ratio, greaterThanOrEqualTo(scalpCoverageMin), reason: '$id $gender $layer');
          }
        }
        final front = await _read('tool/avatar/mannequin/bald_${gender}_front.png');
        final back = await _read('tool/avatar/mannequin/bald_${gender}_back.png');
        await _png(
          '${preview.path}/${id}_${gender}_front.png',
          await _stack([layers['front_behind']!, front, layers['front_over']!]),
        );
        await _png(
          '${preview.path}/${id}_${gender}_back.png',
          await _stack([back, layers['back']!]),
        );
      }
    }
    // ignore: avoid_print
    print(report);
  }, skip: _src == null || _out == null);
}
