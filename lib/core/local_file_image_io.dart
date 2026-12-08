import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// 기기에 저장된 사진 파일을 그리는 이미지.
ImageProvider? localFileImage(String path) => FileImage(File(path));
