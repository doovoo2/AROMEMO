import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// 기기에 저장된 사진 파일을 그리는 이미지(빈 경로·상위 경로 이탈은 거부).
ImageProvider? localFileImage(String path) {
  final trimmed = path.trim();
  if (trimmed.isEmpty) return null;
  if (trimmed.split(RegExp(r'[\\/]')).contains('..')) return null;
  return FileImage(File(trimmed));
}

/// 기기에 저장된 사진 파일의 내용(없거나 읽지 못하면 null).
Future<Uint8List?> readLocalFile(String path) async {
  try {
    final bytes = await File(path).readAsBytes();
    return bytes.isEmpty ? null : bytes;
  } catch (_) {
    return null;
  }
}

/// 사진을 고를 때 image_picker가 남긴 사본([picked]와 앱 캐시의 파일)을 지웁니다.
///
/// 앱은 고른 사진을 일기 저장소에 따로 저장하므로 사본은 쓰이지 않는데, 플러그인은 지우지 않습니다.
/// 앨범의 원본은 건드리지 않습니다. [backups]는 앱을 열 때만 켭니다(만들다 앱이 꺼진 백업 임시 파일).
Future<void> clearTempCopies({String? picked, bool backups = false}) async {
  if (!Platform.isAndroid && !Platform.isIOS) return;
  Future<void> quietly(Future<void> Function() clear) async {
    try {
      await clear();
    } catch (_) {
      // 지우지 못한 사본은 다음에 앱을 열 때 다시 지웁니다.
    }
  }

  if (picked != null && _pickedName.hasMatch(_nameOf(picked))) {
    await quietly(() => File(picked).delete());
  }
  await quietly(() async => clearTempCopiesIn(await getTemporaryDirectory(), backups: backups));
  // iPhone의 사본은 캐시가 아니라 임시 폴더에 생깁니다. 고르다 앱이 꺼지면 남으므로 앱을 열 때 치웁니다.
  if (Platform.isIOS && backups) await quietly(() => clearPickedCopiesIn(Directory.systemTemp));
}

/// 임시 폴더 [temp] 바로 아래에 image_picker가 남긴 사진만 지웁니다. 다른 임시 파일은 그대로 둡니다.
@visibleForTesting
Future<void> clearPickedCopiesIn(Directory temp) async {
  await for (final entry in temp.list(followLinks: false)) {
    if (entry is File && _nameOf(entry.path).startsWith('image_picker_')) await entry.delete();
  }
}

@visibleForTesting
Future<void> clearTempCopiesIn(Directory cache, {bool backups = false}) async {
  await for (final entry in cache.list(followLinks: false)) {
    final name = _nameOf(entry.path);
    if (_pickedName.hasMatch(name) || (backups && _backupName.hasMatch(name))) {
      await entry.delete(recursive: true);
    }
  }
}

String _nameOf(String path) => path.split(RegExp(r'[\\/]')).last;

/// Android: `scaled_…`(줄인 사진), `<UUID>`(앨범 사본 폴더), `<UUID><숫자>.jpg`(카메라 사진). iPhone: `image_picker_…`.
final _pickedName = RegExp(
  r'^(scaled_.+|image_picker_.+|[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}(\d*\.jpg)?)$',
);

/// 백업 임시 파일과, 불러온 백업의 사진을 풀어 둔 폴더(`….tmp.d`).
final _backupName = RegExp(r'^aromemo-[0-9a-f]{32}\.tmp(\.d)?$');
