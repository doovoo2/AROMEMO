import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// 기기에 저장된 사진 파일을 그리는 이미지(빈 경로·상위 경로 이탈은 거부).
ImageProvider? localFileImage(String path) {
  final trimmed = path.trim();
  if (trimmed.isEmpty) return null;
  if (trimmed.split(RegExp(r'[\\/]')).contains('..')) return null;
  return FileImage(File(trimmed));
}
