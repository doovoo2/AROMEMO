import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import '../avatar_check/avatar_checks.dart';
import '../avatar_check/mannequin_spec.dart';

/// 민머리 기준 마네킹(`bald_*`)에서 피부톤별 베이스를 만듭니다. 색만 바꾸고 윤곽(알파)은
/// 그대로 두므로, 모든 톤의 베이스가 픽셀 단위로 같은 윤곽을 가집니다.
///
/// `SKIN_TONE_REF=<예전 베이스 폴더> flutter test test/avatar_tools/skin_tone_bases_test.dart`
/// → 예전 베이스의 정강이 평균색을 목표 색으로 재서 `tool/avatar/mannequin/base_<톤>_<마네킹>.png` 생성.
final _ref = Platform.environment['SKIN_TONE_REF'];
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
  final buffer = await ui.ImmutableBuffer.fromUint8List(img.bytes);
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
