import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import 'local_file_image.dart';

/// 기록에 붙은 사진: 사용자가 첨부한 사진(base64 또는 기기에 저장된 파일) 또는 앱에 들어 있는 예시 사진(asset).
///
/// 기록마다 한 번만 만들어 둡니다. 화면이 다시 그려질 때마다 base64를 풀면 새 바이트가 생겨
/// 이미지 캐시가 맞지 않고, 사진을 매번 다시 디코딩하게 됩니다(스크롤·넘김이 버벅이는 원인).
ImageProvider? sprayPhotoImage(SprayLog log) {
  final cached = _photoImages[log];
  if (cached != null) return cached;
  ImageProvider? image;
  final bytes = decodePhotoBase64(log.photoBase64);
  if (bytes != null) {
    image = MemoryImage(bytes);
  } else if (log.photoFile case final path?) {
    image = localFileImage(path);
  } else if (log.photoAsset case final asset? when asset.isNotEmpty) {
    image = AssetImage(asset);
  }
  if (image != null) _photoImages[log] = image;
  return image;
}

final _photoImages = Expando<ImageProvider>('sprayPhotoImage');

/// 갤러리 또는 카메라에서 사진을 고르고, 기기·웹 모두에서 안전하게 저장할 수 있는
/// base64 문자열로 돌려줍니다. 취소하거나 실패하면 null.
Future<String?> pickSprayPhotoBase64(ImageSource source) async {
  try {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      maxWidth: 900,
      maxHeight: 900,
      imageQuality: 72,
    );
    if (file == null) return null;
    final raw = await file.readAsBytes();
    if (raw.isEmpty) return null;

    // 웹 등 일부 환경에서 원본 그대로 들어온 큰 이미지는 640px로 축소해 저장 용량을 지킵니다.
    final optimized = raw.lengthInBytes > 320 * 1024 ? await _shrinkImage(raw) : raw;
    return base64Encode(optimized);
  } catch (_) {
    return null;
  }
}

Future<Uint8List> _shrinkImage(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 640);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    if (data == null) return bytes;
    final shrunk = data.buffer.asUint8List();
    return shrunk.lengthInBytes < bytes.lengthInBytes ? shrunk : bytes;
  } catch (_) {
    return bytes;
  }
}

/// base64 사진 문자열을 바이트로 안전하게 복원합니다.
Uint8List? decodePhotoBase64(String? encoded) {
  if (encoded == null || encoded.isEmpty) return null;
  try {
    return base64Decode(encoded);
  } catch (_) {
    return null;
  }
}
