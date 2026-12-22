import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/diary_store.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_billing.dart';

/// 12-22 점검에서 나온 저장·컬렉션 쪽 실수 방지.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory tmp;
  late SharedPreferences prefs;

  /// 12-17·12-19에 카탈로그에서 뺀 향수.
  const removed = ['miumiu_twist', 'lancome_idole_aura', 'tamburins_haystacks', 'smn_iris'];

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('data_foolproof');
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    prefs = await SharedPreferences.getInstance();
  });
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows에서 파일이 아직 잡혀 있을 수 있습니다.
    }
  });

  DiaryDatabase database() => DiaryDatabase(NativeDatabase(File('${tmp.path}/diary.sqlite')));

  Future<DriftDiaryStore> open({DiaryDatabase? db}) => DriftDiaryStore.open(
    db: db ?? database(),
    photoDir: Directory('${tmp.path}/photos'),
    legacyPrefs: prefs,
  );

  ProviderContainer scope(DiaryStore store, ProState pro) {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        diaryStoreProvider.overrideWithValue(store),
        proOverride(pro),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 50));

  group('목록에서 빠진 향수는 무료 5칸을 차지하지 않는다', () {
    test('화면에 한 개만 보이면 네 개를 더 담을 수 있고, 저장본과 백업에는 그대로 남는다', () async {
      final store = await open();
      store.writeCollection({...removed, 'creed_aventus'});
      await store.flush();
      final c = scope(store, free);
      final n = c.read(collectionProvider.notifier);
      expect(c.read(collectionProvider), {'creed_aventus'});
      expect(free.canAddToCollection(c.read(collectionProvider), 'byredo_blanche'), isTrue);

      n
        ..add('byredo_blanche')
        ..remove('creed_aventus');
      await store.flush();
      expect(c.read(collectionProvider), {'byredo_blanche'});
      expect(store.readCollection(), {...removed, 'byredo_blanche'});
      final backup = await DiaryBackupData.fromStore(store, prefs);
      expect(backup.collection, containsAll(removed));
      await store.close();
    });

    test('PRO가 끝나 정리할 때 보이는 향수 다섯 개가 남는다', () async {
      final store = await open();
      final real = [for (final p in sampleCatalog.take(6)) p.id];
      store.writeCollection({...real, ...removed});
      await store.flush();
      final c = scope(store, free);
      c.read(collectionProvider.notifier).applyLimit(free);
      await settle();
      expect(c.read(collectionProvider).toList(), real.sublist(1));
      expect(CollectionController.releasedOf(prefs), [real.first]);
      expect(c.read(releasedNoticeProvider), 1);
      await store.flush();
      expect(store.readCollection(), {...removed, ...real.sublist(1)});
      await store.close();
    });

    test('풀린 목록에 있던 향수가 목록에서 빠졌어도 PRO로 돌아올 때 칸을 차지하지 않는다', () async {
      await prefs.setStringList(CollectionController.releasedKey, [removed.first, 'tf_oud_wood']);
      final store = await open();
      store.writeCollection({'creed_aventus'});
      await store.flush();
      final c = scope(store, paid);
      c.read(collectionProvider.notifier).applyLimit(paid);
      await settle();
      expect(c.read(collectionProvider).toList(), ['tf_oud_wood', 'creed_aventus']);
      expect(store.readCollection(), {removed.first, 'tf_oud_wood', 'creed_aventus'});
      await store.close();
    });

    test('직접 등록한 향수는 지금처럼 센다', () async {
      final store = await open();
      final mine = Perfume.fromJson({
        ...sampleCatalog.first.toJson(),
        'id': 'custom-1',
        'name_ko': '내 향수',
      });
      store
        ..writePerfumes([mine], archived: false)
        ..writeCollection({'custom-1', 'creed_aventus'});
      await store.flush();
      expect(scope(store, free).read(collectionProvider), {'custom-1', 'creed_aventus'});
      await store.close();
    });
  });

  group('PRO로 돌아올 때 컬렉션을 저장하지 못하면 풀린 목록을 남긴다', () {
    Future<void> check(List<String> released, {String? addAfter}) async {
      await prefs.setStringList(CollectionController.releasedKey, released);
      final db = database();
      final store = await open(db: db);
      addTearDown(store.close);
      store.writeCollection({'creed_aventus'});
      await store.flush();
      await db.customStatement(
        "CREATE TRIGGER full BEFORE INSERT ON collection_rows BEGIN SELECT RAISE(ABORT,'full'); END",
      );
      final c = scope(store, paid);
      final collection = c.read(collectionProvider.notifier);
      // 화면은 PRO 상태가 다시 올 때마다 부릅니다.
      collection
        ..applyLimit(paid)
        ..applyLimit(paid);
      if (addAfter != null) collection.add(addAfter);
      for (var i = 0; i < 20; i++) {
        await store.flush();
        await Future<void>.delayed(Duration.zero);
      }
      expect(store.lastWriteError, isNotNull);
      expect(prefs.getStringList(CollectionController.releasedKey), released);
    }

    test('목록에서 빠진 향수가 섞여 있어도', () => check([removed.first, 'tf_oud_wood']));

    test('바로 다른 향수를 담아도', () => check(['tf_oud_wood'], addAfter: 'byredo_blanche'));
  });

  test('임시 저장소로 열린 날에는 풀린 향수 목록을 건드리지 않는다', () async {
    var store = await open();
    final five = {for (final p in sampleCatalog.take(5)) p.id};
    store.writeCollection(five);
    await store.flush();
    await store.close();
    const released = ['dior_sauvage_edp', 'tf_oud_wood'];
    await prefs.setStringList(CollectionController.releasedKey, released);

    // 이번 실행은 DB를 열지 못해 임시 저장소.
    final c = scope(PrefsDiaryStore(prefs, isFallback: true), paid);
    c.read(collectionProvider.notifier).applyLimit(paid);
    await settle();
    expect(CollectionController.releasedOf(prefs), released);

    // 다음 실행은 DB가 열림.
    store = await open();
    final c2 = scope(store, paid);
    c2.read(collectionProvider.notifier).applyLimit(paid);
    await store.flush();
    expect(c2.read(collectionProvider), containsAll(released));
    await store.close();
  });

  test('상세 화면에서 뺀 향수는 PRO로 돌아와도 되살아나지 않는다', () async {
    await prefs.setStringList(CollectionController.releasedKey, ['tf_oud_wood']);
    final store = await open();
    store.writeCollection({'creed_aventus'});
    final c = scope(store, paid);
    final n = c.read(collectionProvider.notifier)..add('tf_oud_wood');
    expect(n.toggle('tf_oud_wood'), isFalse);
    expect(n.toggle('byredo_blanche'), isTrue);
    n.applyLimit(paid);
    expect(c.read(collectionProvider), {'creed_aventus', 'byredo_blanche'});
    await store.flush();
    await store.close();
  });

  test('직접 등록 향수를 지우다 보관함 저장만 실패해도 기록의 이름을 잃지 않는다', () async {
    final db = database();
    final store = await open(db: db);
    final custom = Perfume.fromJson({
      ...sampleCatalog.first.toJson(),
      'id': 'custom-1',
      'name_ko': '내 향수',
    });
    store
      ..writePerfumes([custom], archived: false)
      ..writeLogs([
        SprayLog(
          id: 'log-1',
          perfumeId: 'custom-1',
          sprayedAt: DateTime(2026, 12, 1, 9),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.neckL: 1},
        ),
      ]);
    await store.flush();
    // 보관함에 넣는 쓰기만 실패합니다(그 사이 종료되거나 저장 공간이 부족한 것과 같은 결과).
    await db.customStatement(
      'CREATE TRIGGER t BEFORE INSERT ON perfume_rows WHEN NEW.archived = 1 '
      "BEGIN SELECT RAISE(ABORT, 'x'); END",
    );
    expect(deleteCustomPerfume(scope(store, paid).read, custom), isTrue);
    await store.flush();
    expect(store.lastWriteError, isNotNull);
    Future<List<(String, bool)>> rows() async => [
      for (final r in await db.select(db.perfumeRows).get()) (r.id, r.archived),
    ];
    expect(await rows(), [('custom-1', false)], reason: '보관하지 못했으면 목록에서도 지우지 않음');

    // 문제가 풀리면 다시 저장할 때 보관함으로 옮겨집니다.
    await db.customStatement('DROP TRIGGER t');
    await store.retryFailedWrites();
    expect(store.lastWriteError, isNull);
    expect(await rows(), [('custom-1', true)]);
    await store.close();
  });

  group('열 수 없는 내 병 사진', () {
    int missing(DriftDiaryStore store) {
      try {
        store.verifiedFileBackupLogs();
        return 0;
      } on BackupPhotosUnavailable catch (e) {
        return e.gaps!.bottlePhotos;
      }
    }

    test('새로 붙이면 앱을 다시 켜지 않아도 백업에서 빠지는 것으로 묻지 않는다', () async {
      var store = await open();
      store.writePerfumePhotos({'creed_aventus': 'AQID', 'tf_oud_wood': 'BAUG'});
      await store.flush();
      await store.close();
      for (final f in Directory('${tmp.path}/photos').listSync()) {
        f.deleteSync();
      }
      store = await open();
      addTearDown(store.close);
      expect(missing(store), 2);
      store.writePerfumePhotos({'creed_aventus': 'AQID'});
      await store.flush();
      expect(missing(store), 1, reason: '아직 못 여는 한 장은 계속 알린다');
      store.writePerfumePhotos({'creed_aventus': 'AQID', 'tf_oud_wood': 'BAUG'});
      await store.flush();
      expect(missing(store), 0);
    });

    test('예전 앱에서 못 옮긴 사진은 사진이 든 백업으로 복원한 뒤에는 다시 묻지 않는다', () async {
      await prefs.setString('legacy_unreadable_photo_v1_perfume_creed_aventus', '%%%');
      await prefs.setString('legacy_unreadable_photo_v1_log_old', '%%%');
      var store = await open();
      expect(missing(store), 1);
      final backup = DiaryBackupData(
        exportedAt: DateTime(2026, 12, 22),
        logs: [
          SprayLog(
            id: 'old',
            perfumeId: 'creed_aventus',
            sprayedAt: DateTime(2026, 12, 1),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.neckL: 1},
          ),
        ],
        collection: const {},
        bottleSettings: const {},
        customPerfumes: const [],
        archivedPerfumes: const [],
        perfumePhotos: const {},
      );
      await backup.restoreTo(store, prefs);
      expect(missing(store), 0);
      await store.close();
      store = await open();
      addTearDown(store.close);
      expect(store.verifiedFileBackupLogs(), hasLength(1), reason: '다시 켜도 빠지는 것이 없다');
      expect(
        prefs.getString('legacy_unreadable_photo_v1_perfume_creed_aventus'),
        '%%%',
        reason: '원본은 지우지 않는다',
      );
    });
  });

  test('읽지 못한 향수·조합·병 설정은 다른 것을 저장해도 지워지지 않는다', () async {
    final db = database();
    var store = await open(db: db);
    Perfume mine(int i) =>
        Perfume.fromJson({...sampleCatalog.first.toJson(), 'id': 'custom-$i', 'name_ko': '향수 $i'});
    LayeringCombo combo(int i) => LayeringCombo(
      id: 'combo-$i',
      name: '조합 $i',
      perfumeIds: [sampleCatalog.first.id, sampleCatalog[i].id],
      points: const {},
      createdAt: DateTime(2026, 12, i),
    );
    store
      ..writePerfumes([mine(1), mine(2)], archived: false)
      ..writeCombos([combo(1), combo(2)])
      ..writeBottleSettings({'a': const BottleSetting(), 'b': const BottleSetting()});
    await store.flush();
    // 지금 앱이 읽지 못하는 내용(다음 버전이 쓴 형식이나 깨진 줄).
    for (final (table, key, id) in const [
      ('perfume_rows', 'id', 'custom-1'),
      ('combo_rows', 'id', 'combo-1'),
      ('bottle_rows', 'perfume_id', 'a'),
    ]) {
      await db.customStatement("UPDATE $table SET body = '{broken' WHERE $key = ?", [id]);
    }
    await store.close();

    final again = database();
    store = await open(db: again);
    expect(store.readPerfumes(archived: false).map((p) => p.id), ['custom-2']);
    store
      ..writePerfumes([...store.readPerfumes(archived: false), mine(3)], archived: false)
      ..writeCombos([combo(3), ...store.readCombos()])
      ..writeBottleSettings({...store.readBottleSettings(), 'c': const BottleSetting()});
    await store.flush();
    expect(store.lastWriteError, isNull);
    Future<Set<String>> ids(String table, String key) async => {
      for (final r in await again.customSelect('SELECT $key AS k FROM $table').get())
        r.read<String>('k'),
    };
    expect(await ids('perfume_rows', 'id'), {'custom-1', 'custom-2', 'custom-3'});
    expect(await ids('combo_rows', 'id'), {'combo-1', 'combo-2', 'combo-3'});
    expect(await ids('bottle_rows', 'perfume_id'), {'a', 'b', 'c'});

    // 같은 id를 다시 등록하면 읽지 못한 줄 대신 새 내용을 씁니다(저장이 막히지 않음).
    store.writePerfumes([...store.readPerfumes(archived: false), mine(1)], archived: false);
    await store.flush();
    expect(store.lastWriteError, isNull);
    final row = await (again.select(
      again.perfumeRows,
    )..where((t) => t.id.equals('custom-1'))).getSingle();
    expect(jsonDecode(row.body), containsPair('name_ko', '향수 1'));
    // 그 뒤에는 보통 향수처럼 지워집니다.
    store.writePerfumes([mine(2)], archived: false);
    await store.flush();
    expect(await ids('perfume_rows', 'id'), {'custom-2'});
    await store.close();
  });
}
