import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

class _PhotoPrefs extends Fake implements SharedPreferences {
  final photosReady = Completer<bool>();
  bool retry = false;
  String? failKey;
  final values = <String, String>{};
  @override
  Future<bool> setStringList(String key, List<String> value) async => true;
  @override
  String? getString(String key) => values[key];
  @override
  Set<String> getKeys() => values.keys.toSet();
  @override
  Future<bool> setString(String key, String value) async {
    values[key] = value;
    if (key.startsWith(PrefsDiaryStore.photoKeyPrefix) && !retry) return photosReady.future;
    return key != failKey;
  }
}

class _Delayed extends PrefsDiaryStore {
  _Delayed(super.prefs, {super.isFallback});
  final gate = Completer<void>();
  bool failed = false;
  @override
  Object? get lastWriteError => failed ? StateError('failed') : null;
  @override
  Future<void> flush() async {
    await gate.future;
    await super.flush();
  }
}

SprayLog _log(String id, {String? photo}) => SprayLog(
  id: id,
  perfumeId: ownedPerfume,
  sprayedAt: DateTime(2026, 12, 1),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.neckL: 1},
  photoBase64: photo,
);

void main() {
  test('복원 중 일기 데이터 쓰기에 실패하면 마지막 백업 시각을 갱신하지 않는다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final backup = DiaryBackupData.fromPrefs(prefs);
    for (final key in [PrefsDiaryStore.combosKey, PrefsDiaryStore.bottleSettingsKey]) {
      final store = PrefsDiaryStore(_PhotoPrefs()..failKey = key);
      await expectLater(backup.restoreTo(store, prefs), throwsStateError);
      expect(prefs.getString(LastBackupAtController.storageKey), isNull);
      expect(store.lastWriteError, isNotNull);
    }
  });

  test('설정 저장소도 사진 쓰기 완료를 기다리고 실패한 키를 다시 쓴다', () async {
    final prefs = _PhotoPrefs();
    final store = PrefsDiaryStore(prefs);
    final c = ProviderContainer(overrides: [diaryStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    final saved = c.read(logsProvider.notifier).addAndWait(_log('photo', photo: 'eA=='));
    await Future<void>.delayed(Duration.zero);
    expect(store.hasUnsavedWrites, isTrue);
    prefs.photosReady.complete(false);
    expect(await saved, isFalse);
    expect(store.lastWriteError, isNotNull);
    prefs.retry = true;
    await store.retryFailedWrites();
    expect(store.lastWriteError, isNull);
    expect(store.hasUnsavedWrites, isFalse);
  });

  for (final edit in [false, true]) {
    for (final result in ['성공', '실패', '임시 저장소']) {
      testWidgets('${edit ? '고친' : '새'} 기록 $result · 시트는 바로 닫고 영구 저장 성공 뒤에만 알린다', (tester) async {
        late _Delayed store;
        final log = _log('edit');
        final opener = Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showEditLogSheet(context, log),
              child: const Text('open'),
            ),
          ),
        );
        final c = await bootScreen(
          tester,
          edit ? opener : recordOpener(),
          pro: free,
          overrides: [
            diaryStoreProvider.overrideWith((ref) {
              store = _Delayed(ref.read(sharedPreferencesProvider), isFallback: result == '임시 저장소');
              store.writeCollection({ownedPerfume});
              if (edit) store.writeLogs([log]);
              return store;
            }),
          ],
        );
        await openRecordSheet(tester);
        if (edit) {
          await tester.tap(find.text('#행복함'));
          await settle(tester, 2);
          await tester.tap(find.text('저장'));
        } else {
          await tester.ensureVisible(find.text('옷'));
          await settle(tester, 2);
          await tester.tap(find.text('옷'));
          await settle(tester, 2);
          await tester.tap(find.text('저장 · 1회'));
        }
        await settle(tester, 4);
        expect(find.byType(RecordSheet), findsNothing);
        expect(c.read(logsProvider), hasLength(1));
        final toast = shownContaining(edit ? '기록을 고쳤어요' : '기록했어요');
        expect(toast, findsNothing);
        store.failed = result == '실패';
        store.gate.complete();
        await settle(tester, 2);
        expect(toast, result == '성공' ? findsOneWidget : findsNothing);
        await closeScreen(tester);
      });
    }
  }

  test('완료 전 앱 종료·지운 기록 수정은 성공으로 돌려주지 않는다', () async {
    SharedPreferences.setMockInitialValues({});
    final store = _Delayed(await SharedPreferences.getInstance());
    final c = ProviderContainer(overrides: [diaryStoreProvider.overrideWithValue(store)]);
    final n = c.read(logsProvider.notifier);
    expect(await n.updateAndWait(_log('missing')), isFalse);
    final result = n.addAndWait(_log('x'));
    c.dispose();
    store.gate.complete();
    expect(await result, isFalse);
  });

  test('SQLite 연속 저장과 사진이 끝나면 다시 열리고, 사진 쓰기 실패는 재시도할 수 있다', () async {
    final dir = await Directory.systemTemp.createTemp('record-save');
    addTearDown(() => dir.delete(recursive: true));
    Future<DriftDiaryStore> open() => DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase(File('${dir.path}/diary.sqlite'))),
      photoDir: Directory('${dir.path}/photos'),
    );
    final store = await open();
    final c = ProviderContainer(overrides: [diaryStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    final n = c.read(logsProvider.notifier);
    final first = n.addAndWait(_log('a', photo: 'eA=='));
    final second = n.addAndWait(_log('b'));
    expect(await first, isTrue);
    expect(store.hasUnsavedWrites, isFalse);
    expect(await second, isTrue);
    expect(await n.updateAndWait(_log('b', photo: '!')), isFalse);
    expect(store.lastWriteError, isNotNull);
    expect(await n.updateAndWait(_log('b', photo: 'eQ==')), isTrue);
    await store.close();
    final again = await open();
    addTearDown(again.close);
    final saved = await again.readLogsWithPhotoData();
    expect({for (final l in saved) l.id: l.photoBase64}, {'a': 'eA==', 'b': 'eQ=='});
  });
}
