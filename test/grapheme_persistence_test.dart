import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('복합 이모지 메모는 SQLite 저장소를 닫고 다시 열어도 그대로다', () async {
    final tempDir = Directory.systemTemp.createTempSync('aromemo_grapheme_test');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    Future<DriftDiaryStore> openStore() => DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase(File(tempDir.path + '/diary.sqlite'))),
      photoDir: Directory(tempDir.path + '/photos'),
    );

    const memos = [
      '❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️❤️',
      '🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷🇰🇷',
      '👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦👩‍👩‍👦',
    ];

    var store = await openStore();
    store.writeLogs([
      for (var i = 0; i < memos.length; i++)
        SprayLog(
          id: 'emoji-$i',
          perfumeId: 'creed_aventus',
          sprayedAt: DateTime(2026, 12, 12, 9 + i),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.wristL: 1},
          tags: const [],
          memo: memos[i],
        ),
    ]);
    await store.flush();
    expect(store.lastWriteError, isNull);
    await store.close();

    store = await openStore();
    addTearDown(store.close);
    final reopened = store.readLogs();
    expect([for (final memo in memos) reopened.singleWhere((log) => log.memo == memo).memo], memos);
  });

  test('단일 grapheme이 코드 포인트 상한보다 길면 중간을 잘라 저장하지 않는다', () {
    final oversizedGrapheme = 'a' + '\u0301' * (SprayLog.memoMaxLength * 16);
    final log = SprayLog.fromJson({
      'id': 'long-grapheme',
      'perfume_id': 'creed_aventus',
      'sprayed_at': '2026-12-12T09:00:00.000',
      'occasion': 'before_work',
      'points': {'wrist_l': 1},
      'memo': oversizedGrapheme,
    });
    expect(log.memo, isEmpty);
  });

  test('태그·조합 이름은 화면 글자 단위로 자르고 keepWords는 조합 이모지를 보존한다', () {
    final memo = '❤️' * SprayLog.memoMaxLength;
    final flag = '🇰🇷' * 20;
    final family = '👩‍👩‍👦' * 20;
    final log = SprayLog.fromJson({
      'id': 'emoji-text',
      'perfume_id': 'creed_aventus',
      'sprayed_at': '2026-12-12T09:00:00.000',
      'occasion': 'before_work',
      'points': {'wrist_l': 1},
      'memo': memo,
      'tags': [family, flag],
    });
    expect(log.memo, memo);
    expect(log.tags, [family, flag]);

    final combo = LayeringCombo.fromJson({
      'id': 'emoji-combo',
      'name': family,
      'perfume_ids': ['creed_aventus', 'tf_oud_wood'],
      'created_at': '2026-12-12T09:00:00.000',
    });
    expect(combo.name, family);
    expect(keepWords('향기 👩‍👩‍👦'), '향\u2060기 👩‍👩‍👦');
  });

  testWidgets('기록 화면은 태그를 허용 개수까지만 받고 초과 입력을 안내한다', (tester) async {
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(body: RecordSheet(initial: perfumeById('byredo_blanche'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('+ 직접 쓰기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ 직접 쓰기'));
    await tester.pumpAndSettle();
    final tagField = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.hintText == '태그 직접 입력 (예: 성수동, 비오는날)',
    );
    expect(tagField, findsOneWidget);
    for (var i = 0; i < SprayLog.maxTags; i++) {
      tester.widget<TextField>(tagField).onSubmitted!('tag$i');
      await tester.pump();
    }
    tester.widget<TextField>(tagField).onSubmitted!('beyond-limit');
    await tester.pump();

    expect(find.text('#tag19'), findsOneWidget);
    expect(find.text('#beyond-limit'), findsNothing);
    expect(find.text('태그는 최대 20개까지 추가할 수 있어요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
