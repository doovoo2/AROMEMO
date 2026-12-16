import 'dart:typed_data';

/// JPEG에서 촬영 위치(GPS)·기기 이름 같은 부가 정보를 지웁니다. 그림은 다시 압축하지 않습니다.
///
/// 사진이 옆으로 눕지 않도록 회전 값만 남기고, 색을 정하는 정보(ICC·Adobe)는 그대로 둡니다.
/// JPEG가 아니거나 구조를 끝까지 읽지 못하면 [bytes]를 그대로 돌려줍니다.
Uint8List stripJpegMetadata(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return bytes;
  final out = BytesBuilder(copy: false);
  var orientation = 1;
  var removed = false;
  var at = 2;
  while (true) {
    if (at + 4 > bytes.length || bytes[at] != 0xFF) return bytes;
    final marker = bytes[at + 1];
    if (marker == 0xFF) {
      at++; // 채움 바이트
      continue;
    }
    if (marker == 0xDA) break; // 여기부터는 그림 데이터
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD9)) return bytes;
    final end = at + 2 + ((bytes[at + 2] << 8) | bytes[at + 3]);
    if (end < at + 4 || end > bytes.length) return bytes;
    // APP1(EXIF·XMP), APP13(IPTC), COM(설명)
    if (marker == 0xE1 || marker == 0xED || marker == 0xFE) {
      removed = true;
      if (marker == 0xE1) {
        orientation = _orientation(Uint8List.sublistView(bytes, at + 4, end)) ?? orientation;
      }
    } else {
      out.add(Uint8List.sublistView(bytes, at, end));
    }
    at = end;
  }
  if (!removed) return bytes;
  final segments = out.takeBytes();
  // JFIF(APP0)는 맨 앞에 있어야 하므로 회전 값은 그 뒤에 넣습니다.
  final head = segments.length >= 4 && segments[1] == 0xE0
      ? 2 + ((segments[2] << 8) | segments[3])
      : 0;
  return (BytesBuilder(copy: false)
        ..add(const [0xFF, 0xD8])
        ..add(Uint8List.sublistView(segments, 0, head))
        ..add(orientation == 1 ? const [] : _orientationOnly(orientation))
        ..add(Uint8List.sublistView(segments, head))
        ..add(Uint8List.sublistView(bytes, at)))
      .takeBytes();
}

/// APP1 내용에서 회전 값(1~8)을 읽습니다. EXIF가 아니거나 값이 없으면 null.
int? _orientation(Uint8List app1) {
  const header = [0x45, 0x78, 0x69, 0x66, 0, 0]; // "Exif\0\0"
  if (app1.length < 14) return null;
  for (var i = 0; i < header.length; i++) {
    if (app1[i] != header[i]) return null;
  }
  final tiff = ByteData.sublistView(app1, 6);
  final endian = switch (tiff.getUint16(0)) {
    0x4949 => Endian.little,
    0x4D4D => Endian.big,
    _ => null,
  };
  if (endian == null) return null;
  final ifd = tiff.getUint32(4, endian);
  if (ifd + 2 > tiff.lengthInBytes) return null;
  final count = tiff.getUint16(ifd, endian);
  for (var i = 0; i < count; i++) {
    final entry = ifd + 2 + i * 12;
    if (entry + 12 > tiff.lengthInBytes) return null;
    if (tiff.getUint16(entry, endian) != 0x0112) continue;
    final value = tiff.getUint16(entry + 8, endian);
    return value >= 1 && value <= 8 ? value : null;
  }
  return null;
}

/// 회전 값만 든 EXIF.
List<int> _orientationOnly(int value) => [
  0xFF, 0xE1, 0x00, 0x22, // APP1, 길이 34
  0x45, 0x78, 0x69, 0x66, 0x00, 0x00, // "Exif\0\0"
  0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08, // big-endian TIFF, 첫 IFD는 8
  0x00, 0x01, // 항목 1개
  0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, value, 0x00, 0x00, // 회전
  0x00, 0x00, 0x00, 0x00, // 다음 IFD 없음
];
