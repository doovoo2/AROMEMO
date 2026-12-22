import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show listEquals;

import 'backup_service.dart';
import 'models.dart';
import 'store/diary_store.dart';

typedef ArchiveSummary = ({int logs, int photos, int bytes});

/// AROMEMO v1. 한 파일마다 새 salt와 키를 쓰며 프레임 순번은 해당 키에서 재사용하지 않습니다.
/// 첫 프레임은 사진 순서와 다이어리 본문, 이후는 기록 사진과 병 사진입니다.
/// 사용자가 사진 없이 저장한 파일은 첫 프레임 끝에 `false`가 하나 더 붙습니다. 이런 파일을 복원할 때는
/// 휴대폰에 있던 사진을 지우지 않습니다.
abstract final class DiaryArchive {
  static const maxBytes = 64 * 1024 * 1024;

  /// 프레임마다 더 붙는 길이(4)와 검증 값(16).
  static const _frameOverhead = 20;
  static final _magic = ascii.encode('AROMEMO1');
  static final _cipher = AesGcm.with256bits();

  static Future<SecretKey> _key(String password, List<int> salt) {
    if (password.trim().runes.length < 12 || password.length > 256) {
      throw const FormatException('Invalid password length');
    }
    return Argon2id(
      parallelism: 1,
      memory: 19 * 1024,
      iterations: 2,
      hashLength: 32,
    ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
  }

  static Uint8List _nonce(int index) => (ByteData(12)..setUint32(8, index)).buffer.asUint8List();

  /// [exact]는 파일을 만들 때만 씁니다. 빠진 것이 없는지 원문과 한 글자씩 비교합니다.
  ///
  /// 읽을 때는 비교하지 않습니다. 향수를 합치거나 저장 항목을 늘린 새 버전에서 예전 파일을 열면 원문과
  /// 달라지는 것이 정상이고, 파일이 변조되지 않았다는 것은 AES-GCM이 이미 확인합니다.
  /// 다만 사진은 기록의 순번으로 이어지므로, 기록을 하나라도 읽지 못하면 다른 날에 붙지 않게 거부합니다.
  static DiaryBackupData _metadata(String json, {required bool exact}) {
    final data = DiaryBackupData.parse(json);
    if (data.photosIncluded ||
        data.skippedLogCount != 0 ||
        data.excludedPhotoCount != 0 ||
        exact && (data.skippedItemCount != 0 || data.toJsonString(includePhotos: false) != json)) {
      throw const FormatException('Incomplete archive');
    }
    return data;
  }

  /// [photos]가 false면 사진을 하나도 넣지 않습니다(사용자가 고른 경우만).
  static Future<ArchiveSummary> write(
    File file,
    DiaryBackupData data,
    String password, {
    bool photos = true,
  }) => Isolate.run(() => _write(file, data, password, photos));

  static Future<ArchiveSummary> _write(
    File file,
    DiaryBackupData data,
    String password,
    bool photos,
  ) async {
    if (!data.photosIncluded ||
        data.excludedPhotoCount != 0 ||
        data.skippedItemCount != 0 ||
        data.perfumePhotos.length > DiaryBackupData.maxPerfumePhotos) {
      throw const BackupPhotosUnavailable();
    }
    final json = data.toJsonString(includePhotos: false);
    _metadata(json, exact: true);
    final indexes = [
      if (photos)
        for (var i = 0; i < data.logs.length; i++)
          if (data.logs[i].photoBase64 != null || data.logs[i].photoFile != null) i,
    ];
    // 향수를 가리키지 않는 사진은 넣지 않습니다(넣으면 읽을 때 걸려 백업 전체를 못 열었음).
    final bottles = [
      if (photos)
        for (final id in data.perfumePhotos.keys)
          if (id.isNotEmpty) id,
    ];
    final manifest = utf8.encode(jsonEncode([json, indexes, bottles, if (!photos) false]));
    if (manifest.length > DiaryBackupData.maxRawChars) throw const ArchiveTooLarge();
    // 암호화는 오래 걸리므로 한도를 넘는지 먼저 봅니다(1분을 기다린 뒤에야 안 된다고 하지 않게).
    var expected = _magic.length + 16 + _frameOverhead + manifest.length;
    for (final i in indexes) {
      final log = data.logs[i];
      expected +=
          _frameOverhead +
          switch (log.photoFile) {
            final path? => (await FileStat.stat(path)).size,
            _ => log.photoBase64!.length ~/ 4 * 3 - 2,
          };
    }
    for (final id in bottles) {
      expected += _frameOverhead + data.perfumePhotos[id]!.length ~/ 4 * 3 - 2;
    }
    if (expected > maxBytes) throw const ArchiveTooLarge();
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    final key = await _key(password, salt);
    final out = await file.open(mode: FileMode.write);
    try {
      await out.writeFrom([..._magic, ...salt]);
      var index = 0;
      Future<void> frame(List<int> bytes) async {
        if (bytes.isEmpty || (index > 0 && bytes.length > SprayLog.maxPhotoBytes)) {
          throw const BackupPhotosUnavailable();
        }
        if (await out.position() + _frameOverhead + bytes.length > maxBytes) {
          throw const ArchiveTooLarge();
        }
        final box = await _cipher.encrypt(
          bytes,
          secretKey: key,
          nonce: _nonce(index++),
          aad: _magic,
        );
        await out.writeFrom((ByteData(4)..setUint32(0, bytes.length)).buffer.asUint8List());
        await out.writeFrom(box.cipherText);
        await out.writeFrom(box.mac.bytes);
      }

      await frame(manifest);
      for (final i in indexes) {
        final log = data.logs[i];
        if (log.photoFile case final path?) {
          final photo = File(path);
          if (await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.file ||
              await photo.length() > SprayLog.maxPhotoBytes) {
            throw const BackupPhotosUnavailable();
          }
          await frame(await photo.readAsBytes());
        } else {
          await frame(base64Decode(log.photoBase64!));
        }
      }
      for (final id in bottles) {
        await frame(base64Decode(data.perfumePhotos[id]!));
      }
      await out.flush();
      return (logs: data.logs.length, photos: index - 1, bytes: await out.length());
    } finally {
      await out.close();
    }
  }

  static Future<DiaryBackupData> read(File file, String password) =>
      Isolate.run(() => _read(file, password));

  static Future<DiaryBackupData> _read(File file, String password) async {
    final input = await file.open();
    try {
      final size = await input.length();
      if (size > maxBytes) throw const ArchiveTooLarge();
      Future<Uint8List> take(int n) async {
        final bytes = await input.read(n);
        if (bytes.length != n) throw const FormatException('Truncated archive');
        return bytes;
      }

      final magic = await take(_magic.length);
      if (!listEquals(magic, _magic)) {
        // 파일 형식의 버전은 마지막 한 자리입니다.
        final newer =
            listEquals(magic.sublist(0, 7), _magic.sublist(0, 7)) && magic.last > _magic.last;
        throw newer ? BackupFromNewerApp() : const FormatException('Unknown archive');
      }
      final key = await _key(password, await take(16));
      var index = 0;
      Future<List<int>> frame() async {
        final length = ByteData.sublistView(await take(4)).getUint32(0);
        final max = index == 0 ? DiaryBackupData.maxRawChars : SprayLog.maxPhotoBytes;
        if (length == 0 || length > max || await input.position() + length + 16 > size) {
          throw const FormatException('Invalid frame');
        }
        final box = SecretBox(await take(length), nonce: _nonce(index++), mac: Mac(await take(16)));
        return _cipher.decrypt(box, secretKey: key, aad: _magic);
      }

      // 여기까지 풀렸으면 비밀번호가 맞고 파일도 온전합니다. 그런데도 읽지 못하면 새 버전이 만든 것입니다.
      final first = await frame();
      final List<dynamic> manifest;
      final bool photosIncluded;
      final DiaryBackupData data;
      try {
        manifest = jsonDecode(utf8.decode(first)) as List;
        photosIncluded = manifest.length == 3;
        if (!photosIncluded && !(manifest.length == 4 && manifest[3] == false)) {
          throw const FormatException('Invalid manifest');
        }
        data = _metadata(manifest[0] as String, exact: false);
      } catch (_) {
        throw BackupFromNewerApp();
      }
      final indexes = (manifest[1] as List).cast<int>();
      final bottles = (manifest[2] as List).cast<String>();
      final logs = [...data.logs];
      if (!photosIncluded && (indexes.isNotEmpty || bottles.isNotEmpty) ||
          indexes.length > logs.length ||
          bottles.length > DiaryBackupData.maxPerfumePhotos ||
          bottles.toSet().length != bottles.length) {
        throw const FormatException('Invalid photo list');
      }
      var last = -1;
      for (final i in indexes) {
        if (i <= last || i >= logs.length) throw const FormatException('Invalid photo index');
        last = i;
        logs[i] = logs[i].withPhoto(base64Encode(await frame()));
      }
      final photos = <String, String>{};
      for (final id in bottles) {
        final photo = await frame();
        // 예전 앱이 만든 파일에는 빈 ID가 들어 있을 수 있어, 그 사진만 건너뜁니다.
        if (id.isNotEmpty) photos[id] = base64Encode(photo);
      }
      if (await input.position() != size) throw const FormatException('Trailing archive data');
      return DiaryBackupData(
        exportedAt: data.exportedAt,
        logs: logs,
        collection: data.collection,
        bottleSettings: data.bottleSettings,
        customPerfumes: data.customPerfumes,
        archivedPerfumes: data.archivedPerfumes,
        perfumePhotos: withCurrentPerfumeIds(photos),
        layeringCombos: data.layeringCombos,
        avatar: data.avatar,
        appPreset: data.appPreset,
        photosIncluded: photosIncluded,
        skippedItemCount: data.skippedItemCount,
        exportDateKnown: data.exportDateKnown,
      );
    } finally {
      await input.close();
    }
  }
}

class ArchiveTooLarge implements Exception {
  const ArchiveTooLarge();
}
