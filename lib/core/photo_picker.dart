import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import 'jpeg_metadata.dart';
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

/// 사용자가 고른 사진의 처리 결과. 취소와 크기 초과 거부는 서로 다른 상태입니다.
enum PhotoPickStatus { attached, cancelled, rejected, failed }

class PhotoPickResult {
  const PhotoPickResult(this.status, {this.base64});

  final PhotoPickStatus status;
  final String? base64;
}

/// 갤러리 또는 카메라에서 사진을 골라 저장 가능한 base64로 돌려줍니다.
Future<PhotoPickResult> pickSprayPhotoBase64(ImageSource source) async {
  try {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      maxWidth: 900,
      maxHeight: 900,
      imageQuality: 72,
    );
    if (file == null) return const PhotoPickResult(PhotoPickStatus.cancelled);
    return await processPickedPhotoBytes(await file.readAsBytes());
  } catch (_) {
    return const PhotoPickResult(PhotoPickStatus.failed);
  }
}

/// 선택된 바이트를 한도에 맞추거나, 줄일 수 없으면 거부 결과를 돌려줍니다.
Future<PhotoPickResult> processPickedPhotoBytes(Uint8List? bytes) async {
  if (bytes == null) return const PhotoPickResult(PhotoPickStatus.cancelled);
  if (bytes.isEmpty) return const PhotoPickResult(PhotoPickStatus.failed);
  final optimized = await shrinkPngPhotoToLimit(stripJpegMetadata(bytes));
  if (optimized == null) return const PhotoPickResult(PhotoPickStatus.rejected);
  return PhotoPickResult(PhotoPickStatus.attached, base64: base64Encode(optimized));
}

/// 1MB가 넘는 PNG를 긴 변 640 → 512 → 400px로 줄입니다. 사진은 키우지 않습니다.
/// JPEG/WebP는 새 인코더 없이 재압축할 수 없으므로 null을 돌려줍니다.
Future<Uint8List?> shrinkPngPhotoToLimit(Uint8List bytes) async {
  if (bytes.length <= SprayLog.maxPhotoBytes) return bytes;
  if (bytes.length < 8 ||
      bytes[0] != 0x89 ||
      bytes[1] != 0x50 ||
      bytes[2] != 0x4E ||
      bytes[3] != 0x47 ||
      bytes[4] != 0x0D ||
      bytes[5] != 0x0A ||
      bytes[6] != 0x1A ||
      bytes[7] != 0x0A) {
    return null;
  }

  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final longestSide = math.max(descriptor.width, descriptor.height);
        for (final targetSide in const [640, 512, 400]) {
          if (longestSide <= targetSide) continue;
          final scale = targetSide / longestSide;
          final targetWidth = math.max(1, (descriptor.width * scale).round());
          final targetHeight = math.max(1, (descriptor.height * scale).round());
          final codec = await descriptor.instantiateCodec(
            targetWidth: targetWidth,
            targetHeight: targetHeight,
          );
          try {
            final frame = await codec.getNextFrame();
            try {
              final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
              if (data == null) continue;
              final shrunk = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
              if (shrunk.length <= SprayLog.maxPhotoBytes) return shrunk;
            } finally {
              frame.image.dispose();
            }
          } finally {
            codec.dispose();
          }
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  } catch (_) {
    return null;
  }
  return null;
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
