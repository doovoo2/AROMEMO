import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _photoA = 'ZmFrZV9sb2dfcGhvdG9fQQ=='; // fake_log_photo_A
const _photoB = 'ZmFrZV9sb2dfcGhvdG9fQg=='; // fake_log_photo_B
const _bottlePhoto = 'ZmFrZV9ib3R0bGVfcGhvdG8=';

const _custom = Perfume(
  id: 'custom_test_1',
  brand: 'Atelier Test',
  brandKo: '아뜰리에 테스트',
  name: 'Morning Dew',
  nameKo: '모닝 듀',
  concentration: Concentration.edp,
  year: 2026,
  family: '플로럴 머스크',
  top: ['베르가못'],
  middle: ['자스민'],
  base: ['머스크'],
  color: Color(0xFF9C72D6),
  description: '테스트 커스텀 향수',
  isCustom: true,
);

SprayLog _log(String id, int day, {String? photo, String perfume = 'creed_aventus'}) => SprayLog(
  id: id,
  perfumeId: perfume,
  sprayedAt: DateTime(2026, 12, day, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.neckL: 1, BodyPart.wristR: 2},
  tags: const ['설레임'],
  memo: '메모 $id',
  photoBase64: photo,
);

/// SQLite 저장소(drift)와 예전 저장본 옮기기.
void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('aromemo_store_test'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Directory photoDir() => Directory('${tmp.path}/photos');
  File dbFile() => File('${tmp.path}/diary.sqlite');
  Future<DriftDiaryStore> open({SharedPreferences? prefs}) => DriftDiaryStore.open(
    db: DiaryDatabase(NativeDatabase(dbFile())),
    photoDir: photoDir(),
    legacyPrefs: prefs,
  );
  List<String> photoFiles() =>
      photoDir().existsSync() ? [for (final f in photoDir().listSync()) f.path] : [];

  test('예전 저장본을 SQLite로 옮기고, 옮긴 뒤 예전 자리를 비운다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    c.read(customPerfumesProvider.notifier).add(_custom);
    c.read(archivedPerfumesProvider.notifier).add(_custom);
    c.read(collectionProvider.notifier).add('custom_test_1');
    c
        .read(bottleSettingsProvider.notifier)
        .set('custom_test_1', const BottleSetting(ml: 50, startLevel: 0.75));
    c.read(perfumePhotosProvider.notifier).set('custom_test_1', _bottlePhoto);
    c
        .read(layeringCombosProvider.notifier)
        .save(perfumeIds: const ['creed_aventus', 'tf_oud_wood'], name: '출근 조합');
    c.read(logsProvider.notifier)
      ..add(_log('a', 1, photo: _photoA))
      ..add(_log('b', 2))
      ..add(_log('c', 3, photo: _photoB));
    c.dispose();
    await prefs.setString('avatar_v1', '{"nickname":"테스터"}');
    await prefs.setString('app_lang_v1', 'ja');
    expect(prefs.getString(LogsController.photoKeyFor('a')), _photoA);

    final store = await open(prefs: prefs);
    addTearDown(store.close);

    final logs = store.readLogs();
    expect([for (final l in logs) l.id], ['c', 'b', 'a'], reason: '최신순');
    expect(logs.first.memo, '메모 c');
    expect(logs.first.points, {BodyPart.neckL: 1, BodyPart.wristR: 2});
    // 사진은 파일로: 기록에는 경로만, 내용은 그대로.
    expect(logs.first.photoBase64, isNull);
    expect(File(logs.first.photoFile!).readAsBytesSync(), base64Decode(_photoB));
    expect(logs[1].photoFile, isNull);
    expect(File(logs[2].photoFile!).readAsBytesSync(), base64Decode(_photoA));

    expect(store.readPerfumes(archived: false).single.nameKo, '모닝 듀');
    expect(store.readPerfumes(archived: true).single.id, 'custom_test_1');
    expect(store.readCollection(), contains('custom_test_1'));
    expect(store.readBottleSettings()['custom_test_1']!.ml, 50);
    expect(store.readPerfumePhotos(), {'custom_test_1': _bottlePhoto});
    expect(store.readCombos().single.name, '출근 조합');

    // 예전 자리는 비우고, 다이어리와 상관없는 설정은 그대로 둡니다.
    expect(prefs.getKeys().where(PrefsDiaryStore.ownsKey), isEmpty);
    expect(prefs.getString('avatar_v1'), isNotNull);
    expect(prefs.getString('app_lang_v1'), 'ja');
  });

  test('기록을 더하고 지우면 그 줄과 사진 파일만 바뀌고, 다시 열어도 남아 있다', () async {
    var store = await open();
    var c = ProviderContainer(overrides: [diaryStoreProvider.overrideWithValue(store)]);
    // 한 번도 저장하지 않은 컬렉션은 기본 5종을 보여 줍니다.
    expect(store.readCollection(), isNull);
    expect(c.read(collectionProvider), hasLength(5));

    c.read(logsProvider.notifier)
      ..add(_log('a', 1, photo: _photoA))
      ..add(_log('b', 2, photo: _photoB))
      ..add(_log('c', 3));
    c.read(collectionProvider.notifier).toggle('creed_aventus');
    c.read(customPerfumesProvider.notifier).add(_custom);
    c.read(perfumePhotosProvider.notifier).set('custom_test_1', _bottlePhoto);
    await store.flush();
    expect(store.lastWriteError, isNull);
    expect(photoFiles(), hasLength(3));

    c.read(logsProvider.notifier).remove('a');
    c.read(perfumePhotosProvider.notifier).set('custom_test_1', null);
    await store.flush();
    expect(photoFiles(), hasLength(1), reason: '지운 기록·병 사진 파일은 함께 지워진다');
    c.dispose();
    await store.close();

    store = await open();
    addTearDown(store.close);
    c = ProviderContainer(overrides: [diaryStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    final logs = c.read(logsProvider);
    expect([for (final l in logs) l.id], ['c', 'b']);
    expect(File(logs.last.photoFile!).readAsBytesSync(), base64Decode(_photoB));
    expect(c.read(collectionProvider), hasLength(4), reason: '기본 5종에서 하나를 뺐다');
    expect(c.read(customPerfumesProvider).single.id, 'custom_test_1');
    expect(c.read(perfumePhotosProvider), isEmpty);

    c.read(logsProvider.notifier).clear();
    await store.flush();
    expect(photoFiles(), isEmpty);
    expect(store.lastWriteError, isNull);
  });

  test('읽지 못하는 줄은 건너뛰되 지우지 않는다', () async {
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    await db
        .into(db.logRows)
        .insert(
          LogRowsCompanion.insert(id: 'broken', perfumeId: 'x', sprayedAt: 0, body: '{not json'),
        );
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    addTearDown(store.close);
    expect(store.readLogs(), isEmpty);

    store.writeLogs([_log('ok', 1)]);
    await store.flush();
    final ids = [for (final r in await db.select(db.logRows).get()) r.id];
    expect(ids, unorderedEquals(['broken', 'ok']));
  });

  test('백업: 파일로 둔 사진까지 담아 내보내고, 다른 기기의 SQLite 저장소로 복원한다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final a = await open();
    a
      ..writeLogs([_log('b', 2, photo: _photoB), _log('a', 1, photo: _photoA)])
      ..writeCollection({'creed_aventus'})
      ..writePerfumes(const [_custom], archived: false)
      ..writePerfumePhotos({'custom_test_1': _bottlePhoto});
    await a.close();

    // 다시 열면 사진은 파일 경로로만 붙어 있습니다. 백업에는 내용이 들어가야 합니다.
    final reopened = await open();
    expect(reopened.readLogs().first.photoBase64, isNull);
    final full = (await DiaryBackupData.fromStore(reopened, prefs)).toJsonString();
    final lite = (await DiaryBackupData.fromStore(
      reopened,
      prefs,
    )).toJsonString(includePhotos: false);
    expect(full, contains(_photoA));
    expect(full, contains(_photoB));
    expect(lite, isNot(contains(_photoA)));

    // 사진을 뺀 백업을 같은 기기에 복원하면 기기에 있던 사진은 그대로 남습니다.
    await DiaryBackupData.parse(lite).restoreTo(reopened, prefs);
    expect(reopened.lastWriteError, isNull);
    expect(photoFiles(), hasLength(3));
    final kept = await reopened.readLogsWithPhotoData();
    expect({for (final l in kept) l.id: l.photoBase64}, {'a': _photoA, 'b': _photoB});
    await reopened.close();

    // 새 기기로 복원.
    final other = Directory.systemTemp.createTempSync('aromemo_store_other');
    addTearDown(() => other.deleteSync(recursive: true));
    final b = await DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase(File('${other.path}/diary.sqlite'))),
      photoDir: Directory('${other.path}/photos'),
    );
    addTearDown(b.close);
    await DiaryBackupData.parse(full).restoreTo(b, prefs);
    expect(b.lastWriteError, isNull);
    final restored = await b.readLogsWithPhotoData();
    expect({for (final l in restored) l.id: l.photoBase64}, {'a': _photoA, 'b': _photoB});
    expect(b.readCollection(), {'creed_aventus'});
    expect(b.readPerfumes(archived: false).single.id, 'custom_test_1');
    expect(b.readPerfumePhotos(), {'custom_test_1': _bottlePhoto});
  });

  test('옮긴 뒤 예전 자리에 다시 쌓인 기록은 다음에 열 때 받아들인다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    PrefsDiaryStore(prefs).writeLogs([_log('a', 1)]);
    var store = await open(prefs: prefs);
    await store.close();

    // 저장소를 열지 못해 하루를 예전 방식으로 버틴 경우.
    PrefsDiaryStore(prefs).writeLogs([_log('late', 5, photo: _photoA)]);
    store = await open(prefs: prefs);
    addTearDown(store.close);
    expect([for (final l in store.readLogs()) l.id], ['late', 'a']);
    expect(File(store.readLogs().first.photoFile!).existsSync(), isTrue);
    expect(prefs.getString(PrefsDiaryStore.logsKey), isNull);
  });

  test('예시 다이어리는 SQLite 저장소에 한 번만 들어간다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = await open(prefs: prefs);
    addTearDown(store.close);
    store.writeLogs([_log('mine', 1)]);
    final now = DateTime(2026, 12, 3, 12);
    await seedDiarySamplesOnce(prefs, now: now, store: store);
    final count = store.readLogs().length;
    expect(count, greaterThan(1));
    expect(store.readLogs().any((l) => l.id == 'mine'), isTrue);
    await seedDiarySamplesOnce(prefs, now: now, store: store);
    expect(store.readLogs(), hasLength(count));
    expect(prefs.getString(PrefsDiaryStore.logsKey), isNull, reason: '예전 자리에는 쓰지 않는다');
  });
}
