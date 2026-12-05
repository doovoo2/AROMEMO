import 'package:flutter/services.dart';

const _nativeChannel = MethodChannel('com.fragrancediary/native');

/// Android/iOS 네이티브 공유 시트로 9:16 향기 카드 PNG 이미지를 내보냅니다.
Future<bool> shareOrDownloadCardPng({
  required Uint8List bytes,
  required String filename,
  required String shareText,
}) async {
  try {
    final ok = await _nativeChannel.invokeMethod<bool>('sharePng', {
      'bytes': bytes,
      'filename': filename,
      'text': shareText,
    });
    return ok ?? false;
  } catch (_) {
    return false;
  }
}
