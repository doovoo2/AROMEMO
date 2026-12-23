import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

// 테스트용 PNG를 만드는 작은 인코더.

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
