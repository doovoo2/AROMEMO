import 'dart:typed_data';

import 'card_share_stub.dart' if (dart.library.js_interop) 'card_share_web.dart' as impl;

/// 9:16 향기 카드 PNG 바이트를 플랫폼에 맞게 공유(모바일) 또는 다운로드(웹)합니다.
Future<bool> shareOrDownloadCardPng({
  required Uint8List bytes,
  required String filename,
  required String shareText,
}) => impl.shareOrDownloadCardPng(bytes: bytes, filename: filename, shareText: shareText);
