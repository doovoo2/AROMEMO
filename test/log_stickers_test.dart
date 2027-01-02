import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/log_sticker.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_billing.dart';

const _rain = LogSticker(Sticker.underUmbrella, .3, .4);
const _book = LogSticker(Sticker.firstPage, .5, .6);

class _Broken extends PrefsDiaryStore {
  _Broken(super.prefs);

  @override
  Object? get lastWriteError => StateError('write');
}

ProviderContainer _container(SharedPreferences prefs, DiaryStore store) {
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      diaryStoreProvider.overrideWithValue(store),
      proOverride(free),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

SprayLog _edit(SprayLog l) => l.edited(
  perfumeId: l.perfumeId,
  layeredPerfumeIds: [],
  points: l.points,
  perfumePoints: {},
  sprayedAt: l.sprayedAt,
  occasion: l.occasion,
  tags: l.tags,
  memo: '고침',
  keepPhoto: false,
  photoBase64: 'ZGVm',
);

const _old =
    '{"id":"a","perfume_id":"creed_aventus","sprayed_at":"2026-12-05T09:00:00.000",'
    '"occasion":"before_work","points":{"wrist_l":1},"tags":["카페"],"memo":"기억할 날",'
    '"photo_base64":"YWJj","weather_kind":"clear","weather_temp_c":12.5,"weather_place":"서울",'
    '"check":{"stay":"soft","again":"yes","at":"2026-12-05T11:00:00.000"},"ask_after_min":120}';

SprayLog _read([Object? raw]) =>
    SprayLog.fromJson({...jsonDecode(_old) as Map<String, dynamic>, 'stickers': ?raw});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('스티커가 없으면 사진과 답까지 옛 JSON과 글자 단위로 일치한다', () {
    for (final raw in [
      null,
      [],
      'oops',
      {},
      [null, 42, false],
    ]) {
      expect(jsonEncode(_read(raw)), _old);
    }
  });

  test('깨진 스티커만 건너뛰고 유효한 세 장의 자리만 0~1에서 반올림한다', () {
    final log = _read([
      {'name': 'bad', 'x': 0, 'y': 1},
      {'name': 'firstPage', 'x': double.infinity, 'y': 1},
      {'name': 'firstPage', 'x': 0, 'y': '1'},
      {'name': 'firstPage', 'x': 1},
      {'name': 'firstPage', 'x': -1, 'y': 1.2},
      {'name': 'underUmbrella', 'x': 0.3556, 'y': 0.1234},
      {'name': 'firstPage', 'x': 0.2, 'y': 0.4},
      {'name': 'firstSnow', 'x': 0.6, 'y': 0.3},
    ]);
    final body = log.toJson();
    expect(body.remove('stickers'), [
      {'name': 'firstPage', 'x': 0.0, 'y': 1.0},
      {'name': 'underUmbrella', 'x': 0.356, 'y': 0.123},
      {'name': 'firstPage', 'x': 0.2, 'y': 0.4},
    ]);
    expect(jsonEncode(body), _old);
  });

  test('붙인 뒤 사진·아바타·답·질문 시각을 바꿔도 남고 일기 편집과 되돌리기는 최신 자리를 지킨다', () async {
    final c = _container(prefs, PrefsDiaryStore(prefs));
    final logs = c.read(logsProvider.notifier);
    final before = _read();
    final edited = _edit(before);
    logs.add(before);
    expect(await logs.saveStickers('a', [_rain]), isTrue);
    final placed = c.read(logsProvider).single;
    expect(placed.withStickers([]).toJson(), before.toJson());
    expect(_edit(placed).stickers, [_rain]);
    expect(placed.withPhoto('ZGVm').withPhotoFile('a.img').stickers, [_rain]);
    expect(await logs.updateAndWait(edited), isTrue);
    expect(c.read(logsProvider).single.stickers, [_rain]);
    logs.keepAvatar(const Avatar());
    expect(c.read(logsProvider).single.stickers, [_rain]);
    expect(await logs.saveWearCheck('a', null), isTrue);
    expect(c.read(logsProvider).single.stickers, [_rain]);
    logs.update(c.read(logsProvider).single.withAskAfter(90));
    expect(await logs.saveStickers('a', [_book]), isTrue);
    final latest = c.read(logsProvider).single;
    expect(latest.memo, '고침');
    expect(latest.photoBase64, 'ZGVm');
    expect(latest.check, isNull);
    expect(latest.avatar, isNotNull);
    logs.undoEdit(before, edited);
    final undone = c.read(logsProvider).single;
    expect(undone.stickers, [_book]);
    expect(undone.askAfterMinutes, 90);
    expect(undone.check, isNull);
    expect(undone.photoBase64, before.photoBase64);
    expect(await logs.saveStickers('a', [], expected: [_rain]), isFalse);
    expect(await logs.saveStickers('a', [_rain, _rain, _rain, _book]), isFalse);
    logs.remove('a');
    expect(await logs.saveStickers('a', [_rain]), isFalse);
    expect(c.read(logsProvider), isEmpty);
  });

  test('저장 실패 시 다른 편집을 보존하며 자리와 저장 대기본만 되돌린다', () async {
    final store = _Broken(prefs);
    final c = _container(prefs, store);
    final logs = c.read(logsProvider.notifier)..add(_read());
    final saved = logs.saveStickers('a', [_rain]);
    logs.update(_edit(c.read(logsProvider).single));
    expect(await saved, isFalse);
    for (final l in [c.read(logsProvider).single, store.readLogs().single]) {
      expect(l.toJson(), _edit(_read()).toJson());
    }
  });

  test('옛 백업부터 SQLite 재시작·사진 파일·백업 생성·복원·마지막 한 장 떼기까지 보존', () async {
    final dir = await Directory.systemTemp.createTemp('sticker_diary_');
    Future<DriftDiaryStore> open() => DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase(File('${dir.path}/test.sqlite'))),
      photoDir: Directory('${dir.path}/photos'),
    );
    addTearDown(() => dir.delete(recursive: true));
    final old = DiaryBackupData.parse(
      '{"schema":"${DiaryBackupData.schemaTag}","version":1,'
      '"collection":[],"photos_included":true,"logs":[$_old]}',
    );
    expect(jsonEncode(old.logs.single), _old);
    final original = await open();
    await old.restoreTo(original, prefs);
    await original.close();
    final store = await open();
    final path = store.readLogs().single.photoFile!;
    final logs = _container(prefs, store).read(logsProvider.notifier);
    expect(await logs.saveStickers('a', [_rain, _book, _rain]), isTrue);
    await store.close();
    final reopened = await open();
    addTearDown(reopened.close);
    expect(reopened.readLogs().single.photoFile, path);
    expect(await File(path).readAsBytes(), base64Decode('YWJj'));
    final backup = await DiaryBackupData.fromStore(reopened, prefs);
    final restored = DiaryBackupData.parse(backup.toJsonString());
    expect(restored.logs.single.stickers, [_rain, _book, _rain]);
    expect(jsonEncode(restored.logs.single.withStickers([])), _old);
    await restored.restoreTo(reopened, prefs);
    expect(reopened.readLogs().single.stickers, [_rain, _book, _rain]);
    final c = _container(prefs, reopened);
    expect(await c.read(logsProvider.notifier).saveStickers('a', []), isTrue);
    expect(jsonEncode((await reopened.readLogsWithPhotoData()).single), _old);
  });

  test('5,000건 중 한 장 붙이기만 하면 획득 조건·캐릭터 재계산 없이 최신순 색인만 갱신', () async {
    final dir = await Directory.systemTemp.createTemp('sticker_many_');
    addTearDown(() => dir.delete(recursive: true));
    final store = await DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase.memory()),
      photoDir: dir,
    );
    addTearDown(store.close);
    store.writeLogs([
      for (var i = 0; i < 5000; i++)
        SprayLog(
          id: '$i',
          perfumeId: 'creed_aventus',
          sprayedAt: DateTime(2026, 12, 5).subtract(Duration(hours: i)),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.wristL: 1},
          stickers: i == 8 ? [_rain, _rain] : [],
        ),
    ]);
    await store.flush();
    final c = _container(prefs, store);
    final progress = c.read(stickerProgressProvider);
    final timeline = c.read(characterTimelineProvider);
    expect(c.read(usedStickersProvider), [Sticker.underUmbrella]);
    final watch = Stopwatch()..start();
    final result = c.read(logsProvider.notifier).saveStickers('0', [_book, _rain, _book]);
    expect(c.read(usedStickersProvider), [Sticker.firstPage, Sticker.underUmbrella]);
    expect(c.read(stickerDaysProvider)[Sticker.underUmbrella]!.map((l) => l.id), ['0', '8']);
    expect(c.read(stickerProgressProvider), same(progress));
    expect(c.read(characterTimelineProvider), same(timeline));
    watch.stop();
    printOnFailure('5,000건에서 붙이기와 색인 갱신 (DB 완료 대기 제외) ${watch.elapsedMicroseconds}μs');
    expect(await result, isTrue);
    c.read(logsProvider.notifier).remove('8');
    expect(c.read(stickerProgressProvider), isNot(same(progress)));
    expect(c.read(characterTimelineProvider), isNot(same(timeline)));
  });
}
