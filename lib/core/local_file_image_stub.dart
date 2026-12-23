import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// 웹에는 기기 파일이 없습니다.
ImageProvider? localFileImage(String path) => null;

Future<Uint8List?> readLocalFile(String path) async => null;

Future<void> clearTempCopies({String? picked, bool backups = false}) async {}
