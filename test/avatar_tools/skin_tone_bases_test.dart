import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../avatar_check/avatar_checks.dart';
import '../avatar_check/mannequin_spec.dart';

/// 민머리 기준 마네킹(`bald_*`)에서 피부톤별 베이스를 만듭니다. 색만 바꾸고 윤곽(알파)은
/// 그대로 두므로, 모든 톤의 베이스가 픽셀 단위로 같은 윤곽을 가집니다.
///
/// `SKIN_TONE_REF=<예전 베이스 폴더> flutter test test/avatar_tools/skin_tone_bases_test.dart`
/// → 예전 베이스의 정강이 평균색을 목표 색으로 재서 `tool/avatar/mannequin/base_<톤>_<마네킹>.png` 생성.
final _ref = Platform.environment['SKIN_TONE_REF'];

///
/// `SKIN_TONE_FACES=<예전 얼굴 그림 폴더>`를 함께 주면, 서양·흑인 톤 앞모습의 얼굴(눈·코·입)을
/// 예전 얼굴 그림에서 얼굴 타원만 잘라 옮겨 심습니다. 예전 그림의 머리카락·귀걸이·셔츠 깃은
/// 타원 밖이라 들어오지 않습니다(그래서 헤어 레이어를 그대로 쓸 수 있음).
final _faces = Platform.environment['SKIN_TONE_FACES'];

/// 얼굴 타원(중심 x, 중심 y, 반지름 x, 반지름 y)과 턱 높이. 귀와 턱 윤곽선은 건드리지 않습니다.
const _faceOval = {
  'female': (256.0, 130.0, 38.0, 40.0, 158),
  'male': (256.0, 128.0, 39.0, 42.0, 164),
};

/// 얼굴 타원 가장자리 6px에서 서서히 섞는 가중치(0 = 바깥, 1 = 안쪽).
double _faceWeight(String gender, int x, int y) {
  final (cx, cy, rx, ry, chin) = _faceOval[gender]!;
  if (y > chin) return 0;
  final d = math.sqrt(math.pow((x - cx) / rx, 2) + math.pow((y - cy) / ry, 2));
  if (d >= 1) return 0;
  final inside = math.min((1 - d) * math.min(rx, ry), (chin - y).toDouble());
  return (inside / 6).clamp(0.0, 1.0);
}

/// 384×768 예전 얼굴 그림을 앱처럼 512×1024로 늘려 읽습니다.
Future<Rgba> _readScaled(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final src = (await codec.getNextFrame()).image;
  final rec = ui.PictureRecorder();
  Canvas(rec).drawImageRect(
    src,
    Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
    const Rect.fromLTWH(0, 0, 512, 1024),
    Paint()..filterQuality = FilterQuality.high,
  );
  final img = await rec.endRecording().toImage(512, 1024);
  final data = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  return Rgba(512, 1024, data!.buffer.asUint8List());
}

/// 얼굴 타원 안쪽(가중치 1)의 맨살 평균색(어두운 이목구비·하이라이트 제외).
List<double> _faceSkin(Rgba img, String gender) {
  final lum = <(double, int)>[];
  for (var y = 60; y < 200; y++) {
    for (var x = 200; x < 312; x++) {
      if (_faceWeight(gender, x, y) < 1 || !img.on(x, y, 250)) continue;
      lum.add((0.3 * img.r(x, y) + 0.59 * img.g(x, y) + 0.11 * img.b(x, y), y * 512 + x));
    }
  }
  lum.sort((a, b) => a.$1.compareTo(b.$1));
  final mid = lum.sublist((lum.length * 0.4).round(), (lum.length * 0.9).round());
  final acc = [0.0, 0.0, 0.0];
  for (final (_, i) in mid) {
    acc[0] += img.bytes[i * 4];
    acc[1] += img.bytes[i * 4 + 1];
    acc[2] += img.bytes[i * 4 + 2];
  }
  return [for (final v in acc) v / mid.length];
}

/// [out](새 베이스)의 얼굴 타원에 예전 얼굴을 색을 맞춰 옮겨 심습니다. 알파는 그대로.
void _transplantFace(Uint8List out, Rgba face, String gender) {
  final base = Rgba(512, 1024, out);
  final from = _faceSkin(face, gender), to = _faceSkin(base, gender);
  for (var y = 60; y < 200; y++) {
    for (var x = 200; x < 312; x++) {
      final t = _faceWeight(gender, x, y);
      if (t == 0 || face.a(x, y) < 250) continue;
      final i = (y * 512 + x) * 4;
      for (var k = 0; k < 3; k++) {
        final moved = (face.bytes[i + k] * to[k] / from[k]).clamp(0, 255);
        out[i + k] = (out[i + k] + (moved - out[i + k]) * t).round();
      }
    }
  }
}

const _tones = ['asian', 'western', 'black'];

/// 앱 견본색 비: 로지 페어 #FCE2D8 ÷ 아이보리 #F6D9C4 (lib/data/avatar.dart, 아바타 브랜치).
const _westernOverAsian = [252 / 246, 226 / 217, 216 / 196];

Future<Rgba> _read(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  return Rgba(image.width, image.height, data!.buffer.asUint8List());
}

Future<void> _write(String path, Rgba img) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(premultiplied(img.bytes));
  final desc = ui.ImageDescriptor.raw(
    buffer,
    width: img.width,
    height: img.height,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final image = (await (await desc.instantiateCodec()).getNextFrame()).image;
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

/// 정강이 구역 안쪽의 밝은 맨살(윤곽선·그림자 제외) 평균색.
List<double> _shinSkin(Rgba img, Mannequin m) {
  final zones = zoneMap(img, m);
  final px = zonePixels(zones, img.width, Zone.shin, inset: 4);
  final lum = <(double, int)>[];
  for (final i in px) {
    final x = i % img.width, y = i ~/ img.width;
    if (!img.on(x, y, 250)) continue;
    lum.add((0.3 * img.r(x, y) + 0.59 * img.g(x, y) + 0.11 * img.b(x, y), i));
  }
  lum.sort((a, b) => a.$1.compareTo(b.$1));
  // 가운데 60%만(어두운 선과 하이라이트 빼기)
  final mid = lum.sublist((lum.length * 0.2).round(), (lum.length * 0.8).round());
  final acc = [0.0, 0.0, 0.0];
  for (final (_, i) in mid) {
    final x = i % img.width, y = i ~/ img.width;
    acc[0] += img.r(x, y);
    acc[1] += img.g(x, y);
    acc[2] += img.b(x, y);
  }
  return [for (final v in acc) v / mid.length];
}

String _hex(List<double> c) =>
    '#${c.map((v) => v.round().toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';

void main() {
  test('피부톤별 베이스 만들기', () async {
    final report = StringBuffer();
    for (final m in Mannequin.all) {
      final bald = await _read('tool/avatar/mannequin/bald_${m.id}.png');
      final from = _shinSkin(bald, m);
      for (final tone in _tones) {
        final gender = m.id.split('_')[0];
        // 예전 베이스는 뒷모습 색이 앞모습과 달라서(흑인 톤은 더 밝고, 서양 톤은 동양 톤 그대로),
        // 앞모습 색을 앞뒤 공통 목표로 씁니다.
        final front = Mannequin.of(male: gender == 'male', back: false);
        // 서양 톤: 예전 베이스는 동양 톤과 거의 같았습니다. 앱 견본색의 차이(로지 페어 ÷ 아이보리)를
        // 동양 톤 맨살 색에 곱해 분홍빛을 살립니다.
        final List<double> to;
        if (tone == 'western') {
          final asian = _shinSkin(await _read('$_ref/${gender}_asian_front.png'), front);
          to = [for (var k = 0; k < 3; k++) math.min(255.0, asian[k] * _westernOverAsian[k])];
        } else {
          to = _shinSkin(await _read('$_ref/${gender}_${tone}_front.png'), front);
        }
        // 어두운 톤은 색만 곱하면 윤곽선·명암이 피부에 묻힙니다. 어두워지는 만큼 대비를
        // 키웁니다(밝기 비 0.45면 감마 약 1.3).
        double lum(List<double> c) => 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2];
        final gamma = 1 + 0.6 * math.max(0, 1 - lum(to) / lum(from));
        final out = Uint8List.fromList(bald.bytes);
        for (var i = 0; i < out.length; i += 4) {
          if (out[i + 3] == 0) continue;
          for (var k = 0; k < 3; k++) {
            final rel = math.pow(out[i + k] / from[k], gamma);
            out[i + k] = (to[k] * rel).round().clamp(0, 255);
          }
        }
        // 윤곽 가장자리(투명과 맞닿은 픽셀)는 밝아지지 않게 둡니다. 밝은 톤에서는 가장자리가
        // 거의 흰색이 되어 흰 배경 위에서 윤곽이 흐려집니다(검사기 "흰 테두리").
        for (var y = 1; y < 1023; y++) {
          for (var x = 1; x < 511; x++) {
            final i = (y * 512 + x) * 4;
            if (out[i + 3] <= 128) continue;
            final edge = [i - 4, i + 4, i - 2048, i + 2048].any((j) => bald.bytes[j + 3] <= 128);
            if (!edge) continue;
            for (var k = 0; k < 3; k++) {
              out[i + k] = math.min(out[i + k], bald.bytes[i + k]);
            }
          }
        }
        if (_faces != null && tone != 'asian' && !m.id.endsWith('back')) {
          _transplantFace(out, await _readScaled('$_faces/${tone}_${gender}_front.png'), gender);
        }
        final result = Rgba(bald.width, bald.height, out);
        await _write('tool/avatar/mannequin/base_${tone}_${m.id}.png', result);
        final got = _shinSkin(result, m);
        report.writeln('${m.id} $tone: 목표 ${_hex(to)} → 결과 ${_hex(got)} (원본 마네킹 ${_hex(from)})');
        for (var k = 0; k < 3; k++) {
          expect((got[k] - to[k]).abs(), lessThan(6), reason: '${m.id} $tone 채널 $k');
        }
        // 윤곽은 마네킹과 같아야 합니다.
        for (var i = 3; i < out.length; i += 4) {
          expect(out[i], bald.bytes[i]);
        }
      }
    }
    // ignore: avoid_print
    print(report);
  }, skip: _ref == null);
}
