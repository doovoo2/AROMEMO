import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
    final data = await DiaryArchive.read(archive, password);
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
    await expectLater(DiaryArchive.read(archive, 'another password'), throwsA(anything));
    for (final broken in [
      bytes.sublist(0, bytes.length - 1),
      [...bytes, 0],
      [...bytes]..last ^= 1,
    ]) {
      archive.writeAsBytesSync(broken);
      await expectLater(DiaryArchive.read(archive, password), throwsA(anything));
    }
    expect(store.readLogs().single.memo, 'PRIVATE 💜');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('기록 사진이 없으면 파일 백업을 성공으로 처리하지 않는다', () async {
    final store = await open('missing');
    store.writeLogs([log(1, 'AQID')]);
    await store.close();
    Directory('${root.path}/missing').listSync().single.deleteSync();
    final reopened = await open('missing');
    addTearDown(reopened.close);
    final data = DiaryBackupData.fileSnapshot(reopened, prefs, reopened.verifiedFileBackupLogs());
    await expectLater(
      DiaryArchive.write(archive, data, password),
      throwsA(isA<BackupPhotosUnavailable>()),
    );
  });

  test('읽기 한도 초과 파일은 복호화 전에 거부한다', () async {
    final handle = await archive.open(mode: FileMode.write);
    await handle.truncate(DiaryArchive.maxBytes + 1);
    await handle.close();
    await expectLater(DiaryArchive.read(archive, password), throwsA(isA<ArchiveTooLarge>()));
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
}
