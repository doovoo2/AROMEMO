import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/photo_picker.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/record/when_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 남긴 기록 고치기(12-23): 기록 탭 ⋯ → 이 기록 고치기, 한 줄이 비었으면 '한 줄 적기'.
const _lazy = 'mm_lazy_sunday';
const _blanche = 'byredo_blanche';
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
const _me = Avatar(nickname: '로즈', faceId: 'cute');

final _now = DateTime.now();

/// 오늘에서 [daysAgo]일 전. 초까지 남아 있는 실제 기록처럼 만듭니다.
DateTime _at(int daysAgo, [int hour = 0, int minute = 1]) =>
    DateTime(_now.year, _now.month, _now.day - daysAgo, hour, minute, 27);

SprayLog _log(
  String id, {
  int daysAgo = 1,
  int hour = 9,
  String perfume = ownedPerfume,
  Map<BodyPart, int> points = const {BodyPart.neckL: 1, BodyPart.wristR: 2},
  List<String> layered = const [],
  Map<String, Map<BodyPart, int>> perfumePoints = const {},
  String? memo = '원래 한 줄',
  List<String> tags = const ['설레임', '카페'],
  String? asset,
  bool weather = true,
}) => SprayLog(
  id: id,
  perfumeId: perfume,
  sprayedAt: _at(daysAgo, hour, 10),
  occasion: Occasion.goingOut,
  points: perfumePoints.isEmpty ? points : SprayLog.mergePerfumePoints(perfumePoints),
  layeredPerfumeIds: layered,
  perfumePoints: perfumePoints,
  tags: tags,
  memo: memo,
  photoAsset: asset,
  weatherKind: weather ? 'clear' : null,
  weatherTempC: weather ? 7 : null,
  weatherPlace: weather ? '부산광역시' : null,
  avatar: _me,
);

Finder _inSheet(Finder f) => find.descendant(of: find.byType(RecordSheet), matching: f);

Finder _type(String name) => find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

Future<ProviderContainer> _boot(
  WidgetTester tester,
  List<SprayLog> logs, {
  Set<String> collection = const {ownedPerfume, _lazy},
  ProState? pro,
  AppLang lang = AppLang.ko,
  Size size = const Size(390, 844),
  double text = 1,
}) async {
  final c = await bootScreen(
    tester,
    const Scaffold(body: HistoryScreen()),
    collection: collection,
    pro: pro ?? free,
    lang: lang,
    size: size,
    text: text,
  );
  for (final log in logs) {
    c.read(logsProvider.notifier).add(log);
  }
  await settle(tester);
  return c;
}

SprayLog _read(ProviderContainer c, String id) =>
    c.read(logsProvider).firstWhere((l) => l.id == id);

Future<void> _openEdit(WidgetTester tester) async {
  await tester.tap(find.byTooltip(tr('더 보기', 'More', 'その他')));
  await settle(tester);
  await tester.tap(find.text(tr('이 기록 고치기', 'Edit this log', 'この記録を編集')));
  await settle(tester);
  expect(find.byType(RecordSheet), findsOneWidget);
}

/// 저장 줄에 적힌 고친 것들. 없으면 '바꾼 내용이 없어요'.
String _changes(WidgetTester tester) => [
  for (final e
      in find.descendant(of: _type('_ChangesBar'), matching: find.byType(RichText)).evaluate())
    plain((e.widget as RichText).text.toPlainText()),
].where((t) => t != '저장' && t != '바꾼 내용').join('|');

bool _canSave(WidgetTester tester) =>
    tester
        .widget<FilledButton>(
          find.descendant(of: _type('_ChangesBar'), matching: find.byType(FilledButton)),
        )
        .onPressed !=
    null;

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.descendant(of: _type('_ChangesBar'), matching: find.text('저장')));
  await settle(tester, 4);
  expect(find.byType(RecordSheet), findsNothing);
}

Finder _memoField() => find.descendant(of: _type('_MemoCard'), matching: find.byType(TextField));

String _memoText(WidgetTester tester) => tester.widget<TextField>(_memoField()).controller!.text;

/// 고치기 시트에서 [label] 줄을 누릅니다.
Future<void> _openRow(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await settle(tester, 2);
  await tester.tap(find.text(label));
  await settle(tester);
}

/// '언제' 창의 [name] 바퀴를 [steps]칸 굴립니다(화면 읽기의 위아래 쓸기와 같은 길).
Future<void> _roll(WidgetTester tester, String name, int steps) async {
  for (var i = 0; i < steps.abs(); i++) {
    performSemantics(
      tester,
      semanticsNamed(tester, name).single,
      steps > 0 ? SemanticsAction.increase : SemanticsAction.decrease,
    );
    await settle(tester, 3);
  }
}

class _OnePhoto extends ImagePickerPlatform {
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async =>
      XFile.fromData(Uint8List.fromList(base64Decode(_png)), mimeType: 'image/png', name: 'p.png');
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    WidgetController.hitTestWarningShouldBeFatal = true;
    final font = File('assets/fonts/NanumPenScript-Regular.ttf').readAsBytesSync();
    await (FontLoader('NanumPen')..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  group('기록 바꾸기', () {
    test('같은 번호의 기록만 바뀌고, 지운 기록은 되살리지 않는다', () async {
      final (c, _) = await comboContainer();
      final logs = c.read(logsProvider.notifier);
      logs
        ..add(_log('a', daysAgo: 2))
        ..add(_log('b'));
      logs.update(_log('a', daysAgo: 0, hour: 0, memo: '새 한 줄'));
      expect([for (final l in c.read(logsProvider)) l.id], ['a', 'b'], reason: '최근 순서로 다시 놓인다');
      expect(_read(c, 'a').memo, '새 한 줄');
      logs
        ..remove('a')
        ..update(_log('a'));
      expect([for (final l in c.read(logsProvider)) l.id], ['b']);
    });

    test('다른 날로 옮기면 날씨를 비우고, 같은 날이면 그대로 둔다', () {
      final log = _log('a', asset: 'assets/diary/cafe_latte.jpg');
      SprayLog moved(DateTime at, {bool keepPhoto = true}) => log.edited(
        perfumeId: log.perfumeId,
        layeredPerfumeIds: log.layeredPerfumeIds,
        points: log.points,
        perfumePoints: log.perfumePoints,
        sprayedAt: at,
        occasion: log.occasion,
        tags: log.tags,
        memo: log.memo,
        keepPhoto: keepPhoto,
      );
      expect(moved(_at(1, 22)).toJson(), {
        ...log.toJson(),
        'sprayed_at': _at(1, 22).toIso8601String(),
      });
      final other = moved(_at(2, 9), keepPhoto: false);
      expect(other.weatherKind, isNull);
      expect(other.weatherTempC, isNull);
      expect(other.weatherPlace, isNull);
      expect(other.photoAsset, isNull);
      expect(other.avatar, _me);
    });
  });

  group('기기 저장소', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('aromemo_edit_test'));
    tearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });

    Future<DriftDiaryStore> open() => DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase(File('${tmp.path}/diary.sqlite'))),
      photoDir: Directory('${tmp.path}/photos'),
    );
    List<String> files() => [for (final f in Directory('${tmp.path}/photos').listSync()) f.path];
    SprayLog photo(SprayLog log, String? base64, {bool keep = false, String? memo}) => log.edited(
      perfumeId: log.perfumeId,
      layeredPerfumeIds: log.layeredPerfumeIds,
      points: log.points,
      perfumePoints: log.perfumePoints,
      sprayedAt: log.sprayedAt,
      occasion: log.occasion,
      tags: log.tags,
      memo: memo ?? log.memo,
      keepPhoto: keep,
      photoBase64: base64,
    );

    test('한 줄만 고치면 사진 파일은 그대로, 바꾸거나 떼면 전 파일은 지워지고 되돌리면 돌아온다', () async {
      const a = 'ZmFrZV9sb2dfcGhvdG9fQQ==';
      const b = 'ZmFrZV9sb2dfcGhvdG9fQg==';
      var store = await open();
      store.writeLogs([_log('a').withPhoto(a)]);
      await store.flush();
      await store.close();

      store = await open();
      final saved = store.readLogs().single;
      expect(saved.photoBase64, isNull, reason: '앱을 다시 켜면 사진은 파일로 읽는다');
      final file = saved.photoFile!;

      store.writeLogs([photo(saved, null, keep: true, memo: '고친 한 줄')]);
      await store.flush();
      expect(files(), hasLength(1));
      expect(File(file).readAsBytesSync(), base64Decode(a));

      store.writeLogs([photo(saved, b)]);
      await store.flush();
      expect(files(), hasLength(1));
      expect(File(files().single).readAsBytesSync(), base64Decode(b));

      // 되돌리기: 바꾸기 전에 읽어 둔 내용으로 다시 씁니다.
      store.writeLogs([saved.withPhoto(a)]);
      await store.flush();
      await store.close();
      store = await open();
      final undone = store.readLogs().single;
      expect(files(), hasLength(1));
      expect(File(undone.photoFile!).readAsBytesSync(), base64Decode(a));
      expect(undone.memo, '원래 한 줄');

      store.writeLogs([photo(undone, null)]);
      await store.flush();
      await store.close();
      expect(files(), isEmpty);
      store = await open();
      expect(store.readLogs().single.photoFile, isNull);
      await store.close();
    });

    /// 화면에서 시작한 파일 읽기·쓰기는 실제 시간과 화면 시간을 번갈아 흘려야 끝납니다.
    /// 컴퓨터가 바쁘면 오래 걸리므로 시간을 정해 두지 않고 [done]이 될 때까지 기다립니다(최대 약 10초).
    Future<void> diskWork(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 1000 && (i < 25 || !done()); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        // 안내 토스트가 사라지지 않게, 처음에만 화면 시간을 흘립니다.
        await tester.pump(i < 25 ? const Duration(milliseconds: 40) : Duration.zero);
      }
    }

    testWidgets('파일로 저장된 사진을 떼고 저장한 뒤 되돌리면 사진도 돌아온다', (tester) async {
      final store = (await tester.runAsync(() async {
        final first = await open();
        first.writeLogs([_log('a').withPhoto(_png)]);
        await first.flush();
        await first.close();
        return open();
      }))!;
      final c = await bootScreen(
        tester,
        const Scaffold(body: HistoryScreen()),
        collection: const {ownedPerfume},
        pro: free,
        overrides: [diaryStoreProvider.overrideWithValue(store)],
      );
      await settle(tester);
      expect(_read(c, 'a').photoFile, isNotNull);
      await _openEdit(tester);
      await tester.tap(find.byTooltip('사진 지우기'));
      await settle(tester, 2);
      expect(_changes(tester), '사진');
      await tester.tap(find.text('저장'));
      await diskWork(tester, () => files().isEmpty);
      expect(sprayPhotoImage(_read(c, 'a')), isNull);
      expect(files(), isEmpty);

      await tester.tap(find.text('되돌리기'));
      final original = base64Decode(_png);
      await diskWork(
        tester,
        () => files().length == 1 && File(files().single).lengthSync() == original.length,
      );
      expect(File(files().single).readAsBytesSync(), original);
      expect(sprayPhotoImage(_read(c, 'a')), isNotNull);
      await closeScreen(tester);
    });
  });

  group('고치기 시트', () {
    testWidgets('한 줄과 무드를 고쳐 저장하고, 되돌리면 처음 그대로다', (tester) async {
      final c = await _boot(tester, [_log('a')]);
      final before = _read(c, 'a').toJson();
      await _openEdit(tester);
      expect(shown('기록 고치기'), findsOneWidget);
      expect(_memoText(tester), '원래 한 줄');
      expect(_changes(tester), '바꾼 내용이 없어요');
      expect(_canSave(tester), isFalse);

      await tester.enterText(_memoField(), '배 향이 진해졌던 날');
      await settle(tester, 2);
      expect(_changes(tester), '한 줄');
      await tester.tap(_inSheet(find.text('#행복함')));
      await settle(tester, 2);
      expect(_changes(tester), '한 줄 · 무드');
      await _save(tester);

      expect(find.text('기록을 고쳤어요'), findsOneWidget);
      expect(_read(c, 'a').toJson(), {
        ...before,
        'memo': '배 향이 진해졌던 날',
        'tags': ['설레임', '카페', '행복함'],
      });

      await tester.tap(find.text('되돌리기'));
      await settle(tester, 4);
      expect(_read(c, 'a').toJson(), before);
      await closeScreen(tester);
    });

    testWidgets('고쳤다가 처음대로 되돌려 놓으면 바꾼 내용에서 빠진다', (tester) async {
      await _boot(tester, [_log('a')]);
      await _openEdit(tester);
      await tester.tap(_inSheet(find.text('#설레임')));
      await settle(tester, 2);
      expect(_changes(tester), '무드');
      await tester.tap(_inSheet(find.text('#설레임')));
      await tester.enterText(_memoField(), '원래 한 줄 ');
      await settle(tester, 2);
      expect(_changes(tester), '바꾼 내용이 없어요');
      expect(_canSave(tester), isFalse);
      await closeScreen(tester);
    });

    testWidgets('완료를 누르지 않은 태그도 바꾼 것으로 보고 함께 저장한다', (tester) async {
      final c = await _boot(tester, [_log('a')]);
      await _openEdit(tester);
      await tester.ensureVisible(find.text('+ 직접 쓰기'));
      await settle(tester, 2);
      await tester.tap(find.text('+ 직접 쓰기'));
      await settle(tester, 3);
      final field = find.descendant(of: _type('_MoodStep'), matching: find.byType(TextField));
      await tester.enterText(field, '성수동');
      await settle(tester, 2);
      expect(_changes(tester), '무드');
      await _save(tester);
      expect(_read(c, 'a').tags, ['설레임', '카페', '성수동']);
      await closeScreen(tester);
    });

    testWidgets('고친 것이 없으면 묻지 않고 닫고, 있으면 한 번 묻는다', (tester) async {
      final c = await _boot(tester, [_log('a')]);
      await _openEdit(tester);
      await tester.tap(find.byTooltip('닫기'));
      await settle(tester, 4);
      expect(find.byType(RecordSheet), findsNothing);

      await _openEdit(tester);
      await tester.enterText(_memoField(), '다른 말');
      await settle(tester, 2);
      await tester.tap(find.byTooltip('닫기'));
      await settle(tester, 4);
      expect(shown('고친 내용을 버릴까요?'), findsOneWidget);
      expect(shown('저장하지 않으면 원래 기록 그대로 남아요.'), findsOneWidget);
      await tester.tap(find.text('계속 쓰기'));
      await settle(tester, 4);
      expect(_memoText(tester), '다른 말');
      await tester.tap(find.byTooltip('닫기'));
      await settle(tester, 4);
      await tester.tap(find.text('버리기'));
      await settle(tester, 4);
      expect(find.byType(RecordSheet), findsNothing);
      expect(_read(c, 'a').memo, '원래 한 줄');
      await closeScreen(tester);
    });

    testWidgets('한 줄이 비면 일기장에서 바로 적을 수 있고, 있으면 보이지 않는다', (tester) async {
      final c = await _boot(tester, [_log('a', daysAgo: 2), _log('b', memo: null)]);
      await tester.tap(find.text('한 줄 적기'));
      await settle(tester);
      expect(tester.testTextInput.isVisible, isTrue, reason: '키보드가 바로 올라온다');
      expect(_changes(tester), '바꾼 내용이 없어요');
      await tester.enterText(_memoField(), '이제 적는 한 줄');
      await settle(tester, 2);
      await _save(tester);
      expect(_read(c, 'b').memo, '이제 적는 한 줄');
      expect(find.text('한 줄 적기'), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('한 줄을 지워 저장하면 빈 기록이 된다', (tester) async {
      final c = await _boot(tester, [_log('a')]);
      await _openEdit(tester);
      await tester.enterText(_memoField(), '   ');
      await settle(tester, 2);
      expect(_changes(tester), '한 줄');
      await _save(tester);
      expect(_read(c, 'a').memo, isNull);
      expect(find.text('한 줄 적기'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('붙어 있던 사진을 새 사진으로 바꾼다', (tester) async {
      final picker = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = _OnePhoto();
      addTearDown(() => ImagePickerPlatform.instance = picker);
      final c = await _boot(tester, [_log('a', asset: 'assets/diary/cafe_latte.jpg')]);
      await _openEdit(tester);
      await tester.tap(find.bySemanticsLabel('붙인 사진 바꾸기'));
      await settle(tester, 4);
      await tester.tap(find.text('앨범에서 선택'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await settle(tester, 4);
      expect(_changes(tester), '사진');
      await _save(tester);
      expect(_read(c, 'a').photoAsset, isNull);
      expect(_read(c, 'a').photoBase64, _png);
      await tester.tap(find.text('되돌리기'));
      await settle(tester, 4);
      expect(_read(c, 'a').photoAsset, 'assets/diary/cafe_latte.jpg');
      expect(_read(c, 'a').photoBase64, isNull);
      await closeScreen(tester);
    });

    testWidgets('작은 폰에서도 사진 가운데를 누르면 지우지 않고 바꾸기가 열린다', (tester) async {
      await _boot(tester, [
        _log('a', asset: 'assets/diary/cafe_latte.jpg'),
      ], size: const Size(320, 640));
      // 이 크기에서는 일기장이 위아래로 밀려, 더 보기를 화면 안으로 올립니다.
      await tester.ensureVisible(find.byTooltip('더 보기'));
      await _openEdit(tester);
      await tester.tap(find.bySemanticsLabel('붙인 사진 바꾸기'));
      await settle(tester, 4);
      expect(find.text('앨범에서 선택'), findsOneWidget);
      expect(_changes(tester), '바꾼 내용이 없어요');
      await closeScreen(tester);
    });

    testWidgets('저장한 뒤 다른 장을 보다가 되돌려도 보던 장이 그대로다', (tester) async {
      final handle = tester.ensureSemantics();
      final c = await _boot(tester, [
        _log('old', daysAgo: 5),
        _log('mid', daysAgo: 3),
        _log('new'),
      ]);
      await _openEdit(tester);
      await _openRow(tester, '언제');
      await _roll(tester, '날짜', -3);
      await tester.tap(find.text('확인'));
      await settle(tester);
      await _save(tester);
      await tester.tap(find.text('지난 기록'));
      await settle(tester, 4);
      expect(tester.widget<DiaryEntryCard>(find.byType(DiaryEntryCard)).log.id, 'old');
      await tester.tap(find.text('되돌리기'));
      await settle(tester, 4);
      expect(tester.widget<DiaryEntryCard>(find.byType(DiaryEntryCard)).log.id, 'old');
      expect(_read(c, 'new').sprayedAt, _log('new').sprayedAt);
      handle.dispose();
      await closeScreen(tester);
    });

    testWidgets('저장을 빠르게 두 번 눌러도 한 번만 저장하고 한 화면만 닫힌다', (tester) async {
      final c = await _boot(tester, [_log('a')]);
      await _openEdit(tester);
      await tester.enterText(_memoField(), '두 번');
      await settle(tester, 2);
      final save = tester.getCenter(find.text('저장'));
      await tester.tapAt(save);
      await tester.tapAt(save);
      await settle(tester, 4);
      expect(find.byType(RecordSheet), findsNothing);
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(_read(c, 'a').memo, '두 번');
      await closeScreen(tester);
    });

    testWidgets('키보드가 올라와도 사진·한 줄·저장이 함께 보인다', (tester) async {
      await _boot(tester, [
        _log('a', asset: 'assets/diary/cafe_latte.jpg'),
      ], size: const Size(360, 780));
      await _openEdit(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.tap(_memoField());
      await settle(tester);
      final visible = Rect.fromLTWH(0, 0, 360, 780 - 300);
      for (final part in [find.bySemanticsLabel('붙인 사진 바꾸기'), _memoField(), find.text('저장')]) {
        final rect = tester.getRect(part);
        expect(
          visible.top <= rect.top && rect.bottom <= visible.bottom,
          isTrue,
          reason: '$part $rect',
        );
      }
      await closeScreen(tester);
    });
  });

  group('향수와 뿌린 곳', () {
    testWidgets('향수만 바꾸면 뿌린 곳은 그대로 옮겨진다', (tester) async {
      final c = await _boot(tester, [_log('a')]);
      await _openEdit(tester);
      await _openRow(tester, '향수와 뿌린 곳');
      expect(find.byType(BodyMap), findsOneWidget);
      expect(tester.widget<BodyMap>(find.byType(BodyMap)).avatar, _me);
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == '_PerfumePick' && (w as dynamic).perfume.id == _lazy,
        ),
      );
      await settle(tester, 4);
      await tester.tap(find.text('확인'));
      await settle(tester);
      expect(_changes(tester), '향수');
      await _save(tester);
      final log = _read(c, 'a');
      expect(log.perfumeId, _lazy);
      expect(log.points, _log('a').points);
      expect(log.weatherKind, 'clear');
      expect(log.sprayedAt, _log('a').sprayedAt);
      await tester.tap(find.text('되돌리기'));
      await settle(tester, 4);
      expect(_read(c, 'a').perfumeId, ownedPerfume);
      await closeScreen(tester);
    });

    testWidgets('바꾸다 닫으면 묻고, 버리면 고치기 시트의 내용은 그대로다', (tester) async {
      await _boot(tester, [_log('a')]);
      await _openEdit(tester);
      await _openRow(tester, '향수와 뿌린 곳');
      // 바꾸지 않았으면 묻지 않습니다.
      await tester.tap(find.byTooltip('닫기').last);
      await settle(tester);
      expect(find.byType(RecordSheet), findsOneWidget);

      await _openRow(tester, '향수와 뿌린 곳');
      await tester.tap(
        find.text('모두 지우기').hitTestable().evaluate().isEmpty
            ? find.byIcon(Icons.restart_alt_rounded)
            : find.text('모두 지우기'),
      );
      await settle(tester, 2);
      await tester.tap(find.byTooltip('닫기').last);
      await settle(tester, 4);
      expect(shown('확인을 누르지 않으면 바꾸기 전 그대로 남아요.'), findsOneWidget);
      await tester.tap(find.text('버리기'));
      await settle(tester);
      expect(find.byType(RecordSheet), findsOneWidget);
      expect(_changes(tester), '바꾼 내용이 없어요');
      expect(_inSheet(shown('왼쪽 목 1 · 오른쪽 손목 2')), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('무료여도 컬렉션에서 뺀 향수의 기록을 고칠 수 있고, 담으라고 묻지 않는다', (tester) async {
      final c = await _boot(
        tester,
        [_log('a', perfume: _blanche)],
        collection: const {ownedPerfume, _lazy},
      );
      await _openEdit(tester);
      await tester.enterText(_memoField(), '예전 향수 한 줄');
      await settle(tester, 2);
      tester.testTextInput.hide();
      await _openRow(tester, '향수와 뿌린 곳');
      final picks = [
        for (final e in _type('_PerfumePick').evaluate())
          (e.widget as dynamic).perfume.id as String,
      ];
      expect(picks.first, _blanche);
      expect(picks, containsAll([ownedPerfume, _lazy]));
      performSemantics(tester, semanticsNamed(tester, RegExp('^가슴')).first, SemanticsAction.tap);
      await settle(tester, 4);
      await tester.tap(find.text('확인'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(_changes(tester), '한 줄 · 뿌린 곳');
      await _save(tester);
      expect(_read(c, 'a').perfumeId, _blanche);
      expect(_read(c, 'a').points[BodyPart.chest], 1);
      expect(c.read(collectionProvider), isNot(contains(_blanche)));
      await closeScreen(tester);
    });

    testWidgets('담지 않은 향수를 추가로 고르면 컬렉션에 담기고, 뿌린 곳은 그대로 옮겨진다', (tester) async {
      final c = await _boot(tester, [_log('a')]);
      await _openEdit(tester);
      await _openRow(tester, '향수와 뿌린 곳');
      await tester.tap(find.text('추가'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, '블랑쉬');
      await settle(tester);
      await tester.tap(find.text('선택').first);
      await settle(tester);
      expect(find.text('담지 않고 한 번만 기록하기'), findsNothing);
      await tester.tap(find.text('본품'));
      await settle(tester);
      expect(find.byType(RecordSheet), findsNWidgets(2), reason: '고르던 창으로 돌아온다');
      await tester.tap(find.text('확인'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(_changes(tester), '향수');
      await _save(tester);
      expect(_read(c, 'a').perfumeId, _blanche);
      expect(_read(c, 'a').points, _log('a').points);
      expect(c.read(collectionProvider), {ownedPerfume, _lazy, _blanche});
      await closeScreen(tester);
    });

    testWidgets('향수별 횟수가 없던 옛 레이어링 기록은 부위를 고쳐도 함께 뿌린 향수가 남는다', (tester) async {
      final c = await _boot(tester, [
        _log('a', layered: const [_lazy]),
      ]);
      await _openEdit(tester);
      expect(_changes(tester), '바꾼 내용이 없어요');
      await _openRow(tester, '향수와 뿌린 곳');
      performSemantics(tester, semanticsNamed(tester, RegExp('^가슴')).first, SemanticsAction.tap);
      await settle(tester, 4);
      await tester.tap(find.text('확인'));
      await settle(tester);
      expect(_changes(tester), '뿌린 곳');
      await _save(tester);
      final log = _read(c, 'a');
      expect(log.allPerfumeIds, [ownedPerfume, _lazy]);
      expect(log.perfumePoints, isEmpty);
      expect(log.total, 4);
      await closeScreen(tester);
    });

    testWidgets('향수별 횟수가 있는 레이어링 기록은 한 줄을 고쳐도 내역이 그대로다', (tester) async {
      const points = {
        ownedPerfume: {BodyPart.neckL: 1},
        _lazy: {BodyPart.wristR: 2},
      };
      final c = await _boot(tester, [
        _log('a', layered: const [_lazy], perfumePoints: points),
      ]);
      await _openEdit(tester);
      await tester.enterText(_memoField(), '둘을 겹친 날');
      await settle(tester, 2);
      expect(_changes(tester), '한 줄');
      await _save(tester);
      expect(_read(c, 'a').perfumePoints, points);
      await closeScreen(tester);
    });

    testWidgets('목록에 없는 향수의 기록도 한 줄은 고칠 수 있다', (tester) async {
      final c = await _boot(tester, [_log('a', perfume: 'custom_gone')]);
      await _openEdit(tester);
      expect(shown('알 수 없는 향수'), findsWidgets);
      await tester.enterText(_memoField(), '이름은 잊었지만');
      await settle(tester, 2);
      await _save(tester);
      expect(_read(c, 'a').perfumeId, 'custom_gone');
      expect(_read(c, 'a').memo, '이름은 잊었지만');
      await closeScreen(tester);
    });
  });

  group('언제', () {
    testWidgets('날짜를 옮기면 보던 기록을 따라가고 날씨가 빠지며, 되돌리면 돌아온다', (tester) async {
      final handle = tester.ensureSemantics();
      final c = await _boot(tester, [
        _log('old', daysAgo: 5, memo: '닷새 전'),
        _log('mid', daysAgo: 3, memo: '사흘 전'),
        _log('new', memo: '어제'),
      ]);
      expect(shown('3 / 3'), findsOneWidget);
      await _openEdit(tester);
      await _openRow(tester, '언제');
      expect(find.byType(WhenSheet), findsOneWidget);
      expect(shownContaining('날씨 표시는 빠져요'), findsOneWidget);
      await _roll(tester, '날짜', -3);
      expect(shown('${formatDateFull(_at(4), _now)} · 오전 9:10'), findsOneWidget);
      await tester.tap(find.text('잠들기 전'));
      await settle(tester, 2);
      await tester.tap(find.text('확인'));
      await settle(tester);
      expect(_changes(tester), '언제');
      await _save(tester);
      await settle(tester, 4);

      final log = _read(c, 'new');
      expect(isSameDay(log.sprayedAt, _at(4)), isTrue);
      expect((log.sprayedAt.hour, log.sprayedAt.minute), (9, 10));
      expect(log.occasion, Occasion.bedtime);
      expect(log.weatherKind, isNull);
      expect(shown('2 / 3'), findsOneWidget, reason: '옮긴 자리의 같은 기록이 펼쳐져 있다');
      expect(tester.widget<DiaryEntryCard>(find.byType(DiaryEntryCard)).log.id, 'new');

      await tester.tap(find.text('되돌리기'));
      await settle(tester, 4);
      expect(_read(c, 'new').weatherKind, 'clear');
      expect(_read(c, 'new').sprayedAt, _log('new').sprayedAt);
      expect(shown('3 / 3'), findsOneWidget);
      handle.dispose();
      await closeScreen(tester);
    });

    testWidgets('창을 열었다 그대로 확인하면 바뀐 것이 없다', (tester) async {
      await _boot(tester, [_log('a')]);
      await _openEdit(tester);
      await _openRow(tester, '언제');
      await tester.tap(find.text('확인'));
      await settle(tester);
      expect(_changes(tester), '바꾼 내용이 없어요');
      await closeScreen(tester);
    });

    Future<SprayedWhen?> pick(
      WidgetTester tester,
      DateTime at, {
      required Future<void> Function() during,
      bool weather = false,
    }) async {
      SprayedWhen? result;
      await bootScreen(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => result = await showWhenSheet(
                context,
                value: (at: at, occasion: Occasion.goingOut),
                original: at,
                hasWeather: weather,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await settle(tester, 4);
      await during();
      return result;
    }

    FilledButton done(WidgetTester tester) =>
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, '확인'));

    testWidgets('바퀴를 끌거나 칸을 눌러 고르고, 시·분은 끝에서 이어진다', (tester) async {
      final handle = tester.ensureSemantics();
      final at = _at(3, 11, 59);
      final result = await pick(
        tester,
        at,
        during: () async {
          await _roll(tester, '분', 1);
          expect(shown('${formatDateFull(at, _now)} · 오전 11:00'), findsOneWidget);
          await _roll(tester, '시', 1);
          expect(shown('${formatDateFull(at, _now)} · 오전 12:00'), findsOneWidget);
          await _roll(tester, '오전·오후', 1);
          expect(shown('${formatDateFull(at, _now)} · 오후 12:00'), findsOneWidget);
          // 가운데 바로 위 칸(하루 전)을 누릅니다.
          final wheel = find.byType(ListWheelScrollView).first;
          await tester.tapAt(tester.getCenter(wheel) - const Offset(0, 40));
          await settle(tester, 3);
          expect(shown('${formatDateFull(_at(4), _now)} · 오후 12:00'), findsOneWidget);
          // 처음 20은 끌기로 알아보는 데 쓰이고, 나머지 두 칸만큼 굴러갑니다.
          await tester.drag(wheel, const Offset(0, 100));
          await settle(tester, 6);
          await tester.tap(find.text('확인'));
          await settle(tester, 4);
        },
      );
      final day = _at(6);
      expect(result!.at, DateTime(day.year, day.month, day.day, 12));
      handle.dispose();
      await closeScreen(tester);
    });

    testWidgets('앞으로 올 시간이면 까닭을 알려 주고 확인이 꺼진다', (tester) async {
      final handle = tester.ensureSemantics();
      // 자정 직전에도 '내일'이 없는 달력이라, 오늘 오후로 옮겨 미래를 만듭니다.
      final morning = DateTime(_now.year, _now.month, _now.day, 0, 0, 5);
      await pick(
        tester,
        morning,
        during: () async {
          expect(done(tester).onPressed, isNotNull);
          await _roll(tester, '오전·오후', 1);
          await _roll(tester, '시', -1);
          await _roll(tester, '분', -1);
          final late = DateTime.now();
          if (late.hour == 23 && late.minute == 59) return;
          expect(shown('앞으로 올 시간은 고를 수 없어요'), findsOneWidget);
          expect(done(tester).onPressed, isNull);
        },
      );
      handle.dispose();
      await closeScreen(tester);
    });

    testWidgets('시계가 바뀌어 앞으로 올 시각이 된 기록도 그대로 둘 수 있다', (tester) async {
      final future = DateTime(_now.year, _now.month, _now.day + 2, 9, 10, 27);
      final result = await pick(
        tester,
        future,
        during: () async {
          expect(done(tester).onPressed, isNotNull);
          await tester.tap(find.text('잠들기 전'));
          await settle(tester, 2);
          await tester.tap(find.text('확인'));
          await settle(tester, 4);
        },
      );
      expect(result, (at: future, occasion: Occasion.bedtime));
      await closeScreen(tester);
    });

    testWidgets('영어는 오전·오후를 맨 뒤에 둔다', (tester) async {
      await bootScreen(
        tester,
        Scaffold(
          body: WhenSheet(
            value: (at: _at(1, 7, 40), occasion: Occasion.goingOut),
            original: _at(1, 7, 40),
            hasWeather: true,
          ),
        ),
        lang: AppLang.en,
      );
      expect(
        tester.getCenter(find.text('AM')).dx,
        greaterThan(tester.getCenter(find.text('40')).dx),
      );
      await closeScreen(tester);
    });
  });

  group('작은 화면·큰 글자', () {
    const sizes = [Size(320, 568), Size(360, 640), Size(390, 844), Size(884, 1104), Size(640, 360)];
    for (final lang in AppLang.values) {
      for (final text in const [1.0, 2.0]) {
        testWidgets('${lang.name} ×$text: 넘치지 않는다', (tester) async {
          for (final size in sizes) {
            final handle = tester.ensureSemantics();
            await _boot(
              tester,
              [
                _log(
                  'a',
                  memo: null,
                  layered: const [_lazy],
                  perfumePoints: const {
                    ownedPerfume: {BodyPart.collarboneL: 1, BodyPart.wristR: 2},
                    _lazy: {BodyPart.neckL: 1, BodyPart.kneeBackL: 1},
                  },
                ),
              ],
              lang: lang,
              size: size,
              text: text,
            );
            expect(tester.takeException(), isNull, reason: '일기장 $size');
            final hint = tr('한 줄 적기', 'Add a line', 'ひとこと書く');
            await tester.ensureVisible(find.text(hint));
            await settle(tester, 2);
            expect(
              tester
                  .getSize(
                    find.ancestor(of: find.text(hint), matching: find.byType(Container)).first,
                  )
                  .height,
              greaterThanOrEqualTo(40),
            );
            await tester.ensureVisible(find.byTooltip(tr('더 보기', 'More', 'その他')));
            await _openEdit(tester);
            expect(tester.takeException(), isNull, reason: '고치기 $size');
            await _openRow(tester, tr('언제', 'When', 'いつ'));
            expect(find.byType(WhenSheet), findsOneWidget);
            expect(tester.takeException(), isNull, reason: '언제 $size');
            final ok = tr('확인', 'Done', '確認');
            await tester.tap(find.text(ok));
            await settle(tester);
            await _openRow(tester, tr('향수와 뿌린 곳', 'Perfume & spots', '香水とつけた場所'));
            expect(find.byType(RecordSheet), findsNWidgets(2));
            expect(tester.takeException(), isNull, reason: '향수와 뿌린 곳 $size');
            handle.dispose();
            await closeScreen(tester);
          }
        });
      }
    }
  });
}
