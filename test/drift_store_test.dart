import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/diary_store.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/data/store/open_diary_store_io.dart';

import 'support/png.dart';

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

  // 업데이트 직후 갤럭시가 앱을 다시 여는 순간 아이콘도 눌리면 앱이 겹쳐 켜집니다(27-01-02 실기기에서 확인).
  // 기다리지 않으면 늦은 쪽이 "database is locked"로 실패해 빈 일기와 안내가 보였습니다.
  test('앱이 겹쳐 두 번 켜져도 둘 다 일기를 연다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    Future<DriftDiaryStore> openLikeApp() => DriftDiaryStore.open(
      db: DiaryDatabase(
        NativeDatabase.createInBackground(dbFile(), setup: diaryNativeOptions.setup),
      ),
      photoDir: photoDir(),
      legacyPrefs: prefs,
    );
    final first = await openLikeApp();
    first.writeLogs([_log('kept', 2)]);
    await first.close();

    for (var i = 0; i < 20; i++) {
      final both = await Future.wait([openLikeApp(), openLikeApp()]);
      for (final store in both) {
        expect(store.readLogs().single.id, 'kept');
        await store.close();
      }
    }
  });

  test('DB 저장 실패를 디버그 출력할 때 메모와 기록 ID를 포함하지 않는다', () async {
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    addTearDown(store.close);
    await db.customStatement(
      "CREATE TRIGGER reject_log BEFORE INSERT ON log_rows BEGIN SELECT RAISE(ABORT, 'failed'); END",
    );
    final original = debugPrint;
    final messages = <String>[];
    try {
      debugPrint = (message, {wrapWidth}) => messages.add(message ?? '');
      store.writeLogs([_log('private_diary_id', 1)]);
      await store.flush();
    } finally {
      debugPrint = original;
    }
    expect(store.lastWriteError, isNotNull);
    expect(messages.join(), isNot(contains('private_diary_id')));
  });

  test('SQL 변수 한도보다 많은 기록이 있어도 복원으로 바꿀 수 있다', () async {
    final store = await open();
    addTearDown(store.close);
    Future<void> restore(List<SprayLog> logs) => store.replaceAllFromBackup(
      logs: logs,
      collection: const {},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
      layeringCombos: const [],
      photosIncluded: true,
    );
    await restore([for (var i = 0; i < 33000; i++) _log('old-$i', 1)]);
    expect(store.readLogs(), hasLength(33000));
    await restore([_log('new', 1)]);
    expect(store.readLogs().single.id, 'new');
  });

  test('복원 직전 대기 중이던 쓰기가 복원 뒤의 변경을 먼저 소비하지 않는다', () async {
    final store = await open();
    store.writeCollection({'before'});
    final restore = store.replaceAllFromBackup(
      logs: [_log('restored', 3)],
      collection: {'restored'},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
      layeringCombos: const [],
      photosIncluded: true,
    );
    store.writeCollection({'after'});
    store.writePerfumePhotos({'after': _photoA});
    store.writePerfumes([_custom], archived: false);
    store.writeBottleSettings({'after': const BottleSetting(ml: 30)});
    await restore;
    await store.flush();
    final photos = store.readPerfumePhotos();
    final collection = store.readCollection();
    await store.close();
    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readCollection(), {'after'});
    expect(collection, reopened.readCollection());
    expect(reopened.readPerfumePhotos(), {'after': _photoA});
    expect(photos, reopened.readPerfumePhotos());
    expect(reopened.readBottleSettings()['after']?.ml, 30);
    expect(reopened.readPerfumes(archived: false).single.id, _custom.id);
  });

  test('복원 도중 추가했다 취소한 기록이 같은 ID의 복원 기록을 지우지 않는다', () async {
    final store = await open();
    final restore = store.replaceAllFromBackup(
      logs: [_log('same', 1, photo: _photoA)],
      collection: const {},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
      layeringCombos: const [],
      photosIncluded: true,
    );
    store.writeLogs([_log('same', 2)]);
    store.writeLogs([]);
    await restore;
    await store.flush();
    final memory = store.readLogs().map((l) => l.id).toList();
    await store.close();
    final reopened = await open();
    addTearDown(reopened.close);
    expect(memory, ['same']);
    expect(reopened.readLogs().map((l) => l.id), memory);
    expect((await reopened.readLogsWithPhotoData()).single.photoBase64, _photoA);
  });

  test('읽지 못한 기록과 복원할 ID가 겹치면 원본을 남겨 두고 복원한다', () async {
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    await db.customStatement(
      "INSERT INTO log_rows (id, perfume_id, sprayed_at, body) VALUES ('broken', 'x', 0, '{bad')",
    );
    var store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    expect(store.unreadableLogCount, 1);
    Future<void> restore() => store.replaceAllFromBackup(
      logs: [
        _log('broken', 1, photo: _photoA),
        _log('fine', 2),
      ],
      collection: const {},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
      layeringCombos: const [],
      photosIncluded: true,
    );
    await restore();
    expect(store.readLogs().map((l) => l.id), ['fine', 'broken']);
    expect(store.unreadableLogCount, 0);
    await restore(); // 같은 백업을 한 번 더 불러와도 됩니다.
    await store.close();

    // 읽지 못한 원본은 지우지 않았고, 다시 열어도 앱의 기록이나 백업을 막지 않습니다.
    final raw = DiaryDatabase(NativeDatabase(dbFile()));
    final rows = {for (final r in await raw.select(raw.logRows).get()) r.id: r.body};
    expect(rows.keys, unorderedEquals(['unreadable:broken', 'broken', 'fine']));
    expect(rows['unreadable:broken'], '{bad');
    await raw.close();
    store = await open();
    addTearDown(store.close);
    expect(store.readLogs().map((l) => l.id), ['fine', 'broken']);
    expect(store.unreadableLogCount, 0);
    expect(store.verifiedFileBackupLogs(), hasLength(2));
  });

  test('복원 도중 삭제한 기록의 백업 사진 파일도 정리한다', () async {
    final store = await open();
    addTearDown(store.close);
    store.writeLogs([_log('same', 1)]);
    await store.flush();
    final restore = store.replaceAllFromBackup(
      logs: [_log('same', 2, photo: _photoB)],
      collection: const {},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
      layeringCombos: const [],
      photosIncluded: true,
    );
    store.writeLogs([]);
    await restore;
    await store.flush();
    expect(store.readLogs(), isEmpty);
    expect(photoFiles(), isEmpty);
  });

  for (final bottle in [false, true]) {
    test('앱을 다시 열기 전에 사라진 ${bottle ? "병" : "기록"} 사진도 백업에서 감지한다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = await open();
      store.writeLogs([_log('missing', 1, photo: bottle ? null : _photoA)]);
      if (bottle) store.writePerfumePhotos({'a': _photoB});
      await store.close();
      await File(photoFiles().single).delete();
      final reopened = await open();
      addTearDown(reopened.close);
      final copy = await copyBackupToClipboard(prefs, store: reopened, write: (_) async {});
      expect(copy?.photosIncluded, isFalse);
      expect(copy?.data.logs.single.id, 'missing');
    });
  }

  test('기록 사진을 읽지 못하면 사진 포함 백업이라고 복사하지 않는다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = await open();
    store.writeLogs([_log('missing', 1, photo: _photoA)]);
    await store.close();
    final reopened = await open();
    addTearDown(reopened.close);
    await File(reopened.readLogs().single.photoFile!).delete();
    final written = <String>[];
    final copied = await copyBackupToClipboard(
      prefs,
      store: reopened,
      write: (s) async => written.add(s),
    );
    expect(copied?.photosIncluded, isFalse);
    expect(DiaryBackupData.parse(written.single).logs.single.id, 'missing');
  });

  test('종류 쓰기가 실패하면 샘플이 본품으로 저장되지 않고 재시도 때 함께 저장된다', () async {
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    store.writeCollection({'creed_aventus'});
    await store.flush();
    await db.customStatement(
      "CREATE TRIGGER reject_kind BEFORE INSERT ON bottle_rows BEGIN SELECT RAISE(ABORT,'failed'); END",
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [
        diaryStoreProvider.overrideWithValue(store),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(collectionProvider.notifier).addAs('byredo_blanche', BottleKind.sample), isTrue);
    await store.flush();
    expect(store.lastWriteError, isNotNull);
    expect(await db.select(db.collectionRows).get(), hasLength(1));
    await db.customStatement('DROP TRIGGER reject_kind');
    await store.retryFailedWrites();
    await store.close();
    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readCollection(), {'creed_aventus', 'byredo_blanche'});
    expect(reopened.readBottleSettings()['byredo_blanche']!.kind, BottleKind.sample);
  });

  test('예전 저장본을 SQLite로 옮기고, 옮긴 뒤 예전 자리를 비운다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    c.read(customPerfumesProvider.notifier).add(_custom);
    c.read(archivedPerfumesProvider.notifier).add(_custom);
    // 이전 버전에서 이미 담은 여섯 병을 새로 담을 때의 무료 한도와 무관하게 옮깁니다.
    PrefsDiaryStore(prefs).writeCollection({...CollectionController.defaults, 'custom_test_1'});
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
    expect(prefs.getString(PrefsDiaryStore.photoKeyFor('a')), _photoA);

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
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ProviderContainer container(DriftDiaryStore store) => ProviderContainer(
      overrides: [
        diaryStoreProvider.overrideWithValue(store),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    var store = await open();
    var c = container(store);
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
    c = container(store);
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
    expect(reopened.readPerfumePhotos(), {'custom_test_1': _bottlePhoto});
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

  test('1MB 초과 PNG와 깨진 사진이 있어도 예전 기록 전체를 옮기고 두 번째 실행은 SQLite를 쓴다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final oversized = base64Encode(encodeRandomTransparentPng(900, 900));
    final broken = _log('broken_photo', 2).toJson()..['photo_base64'] = '%%%not-base64%%%';
    final large = _log('large_photo', 1).toJson()..['photo_base64'] = oversized;
    await prefs.setString(PrefsDiaryStore.logsKey, jsonEncode([broken, large]));

    final store = await open(prefs: prefs);
    expect(store.readLogs(), hasLength(2));
    final brokenLog = store.readLogs().singleWhere((log) => log.id == 'broken_photo');
    expect(brokenLog.photoFile, isNull);
    expect(prefs.getString('legacy_unreadable_photo_v1_log_broken_photo'), '%%%not-base64%%%');
    expect(PrefsDiaryStore.ownsKey('legacy_unreadable_photo_v1_log_broken_photo'), isFalse);
    final largeLog = store.readLogs().singleWhere((log) => log.id == 'large_photo');
    expect(largeLog.photoFile, isNotNull);
    expect(File(largeLog.photoFile!).lengthSync(), lessThanOrEqualTo(SprayLog.maxPhotoBytes));
    await store.close();

    final reopened = await open(prefs: prefs);
    addTearDown(reopened.close);
    expect(reopened.readLogs().map((log) => log.id), containsAll(['broken_photo', 'large_photo']));
    expect(prefs.getString(PrefsDiaryStore.logsKey), isNull);
  });

  test('새 병 사진이 거부되어도 이미 저장된 병 사진은 남는다', () async {
    final store = await open();
    addTearDown(store.close);
    store.writePerfumePhotos({'custom_test_1': _bottlePhoto});
    await store.flush();
    final oldFiles = photoFiles();

    final tooLarge = base64Encode(Uint8List(SprayLog.maxPhotoBytes + 1));
    store.writePerfumePhotos({'custom_test_1': tooLarge});
    await store.flush();

    expect(store.readPerfumePhotos(), {'custom_test_1': _bottlePhoto});
    expect(photoFiles(), oldFiles);
  });

  test('사진 파일 쓰기가 실패하면 예전 키를 남겨 다음 실행에서 다시 옮긴다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    PrefsDiaryStore(prefs).writeLogs([_log('retry', 1, photo: _photoA)]);
    await photoDir().create(recursive: true);
    final bytes = base64Decode(_photoA);
    int hash(List<int> input) {
      var value = 0x811c9dc5;
      for (final byte in input) {
        value = ((value ^ byte) * 0x01000193) & 0xffffffff;
      }
      return value;
    }

    final idHash = hash(utf8.encode('retry')).toRadixString(16).padLeft(8, '0');
    final dataHash = hash(bytes).toRadixString(16).padLeft(8, '0');
    for (var suffix = 0; suffix <= 100; suffix++) {
      final extra = suffix == 0 ? '' : '_$suffix';
      Directory('${photoDir().path}/log_retry_${idHash}_${dataHash}${extra}.img').createSync();
    }
    final failedDb = DiaryDatabase(NativeDatabase(dbFile()));
    await expectLater(
      DriftDiaryStore.open(db: failedDb, photoDir: photoDir(), legacyPrefs: prefs),
      throwsA(anything),
    );
    await failedDb.close();
    expect(prefs.getString(PrefsDiaryStore.logsKey), isNotNull);

    for (var suffix = 0; suffix <= 100; suffix++) {
      final extra = suffix == 0 ? '' : '_$suffix';
      Directory('${photoDir().path}/log_retry_${idHash}_${dataHash}${extra}.img').deleteSync();
    }
    final retried = await open(prefs: prefs);
    addTearDown(retried.close);
    expect(retried.readLogs().map((log) => log.id), contains('retry'));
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
  test('한 기록의 저장이 계속 실패해도 다른 기록은 저장되고 재시작 뒤 남는다', () async {
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    await db.customStatement(
      "CREATE TRIGGER fail_log_a BEFORE INSERT ON log_rows WHEN NEW.id = 'a' BEGIN SELECT RAISE(ABORT, 'blocked a'); END",
    );

    store.writeLogs([_log('a', 1), _log('b', 2)]);
    await store.flush();
    expect((await db.select(db.logRows).get()).map((row) => row.id), contains('b'));
    expect(store.lastWriteError, isNotNull);
    await store.close();

    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readLogs().map((log) => log.id), contains('b'));
  });

  test('병 사진 교체 저장이 실패하면 메모리와 재시작 뒤 예전 사진을 유지한다', () async {
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    store.writePerfumePhotos({'custom_test_1': _bottlePhoto});
    await store.flush();
    await db.customStatement(
      "CREATE TRIGGER fail_bottle BEFORE INSERT ON perfume_photo_rows WHEN NEW.perfume_id = 'custom_test_1' BEGIN SELECT RAISE(ABORT, 'blocked bottle'); END",
    );

    store.writePerfumePhotos({'custom_test_1': _photoA});
    await store.flush();
    expect(store.readPerfumePhotos(), {'custom_test_1': _bottlePhoto});
    await store.close();

    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readPerfumePhotos(), {'custom_test_1': _bottlePhoto});
  });

  test('복원 트랜잭션 실패 시 DB와 메모리를 복원 전 상태로 둔다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    store.writeLogs([_log('before', 1)]);
    store.writeCollection({'creed_aventus'});
    await store.flush();
    await db.customStatement(
      "CREATE TRIGGER fail_restore BEFORE INSERT ON log_rows WHEN NEW.id = 'restore' BEGIN SELECT RAISE(ABORT, 'blocked restore'); END",
    );
    final backup = DiaryBackupData(
      exportedAt: DateTime(2026, 12, 12),
      logs: [_log('restore', 2, photo: _photoB)],
      collection: {'tf_oud_wood'},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
    );

    await expectLater(backup.restoreTo(store, prefs), throwsA(anything));
    expect(store.readLogs().map((log) => log.id), ['before']);
    expect(store.readCollection(), {'creed_aventus'});
    expect((await db.select(db.logRows).get()).map((row) => row.id), ['before']);
    expect((await db.select(db.collectionRows).get()).map((row) => row.perfumeId), [
      'creed_aventus',
    ]);
    expect(prefs.getBool(diarySamplesSeededKey), isNull);
    expect(photoFiles(), isEmpty);
    await store.close();
  });
  test('기록 수정이 실패한 뒤 삭제하고 재시도하면 지운 기록은 되살아나지 않는다', () async {
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    store.writeLogs([_log('a', 1)]);
    await store.flush();
    await db.customStatement(
      "CREATE TRIGGER fail_update_a BEFORE UPDATE ON log_rows WHEN OLD.id = 'a' BEGIN SELECT RAISE(ABORT, 'blocked update'); END",
    );

    store.writeLogs([_log('a', 2)]);
    await store.flush();
    store.writeLogs([]);
    await store.retryFailedWrites();
    await store.flush();
    expect(store.readLogs(), isEmpty);
    expect(await db.select(db.logRows).get(), isEmpty);
    expect(store.lastWriteError, isNull);
    await store.close();

    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readLogs(), isEmpty);
  });

  test('기록 외 각 표의 실패는 최신 메모리 값으로 재시도된다', () async {
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    await db.customStatement(
      "CREATE TRIGGER fail_collection BEFORE INSERT ON collection_rows BEGIN SELECT RAISE(ABORT, 'blocked collection'); END",
    );
    await db.customStatement(
      "CREATE TRIGGER fail_perfume BEFORE INSERT ON perfume_rows BEGIN SELECT RAISE(ABORT, 'blocked perfume'); END",
    );
    await db.customStatement(
      "CREATE TRIGGER fail_bottle BEFORE INSERT ON bottle_rows BEGIN SELECT RAISE(ABORT, 'blocked bottle'); END",
    );
    await db.customStatement(
      "CREATE TRIGGER fail_combo BEFORE INSERT ON combo_rows BEGIN SELECT RAISE(ABORT, 'blocked combo'); END",
    );
    await db.customStatement(
      "CREATE TRIGGER fail_photo BEFORE INSERT ON perfume_photo_rows BEGIN SELECT RAISE(ABORT, 'blocked photo'); END",
    );

    store.writeCollection({'creed_aventus'});
    store.writePerfumes(const [_custom], archived: false);
    store.writeBottleSettings(const {'custom_test_1': BottleSetting(ml: 50)});
    store.writeCombos([
      LayeringCombo(
        id: 'combo-a',
        name: '첫 조합',
        perfumeIds: const ['creed_aventus', 'tf_oud_wood'],
        createdAt: DateTime(2026, 12, 1),
      ),
    ]);
    store.writePerfumePhotos({'custom_test_1': _bottlePhoto});
    await store.flush();
    expect(store.lastWriteError, isNotNull);

    for (final trigger in const [
      'fail_collection',
      'fail_perfume',
      'fail_bottle',
      'fail_combo',
      'fail_photo',
    ]) {
      await db.customStatement('DROP TRIGGER $trigger');
    }
    store.writeCollection({'tf_oud_wood'});
    store.writePerfumes(const [_custom], archived: true);
    store.writeBottleSettings(const {'custom_test_1': BottleSetting(ml: 75)});
    store.writeCombos([
      LayeringCombo(
        id: 'combo-b',
        name: '두 번째 조합',
        perfumeIds: const ['creed_aventus', 'tf_oud_wood'],
        createdAt: DateTime(2026, 12, 2),
      ),
    ]);
    store.writePerfumePhotos({'custom_test_1': _bottlePhoto});
    await store.retryFailedWrites();
    await store.flush();
    expect(store.lastWriteError, isNull);
    await store.close();

    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readCollection(), {'tf_oud_wood'});
    expect(reopened.readPerfumes(archived: true).single.id, 'custom_test_1');
    expect(reopened.readBottleSettings()['custom_test_1']!.ml, 75);
    expect(reopened.readCombos().single.id, 'combo-b');
    expect(reopened.readPerfumePhotos(), {'custom_test_1': _bottlePhoto});
  });

  test('실패 목록이 있어도 복원 성공 뒤 새 기록을 저장하면 복원 전 데이터가 섞이지 않는다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    await db.customStatement(
      "CREATE TRIGGER fail_old_a BEFORE INSERT ON log_rows WHEN NEW.id = 'a' BEGIN SELECT RAISE(ABORT, 'blocked a'); END",
    );
    store.writeLogs([_log('a', 1)]);
    await store.flush();

    final backup = DiaryBackupData(
      exportedAt: DateTime(2026, 12, 12),
      logs: [_log('restored', 2)],
      collection: {'tf_oud_wood'},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
    );
    await backup.restoreTo(store, prefs);
    expect(store.lastWriteError, isNull);
    store.writeLogs([...store.readLogs(), _log('new', 3)]);
    await store.flush();
    await store.close();

    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readLogs().map((log) => log.id), unorderedEquals(['restored', 'new']));
    expect(reopened.readCollection(), {'tf_oud_wood'});
  });

  test('복원 사진 쓰기 실패 시 저장 데이터와 기존 사진 파일을 보존한다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    store.writeLogs([_log('before', 1, photo: _photoA)]);
    await store.flush();
    final beforeFiles = photoFiles().toSet();
    final beforeRows = await db.select(db.logRows).get();
    await photoDir().create(recursive: true);
    int hash(List<int> input) {
      var value = 0x811c9dc5;
      for (final byte in input) {
        value = ((value ^ byte) * 0x01000193) & 0xffffffff;
      }
      return value;
    }

    final idHash = hash(utf8.encode('blocked')).toRadixString(16).padLeft(8, '0');
    final dataHash = hash(base64Decode(_photoB)).toRadixString(16).padLeft(8, '0');
    for (var suffix = 0; suffix <= 100; suffix++) {
      final extra = suffix == 0 ? '' : '_$suffix';
      Directory('${photoDir().path}/log_blocked_${idHash}_${dataHash}${extra}.img').createSync();
    }
    final expectedFiles = photoFiles().toSet();
    final backup = DiaryBackupData(
      exportedAt: DateTime(2026, 12, 12),
      logs: [_log('blocked', 2, photo: _photoB)],
      collection: {'tf_oud_wood'},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
    );

    await expectLater(backup.restoreTo(store, prefs), throwsA(anything));
    expect(store.readLogs().map((log) => log.id), ['before']);
    expect(await db.select(db.logRows).get(), beforeRows);
    expect(photoFiles().toSet(), expectedFiles);
    expect(beforeFiles, isNotEmpty);
    await store.close();
  });

  test('기존 기록이 있는 복원 중 추가한 기록만 복원 기준에 적용한다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    final old1 = _log('old1', 1);
    final old2 = _log('old2', 2);
    store.writeLogs([old1, old2]);
    await store.flush();
    final restored = _log('restored', 3);
    final backup = DiaryBackupData(
      exportedAt: DateTime(2026, 12, 12),
      logs: [restored],
      collection: {'creed_aventus'},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
    );
    final restore = store.replaceAllFromBackup(
      logs: backup.logs,
      collection: backup.collection,
      bottleSettings: backup.bottleSettings,
      customPerfumes: backup.customPerfumes,
      archivedPerfumes: backup.archivedPerfumes,
      perfumePhotos: backup.perfumePhotos,
      layeringCombos: backup.layeringCombos,
      photosIncluded: true,
    );
    final added = _log('new', 4);
    store.writeLogs([added, old1, old2]);
    await restore;
    await store.flush();
    expect(store.readLogs().map((log) => log.id), unorderedEquals(['restored', 'new']));
    await store.close();

    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readLogs().map((log) => log.id), unorderedEquals(['restored', 'new']));
  });

  test('복원 중 접수한 컬렉션·향수·병 설정·조합·병 사진은 메모리와 재시작 뒤 일치한다', () async {
    SharedPreferences.setMockInitialValues({});
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    final backup = DiaryBackupData(
      exportedAt: DateTime(2026, 12, 12),
      logs: const [],
      collection: {'creed_aventus'},
      bottleSettings: const {'creed_aventus': BottleSetting(ml: 10)},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
    );
    final restore = store.replaceAllFromBackup(
      logs: backup.logs,
      collection: backup.collection,
      bottleSettings: backup.bottleSettings,
      customPerfumes: backup.customPerfumes,
      archivedPerfumes: backup.archivedPerfumes,
      perfumePhotos: backup.perfumePhotos,
      layeringCombos: backup.layeringCombos,
      photosIncluded: true,
    );
    final combo = LayeringCombo(
      id: 'during-restore',
      name: '복원 중 조합',
      perfumeIds: const ['creed_aventus', 'tf_oud_wood'],
      createdAt: DateTime(2026, 12, 12),
    );
    store.writeCollection({'tf_oud_wood'});
    store.writeBottleSettings(const {'tf_oud_wood': BottleSetting(ml: 75)});
    store.writePerfumes(const [_custom], archived: false);
    store.writePerfumes(const [_custom], archived: true);
    store.writeCombos([combo]);
    store.writePerfumePhotos(const {'custom_test_1': _bottlePhoto});
    await restore;
    await store.flush();
    expect(store.readCollection(), {'tf_oud_wood'});
    expect(store.readBottleSettings()['tf_oud_wood']?.ml, 75);
    expect(store.readPerfumes(archived: false).map((p) => p.id), ['custom_test_1']);
    expect(store.readPerfumes(archived: true).map((p) => p.id), ['custom_test_1']);
    expect(store.readCombos().map((c) => c.id), ['during-restore']);
    expect(store.readPerfumePhotos(), {'custom_test_1': _bottlePhoto});
    await store.close();

    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readCollection(), {'tf_oud_wood'});
    expect(reopened.readBottleSettings()['tf_oud_wood']?.ml, 75);
    expect(reopened.readPerfumes(archived: false).map((p) => p.id), ['custom_test_1']);
    expect(reopened.readPerfumes(archived: true).map((p) => p.id), ['custom_test_1']);
    expect(reopened.readCombos().map((c) => c.id), ['during-restore']);
    expect(reopened.readPerfumePhotos(), {'custom_test_1': _bottlePhoto});
  });

  test('병 사진 묶음 저장이 실패하면 성공한 사진은 저장하고 실패한 항목만 재시도한다', () async {
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    await db.customStatement(
      "CREATE TRIGGER fail_one_bottle BEFORE INSERT ON perfume_photo_rows WHEN NEW.perfume_id = 'custom_test_1' BEGIN SELECT RAISE(ABORT, 'blocked bottle'); END",
    );
    store.writePerfumePhotos({'custom_test_1': _photoA, 'custom_test_2': _bottlePhoto});
    await store.flush();
    expect(store.lastWriteError, isNotNull);
    expect((await db.select(db.perfumePhotoRows).get()).map((row) => row.perfumeId), [
      'custom_test_2',
    ]);
    expect(store.readPerfumePhotos(), {'custom_test_2': _bottlePhoto});

    await db.customStatement('DROP TRIGGER fail_one_bottle');
    await store.retryFailedWrites();
    expect(store.lastWriteError, isNull);
    await store.close();
    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readPerfumePhotos(), {'custom_test_1': _photoA, 'custom_test_2': _bottlePhoto});
  });
  test('기록 본문은 저장하고 실패한 사진 파일은 재시도한다', () async {
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    await photoDir().create(recursive: true);
    int hash(List<int> input) {
      var value = 0x811c9dc5;
      for (final byte in input) {
        value = ((value ^ byte) * 0x01000193) & 0xffffffff;
      }
      return value;
    }

    final idHash = hash(utf8.encode('photo_retry')).toRadixString(16).padLeft(8, '0');
    final dataHash = hash(base64Decode(_photoA)).toRadixString(16).padLeft(8, '0');
    for (var suffix = 0; suffix <= 100; suffix++) {
      final extra = suffix == 0 ? '' : '_$suffix';
      Directory('${photoDir().path}/log_photo_retry_${idHash}_${dataHash}${extra}.img')
          .createSync();
    }

    store.writeLogs([_log('photo_retry', 1, photo: _photoA)]);
    await store.flush();
    final row = (await db.select(db.logRows).get()).single;
    expect(row.photoFile, isNull);
    expect(store.lastWriteError, isNotNull);

    for (var suffix = 0; suffix <= 100; suffix++) {
      final extra = suffix == 0 ? '' : '_$suffix';
      Directory('${photoDir().path}/log_photo_retry_${idHash}_${dataHash}${extra}.img')
          .deleteSync();
    }
    await store.retryFailedWrites();
    expect(store.lastWriteError, isNull);
    await store.close();

    final reopened = await open();
    addTearDown(reopened.close);
    final restored = reopened.readLogs().single;
    expect(File(restored.photoFile!).readAsBytesSync(), base64Decode(_photoA));
  });

  test('복원은 읽지 못한 기록과 그 사진 파일을 남겨 둔다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DiaryDatabase(NativeDatabase(dbFile()));
    await photoDir().create(recursive: true);
    final unknownPhoto = File('${photoDir().path}/unreadable_log.img')
      ..writeAsBytesSync(base64Decode(_photoA));
    await db.customStatement(
      "INSERT INTO log_rows (id, perfume_id, sprayed_at, body, photo_file) VALUES ('broken', 'x', 0, '{bad', 'unreadable_log.img')",
    );
    final store = await DriftDiaryStore.open(db: db, photoDir: photoDir());
    final backup = DiaryBackupData(
      exportedAt: DateTime(2026, 12, 12),
      logs: [_log('restored', 2)],
      collection: const {},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {},
    );

    await backup.restoreTo(store, prefs);
    expect(
      (await db.select(db.logRows).get()).map((row) => row.id),
      unorderedEquals(['broken', 'restored']),
    );
    expect(unknownPhoto.existsSync(), isTrue);
    await store.close();
  });
}
