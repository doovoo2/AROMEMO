import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fragrance_diary/pixel/pixel_raster.dart';

// 도트 그림을 눈으로 검수할 때만 쓰는 작은 PNG 인코더(테스트 전용).

final _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
  }
  return c;
});

int _crc(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >>> 8);
  }
  return c ^ 0xFFFFFFFF;
}

List<int> _u32(int v) => [(v >>> 24) & 0xFF, (v >>> 16) & 0xFF, (v >>> 8) & 0xFF, v & 0xFF];

/// 가장 가까운 픽셀로 [scale]배 확대한 PNG.
Uint8List encodePng(PixelImage img, {int scale = 1, int background = 0xFFFFFFFF}) {
  final w = img.width * scale;
  final h = img.height * scale;
  final raw = Uint8List(h * (w * 4 + 1));
  var o = 0;
  for (var y = 0; y < h; y++) {
    raw[o++] = 0;
    for (var x = 0; x < w; x++) {
      var c = img.pixels[(y ~/ scale) * img.width + (x ~/ scale)];
      final a = c >>> 24;
      if (a < 255) c = mixArgb(background, c | 0xFF000000, a / 255);
      raw[o++] = (c >> 16) & 0xFF;
      raw[o++] = (c >> 8) & 0xFF;
      raw[o++] = c & 0xFF;
      raw[o++] = 0xFF;
    }
  }
  final out = BytesBuilder();
  out.add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    out
      ..add(_u32(data.length))
      ..add(body)
      ..add(_u32(_crc(body)));
  }

  chunk('IHDR', [..._u32(w), ..._u32(h), 8, 6, 0, 0, 0]);
  chunk('IDAT', zlib.encode(raw));
  chunk('IEND', const []);
  return out.takeBytes();
}

/// 투명도가 있는 난수 픽셀 PNG. 사진 압축 테스트에서 1MB 초과 입력을 만듭니다.
Uint8List encodeRandomTransparentPng(int width, int height, {int seed = 8128}) {
  final random = math.Random(seed);
  final raw = Uint8List(height * (width * 4 + 1));
  var offset = 0;
  for (var y = 0; y < height; y++) {
    raw[offset++] = 0;
    for (var x = 0; x < width; x++) {
      raw[offset++] = random.nextInt(256);
      raw[offset++] = random.nextInt(256);
      raw[offset++] = random.nextInt(256);
      raw[offset++] = random.nextInt(256);
    }
  }
  final out = BytesBuilder();
  out.add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    out
      ..add(_u32(data.length))
      ..add(body)
      ..add(_u32(_crc(body)));
  }

  chunk('IHDR', [..._u32(width), ..._u32(height), 8, 6, 0, 0, 0]);
  chunk('IDAT', zlib.encode(raw));
  chunk('IEND', const []);
  return out.takeBytes();
}

/// 여러 장을 격자로 붙입니다.
PixelImage contactSheet(
  List<PixelImage> tiles,
  int cols, {
  int gap = 4,
  int background = 0xFFF4EEF0,
}) {
  final tw = tiles.map((t) => t.width).reduce(math.max);
  final th = tiles.map((t) => t.height).reduce(math.max);
  final rows = (tiles.length + cols - 1) ~/ cols;
  final sheet = PixelImage(cols * (tw + gap) + gap, rows * (th + gap) + gap);
  sheet.pixels.fillRange(0, sheet.pixels.length, background);
  for (var i = 0; i < tiles.length; i++) {
    final t = tiles[i];
    final ox = gap + (i % cols) * (tw + gap);
    final oy = gap + (i ~/ cols) * (th + gap);
    for (var y = 0; y < t.height; y++) {
      for (var x = 0; x < t.width; x++) {
        final c = t.pixels[y * t.width + x];
        final a = c >>> 24;
        if (a == 0) continue;
        sheet.blend(ox + x, oy + y, c, a / 255);
      }
    }
  }
  return sheet;
}
