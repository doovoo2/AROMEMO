import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _photoA = 'ZmFrZV9sb2dfcGhvdG9fQQ==';
const _photoB = 'ZmFrZV9sb2dfcGhvdG9fQg==';
const _old = 'lelabo_fleur_doranger_27';
const _kept = 'lelabo_fleur_doranger27';
const _oldHermes = 'hermes_tdh_eau_givree';
const _keptHermes = 'hermes_terre_eau_givree';

SprayLog _log(String perfume, {List<String> layered = const []}) => SprayLog(
  id: 'log-$perfume',
  perfumeId: perfume,
  sprayedAt: DateTime(2026, 12, 1, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.neckL: 1, BodyPart.wristR: 2},
  layeredPerfumeIds: layered,
  perfumePoints: {
    if (layered.isNotEmpty) perfume: const {BodyPart.neckL: 1},
    for (final id in layered) id: const {BodyPart.wristR: 2},
  },
  memo: '지우면 안 되는 메모',
);

/// 두 번 등록됐던 향수를 하나로 합쳐도 예전 기록·컬렉션·병 사진·백업이 이어지는지.
void main() {
  test('지운 향수는 카탈로그에 없고, 남긴 향수는 있다', () {
    final ids = [for (final p in sampleCatalog) p.id];
    expect(ids.toSet(), hasLength(ids.length));
    for (final MapEntry(key: old, value: kept) in replacedPerfumeIds.entries) {
      expect(ids, isNot(contains(old)));
      expect(ids, contains(kept));
      expect(perfumeById(old)?.id, kept);
    }
  });

  test('같은 브랜드에 이름이 같은 향수가 두 번 등록되지 않는다', () {
    final seen = <String, String>{};
    for (final p in sampleCatalog) {
      final key = '${p.brand}|${searchKey(p.name)}|${p.concentration.name}';
      expect(seen[key], isNull, reason: '${p.id} = ${seen[key]}');
      seen[key] = p.id;
    }
  });

  test('예전 기록과 조합을 읽으면 남긴 향수로 바뀌고 횟수는 그대로다', () {
    final log = SprayLog.fromJson(_log(_old, layered: ['creed_aventus', _oldHermes]).toJson());
    expect(log.perfumeId, _kept);
    expect(log.layeredPerfumeIds, ['creed_aventus', _keptHermes]);
    expect(log.totalFor(_kept), 1);
    expect(log.totalFor(_keptHermes), 2);
    expect(log.memo, '지우면 안 되는 메모');

    // 같은 향수의 두 이름을 레이어링했던 기록도 전체 횟수를 잃지 않습니다.
    final same = SprayLog.fromJson(_log(_old, layered: [_kept]).toJson());
    expect(same.layeredPerfumeIds, isEmpty);
    expect(same.totalFor(_kept), 3);

    LayeringCombo combo(List<String> ids) => LayeringCombo.fromJson({
      'id': 'c',
      'perfume_ids': ids,
      'points': {
        ids.first: {BodyPart.neckL.code: 2},
      },
    });
    final read = combo([_old, 'creed_aventus']);
    expect(read.perfumeIds, [_kept, 'creed_aventus']);
    expect(read.points[_kept], {BodyPart.neckL: 2});
    expect(combo([_old, _kept]).perfumeIds, hasLength(2));
  });

  test('기기 DB의 컬렉션·병 설정·병 사진이 남긴 향수로 옮겨지고, 지운 사진이 되살아나지 않는다', () async {
    final tmp = Directory.systemTemp.createTempSync('aromemo_replaced');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });
    Future<DriftDiaryStore> open() => DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase(File('${tmp.path}/d.sqlite'))),
      photoDir: Directory('${tmp.path}/photos'),
    );

    var store = await open();
    store.writeLogs([_log(_old)]);
    store.writeCollection({_old, 'creed_aventus', _oldHermes, _keptHermes});
    store.writeBottleSettings({_old: const BottleSetting(ml: 30)});
    store.writePerfumePhotos({_old: _photoA, _oldHermes: _photoA, _keptHermes: _photoB});
    await store.close();

    store = await open();
    expect(store.readLogs().single.perfumeId, _kept);
    expect(store.readCollection(), {_kept, 'creed_aventus', _keptHermes});
    expect(store.readBottleSettings()[_kept]?.ml, 30);
    expect(store.readPerfumePhotos(), {_kept: _photoA, _keptHermes: _photoB});
    store.writePerfumePhotos({_keptHermes: _photoB});
    await store.close();

    store = await open();
    expect(store.readPerfumePhotos(), {_keptHermes: _photoB});
    await store.close();
  });

  test('예전 백업을 복원하고, PRO가 끝나 풀린 목록을 읽어도 남긴 향수로 이어진다', () async {
    final raw = DiaryBackupData(
      exportedAt: DateTime(2026, 12, 12),
      logs: [_log(_old)],
      collection: const {_old, _kept},
      bottleSettings: const {_old: BottleSetting(ml: 30)},
      customPerfumes: const [],
      archivedPerfumes: const [],
      perfumePhotos: const {_old: _photoA},
    ).toJsonString();
    final backup = DiaryBackupData.parse(raw);
    expect(backup.logs.single.perfumeId, _kept);
    expect(backup.collection, {_kept});
    expect(backup.bottleSettings.keys, [_kept]);
    expect(backup.perfumePhotos, {_kept: _photoA});

    SharedPreferences.setMockInitialValues({
      CollectionController.releasedKey: [_old, 'creed_aventus', _kept],
    });
    final prefs = await SharedPreferences.getInstance();
    expect(CollectionController.releasedOf(prefs), [_kept, 'creed_aventus']);
  });
}
