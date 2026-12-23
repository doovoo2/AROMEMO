import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/features/settings/diary_file_buttons.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('파일 백업 비밀번호 길이·재입력 확인과 취소, 세 언어', (tester) async {
    final store = await tester.runAsync(() async {
      final tmp = Directory.systemTemp.createTempSync('aromemo_ui');
      final db = await DriftDiaryStore.open(
        db: DiaryDatabase(NativeDatabase.memory()),
        photoDir: tmp,
      );
      addTearDown(() async {
        await db.close();
        tmp.deleteSync(recursive: true);
      });
      return db;
    });
    try {
      for (final (platform, lang, save, submit, cancel) in [
        (TargetPlatform.android, AppLang.ko, '백업 파일 만들기', '저장 위치 선택', '취소'),
        (TargetPlatform.android, AppLang.en, 'Make a backup file', 'Choose location', 'Cancel'),
        (TargetPlatform.android, AppLang.ja, 'バックアップファイルを作る', '保存先を選ぶ', 'キャンセル'),
        (TargetPlatform.iOS, AppLang.ko, '백업 파일 만들기', '저장 위치 선택', '취소'),
        (TargetPlatform.iOS, AppLang.en, 'Make a backup file', 'Choose location', 'Cancel'),
        (TargetPlatform.iOS, AppLang.ja, 'バックアップファイルを作る', '保存先を選ぶ', 'キャンセル'),
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        L.current = lang;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [diaryStoreProvider.overrideWithValue(store!)],
            child: MaterialApp(
              home: Scaffold(body: diaryFileButtons((_) async => fail('unexpected restore'))!),
            ),
          ),
        );
        expect(find.byIcon(Icons.folder_open_rounded), findsOneWidget);
        await tester.tap(find.text(save));
        await tester.pumpAndSettle();
        final button = find.widgetWithText(FilledButton, submit);
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        await tester.enterText(find.byType(TextField).first, 'long enough password');
        await tester.enterText(find.byType(TextField).last, 'wrong');
        await tester.pump();
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        await tester.enterText(find.byType(TextField).last, 'long enough password');
        await tester.pump();
        expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
        await tester.tap(find.text(cancel));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
      }
    } finally {
      L.current = AppLang.ko;
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
