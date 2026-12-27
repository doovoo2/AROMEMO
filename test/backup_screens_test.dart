import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/local_file_image_io.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/diary_archive.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/settings/diary_file_buttons.dart';
import 'package:fragrance_diary/features/settings/restore_notice.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';
import 'support/settings_harness.dart';

/// 2026-12-22 앱 점검: 백업·복원 화면이 무엇을 잃는지 말하고, 막힐 때 다른 길을 주는지(D4~D7, S4~S6).
const _native = MethodChannel('com.fragrancediary/native');
const _paths = MethodChannel('plugins.flutter.io/path_provider');
const _password = 'long enough password';

SprayLog _log(int i, {String? photo, DateTime? at, String? memo}) => SprayLog(
  id: 'log-$i',
  perfumeId: 'byredo_blanche',
  sprayedAt: at ?? DateTime(2026, 12, i, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.neckL: 1},
  memo: memo ?? '메모 $i',
  photoBase64: photo,
);

void main() {
  late Directory root;
  late Directory cache;
  late SharedPreferences prefs;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('aromemo_backup_ui');
    cache = Directory('${root.path}/cache')..createSync();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    L.current = AppLang.ko;
  });
  tearDown(() {
    L.current = AppLang.ko;
    root.deleteSync(recursive: true);
  });

  Future<DriftDiaryStore> open() => DriftDiaryStore.open(
    db: DiaryDatabase(NativeDatabase.memory()),
    photoDir: Directory('${root.path}/photos'),
  );

  void mockChannels(WidgetTester tester, Future<Object?> Function(MethodCall call) native) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger
      ..setMockMethodCallHandler(_paths, (_) async => cache.path)
      ..setMockMethodCallHandler(_native, native);
    addTearDown(
      () => messenger
        ..setMockMethodCallHandler(_paths, null)
        ..setMockMethodCallHandler(_native, null),
    );
  }

  /// 실제 파일 입출력과 암호화가 끝날 때까지 기다리며 화면을 다시 그립니다.
  Future<void> settle(WidgetTester tester, Finder until) async {
    for (var i = 0; i < 400 && until.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 400));
    expect(until, findsOneWidget);
  }

  /// 임시 파일과 폴더를 모두 치울 때까지 기다립니다.
  Future<void> expectCacheCleared(WidgetTester tester) async {
    for (var i = 0; i < 100 && cache.listSync().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(cache.listSync(), isEmpty, reason: '임시 파일은 남기지 않는다');
  }

  Future<void> pumpButtons(
    WidgetTester tester,
    DriftDiaryStore store, {
    Future<void> Function(DiaryBackupData)? restore,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          diaryStoreProvider.overrideWithValue(store),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: diaryFileButtons(restore ?? (_) async => fail('unexpected restore'))!,
          ),
        ),
      ),
    );
  }

  Future<void> startSave(WidgetTester tester, [Finder? button]) async {
    await tester.tap(button ?? find.text('백업 파일 만들기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, _password);
    await tester.enterText(find.byType(TextField).last, _password);
    await tester.pump();
    await tester.tap(find.text('저장 위치 선택'));
    await tester.pump();
  }

  testWidgets('사진이 없어진 기록은 무엇이 빠지는지 보여 주고, 고른 경우에만 빼고 저장한다', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    Uint8List? saved;
    mockChannels(tester, (call) async {
      if (call.method != 'saveDiaryFile') return null;
      final name = (call.arguments as Map<Object?, Object?>)['name']! as String;
      saved = File('${cache.path}/$name').readAsBytesSync();
      return true;
    });
    final store = (await tester.runAsync(() async {
      final store = await open();
      store.writeLogs([_log(3, photo: 'AQID'), _log(2, photo: 'BAUG'), _log(1)]);
      await store.flush();
      // 첫 기록(3번)의 사진 파일만 사라진 상황
      Directory('${root.path}/photos')
          .listSync()
          .whereType<File>()
          .singleWhere((f) => listEquals(f.readAsBytesSync(), base64Decode('AQID')))
          .deleteSync();
      return store;
    }))!;
    addTearDown(store.close);
    try {
      await pumpButtons(tester, store);
      await startSave(tester);
      await settle(tester, find.text('빠지는 것이 있어요'));
      expect(find.textContaining('사진을 찾을 수 없는 기록 1건: 2026년 12월 3일 블랑쉬'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(saved, isNull, reason: '취소하면 아무것도 저장하지 않는다');
      expect(prefs.containsKey('last_backup_at_v1'), isFalse);

      await startSave(tester);
      await settle(tester, find.text('빼고 저장'));
      await tester.tap(find.text('빼고 저장'));
      await settle(tester, find.text('파일 저장 및 확인 완료'));
      expect(find.textContaining('기록 3건 · 사진 1장'), findsOneWidget);
      final data = (await tester.runAsync(() async {
        final file = File('${root.path}/saved.aromemo')..writeAsBytesSync(saved!);
        return DiaryArchive.read(file, _password, photoDir: Directory('${root.path}/unpacked'));
      }))!;
      expect([for (final l in data.logs) l.memo], ['메모 3', '메모 2', '메모 1']);
      expect(
        DateTime.parse(prefs.getString('last_backup_at_v1')!).isAtSameMomentAs(data.exportedAt),
        isTrue,
      );
      expect(data.logs.first.photoFile, isNull);
      expect(base64Encode(File(data.logs[1].photoFile!).readAsBytesSync()), 'BAUG');
      expect(cache.listSync(), isEmpty, reason: '임시 파일은 남기지 않는다');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('파일에 담기에 너무 크면 사진 없이 저장할 수 있다', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final saved = <Uint8List>[];
    mockChannels(tester, (call) async {
      if (call.method != 'saveDiaryFile') return null;
      final name = (call.arguments as Map<Object?, Object?>)['name']! as String;
      saved.add(File('${cache.path}/$name').readAsBytesSync());
      if (saved.length == 1) throw PlatformException(code: 'size');
      return true;
    });
    final store = (await tester.runAsync(() async {
      final store = await open();
      store.writeLogs([_log(1, photo: 'AQID')]);
      await store.flush();
      return store;
    }))!;
    addTearDown(store.close);
    try {
      await pumpButtons(tester, store);
      await startSave(tester);
      await settle(tester, find.text('사진이 너무 커요'));
      expect(prefs.containsKey('last_backup_at_v1'), isFalse);
      await tester.tap(find.text('사진 없이 저장'));
      await settle(tester, find.text('파일 저장 및 확인 완료'));
      expect(find.textContaining('기록 1건 · 사진 0장'), findsOneWidget);
      final data = (await tester.runAsync(() async {
        final file = File('${root.path}/saved.aromemo')..writeAsBytesSync(saved.last);
        return DiaryArchive.read(file, _password, photoDir: Directory('${root.path}/unpacked'));
      }))!;
      expect(data.photosIncluded, isFalse);
      expect(data.logs.single.memo, '메모 1');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('iOS에서 파일 저장을 취소하면 이전 백업 시각을 그대로 둔다', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final old = DateTime.utc(2026, 1, 1).toIso8601String();
      await prefs.setString('last_backup_at_v1', old);
      var picked = false;
      mockChannels(tester, (call) async {
        if (call.method == 'saveDiaryFile') picked = true;
        return false;
      });
      final store = (await tester.runAsync(open))!;
      addTearDown(store.close);
      await pumpButtons(tester, store);
      await startSave(tester);
      for (
        var i = 0;
        i < 400 && (!picked || find.byType(CircularProgressIndicator).evaluate().isNotEmpty);
        i++
      ) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(picked, isTrue);
      await expectCacheCleared(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('파일 저장 및 확인 완료'), findsNothing);
      expect(prefs.getString('last_backup_at_v1'), old);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  for (final size in const [Size(360, 640), Size(412, 915)]) {
    testWidgets('기록 탭의 백업 권유 카드로 저장해도 완료 안내가 뜬다(${size.width.toInt()}×${size.height.toInt()})', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      mockChannels(tester, (call) async => call.method == 'saveDiaryFile');
      final store = (await tester.runAsync(() async {
        final store = await open();
        store.writeLogs([for (var i = 12; i > 0; i--) _log(i)]);
        await store.flush();
        return store;
      }))!;
      addTearDown(store.close);
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              diaryStoreProvider.overrideWithValue(store),
              sharedPreferencesProvider.overrideWithValue(prefs),
              diaryClockProvider.overrideWithValue(() => DateTime(2026, 12, 26, 12)),
            ],
            child: MaterialApp(
              theme: AppTheme.light(AppPreset.floral),
              home: const Scaffold(body: HistoryScreen()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const Key('backup_reminder_card')), findsOneWidget);
        await startSave(tester, find.byKey(const Key('backup_reminder_create')));
        // 저장이 끝나면 카드가 사라지면서 화면 배치가 바뀌어도 안내는 남아야 합니다.
        await settle(tester, find.text('파일 저장 및 확인 완료'));
        expect(find.byKey(const Key('backup_reminder_card')), findsNothing);
        await expectCacheCleared(tester);
        await tester.pumpWidget(const SizedBox());
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('백업을 만드는 동안 얼마나 됐는지 보여 준다', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final picked = Completer<Object?>();
    mockChannels(tester, (call) => picked.future);
    final store = (await tester.runAsync(() async {
      final store = await open();
      store.writeLogs([_log(1, photo: 'AQID')]);
      await store.flush();
      return store;
    }))!;
    addTearDown(store.close);
    try {
      await pumpButtons(tester, store);
      await startSave(tester);
      expect(find.text('사진과 기록을 암호화하고 있어요…'), findsOneWidget);
      await settle(tester, find.text('사진과 기록을 암호화하고 있어요… 100%'));
      picked.complete(true);
      await settle(tester, find.text('파일 저장 및 확인 완료'));
      await expectCacheCleared(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('사진이 1 GB에 가까워지면 미리, 넘으면 다른 방법을 알린다', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      for (final (bytes, texts) in const [
        (790000000, null),
        (850000000, ['모두 850\u00a0MB예요', 'take up 850\u00a0MB', '合計850\u00a0MBです']),
        (
          1010000000,
          ['모두 1.1\u00a0GB라 파일 하나(1\u00a0GB)', 'take up 1.1\u00a0GB, more', '合計1.1\u00a0GBあり'],
        ),
      ]) {
        final store = (await tester.runAsync(() async {
          final store = await open();
          store.writeLogs([_log(1, photo: 'AQID')]);
          await store.flush();
          final photo = File(Directory('${root.path}/photos').listSync().single.path);
          final handle = await photo.open(mode: FileMode.append);
          await handle.truncate(bytes);
          await handle.close();
          return store;
        }))!;
        for (final lang in AppLang.values) {
          L.current = lang;
          await tester.pumpWidget(const SizedBox());
          await pumpButtons(tester, store);
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
          await tester.pump();
          if (texts == null) {
            expect(find.textContaining(RegExp('MB|GB')), findsNothing);
          } else {
            expect(find.textContaining(texts[lang.index]), findsOneWidget);
          }
        }
        L.current = AppLang.ko;
        await tester.runAsync(() async {
          await store.close();
          Directory('${root.path}/photos').deleteSync(recursive: true);
        });
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('파일에서 복원하기 전에 백업 날짜와 사라질 기록 수를 보여 준다', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    late File archive;
    final store = (await tester.runAsync(() async {
      final store = await open();
      store.writeLogs([_log(1, photo: 'AQID')]);
      await store.flush();
      archive = File('${root.path}/old.aromemo');
      await DiaryArchive.write(
        archive,
        DiaryBackupData.fileSnapshot(store, prefs, store.verifiedFileBackupLogs()),
        _password,
      );
      store.writeLogs([_log(9), _log(8), _log(1)]);
      await store.flush();
      return store;
    }))!;
    addTearDown(store.close);
    mockChannels(tester, (call) async {
      if (call.method != 'openDiaryFile') return null;
      final name = (call.arguments as Map<Object?, Object?>)['name']! as String;
      archive.copySync('${cache.path}/$name');
      return true;
    });
    try {
      DiaryBackupData? restored;
      List<int>? photo;
      await pumpButtons(
        tester,
        store,
        restore: (data) async {
          restored = data;
          photo = File(data.logs.single.photoFile!).readAsBytesSync();
        },
      );
      Future<void> openFile() async {
        await tester.tap(find.text('백업 파일 불러오기'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), _password);
        await tester.pump();
        await tester.tap(find.text('파일 선택'));
        await tester.pump();
        await settle(tester, find.text('일기를 교체할까요?'));
      }

      await openFile();
      expect(find.textContaining('백업한 날: ${DateTime.now().year}년'), findsOneWidget);
      expect(find.textContaining('지금 휴대폰: 기록 3건(마지막 2026년 12월 9일)'), findsOneWidget);
      expect(find.text('이 휴대폰에만 있는 기록 2건이 사라져요.'), findsOneWidget);
      expect(find.textContaining('기록 1건 · 사진 1장 · 1\u00a0KB'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(restored, isNull);
      await expectCacheCleared(tester);

      await openFile();
      await tester.tap(find.text('복원하기'));
      await tester.pumpAndSettle();
      expect(restored?.logs.single.id, 'log-1');
      expect(photo, [1, 2, 3], reason: '복원하는 동안에는 풀어 둔 사진이 있어야 한다');
      await expectCacheCleared(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('복원 안내는 세 언어에서 날짜를 모르거나 사진이 없는 백업도 정확히 말한다', (tester) async {
    final korean = RegExp(r'[가-힣]');
    DiaryBackupData backup({String? at, bool photos = true, String? photo}) =>
        DiaryBackupData.parse(
          jsonEncode({
            'schema': DiaryBackupData.schemaTag,
            'version': DiaryBackupData.currentVersion,
            'exported_at': ?at,
            'photos_included': photos,
            'logs': [_log(1, photo: photo).toJson()],
            'collection': <String>[],
          }),
        );
    Future<String> textOf(AppLang lang, DiaryBackupData data, List<SprayLog> current) async {
      L.current = lang;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RestoreNotice(backup: data, current: current, summary: '-'),
          ),
        ),
      );
      return [
        for (final text in tester.widgetList<RichText>(find.byType(RichText)))
          text.text.toPlainText(),
      ].join('\n').replaceAll(RegExp('[\u2060\u200b]'), '').replaceAll('\u00a0', ' ');
    }

    final old = backup(at: '2026-09-01T10:30:00.000');
    expect(await textOf(AppLang.ko, old, [_log(9), _log(1)]), contains('백업한 날: 2026년 9월 1일'));
    for (final (lang, lost, changed, kept, unknown, noPhotos, photoNote, stickers) in [
      (
        AppLang.ko,
        '이 휴대폰에만 있는 기록 1건이 사라져요.',
        '내용이 다른 기록 1건은 백업에 있는 내용으로 바뀌어요.',
        '모두 이 백업에 있어요',
        '알 수 없음',
        '이 백업에는 사진이 없어요',
        '기록에 붙은 사진은 백업한 날의 사진으로 바뀌어요.',
        '스티커·타이틀',
      ),
      (
        AppLang.en,
        '1 log that is only on this phone',
        '1 log that differs will change to what is in the backup.',
        'Every log on this phone',
        'unknown',
        'no photos',
        'Photos on your logs will change to the ones from the backup.',
        'stickers and title',
      ),
      (
        AppLang.ja,
        'この端末にだけある記録1件が消えます',
        '内容が違う記録1件はバックアップの内容に変わります。',
        'すべてこのバックアップにあります',
        '不明',
        '写真はありません',
        '記録に付いた写真は、バックアップした日の写真に変わります。',
        'ステッカー・称号',
      ),
    ]) {
      final first = await textOf(lang, old, [_log(9), _log(1)]);
      expect(first, contains(lost), reason: lang.name);
      expect(first, isNot(contains(noPhotos)), reason: lang.name);
      final second = await textOf(lang, backup(photos: false), [_log(1)]);
      expect(
        second,
        allOf(contains(kept), contains(unknown), contains(noPhotos)),
        reason: lang.name,
      );
      expect(await textOf(lang, old, const []), isNot(contains(kept)), reason: '빈 휴대폰');
      final edited = await textOf(lang, old, [_log(1, memo: '고친 한 줄')]);
      expect(edited, allOf(contains(changed), isNot(contains(kept))), reason: '백업한 뒤 고친 기록');
      expect(edited, isNot(contains(lost)), reason: lang.name);
      final answered = _log(1).withCheck(
        WearCheck(
          stay: ScentStay.soft,
          again: WearAgain.yes,
          answeredAt: _log(1).sprayedAt.add(const Duration(hours: 3)),
        ),
      );
      for (final (reason, log) in [
        ('백업한 뒤 남긴 살까 말까 답', answered),
        ('백업한 뒤 정한 묻는 시간', _log(1).withAskAfter(60)),
      ]) {
        final text = await textOf(lang, old, [log]);
        expect(
          text,
          allOf(contains(changed), isNot(contains(kept))),
          reason: '${lang.name} $reason',
        );
      }
      // 사진의 내용이 같은지는 알 수 없으므로, 둘 다 사진이 있으면 바뀔 수 있다고 말합니다.
      final photoBackup = backup(at: '2026-09-01T10:30:00.000', photo: 'QUJD');
      final swapped = await textOf(lang, photoBackup, [_log(1, photo: 'QUJE')]);
      expect(swapped, allOf(contains(kept), contains(photoNote)), reason: '다른 사진으로 바꾼 기록');
      expect(first, isNot(contains(photoNote)), reason: '사진이 없는 기록');
      expect(first, contains(stickers), reason: '스티커와 타이틀도 바뀐다');
      final both = await textOf(lang, old, [_log(9), _log(1, photo: 'QUJD')]);
      expect(both, allOf(contains(lost), contains(changed)), reason: '사진을 붙인 기록');
      final noPhoto = await textOf(lang, backup(photos: false), [_log(1, photo: 'QUJD')]);
      expect(noPhoto, contains(kept), reason: '사진 없는 백업은 휴대폰 사진을 그대로 둔다');
      if (lang != AppLang.ko) {
        expect(korean.hasMatch(first + second + both), isFalse, reason: lang.name);
      }
    }
  });

  for (final (size, text) in const [
    (Size(390, 844), 1.0),
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(568, 320), 1.0),
  ]) {
    testWidgets('클립보드 복원은 사라질 기록 수를 먼저 보여 주고 물은 뒤에만 바꾼다 '
        '(${size.width.round()}×${size.height.round()} ×$text)', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final backup = jsonEncode({
        'schema': DiaryBackupData.schemaTag,
        'version': DiaryBackupData.currentVersion,
        'exported_at': '2026-09-01T10:30:00.000',
        'logs': [_log(1).toJson()],
        'collection': <String>[],
      });
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData' ? {'text': backup} : null,
      );
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(FakeAuthBackend()),
        ],
      );
      addTearDown(container.dispose);
      container.read(logsProvider.notifier)
        ..add(_log(8))
        ..add(_log(9));
      await tester.pumpWidget(_opener(container, showSettingsSheet));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      Future<void> toQuestion() async {
        await openTextBackup(tester, copy: false);
        await tester.ensureVisible(find.text('붙여 넣기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('붙여 넣기'));
        await tester.pumpAndSettle();
        expect(find.textContaining('복원 예정: 기록 1건'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, '다음'));
        await tester.pumpAndSettle();
      }

      await toQuestion();
      final lost = find.text('이 휴대폰에만 있는 기록 2건이 사라져요.');
      final restore = find.widgetWithText(FilledButton, '복원하기');
      expect(lost.hitTestable(), findsOneWidget, reason: '내리지 않아도 보여야 한다');
      expect(restore.hitTestable(), findsOneWidget);
      expect(find.textContaining('백업한 날: 2026년 9월 1일'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(container.read(logsProvider), hasLength(2), reason: '취소하면 그대로');

      await toQuestion();
      await tester.tap(restore);
      await tester.pumpAndSettle();
      expect(container.read(logsProvider).map((l) => l.id), [_log(1).id]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('더 새로운 앱이 만든 백업 파일은 업데이트하라고 안내한다', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    mockChannels(tester, (call) async {
      if (call.method != 'openDiaryFile') return null;
      final name = (call.arguments as Map<Object?, Object?>)['name']! as String;
      File('${cache.path}/$name').writeAsBytesSync([...ascii.encode('AROMEMO2'), 1, 2, 3]);
      return true;
    });
    final store = (await tester.runAsync(open))!;
    await pumpButtons(tester, store);
    await tester.tap(find.text('백업 파일 불러오기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), _password);
    await tester.pump();
    await tester.tap(find.byType(FilledButton).last);
    await settle(tester, find.textContaining('Aromemo를 업데이트한 뒤'));
    expect(
      find.descendant(of: find.byType(AlertDialog), matching: find.textContaining('비밀번호')),
      findsNothing,
    );
    await tester.runAsync(store.close);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('PRO일 때만 로그아웃 전에 컬렉션이 줄어든다고 묻는다', (tester) async {
    for (final pro in [true, false]) {
      final backend = FakeAuthBackend(
        current: const AuthAccount(uid: 'u', provider: SocialProvider.google),
      );
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(backend),
          proOverride(pro ? paid : free),
        ],
      );
      await tester.pumpWidget(_opener(container, showSettingsSheet));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await openAccountSheet(tester);
      await tester.tap(find.text('로그아웃'));
      await tester.pumpAndSettle();
      if (pro) {
        expect(find.text('로그아웃할까요?'), findsOneWidget);
        await tester.tap(find.text('취소'));
        await tester.pumpAndSettle();
        expect(backend.current, isNotNull, reason: '취소하면 로그인을 유지한다');
        await openAccountSheet(tester);
        await tester.tap(find.text('로그아웃'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, '로그아웃'));
        await tester.pumpAndSettle();
      }
      expect(find.text('로그아웃할까요?'), findsNothing);
      expect(backend.current, isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
      container.dispose();
    }
  });

  testWidgets('저장하다 앱이 꺼졌으면 다시 저장하라고 한 번 알린다', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 740)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var asked = 0;
    mockChannels(
      tester,
      (call) async => call.method == 'takeInterruptedBackup' ? asked++ == 0 : null,
    );
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(FakeAuthBackend()),
      ],
    );
    addTearDown(container.dispose);
    Future<void> show() async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.floral),
            builder: (_, child) => Material(type: MaterialType.transparency, child: child),
            home: const AppShell(),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
    }

    await show();
    expect(find.textContaining('백업 파일을 저장하지 못했어요'), findsOneWidget);
    await tester.tap(find.text('확인'));
    await tester.pump();
    expect(find.textContaining('백업 파일을 저장하지 못했어요'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await show();
    expect(find.textContaining('백업 파일을 저장하지 못했어요'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Android는 백업을 민감한 내용으로 복사하고, 너무 크면 사진을 빼고 다시 복사한다', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final native = <String>[];
    final system = <String>[];
    mockChannels(tester, (call) async {
      if (call.method != 'copySensitiveText') return null;
      native.add((call.arguments as Map<Object?, Object?>)['text']! as String);
      if (native.length == 1) throw PlatformException(code: 'copy');
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        system.add((call.arguments as Map<Object?, Object?>)['text']! as String);
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final store = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(store.dispose);
    store.read(logsProvider.notifier).add(_log(1, photo: 'AQID'));
    try {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final copied = await copyBackupToClipboard(prefs, store: store.read(diaryStoreProvider));
      expect(copied?.photosIncluded, isFalse);
      expect(native, hasLength(2));
      expect(native.first, contains('AQID'));
      expect(native.last, isNot(contains('AQID')));
      expect(system, isEmpty, reason: '일반 복사를 쓰면 미리보기에 일기가 보인다');

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect((await copyBackupToClipboard(prefs))?.photosIncluded, isTrue);
      expect(native, hasLength(2));
      expect(system, hasLength(1));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('사진 선택기가 남긴 사본만 지우고, 공유 카드와 다른 파일은 그대로 둔다', () async {
    const uuid = '123e4567-e89b-12d3-a456-426614174000';
    const backup = 'aromemo-0123456789abcdef0123456789abcdef.tmp';
    void file(String path) => File('${cache.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync('x');
    for (final path in [
      'scaled_IMG_1.jpg',
      '$uuid/IMG_1.jpg',
      '${uuid}8812345.jpg',
      'image_picker_ABC.jpg',
      'shared_cards/card.png',
      'http_cache/$uuid',
      '$uuid-journal',
      'notes.txt',
      backup,
    ]) {
      file(path);
    }
    List<String> left() =>
        [for (final e in cache.listSync()) e.path.split(RegExp(r'[\\/]')).last]..sort();

    await clearTempCopiesIn(cache);
    expect(left(), ['$uuid-journal', backup, 'http_cache', 'notes.txt', 'shared_cards']..sort());
    expect(File('${cache.path}/http_cache/$uuid').existsSync(), isTrue);
    await clearTempCopiesIn(cache, backups: true);
    expect(left(), isNot(contains(backup)), reason: '만들다 만 백업은 앱을 열 때 지운다');
  });
}

Widget _opener(ProviderContainer container, Future<void> Function(BuildContext) open) =>
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(onPressed: () => open(context), child: const Text('open')),
          ),
        ),
      ),
    );
