import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/data/diary_archive.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/diary_store.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const password = '오늘의 향수 💜 long passphrase';
  late Directory root;
  late File archive;
  late SharedPreferences prefs;
  Future<DriftDiaryStore> open(String name) => DriftDiaryStore.open(
    db: DiaryDatabase(NativeDatabase(File('${root.path}/$name.db'))),
    photoDir: Directory('${root.path}/$name'),
  );
  setUp(() async {
    root = Directory.systemTemp.createTempSync('aromemo_archive');
    archive = File('${root.path}/test.aromemo');
    SharedPreferences.setMockInitialValues({
      'auth_session_v1': 'private',
      'onboarding_done_v1': true,
      'age14_confirmed_v1': true,
    });
    prefs = await SharedPreferences.getInstance();
  });
  tearDown(() => root.deleteSync(recursive: true));
  Future<DiaryBackupData> read(File file, String password) =>
      DiaryArchive.read(file, password, photoDir: Directory('${root.path}/unpacked'));
  SprayLog log(int id, String photo) => SprayLog(
    id: '$id',
    perfumeId: 'bottle',
    sprayedAt: DateTime(2026, 12, 1),
    occasion: Occasion.beforeWork,
    points: const {BodyPart.neckL: 1},
    memo: 'PRIVATE 💜',
    photoBase64: photo,
  );

  test('클립보드 한도보다 큰 사진 모음을 빈 DB에 복원한 뒤 다시 열 수 있다', () async {
    final original = await open('original');
    final photo = base64Encode(Uint8List(SprayLog.maxPhotoBytes));
    original.writeLogs([for (int i = 0; i < 12; i++) log(i, photo)]);
    original.writePerfumePhotos({'bottle': 'AQID'});
    original.writeCollection({'bottle'});
    original.writeBottleSettings({'bottle': const BottleSetting(ml: 50, startLevel: 0.5)});
    original.writePerfumes([
      Perfume.fromJson({'id': 'bottle', 'name': 'Test', 'is_custom': true}),
    ], archived: false);
    original.writePerfumes([
      Perfume.fromJson({'id': 'old', 'name': 'Old'}),
    ], archived: true);
    original.writeCombos([
      LayeringCombo(
        id: 'combo',
        name: '아침',
        perfumeIds: const ['bottle', 'old'],
        createdAt: DateTime(2026),
      ),
    ]);
    await prefs.setString('avatar_v1', jsonEncode(const Avatar(nickname: '향기').toJson()));
    await prefs.setString('app_preset_v1', AppPreset.values.last.name);
    await original.flush();
    final snapshot = DiaryBackupData.fileSnapshot(
      original,
      prefs,
      original.verifiedFileBackupLogs(),
    );
    final json = snapshot.toJsonString(includePhotos: false);
    expect(json, isNot(contains('auth_session_v1')));
    expect(json, isNot(contains('onboarding_done_v1')));
    expect(json, isNot(contains('age14_confirmed_v1')));
    expect(json, isNot(contains('private')));
    expect((await DiaryBackupData.fromStore(original, prefs)).photosIncluded, isFalse);
    final info = await DiaryArchive.write(archive, snapshot, password);
    expect(info.photos, 13);
    await original.close();
    expect(latin1.decode(archive.readAsBytesSync()), isNot(contains('PRIVATE')));
    final data = await read(archive, password);
    SharedPreferences.setMockInitialValues({
      'auth_session_v1': 'other',
      'onboarding_done_v1': false,
      'age14_confirmed_v1': false,
    });
    prefs = await SharedPreferences.getInstance();
    final fresh = await open('fresh');
    await data.restoreTo(fresh, prefs);
    await fresh.close();
    final reopened = await open('fresh');
    addTearDown(reopened.close);
    final logs = await reopened.readLogsWithPhotoData();
    expect(logs.length, 12);
    expect(logs.every((l) => l.photoBase64 == photo && l.memo == 'PRIVATE 💜'), isTrue);
    expect(reopened.readPerfumePhotos(), {'bottle': 'AQID'});
    expect(reopened.readCollection(), {'bottle'});
    expect(reopened.readPerfumes(archived: false).single.name, 'Test');
    expect(reopened.readPerfumes(archived: true).single.name, 'Old');
    expect(reopened.readCombos().single.name, '아침');
    expect(reopened.readBottleSettings()['bottle']!.ml, 50);
    expect(jsonDecode(prefs.getString('avatar_v1')!)['nickname'], '향기');
    expect(prefs.getString('app_preset_v1'), AppPreset.values.last.name);
    expect(prefs.getString('auth_session_v1'), 'other');
    expect(prefs.getBool('onboarding_done_v1'), isFalse);
    expect(prefs.getBool('age14_confirmed_v1'), isFalse);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('잘못된 비밀번호·변조·잘림·추가 바이트를 모두 거부한다', () async {
    final store = await open('original');
    addTearDown(store.close);
    store.writeLogs([log(1, 'AQID')]);
    await store.flush();
    final snapshot = DiaryBackupData.fileSnapshot(store, prefs, store.verifiedFileBackupLogs());
    await DiaryArchive.write(archive, snapshot, password);
    final bytes = archive.readAsBytesSync();
    await expectLater(read(archive, 'another password'), throwsA(anything));
    for (final broken in [
      bytes.sublist(0, bytes.length - 1),
      [...bytes, 0],
      [...bytes]..last ^= 1,
    ]) {
      archive.writeAsBytesSync(broken);
      await expectLater(read(archive, password), throwsA(anything));
    }
    expect(store.readLogs().single.memo, 'PRIVATE 💜');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('더 새로운 앱이 만든 파일은 비밀번호 오류와 구분한다', () async {
    Future<void> writeV1(Object manifest) async {
      final salt = List.generate(16, (i) => i);
      final key = await Argon2id(
        parallelism: 1,
        memory: 19 * 1024,
        iterations: 2,
        hashLength: 32,
      ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
      final bytes = utf8.encode(jsonEncode(manifest));
      final box = await AesGcm.with256bits().encrypt(
        bytes,
        secretKey: key,
        nonce: Uint8List(12),
        aad: ascii.encode('AROMEMO1'),
      );
      archive.writeAsBytesSync([
        ...ascii.encode('AROMEMO1'),
        ...salt,
        ...(ByteData(4)..setUint32(0, bytes.length)).buffer.asUint8List(),
        ...box.cipherText,
        ...box.mac.bytes,
      ]);
    }

    final newer = throwsA(isA<BackupFromNewerApp>());
    archive.writeAsBytesSync([...ascii.encode('AROMEMO2'), 1, 2, 3]);
    await expectLater(read(archive, password), newer, reason: '파일 형식이 새것');

    final v2 = jsonEncode({
      'schema': DiaryBackupData.schemaTag,
      'version': DiaryBackupData.currentVersion + 1,
      'logs': <Object>[],
      'collection': <String>[],
      'photos_included': false,
    });
    await writeV1([v2, <int>[], <String>[]]);
    await expectLater(read(archive, password), newer, reason: '내용의 버전이 새것');
    await expectLater(
      read(archive, 'another password'),
      throwsA(isNot(isA<BackupFromNewerApp>())),
      reason: '비밀번호가 틀리면 전처럼 확인하라고 한다',
    );
    await writeV1({'shape': 'new'});
    await expectLater(read(archive, password), newer, reason: '첫 묶음의 모양이 새것');

    for (final other in ['AROMEMO0', 'PK\x03\x04zip!', '{"logs":[]']) {
      archive.writeAsBytesSync([...ascii.encode(other), 1, 2, 3]);
      await expectLater(
        read(archive, password),
        throwsA(isNot(isA<BackupFromNewerApp>())),
        reason: other,
      );
    }
    expect(() => DiaryBackupData.parse(v2), newer, reason: '붙여 넣기 복원');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('기록 사진이 없으면 파일 백업을 성공으로 처리하지 않는다', () async {
    final store = await open('missing');
    store.writeLogs([log(1, 'AQID')]);
    await store.close();
    Directory('${root.path}/missing').listSync().single.deleteSync();
    final reopened = await open('missing');
    addTearDown(reopened.close);
    expect(
      reopened.verifiedFileBackupLogs,
      throwsA(
        isA<BackupPhotosUnavailable>().having(
          (e) => e.gaps!.photoLogs.map((l) => l.id),
          '사진이 없는 기록',
          ['1'],
        ),
      ),
    );
  });

  test('저장하는 동안 사진이 사라져도 파일 백업을 성공으로 처리하지 않는다', () async {
    final store = await open('vanish');
    addTearDown(store.close);
    store.writeLogs([log(1, 'AQID')]);
    await store.flush();
    final data = DiaryBackupData.fileSnapshot(store, prefs, store.verifiedFileBackupLogs());
    Directory('${root.path}/vanish').listSync().single.deleteSync();
    await expectLater(
      DiaryArchive.write(archive, data, password),
      throwsA(isA<BackupPhotosUnavailable>()),
    );
  });

  test('읽기 한도 초과 파일은 복호화 전에 거부한다', () async {
    final handle = await archive.open(mode: FileMode.write);
    await handle.truncate(DiaryArchive.maxBytes + 1);
    await handle.close();
    await expectLater(read(archive, password), throwsA(isA<ArchiveTooLarge>()));
  });

  test('오류로 건너뛴 일기가 있으면 완전한 백업을 만들지 않는다', () async {
    final db = DiaryDatabase(NativeDatabase.memory());
    await db.customStatement(
      "INSERT INTO log_rows (id,perfume_id,sprayed_at,body) VALUES ('bad','old',0,'{')",
    );
    final store = await DriftDiaryStore.open(db: db, photoDir: root);
    addTearDown(store.close);
    expect(store.verifiedFileBackupLogs, throwsA(isA<BackupPhotosUnavailable>()));
  });

  group('온전히 담을 수 없을 때', () {
    test('무엇이 빠지는지 알려 주고, 그것만 빼고 저장할 수 있다', () async {
      final db = DiaryDatabase(NativeDatabase(File('${root.path}/gaps.db')));
      var store = await DriftDiaryStore.open(db: db, photoDir: Directory('${root.path}/gaps'));
      store
        ..writeLogs([log(1, 'AQID'), log(2, 'BAUG')])
        ..writePerfumes([
          Perfume.fromJson({'id': 'bottle', 'name': 'Test', 'is_custom': true}),
        ], archived: false);
      await store.flush();
      await db.customStatement(
        "INSERT INTO log_rows (id,perfume_id,sprayed_at,body) VALUES ('bad','old',0,'{')",
      );
      await db.customStatement(
        "INSERT INTO perfume_rows (id,archived,position,body) VALUES ('bad',0,9,'{')",
      );
      await store.close();
      Directory('${root.path}/gaps')
          .listSync()
          .firstWhere((f) => f.path.contains('log_2'))
          .deleteSync();

      store = await open('gaps');
      addTearDown(store.close);
      late BackupGaps gaps;
      try {
        store.verifiedFileBackupLogs();
        fail('빠지는 것이 있는데 알리지 않음');
      } on BackupPhotosUnavailable catch (e) {
        gaps = e.gaps!;
      }
      expect(gaps.photoLogs.map((l) => l.id), ['2']);
      expect((gaps.logs, gaps.others, gaps.bottlePhotos), (1, 1, 0));
      expect(store.unreadableLogCount, 1);

      final data = DiaryBackupData.fileSnapshot(
        store,
        prefs,
        store.verifiedFileBackupLogs(skipGaps: true),
      );
      final info = await DiaryArchive.write(archive, data, password);
      expect((info.logs, info.photos), (2, 1));
      final back = await read(archive, password);
      expect(
        {
          for (final l in back.logs)
            l.id: l.photoFile == null ? null : base64Encode(File(l.photoFile!).readAsBytesSync()),
        },
        {'1': 'AQID', '2': null},
      );
      expect(back.logs.map((l) => l.memo).toSet(), {'PRIVATE 💜'});
      expect(back.customPerfumes.single.id, 'bottle');
    });

    test('옮기지 못한 예전 사진은 그 기록이 있을 때만 알린다', () async {
      await prefs.setString('legacy_unreadable_photo_v1_log_1', '%%%');
      await prefs.setString('legacy_unreadable_photo_v1_log_deleted', '%%%');
      final store = await DriftDiaryStore.open(
        db: DiaryDatabase(NativeDatabase.memory()),
        photoDir: Directory('${root.path}/legacy'),
        legacyPrefs: prefs,
      );
      addTearDown(store.close);
      expect(store.verifiedFileBackupLogs(), isEmpty);
      store.writeLogs([log(1, 'AQID').withoutPhoto]);
      await store.flush();
      expect(
        store.verifiedFileBackupLogs,
        throwsA(isA<BackupPhotosUnavailable>().having((e) => e.gaps?.photoLogs.length, '기록', 1)),
      );
      store.writeLogs([log(1, 'AQID')]);
      await store.flush();
      expect(store.verifiedFileBackupLogs().single.photoFile, isNotNull);
    });

    test('사진 없이 저장한 파일을 복원해도 휴대폰에 있던 사진은 남는다', () async {
      final store = await open('phone');
      addTearDown(store.close);
      store
        ..writeLogs([log(1, 'AQID')])
        ..writePerfumePhotos({'bottle': 'BAUG'});
      await store.flush();
      final data = DiaryBackupData.fileSnapshot(store, prefs, store.verifiedFileBackupLogs());
      final info = await DiaryArchive.write(archive, data, password, photos: false);
      expect((info.logs, info.photos), (1, 0));
      final back = await read(archive, password);
      expect(back.photosIncluded, isFalse);
      expect(back.exportDateKnown, isTrue);
      expect(back.exportedAt, data.exportedAt);
      await back.restoreTo(store, prefs);
      expect((await store.readLogsWithPhotoData()).single.photoBase64, 'AQID');
      expect(store.readPerfumePhotos(), {'bottle': 'BAUG'});
    });

    test('사진이 한도를 넘으면 암호화하기 전에 바로 알리고, 사진 없이는 저장된다', () async {
      final photo = File('${root.path}/big.img');
      final handle = await photo.open(mode: FileMode.write);
      await handle.truncate(SprayLog.maxPhotoBytes);
      await handle.close();
      final data = DiaryBackupData(
        exportedAt: DateTime(2026, 12, 22),
        logs: [
          for (var i = 0; i <= DiaryArchive.maxBytes ~/ SprayLog.maxPhotoBytes; i++)
            log(i, 'AQID').withoutPhoto.withPhotoFile(photo.path),
        ],
        collection: const {},
        bottleSettings: const {},
        customPerfumes: const [],
        archivedPerfumes: const [],
        perfumePhotos: const {},
      );
      final watch = Stopwatch()..start();
      await expectLater(
        DiaryArchive.write(archive, data, password),
        throwsA(isA<ArchiveTooLarge>()),
      );
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
      final info = await DiaryArchive.write(archive, data, password, photos: false);
      expect(info.logs, data.logs.length);
      expect((await read(archive, password)).logs, hasLength(data.logs.length));
    });

    test('사진 크기 합을 미리 알 수 있다', () async {
      final store = await open('size');
      addTearDown(store.close);
      store
        ..writeLogs([log(1, 'AQID'), log(2, 'BAUG')])
        ..writePerfumePhotos({'bottle': 'AQID'});
      await store.flush();
      expect(await store.photoBytes(), 9);
    });

    test('자른 지역 이름이 빈칸으로 끝나도 파일로 저장된다', () async {
      final store = await open('place');
      addTearDown(store.close);
      final place = '${'가' * 39} ${'나' * 5}';
      final json = log(1, 'AQID').toJson()
        ..['weather_place'] = place
        ..['tags'] = ['${'다' * (SprayLog.maxTagLength - 1)} 라'];
      store.writeLogs([SprayLog.fromJson(json)]);
      await store.flush();
      final data = DiaryBackupData.fileSnapshot(store, prefs, store.verifiedFileBackupLogs());
      await DiaryArchive.write(archive, data, password);
      final back = (await read(archive, password)).logs.single;
      expect(back.weatherPlace, '가' * 39);
      expect(back.tags, ['다' * (SprayLog.maxTagLength - 1)]);
    });
  });

  group('예전 버전이 만든 파일', () {
    // 12-17에 향수 3종을 합치기 바로 전 코드(c7dd775)로 만든 진짜 파일입니다. 기록 50건 중 한 건이
    // 합쳐진 향수를 가리킵니다. 이 파일이 안 열리면 사용자의 예전 백업도 안 열립니다.
    test('향수를 합친 뒤에도 열린다', () async {
      final data = await read(
        File('test/fixtures/backup_2026-12-17_before_merge.aromemo'),
        'test-only-12345',
      );
      expect(data.logs, hasLength(50));
      expect(data.logs.map((l) => l.perfumeId).toSet(), contains('lelabo_fleur_doranger27'));
      expect(data.logs.map((l) => l.perfumeId), isNot(contains('lelabo_fleur_doranger_27')));
    });

    test('합쳐진 향수의 내 병 사진이 남긴 향수로 이어진다', () async {
      await _writeRaw(archive, _oldJson('lelabo_fleur_doranger_27'), password, {
        'lelabo_fleur_doranger_27': [1, 2, 3],
      });
      final data = await read(archive, password);
      expect(data.logs.single.perfumeId, 'lelabo_fleur_doranger27');
      expect(data.collection, {'lelabo_fleur_doranger27'});
      expect(data.perfumePhotos, {'lelabo_fleur_doranger27': 'AQID'});
    });

    test('기록에 모르는 항목이 있거나 설정 하나를 읽지 못해도 일기는 열린다', () async {
      final map = jsonDecode(_oldJson('creed_aventus')) as Map<String, dynamic>;
      ((map['logs'] as List).first as Map)['new_field'] = 1;
      map['app_preset'] = 'preset_from_another_version';
      await _writeRaw(archive, jsonEncode(map), password, {});
      final data = await read(archive, password);
      expect(data.logs.single.memo, '지우면 안 되는 일기');
      expect(data.skippedItemCount, 1, reason: '빠진 것이 있으면 화면에서 알린다');
    });

    test('기록을 하나라도 읽지 못하면 사진이 다른 날에 붙을 수 있어 거부한다', () async {
      final map = jsonDecode(_oldJson('creed_aventus')) as Map<String, dynamic>;
      (map['logs'] as List).insert(0, {'id': 'broken'});
      await _writeRaw(archive, jsonEncode(map), password, {});
      await expectLater(read(archive, password), throwsFormatException);
    });
  });
}

extension on SprayLog {
  SprayLog get withoutPhoto => SprayLog.fromJson(toJson()..remove('photo_base64'));
}

String _oldJson(String perfumeId) => DiaryBackupData(
  exportedAt: DateTime(2026, 12, 16),
  logs: [
    SprayLog(
      id: 'log-1',
      perfumeId: perfumeId,
      sprayedAt: DateTime(2026, 12, 1, 9),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.neckL: 2},
      memo: '지우면 안 되는 일기',
    ),
  ],
  collection: {perfumeId},
  bottleSettings: const {},
  customPerfumes: const [],
  archivedPerfumes: const [],
  perfumePhotos: const {},
).toJsonString(includePhotos: false);

/// 앱의 쓰기 검사를 거치지 않고 AROMEMO1 형식 그대로 파일을 만듭니다(다른 버전이 만든 파일 흉내).
Future<void> _writeRaw(
  File file,
  String json,
  String password,
  Map<String, List<int>> bottles,
) async {
  final magic = ascii.encode('AROMEMO1');
  final salt = List.filled(16, 7);
  final key = await Argon2id(
    parallelism: 1,
    memory: 19 * 1024,
    iterations: 2,
    hashLength: 32,
  ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
  final out = BytesBuilder()..add([...magic, ...salt]);
  var i = 0;
  for (final frame in [
    utf8.encode(jsonEncode([json, <int>[], bottles.keys.toList()])),
    ...bottles.values,
  ]) {
    final box = await AesGcm.with256bits().encrypt(
      frame,
      secretKey: key,
      nonce: (ByteData(12)..setUint32(8, i++)).buffer.asUint8List(),
      aad: magic,
    );
    out
      ..add((ByteData(4)..setUint32(0, frame.length)).buffer.asUint8List())
      ..add(box.cipherText)
      ..add(box.mac.bytes);
  }
  await file.writeAsBytes(out.takeBytes());
}
