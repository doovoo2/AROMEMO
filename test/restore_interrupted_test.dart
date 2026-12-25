import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/local_file_image_io.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/diary_archive.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-26 백업 복원 시험에서 찾은 것: 복원하는 도중 앱이 꺼졌을 때 남는 것들.
const _password = 'long enough password';

SprayLog _log(int i, {String? photo}) => SprayLog(
  id: 'log-$i',
  perfumeId: 'byredo_blanche',
  sprayedAt: DateTime(2026, 12, i, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.neckL: 1},
  photoBase64: photo,
);

DiaryBackupData _backup(List<SprayLog> logs, {Map<String, String> bottles = const {}}) =>
    DiaryBackupData(
      exportedAt: DateTime(2026, 12, 26),
      logs: logs,
      collection: const {'byredo_blanche'},
      bottleSettings: const {},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: bottles,
      avatar: const Avatar(nickname: '새 아바타'),
      appPreset: AppPreset.values.last,
    );

/// 무엇을 쓰든 실패하는 설정 저장소.
class _BrokenPrefs implements SharedPreferences {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('저장할 수 없음');
}

void main() {
  late Directory root;
  late Directory photos;
  late SharedPreferences prefs;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('aromemo_interrupted');
    photos = Directory('${root.path}/photos');
    SharedPreferences.setMockInitialValues({
      'avatar_v1': jsonEncode(const Avatar(nickname: '옛 아바타').toJson()),
      'app_preset_v1': AppPreset.values.first.name,
    });
    prefs = await SharedPreferences.getInstance();
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<DriftDiaryStore> open() => DriftDiaryStore.open(
    db: DiaryDatabase(NativeDatabase(File('${root.path}/diary.db'))),
    photoDir: photos,
  );
  String nickname() => (jsonDecode(prefs.getString('avatar_v1')!) as Map)['nickname'] as String;
  List<String> files() => [for (final f in photos.listSync()) f.uri.pathSegments.last]..sort();

  test('일기를 바꾼 직후 앱이 꺼져도 다음에 열 때 아바타와 테마가 백업의 것이 된다', () async {
    var store = await open();
    final backup = _backup([_log(1)]);
    // 일기 DB는 바뀌고 설정은 쓰지 못한 상태에서 앱이 꺼집니다.
    await store.replaceAllFromBackup(
      logs: backup.logs,
      collection: backup.collection,
      bottleSettings: backup.bottleSettings,
      customPerfumes: backup.customPerfumes,
      archivedPerfumes: backup.archivedPerfumes,
      perfumePhotos: backup.perfumePhotos,
      layeringCombos: backup.layeringCombos,
      photosIncluded: true,
      settings: backup.settings,
    );
    await store.close();
    expect(nickname(), '옛 아바타');

    store = await open();
    await store.applyRestoredSettings(prefs);
    expect(store.readLogs().single.id, 'log-1');
    expect(nickname(), '새 아바타');
    expect(prefs.getString('app_preset_v1'), AppPreset.values.last.name);

    // 한 번만 합니다. 그 뒤에 사용자가 바꾼 아바타를 다시 덮어쓰지 않습니다.
    await prefs.setString('avatar_v1', jsonEncode(const Avatar(nickname: '고친 아바타').toJson()));
    await store.close();
    store = await open();
    addTearDown(store.close);
    await store.applyRestoredSettings(prefs);
    expect(nickname(), '고친 아바타');
  });

  test('끝까지 복원했으면 다음에 열 때 설정을 다시 쓰지 않는다', () async {
    var store = await open();
    await _backup([_log(1)]).restoreTo(store, prefs);
    expect(nickname(), '새 아바타');
    await prefs.setString('avatar_v1', jsonEncode(const Avatar(nickname: '고친 아바타').toJson()));
    await store.close();
    store = await open();
    addTearDown(store.close);
    await store.applyRestoredSettings(prefs);
    expect(nickname(), '고친 아바타');
  });

  test('설정을 쓰지 못하면 알리고 일기는 복원한다', () async {
    final store = await open();
    addTearDown(store.close);
    final failed = <String>{};
    await _backup([_log(1)]).restoreTo(store, _BrokenPrefs(), onPreferenceSaveError: failed.add);
    expect(failed, {'avatar', 'theme'});
    expect(store.readLogs().single.id, 'log-1');
  });

  test('쓰이지 않는 사진만 지우고, 읽지 못한 기록과 병의 사진은 남긴다', () async {
    var store = await open();
    store
      ..writeLogs([_log(1, photo: 'AQID'), _log(2, photo: 'BAUG')])
      ..writePerfumePhotos({'byredo_blanche': 'BwgJ'});
    await store.close();
    final db = DiaryDatabase(NativeDatabase(File('${root.path}/diary.db')));
    // 1번은 이 앱이 읽지 못하는 기록, 2번은 복원 때 이름표만 바꿔 남긴 원본입니다.
    await db.customStatement("UPDATE log_rows SET body = '{' WHERE id = 'log-1'");
    await db.customStatement("UPDATE log_rows SET id = 'unreadable:log-2' WHERE id = 'log-2'");
    // 이름 앞에 폴더가 붙어 이 앱이 거부하는 사진도, 이름이 같은 파일은 남깁니다.
    File('${photos.path}/log_odd_1_2.img').writeAsBytesSync([1]);
    await db.customStatement(
      "INSERT INTO log_rows (id,perfume_id,sprayed_at,body,photo_file) "
      "VALUES ('odd','x',0,'{','photos/log_odd_1_2.img')",
    );
    await db.close();
    final kept = files();
    expect(kept, hasLength(4));
    File('${photos.path}/log_left_1_2.img').writeAsBytesSync([1]);
    File('${photos.path}/다른 파일.txt').writeAsBytesSync([1]);

    store = await open();
    addTearDown(store.close);
    await store.clearUnusedPhotos();
    expect(files(), [...kept, '다른 파일.txt']..sort());
    expect(store.lastWriteError, isNull);
  });

  test('사진을 치우는 동안 붙인 새 사진은 지우지 않는다', () async {
    final store = await open();
    addTearDown(store.close);
    store.writeLogs([_log(1, photo: 'AQID')]);
    final sweep = store.clearUnusedPhotos();
    store.writeLogs([_log(2, photo: 'BAUG'), ...store.readLogs()]);
    await sweep;
    await store.flush();
    expect(files(), hasLength(2));
  });

  test('가리키는 사진이 하나도 없으면 사진 폴더를 비우지 않는다', () async {
    final store = await open();
    addTearDown(store.close);
    File('${photos.path}/log_left_1_2.img').writeAsBytesSync([1]);
    await store.clearUnusedPhotos();
    expect(files(), ['log_left_1_2.img']);
  });

  test('백업 파일의 사진은 메모리에 올리지 않고 임시 폴더에 풀었다가 사진 폴더로 옮긴다', () async {
    final archive = File('${root.path}/a.aromemo');
    final staged = Directory('${root.path}/staged');
    final photo = base64Encode(Uint8List(300000)..[7] = 9);
    await DiaryArchive.write(
      archive,
      _backup(
        [_log(1, photo: photo), _log(2), _log(3, photo: 'AQID')],
        bottles: {'x': 'BAUG'},
      ),
      _password,
    );
    final percents = <int>[];
    final data = await DiaryArchive.read(
      archive,
      _password,
      photoDir: staged,
      onProgress: percents.add,
    );
    expect(data.logs.map((l) => l.photoBase64), everyElement(isNull));
    expect(data.logs.map((l) => l.photoFile != null), [true, false, true]);
    expect(staged.listSync(), hasLength(2));
    expect(percents, isNotEmpty);
    expect(percents.last, 100);

    final store = await open();
    addTearDown(store.close);
    await data.restoreTo(store, prefs);
    expect(staged.listSync(), isEmpty, reason: '복사하지 않고 옮겨 저장 공간을 두 배로 쓰지 않는다');
    final back = {for (final l in await store.readLogsWithPhotoData()) l.id: l.photoBase64};
    expect(back, {'log-1': photo, 'log-2': null, 'log-3': 'AQID'});
    for (final l in store.readLogs()) {
      if (l.photoFile case final path?) expect(File(path).parent.path, photos.path);
    }
    // 같은 백업을 다시 불러와도 사진이 두 벌이 되지 않습니다.
    final again = await DiaryArchive.read(archive, _password, photoDir: staged);
    await again.restoreTo(store, prefs);
    expect(files(), hasLength(3));
  });

  test('풀어 둔 사진이 사라졌으면 복원하지 않고 원래 일기를 그대로 둔다', () async {
    final archive = File('${root.path}/a.aromemo');
    final staged = Directory('${root.path}/staged');
    await DiaryArchive.write(
      archive,
      _backup([_log(1, photo: 'AQID'), _log(2, photo: 'BAUG')]),
      _password,
    );
    final data = await DiaryArchive.read(archive, _password, photoDir: staged);
    staged.listSync().last.deleteSync();
    final store = await open();
    addTearDown(store.close);
    store.writeLogs([_log(9, photo: 'BwgJ')]);
    await store.flush();
    final before = files();
    await expectLater(data.restoreTo(store, prefs), throwsA(isA<FileSystemException>()));
    expect(store.readLogs().single.id, 'log-9');
    expect(nickname(), '옛 아바타');
    expect(files(), before);
  });

  test('앱을 열 때 풀다 만 백업 사진 폴더도 지운다', () async {
    final cache = Directory('${root.path}/cache')..createSync();
    final name = 'aromemo-${'0a' * 16}.tmp';
    File('${cache.path}/$name').writeAsBytesSync([1]);
    File('${cache.path}/$name.d/0').createSync(recursive: true);
    File('${cache.path}/keep').writeAsBytesSync([1]);
    await clearTempCopiesIn(cache);
    expect(cache.listSync(), hasLength(3), reason: '쓰는 중일 수 있어 앱을 열 때만 지운다');
    await clearTempCopiesIn(cache, backups: true);
    expect([for (final f in cache.listSync()) f.uri.pathSegments.last], ['keep']);
  });
}
