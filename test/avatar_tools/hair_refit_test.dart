import 'dart:convert';
import 'dart:math' show sqrt;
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
  _Fix(this.result, this.filledPx, this.despilled);
  final Rgba result;

  /// 메운 픽셀(결 입히기 단계가 이 자리만 다시 그립니다).
  final Set<int> filledPx;
  int get filled => filledPx.length;
  final int despilled;
}

_Fix _fit(Rgba hair, Rgba bald, Mannequin m, {required bool fillGaps}) {
  final px = Uint8List.fromList(hair.bytes);
  _dropWhiteChunks(px);
  var despilled = 0;
  final filledPx = <int>{};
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
      filledPx.add(i);
    }
    return _Fix(Rgba(512, 1024, copy), filledPx, despilled);
  }
  return _Fix(Rgba(512, 1024, px), filledPx, despilled);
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
          var source = await _read('$_src/${id}_$layer.png');
          if (layer == 'back' && _backGraft.containsKey(id)) {
            final donor = await _read('$_src/${_graftDonor[id]}_back.png');
            _dropWhiteChunks(donor.bytes);
            source = _backGraft[id]!(source, donor);
          } else if (layer == 'back') {
            source = _roundCrown(source, _topRow(await _read('$_src/${id}_front_over.png')));
          }
          final fix = _fit(source, bald, m, fillGaps: layer != 'front_behind');
          layers[layer] = fix.result;
          await _png('${out.path}/${id}_${gender}_$layer.png', await _image(fix.result));
          await _png(
            '${out.path}/${id}_${gender}_${layer}_mask.png',
            await _image(_grayMask(fix.result)),
          );
          if (fix.filledPx.isNotEmpty) {
            final fillDir = Directory('${out.path}/fill')..createSync();
            final mask = Uint8List(512 * 1024 * 4);
            for (final i in fix.filledPx) {
              mask.fillRange(i * 4, i * 4 + 4, 255);
            }
            await _png(
              '${fillDir.path}/${id}_${gender}_$layer.png',
              await _image(Rgba(512, 1024, mask)),
            );
          }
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

  // ── 결 입히기: 메운 자리(네모난 단색 덩어리)에 ComfyUI로 머리카락 결만 낮은 강도로 입힙니다 ──
  // HAIR_STEP=tex_prep → python_embeded\python.exe -I tool/avatar/mannequin_inpaint.py <HAIR_OUT>/tex 2
  // → HAIR_STEP=tex_compose. 결과: <HAIR_OUT>/textured/<id>_<성별>_<레이어>_s<시드>.png, preview/
  test('결 입히기 준비', () async {
    final out = Directory(_out!);
    final tex = Directory('${out.path}/tex')..createSync(recursive: true);
    final jobs = <Map<String, Object>>[];
    for (final f in Directory('${out.path}/fill').listSync().whereType<File>()) {
      final stem = f.uri.pathSegments.last.replaceAll('.png', '');
      final (layerMask, layer) = (await _read(f.path), await _read('${out.path}/$stem.png'));
      final region = _texRegion(layerMask, layer);
      if (region.length < 40) continue;
      final p = stem.split('_');
      final gender = p[p.length - (stem.endsWith('back') ? 2 : 3)];
      final view = stem.endsWith('back') ? 'back' : 'front';
      final id = stem.substring(0, stem.indexOf('_$gender'));
      final stack = await _stack([
        if (view == 'front') await _read('${out.path}/${id}_${gender}_front_behind.png'),
        await _read('tool/avatar/mannequin/bald_${gender}_$view.png'),
        layer,
      ]);
      final box = _squareBox(region);
      await _png('${tex.path}/$stem.png', await _scale(stack, box, 1024, 1024));
      final m = Uint8List(512 * 1024 * 4);
      for (var i = 0; i < 512 * 1024; i++) {
        final v = region.contains(i) ? 255 : 0;
        m
          ..[i * 4] = v
          ..[i * 4 + 1] = v
          ..[i * 4 + 2] = v
          ..[i * 4 + 3] = 255;
      }
      await _png(
        '${tex.path}/${stem}_mask.png',
        await _scale(await _image(Rgba(512, 1024, m)), box, 1024, 1024, white: false),
      );
      jobs.add({
        'name': stem,
        'mannequin': '${gender}_$view',
        'part': 'hair',
        'box': [box.left, box.top, box.width, box.height],
      });
    }
    File('${tex.path}/jobs.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(jobs));
  }, skip: _env['HAIR_STEP'] != 'tex_prep' || _out == null);

  test('결 입히기 합성', () async {
    final out = Directory(_out!);
    final tex = Directory('${out.path}/tex');
    final done = Directory('${out.path}/textured')..createSync(recursive: true);
    final preview = Directory('${done.path}/preview')..createSync(recursive: true);
    final jobs = (jsonDecode(File('${tex.path}/jobs.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();
    for (final job in jobs) {
      final stem = job['name'] as String;
      final layer = await _read('${out.path}/$stem.png');
      final fill = await _read('${out.path}/fill/$stem.png');
      final region = _texRegion(fill, layer);
      final core = {
        for (var i = 0; i < 512 * 1024; i++)
          if (fill.bytes[i * 4] > 128) i,
      };
      final b = (job['box'] as List).cast<num>();
      final box = Rect.fromLTWH(b[0].toDouble(), b[1].toDouble(), b[2].toDouble(), b[3].toDouble());
      for (final f in Directory('${tex.path}/results').listSync().whereType<File>()) {
        final seed = RegExp('${RegExp.escape(stem)}_s(\\d+)\\.png\$').firstMatch(f.path)?[1];
        if (seed == null) continue;
        final gen = await _image(await _read(f.path));
        final rec = ui.PictureRecorder();
        Canvas(rec).drawImageRect(
          gen,
          Rect.fromLTWH(0, 0, gen.width.toDouble(), gen.height.toDouble()),
          box,
          Paint()..filterQuality = FilterQuality.high,
        );
        final full = await rec.endRecording().toImage(512, 1024);
        final g = (await full.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer
            .asUint8List();
        final px = Uint8List.fromList(layer.bytes);
        for (final i in region) {
          // 메운 자리는 생성 결 그대로, 둘레(원래 머리)는 반만 섞어 경계가 안 보이게. 투명도는 그대로.
          final t = core.contains(i) ? 1.0 : 0.5;
          for (var k = 0; k < 3; k++) {
            px[i * 4 + k] = (px[i * 4 + k] + (g[i * 4 + k] - px[i * 4 + k]) * t).round();
          }
        }
        final result = Rgba(512, 1024, px);
        await _png('${done.path}/${stem}_s$seed.png', await _image(result));
        final view = stem.endsWith('back') ? 'back' : 'front';
        final gender = (job['mannequin'] as String).split('_')[0];
        final id = stem.substring(0, stem.indexOf('_$gender'));
        await _png(
          '${preview.path}/${id}_${gender}_${view}_s$seed.png',
          await _stack([
            if (view == 'front') await _read('${out.path}/${id}_${gender}_front_behind.png'),
            await _read('tool/avatar/mannequin/bald_${gender}_$view.png'),
            result,
          ]),
        );
      }
    }
  }, skip: _env['HAIR_STEP'] != 'tex_compose' || _out == null);

  // ── 최종본: 스타일·성별·레이어마다 결 입힌 후보 중 하나를 고르고(올리브 기운이 가장 적고 주변 머리와
  // 색이 가장 가까운 것), 가장자리를 한 번 더 정리해 <HAIR_OUT>/final/<성별>/hairs/<id>_<레이어>.png로.
  // 이 폴더는 AVATAR_ASSET_ROOT로 에셋 검사기에 그대로 넣을 수 있습니다.
  test('최종본 고르기', () async {
    final out = Directory(_out!);
    final report = StringBuffer();
    for (final f in Directory(out.path).listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      final m = RegExp(r'^(.+)_(female|male)_(front_behind|front_over|back)\.png$')
          .firstMatch(name);
      if (m == null) continue;
      final (id, gender, layer) = (m[1]!, m[2]!, m[3]!);
      final stem = '${id}_${gender}_$layer';
      var pick = await _read(f.path);
      if (pick.width != 512 || pick.height != 1024) continue; // 미리보기 모음 등 헤어가 아닌 그림
      var chosen = '메우기만';
      final fillFile = File('${out.path}/fill/$stem.png');
      if (fillFile.existsSync()) {
        final region = _texRegion(await _read(fillFile.path), pick);
        double? best;
        for (final seed in ['101', '102']) {
          final c = File('${out.path}/textured/${stem}_s$seed.png');
          if (!c.existsSync()) continue;
          final img = await _read(c.path);
          final score = _pickScore(img, region);
          if (best == null || score < best) {
            best = score;
            pick = img;
            chosen = 's$seed';
          }
        }
      }
      final mannequin = Mannequin.of(male: gender == 'male', back: layer == 'back');
      final bald = await _read('tool/avatar/mannequin/bald_${mannequin.id}.png');
      final cleaned = _fit(pick, bald, mannequin, fillGaps: false).result;
      final dir = Directory('${out.path}/final/$gender/hairs')..createSync(recursive: true);
      await _png('${dir.path}/${id}_$layer.png', await _image(cleaned));
      await _png('${dir.path}/${id}_${layer}_mask.png', await _image(_grayMask(cleaned)));
      if (layer != 'front_behind') report.writeln('$stem: $chosen');
    }
    // ignore: avoid_print
    print(report);
  }, skip: _env['HAIR_STEP'] != 'final' || _out == null);
}

/// 후보 점수(낮을수록 좋음): 결 입힌 자리의 올리브 기운 픽셀 수 × 3 + 둘레 머리카락과의 평균 색 차이.
double _pickScore(Rgba img, Set<int> region) {
  var olive = 0;
  final inner = [0.0, 0.0, 0.0];
  for (final i in region) {
    final r = img.bytes[i * 4], g = img.bytes[i * 4 + 1], b = img.bytes[i * 4 + 2];
    if (_greenish(r, g, b)) olive++;
    inner[0] += r;
    inner[1] += g;
    inner[2] += b;
  }
  // 둘레: 자리에서 4~8px 떨어진 머리카락
  final ring = [0.0, 0.0, 0.0];
  var n = 0;
  for (final i in region) {
    final x = i % 512, y = i ~/ 512;
    for (final (dx, dy) in [(-6, 0), (6, 0), (0, -6)]) {
      final nx = x + dx, ny = y + dy;
      if (nx < 0 || nx >= 512 || ny < 0 || ny >= 1024) continue;
      final j = ny * 512 + nx;
      if (region.contains(j) || img.bytes[j * 4 + 3] < 250) continue;
      ring[0] += img.bytes[j * 4];
      ring[1] += img.bytes[j * 4 + 1];
      ring[2] += img.bytes[j * 4 + 2];
      n++;
    }
  }
  var diff = 0.0;
  if (n > 0 && region.isNotEmpty) {
    for (var k = 0; k < 3; k++) {
      diff += (inner[k] / region.length - ring[k] / n).abs();
    }
  }
  return olive * 3 + diff;
}

/// 결을 입힐 자리: 메운 픽셀을 3px 넓히되 헤어가 있는 곳만(얼굴로 번지지 않게).
Set<int> _texRegion(Rgba fill, Rgba layer) {
  final out = <int>{};
  for (var y = 0; y < 1024; y++) {
    for (var x = 0; x < 512; x++) {
      if (fill.bytes[(y * 512 + x) * 4] < 128) continue;
      for (var dy = -3; dy <= 3; dy++) {
        for (var dx = -3; dx <= 3; dx++) {
          final nx = x + dx, ny = y + dy;
          if (nx < 0 || nx >= 512 || ny < 0 || ny >= 1024) continue;
          if (layer.a(nx, ny) > 0) out.add(ny * 512 + nx);
        }
      }
    }
  }
  return out;
}

/// 정사각형 자르기 상자(최소 160px, 여백 48px).
Rect _squareBox(Set<int> px) {
  var x0 = 512, y0 = 1024, x1 = 0, y1 = 0;
  for (final i in px) {
    x0 = x0 < i % 512 ? x0 : i % 512;
    x1 = x1 > i % 512 ? x1 : i % 512;
    y0 = y0 < i ~/ 512 ? y0 : i ~/ 512;
    y1 = y1 > i ~/ 512 ? y1 : i ~/ 512;
  }
  var side = (x1 - x0 > y1 - y0 ? x1 - x0 : y1 - y0) + 96;
  if (side < 160) side = 160;
  final left = ((x0 + x1) / 2 - side / 2).clamp(0.0, 512.0 - side);
  final top = ((y0 + y1) / 2 - side / 2).clamp(0.0, 1024.0 - side);
  return Rect.fromLTWH(left, top, side.toDouble(), side.toDouble());
}

Future<ui.Image> _scale(ui.Image src, Rect from, int w, int h, {bool white = true}) async {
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
    from,
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    Paint()..filterQuality = FilterQuality.high,
  );
  return rec.endRecording().toImage(w, h);
}

/// 헤어 파일에 남아 있는 흰 조각(예전 그림의 속옷 등)을 지웁니다. 머리카락과 이어져 있어도
/// 흰 픽셀끼리 이어진 덩어리가 300px 이상이면 머리 하이라이트가 아니라 조각으로 보고 지우고,
/// 그 둘레 3px 안의 채도 낮은 회색 윤곽선도 함께 지웁니다.
void _dropWhiteChunks(Uint8List px) {
  bool white(int i) =>
      px[i * 4 + 3] > 20 && 0.3 * px[i * 4] + 0.59 * px[i * 4 + 1] + 0.11 * px[i * 4 + 2] > 215;
  final seen = Uint8List(512 * 1024);
  final drop = <int>[];
  for (var start = 0; start < 512 * 1024; start++) {
    if (seen[start] == 1 || !white(start)) continue;
    final comp = <int>[start];
    seen[start] = 1;
    for (var k = 0; k < comp.length; k++) {
      final x = comp[k] % 512, y = comp[k] ~/ 512;
      for (final (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]) {
        if (nx < 0 || nx >= 512 || ny < 0 || ny >= 1024) continue;
        final j = ny * 512 + nx;
        if (seen[j] == 1 || !white(j)) continue;
        seen[j] = 1;
        comp.add(j);
      }
    }
    if (comp.length >= 300) drop.addAll(comp);
  }
  final rim = <int>{};
  for (final i in drop) {
    final x = i % 512, y = i ~/ 512;
    for (var dy = -3; dy <= 3; dy++) {
      for (var dx = -3; dx <= 3; dx++) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || nx >= 512 || ny < 0 || ny >= 1024) continue;
        final j = ny * 512 + nx;
        final r = px[j * 4], g = px[j * 4 + 1], b = px[j * 4 + 2];
        final hi = r > g ? (r > b ? r : b) : (g > b ? g : b);
        final lo = r < g ? (r < b ? r : b) : (g < b ? g : b);
        if (hi - lo < 30) rim.add(j);
      }
    }
  }
  for (final i in [...drop, ...rim]) {
    px.fillRange(i * 4, i * 4 + 4, 0);
  }
}

int _topRow(Rgba h) {
  for (var y = 0; y < 1024; y++) {
    for (var x = 0; x < 512; x++) {
      if (h.a(x, y) > 128) return y;
    }
  }
  return 1024;
}

/// 뒷모습 헤어가 캔버스 맨 위에서 잘려 있으면(맨 윗줄에 20px 넘게 걸침) 위쪽 [_crownRows]줄을
/// 아래로 눌러 정수리를 둥글게 만듭니다. 가운데 꼭대기는 앞모습 꼭대기 높이(-6px)에, 양옆은 더
/// 아래에 오도록 줄마다 세로로 다시 뽑습니다. [_crownRows] 아래는 그대로라 목·어깨 위치는 안 바뀝니다.
const _crownRows = 170;

Rgba _roundCrown(Rgba hair, int frontTop) {
  var a = 512, b = -1;
  for (var x = 0; x < 512; x++) {
    if (hair.a(x, 0) > 128) {
      if (x < a) a = x;
      b = x;
    }
  }
  if (b - a < 20) return hair;
  // 둥근 지붕의 폭: 위쪽 80줄 중 가장 넓은 곳(어깨처럼 튀어나온 데까지 매끈하게 덮도록).
  for (var y = 1; y < 80; y++) {
    for (var x = 0; x < 512; x++) {
      if (hair.a(x, y) > 128) {
        if (x < a) a = x;
        if (x > b) b = x;
      }
    }
  }
  final cx = (a + b) / 2, hw = (b - a) / 2 + 1;
  final s = (frontTop - 6).clamp(6, 30).toDouble();
  final depth = hw * 0.9;
  final px = Uint8List.fromList(hair.bytes);
  for (var x = 0; x < 512; x++) {
    final u = ((x - cx) / hw).abs().clamp(0.0, 1.0);
    final t = s + depth * (1 - sqrt(1 - u * u)); // 이 열의 새 꼭대기(타원)
    for (var y = 0; y < _crownRows; y++) {
      final i = (y * 512 + x) * 4;
      if (y + 1 <= t) {
        px.fillRange(i, i + 4, 0);
        continue;
      }
      // y ∈ [t, _crownRows) → 원본 [0, _crownRows)
      final sy = (y - t) / (_crownRows - t) * _crownRows;
      final y0 = sy.floor().clamp(0, _crownRows - 1), y1 = (y0 + 1).clamp(0, _crownRows - 1);
      final f = sy - y0;
      final j0 = (y0 * 512 + x) * 4, j1 = (y1 * 512 + x) * 4;
      // 미리 곱한 값으로 섞어야 투명 쪽 색이 번지지 않습니다.
      final a0 = hair.bytes[j0 + 3] * (1 - f), a1 = hair.bytes[j1 + 3] * f;
      var alpha = a0 + a1;
      for (var k = 0; k < 3; k++) {
        px[i + k] = alpha == 0
            ? 0
            : ((hair.bytes[j0 + k] * a0 + hair.bytes[j1 + k] * a1) / alpha).round();
      }
      if (y < t) alpha *= 1 - (t - y); // 새 꼭대기 줄은 걸친 만큼만(계단 방지)
      px[i + 3] = alpha.round().clamp(0, 255);
    }
  }
  return Rgba(512, 1024, px);
}

// ── 뒷모습 다시 짜기: 원본 뒷모습이 머리 윗부분 없이 잘려 그려진 스타일은, 잘 그려진 다른 스타일의
// 뒷머리(정수리)를 색만 맞춰 가져와 원본의 아래쪽 머리카락과 이어 붙입니다.

const _graftDonor = {
  'long_straight': 'short_straight',
  'high_ponytail': 'short_straight',
  'half_up': 'long_scurl',
};
final _backGraft = <String, Rgba Function(Rgba, Rgba)>{
  'long_straight': _graftLongStraight,
  'high_ponytail': _graftHighPonytail,
  'half_up': (hair, donor) => _graftCrown(donor, hair, 120, 95, 135),
};

/// 긴 생머리: 단발 생머리의 정수리를 (256,120)을 기준으로 0.77배 줄여(폭이 긴 생머리 줄기와 같아짐)
/// 위에 두고, y 95~135에서 원본 줄기로 서서히 넘깁니다.
Rgba _graftLongStraight(Rgba hair, Rgba donor) {
  final crown = _scaleAbout(_matchColor(donor, hair), 256, 120, 0.77);
  return _crossfade(crown, hair, 95, 135);
}

/// 일반형: 기준 줄 [row]에서 받는 쪽과 폭이 같아지도록 정수리를 줄이고(가로 가운데 기준),
/// [y0]~[y1]에서 원본으로 넘깁니다.
Rgba _graftCrown(Rgba donor, Rgba hair, int row, int y0, int y1) {
  (int, int) span(Rgba im) {
    var a = 512, b = -1;
    for (var x = 0; x < 512; x++) {
      if (im.a(x, row) > 128) {
        if (x < a) a = x;
        b = x;
      }
    }
    return (a, b);
  }

  final (da, db) = span(donor);
  final (ha, hb) = span(hair);
  final scale = (hb - ha) / (db - da);
  final moved = _shiftX(donor, ((ha + hb) - (da + db)) / 2);
  final crown = _scaleAbout(_matchColor(moved, hair), (ha + hb) / 2, row.toDouble(), scale);
  return _crossfade(crown, hair, y0, y1);
}

/// 가로로 dx만큼 옮기기.
Rgba _shiftX(Rgba src, double dx) {
  final px = Uint8List(src.bytes.length);
  final d = dx.round();
  for (var y = 0; y < 1024; y++) {
    for (var x = 0; x < 512; x++) {
      final sx = x - d;
      if (sx < 0 || sx >= 512) continue;
      final i = (y * 512 + x) * 4, j = (y * 512 + sx) * 4;
      px.setRange(i, i + 4, src.bytes, j);
    }
  }
  return Rgba(512, 1024, px);
}

/// 하이 포니테일: 단발 생머리의 뒷머리를 (256,110) 기준 0.63배로 줄여 머리에 붙은 매끈한 뒷머리로 두고
// (머리를 묶어 당긴 모양), 원본의 늘어진 꼬리(y 60 아래)를 그 위에 겹칩니다.
Rgba _graftHighPonytail(Rgba hair, Rgba donor) {
  final base = _scaleAbout(_matchColor(donor, hair), 256, 110, 0.63);
  final px = Uint8List.fromList(base.bytes);
  // 꼬리는 y 60부터(정수리 아래 묶은 자리), 윗부분 40줄은 폭을 45%→100%로 좁혀 묶인 듯 모이게.
  const from = 60, pinch = 40, fade = 8;
  for (var y = from; y < 1024; y++) {
    int? a, b;
    for (var x = 0; x < 512; x++) {
      if (hair.bytes[(y * 512 + x) * 4 + 3] > 128) {
        a ??= x;
        b = x;
      }
    }
    if (a == null) continue;
    final cx = (a + b!) / 2;
    final sc = 0.45 + 0.55 * ((y - from) / pinch).clamp(0.0, 1.0);
    final f = ((y - from + 1) / fade).clamp(0.0, 1.0);
    for (var x = 0; x < 512; x++) {
      final sx = cx + (x - cx) / sc;
      final x0 = sx.floor();
      if (x0 < 0 || x0 >= 511) continue;
      final fx = sx - x0;
      final j0 = (y * 512 + x0) * 4, j1 = j0 + 4;
      final w0 = hair.bytes[j0 + 3] * (1 - fx), w1 = hair.bytes[j1 + 3] * fx;
      final sa = (w0 + w1) / 255 * f;
      if (sa <= 0) continue;
      final i = (y * 512 + x) * 4;
      final da = px[i + 3] / 255;
      final oa = sa + da * (1 - sa);
      for (var k = 0; k < 3; k++) {
        final c = (hair.bytes[j0 + k] * w0 + hair.bytes[j1 + k] * w1) / (w0 + w1);
        px[i + k] = ((c * sa + px[i + k] * da * (1 - sa)) / oa).round();
      }
      px[i + 3] = (oa * 255).round();
    }
  }
  return Rgba(512, 1024, px);
}

/// 색 맞추기: 불투명 픽셀의 채널별 평균·표준편차를 목표 그림에 맞춥니다(명암은 유지).
Rgba _matchColor(Rgba src, Rgba target) {
  List<(double, double)> stats(Rgba im) {
    final s = List.filled(3, 0.0), q = List.filled(3, 0.0);
    var n = 0;
    for (var i = 0; i < im.bytes.length; i += 4) {
      if (im.bytes[i + 3] < 230) continue;
      n++;
      for (var k = 0; k < 3; k++) {
        s[k] += im.bytes[i + k];
        q[k] += im.bytes[i + k] * im.bytes[i + k];
      }
    }
    return [for (var k = 0; k < 3; k++) (s[k] / n, sqrt(q[k] / n - (s[k] / n) * (s[k] / n)))];
  }

  final a = stats(src), b = stats(target);
  final px = Uint8List.fromList(src.bytes);
  for (var i = 0; i < px.length; i += 4) {
    if (px[i + 3] == 0) continue;
    for (var k = 0; k < 3; k++) {
      px[i + k] = ((px[i + k] - a[k].$1) * b[k].$2 / a[k].$2 + b[k].$1).round().clamp(0, 255);
    }
  }
  return Rgba(512, 1024, px);
}

/// (cx, cy)를 기준으로 scale배(양선형, 미리 곱한 값으로 섞기).
Rgba _scaleAbout(Rgba src, double cx, double cy, double scale) {
  final px = Uint8List(src.bytes.length);
  for (var y = 0; y < 1024; y++) {
    for (var x = 0; x < 512; x++) {
      final sx = cx + (x - cx) / scale, sy = cy + (y - cy) / scale;
      final x0 = sx.floor(), y0 = sy.floor();
      final fx = sx - x0, fy = sy - y0;
      final acc = [0.0, 0.0, 0.0, 0.0];
      for (final (dx, dy, w) in [
        (0, 0, (1 - fx) * (1 - fy)),
        (1, 0, fx * (1 - fy)),
        (0, 1, (1 - fx) * fy),
        (1, 1, fx * fy),
      ]) {
        final nx = x0 + dx, ny = y0 + dy;
        if (nx < 0 || nx >= 512 || ny < 0 || ny >= 1024 || w == 0) continue;
        final j = (ny * 512 + nx) * 4;
        final a = src.bytes[j + 3] * w;
        acc[0] += src.bytes[j] * a;
        acc[1] += src.bytes[j + 1] * a;
        acc[2] += src.bytes[j + 2] * a;
        acc[3] += a;
      }
      final i = (y * 512 + x) * 4;
      if (acc[3] < 0.5) continue;
      for (var k = 0; k < 3; k++) {
        px[i + k] = (acc[k] / acc[3]).round();
      }
      px[i + 3] = acc[3].round().clamp(0, 255);
    }
  }
  return Rgba(512, 1024, px);
}

/// y0 위는 top, y1 아래는 bottom, 사이는 섞기(미리 곱한 값으로).
Rgba _crossfade(Rgba top, Rgba bottom, int y0, int y1) {
  final px = Uint8List(top.bytes.length);
  for (var y = 0; y < 1024; y++) {
    final t = ((y - y0) / (y1 - y0)).clamp(0.0, 1.0);
    for (var x = 0; x < 512; x++) {
      final i = (y * 512 + x) * 4;
      // 섞는 구간의 앞쪽(t<0.7)에서는 위 그림 윤곽 밖의 원본을 쓰지 않습니다(반투명 유령 방지).
      if (t > 0 && t < 0.7 && top.bytes[i + 3] == 0) continue;
      final a0 = top.bytes[i + 3] * (1 - t), a1 = bottom.bytes[i + 3] * t;
      final a = a0 + a1;
      if (a < 0.5) continue;
      for (var k = 0; k < 3; k++) {
        px[i + k] = ((top.bytes[i + k] * a0 + bottom.bytes[i + k] * a1) / a).round();
      }
      px[i + 3] = a.round().clamp(0, 255);
    }
  }
  return Rgba(512, 1024, px);
}
