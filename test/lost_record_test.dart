import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/photo_picker.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/features/record/lost_record.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/app_splash_overlay.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 사진을 고르러 나간 사이 휴대폰이 앱을 꺼도 쓰던 기록과 사진이 남습니다(12-28).
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
const _lazy = 'mm_lazy_sunday';

XFile _file() => XFile.fromData(base64Decode(_png), mimeType: 'image/png', name: 'p.png');

/// 사진을 고르는 동안 멈춰 있고, 앱이 꺼진 뒤에는 잃은 사진을 돌려주는 카메라·앨범.
class _Picker extends ImagePickerPlatform {
  final opened = Completer<void>();
  final picked = Completer<XFile?>();

  /// [retrieveLostData]를 부를 때마다 하나씩 돌려줄 대답.
  final lost = <Object?>[];
  int asked = 0;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) {
    if (!opened.isCompleted) opened.complete();
    return picked.future;
  }

  @override
  Future<LostDataResponse> getLostData() async {
    asked++;
    final next = lost.isEmpty ? null : lost.removeAt(0);
    if (next is XFile) return LostDataResponse(file: next, files: [next], type: RetrieveType.image);
    if (next != null) throw next;
    return LostDataResponse.empty();
  }
}

SprayLog _saved({String? photo}) => SprayLog(
  id: 'log-1',
  perfumeId: ownedPerfume,
  sprayedAt: DateTime(2026, 12, 20, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.wristL: 2},
  tags: const ['설렘'],
  memo: '원래 한 줄',
  photoBase64: photo,
);

void main() {
  late _Picker picker;

  setUp(() {
    final before = ImagePickerPlatform.instance;
    picker = _Picker();
    ImagePickerPlatform.instance = picker;
    addTearDown(() => ImagePickerPlatform.instance = before);
  });

  Future<PhotoPickResult> photo() async =>
      const PhotoPickResult(PhotoPickStatus.attached, base64: _png);
  Future<PhotoPickResult> none() async => const PhotoPickResult(PhotoPickStatus.cancelled);

  dynamic memoCard(WidgetTester tester) => tester.widget(
    find.byWidgetPredicate((w) => w.runtimeType.toString() == '_MemoCard', skipOffstage: false),
  );
  Map<BodyPart, int> counts(WidgetTester tester) =>
      tester.widget<BodyMap>(find.byType(BodyMap, skipOffstage: false).last).counts;

  /// 'open'을 누르면 [lost]를 이어서 여는 화면.
  Future<ProviderContainer> open(
    WidgetTester tester,
    LostRecord lost, {
    List<SprayLog> logs = const [],
    Set<String> collection = const {ownedPerfume, _lazy},
    AppLang lang = AppLang.ko,
  }) async {
    final c = await bootScreen(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => resumeLostRecord(context, lost),
            child: const Text('open'),
          ),
        ),
      ),
      collection: collection,
      pro: free,
      lang: lang,
    );
    for (final log in logs) {
      c.read(logsProvider.notifier).add(log);
    }
    await tester.tap(find.text('open'));
    await settle(tester);
    return c;
  }

  Future<void> choosePhoto(WidgetTester tester) async {
    (memoCard(tester).onChoosePhoto as VoidCallback)();
    await settle(tester, 4);
    await tester.tap(find.text('카메라 촬영'));
    await settle(tester, 3);
    expect(picker.opened.isCompleted, isTrue);
  }

  test('쓰던 기록은 그대로 저장됐다가 한 번만 꺼내지고, 깨진 값은 버린다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(RecordDraft.take(prefs), isNull);
    final log = SprayLog(
      id: '',
      perfumeId: ownedPerfume,
      sprayedAt: DateTime(2026, 12, 28, 8, 30),
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 1, BodyPart.chest: 2},
      layeredPerfumeIds: const [_lazy],
      perfumePoints: const {
        ownedPerfume: {BodyPart.wristL: 1},
        _lazy: {BodyPart.chest: 2},
      },
      tags: const ['설렘', '바다'],
      memo: '겨울 바다',
      photoBase64: _png,
    );
    await RecordDraft(log: log, timePicked: true, photoRemoved: true, tagText: '산').save(prefs);
    final draft = RecordDraft.take(prefs)!;
    expect(draft.log.toJson(), log.toJson());
    expect((draft.timePicked, draft.photoRemoved, draft.tagText), (true, true, '산'));
    expect(RecordDraft.take(prefs), isNull);
    for (final broken in ['', '{', '[]', '{"log":{}}', '{"log":{"id":1}}']) {
      await prefs.setString(RecordDraft.storageKey, broken);
      expect(RecordDraft.take(prefs), isNull, reason: broken);
      expect(prefs.containsKey(RecordDraft.storageKey), isFalse);
    }
  });

  group('사진을 고르는 동안', () {
    testWidgets('쓰던 기록을 적어 두고, 돌아오면 지운다', (tester) async {
      final c = await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
      await openRecordSheet(tester);
      final prefs = c.read(sharedPreferencesProvider);
      (memoCard(tester).controller as TextEditingController).text = '첫눈 오는 날';
      await choosePhoto(tester);
      final kept = jsonDecode(prefs.getString(RecordDraft.storageKey)!) as Map<String, dynamic>;
      expect((kept['log'] as Map)['memo'], '첫눈 오는 날');
      expect((kept['log'] as Map)['perfume_id'], ownedPerfume);

      picker.picked.complete(_file());
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await settle(tester, 4);
      expect(prefs.containsKey(RecordDraft.storageKey), isFalse);
      expect(memoCard(tester).photo, isNotNull);
      expect(shown('사진을 첨부했어요'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('고르지 않고 돌아와도 지운다', (tester) async {
      final c = await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
      await openRecordSheet(tester);
      await choosePhoto(tester);
      picker.picked.complete(null);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await settle(tester, 2);
      expect(c.read(sharedPreferencesProvider).containsKey(RecordDraft.storageKey), isFalse);
      await closeScreen(tester);
    });
  });

  group('이어서 열기', () {
    testWidgets('새 기록: 향수·부위·한 줄·무드와 사진까지 돌아오고 그대로 저장된다', (tester) async {
      final lost = LostRecord(
        RecordDraft(
          log: SprayLog(
            id: '',
            perfumeId: _lazy,
            sprayedAt: DateTime.now().subtract(const Duration(minutes: 1)),
            occasion: Occasion.bedtime,
            points: const {BodyPart.wristL: 1, BodyPart.chest: 2},
            tags: const ['설렘'],
            memo: '첫눈 오는 날',
          ),
          tagText: '바다',
        ),
        photo(),
      );
      final c = await open(tester, lost);
      expect(find.byType(RecordSheet), findsOneWidget);
      expect(shown('쓰던 기록과 사진을 다시 불러왔어요'), findsOneWidget);
      expect(counts(tester), {BodyPart.wristL: 1, BodyPart.chest: 2});
      expect((memoCard(tester).controller as TextEditingController).text, '첫눈 오는 날');
      expect(memoCard(tester).photo, isNotNull);
      expect(memoCard(tester).pickingPhoto, isFalse);

      // 저장하지 않고 닫으려 하면 물어본다.
      await tester.binding.handlePopRoute();
      await settle(tester, 4);
      expect(find.text('적던 내용을 버릴까요?'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester, 4);

      await tester.tap(shown('저장 · 3회'));
      await settle(tester);
      final log = c.read(logsProvider).single;
      expect(log.perfumeId, _lazy);
      expect(log.points, {BodyPart.wristL: 1, BodyPart.chest: 2});
      expect(log.tags, ['설렘', '바다']);
      expect(log.memo, '첫눈 오는 날');
      expect(log.occasion, Occasion.bedtime);
      expect(log.photoBase64, _png);
      expect(DateTime.now().difference(log.sprayedAt), lessThan(const Duration(minutes: 1)));
      await closeScreen(tester);
    });

    testWidgets('한참 뒤에 켰으면 그때 뿌린 시각으로 남긴다', (tester) async {
      final then = DateTime.now().subtract(const Duration(hours: 5));
      final c = await open(
        tester,
        LostRecord(
          RecordDraft(
            log: SprayLog(
              id: '',
              perfumeId: ownedPerfume,
              sprayedAt: then,
              occasion: Occasion.goingOut,
              points: const {BodyPart.wristL: 1},
            ),
          ),
          none(),
        ),
      );
      expect(shown('쓰던 기록을 다시 불러왔어요'), findsOneWidget);
      await tester.tap(shown('저장 · 1회'));
      await settle(tester);
      final log = c.read(logsProvider).single;
      expect(log.sprayedAt, then);
      expect(log.weatherKind, isNull);
      await closeScreen(tester);
    });

    testWidgets('향수를 고르기 전이었으면 고르지 않은 채로 열고, 누른 횟수는 처음 고른 향수의 것이 된다', (tester) async {
      await open(
        tester,
        LostRecord(
          RecordDraft(
            log: SprayLog(
              id: '',
              perfumeId: '',
              sprayedAt: DateTime.now(),
              occasion: Occasion.goingOut,
              points: const {BodyPart.wristL: 2},
              memo: '아직',
            ),
          ),
          none(),
        ),
      );
      expect(counts(tester), {BodyPart.wristL: 2});
      final pick = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PerfumePick').first;
      await tester.ensureVisible(pick);
      await settle(tester, 2);
      await tester.tap(pick);
      await settle(tester, 4);
      expect(shown('저장 · 2회'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('고치던 기록: 고친 내용과 새 사진이 돌아오고, 저장하면 그 기록이 바뀐다', (tester) async {
      final original = _saved();
      final c = await open(
        tester,
        LostRecord(
          RecordDraft(
            log: SprayLog(
              id: original.id,
              perfumeId: ownedPerfume,
              sprayedAt: original.sprayedAt,
              occasion: original.occasion,
              points: original.points,
              tags: original.tags,
              memo: '고친 한 줄',
            ),
          ),
          photo(),
        ),
        logs: [original],
      );
      expect(shown('기록 고치기'), findsOneWidget);
      expect(memoCard(tester).photo, isNotNull);
      await tester.tap(shown('저장'));
      await settle(tester);
      final log = c.read(logsProvider).single;
      expect((log.id, log.memo, log.photoBase64), (original.id, '고친 한 줄', _png));
      expect((log.points, log.tags), (original.points, original.tags));
      expect(log.sprayedAt, original.sprayedAt);
      await closeScreen(tester);
    });

    testWidgets('고치던 기록이 지워졌으면 아무것도 열지 않는다', (tester) async {
      await open(tester, LostRecord(RecordDraft(log: _saved()), none()));
      expect(find.byType(RecordSheet), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('사진을 되찾는 동안에는 기다리라고 알리고 저장하지 않는다', (tester) async {
      final late = Completer<PhotoPickResult>();
      final c = await open(
        tester,
        LostRecord(
          RecordDraft(
            log: SprayLog(
              id: '',
              perfumeId: ownedPerfume,
              sprayedAt: DateTime.now(),
              occasion: Occasion.goingOut,
              points: const {BodyPart.wristL: 1},
            ),
          ),
          late.future,
        ),
      );
      expect(memoCard(tester).pickingPhoto, isTrue);
      await tester.tap(shown('저장 · 1회'));
      await settle(tester, 3);
      expect(c.read(logsProvider), isEmpty);
      late.complete(await photo());
      await settle(tester, 3);
      await tester.tap(shown('저장 · 1회'));
      await settle(tester);
      expect(c.read(logsProvider).single.photoBase64, _png);
      await closeScreen(tester);
    });
  });

  group('앱을 켤 때', () {
    test('적어 둔 기록이 없으면 사진을 찾지 않는다', () async {
      SharedPreferences.setMockInitialValues({});
      expect(LostRecord.find(await SharedPreferences.getInstance()), isNull);
      expect(picker.asked, 0);
    });

    test('사진이 늦게 들어와도 기다려 되찾고, 끝내 없으면 취소로 본다', () async {
      picker.lost.addAll([null, PlatformException(code: 'no_activity'), _file()]);
      final found = await recoverLostPhoto();
      expect((found.status, found.base64), (PhotoPickStatus.attached, _png));
      expect(picker.asked, 3);

      picker.asked = 0;
      expect((await recoverLostPhoto()).status, PhotoPickStatus.cancelled);
      expect(picker.asked, 8);

      // iPhone에는 없는 기능이라 바로 끝낸다.
      picker
        ..asked = 0
        ..lost.add(UnimplementedError());
      expect((await recoverLostPhoto()).status, PhotoPickStatus.cancelled);
      expect(picker.asked, 1);
    });

    test('되찾기 전에 임시 사진을 지우지 않는다', () {
      final main = File('lib/main.dart').readAsStringSync();
      final found = main.indexOf('LostRecord.find(prefs)');
      final waited = main.indexOf('await lost?.photo');
      final cleared = main.indexOf('clearTempCopies(backups: true)');
      expect(found, greaterThan(0));
      expect(waited, greaterThan(found));
      expect(cleared, greaterThan(waited));
    });

    testWidgets('시작 그림이 사라지면 쓰던 기록을 열고, 닫은 뒤 다시 열지 않는다', (tester) async {
      splashVisible.value = true;
      addTearDown(() => splashVisible.value = false);
      final lost = LostRecord(
        RecordDraft(
          log: SprayLog(
            id: '',
            perfumeId: ownedPerfume,
            sprayedAt: DateTime.now(),
            occasion: Occasion.goingOut,
            points: const {BodyPart.wristL: 1},
            memo: '첫눈',
          ),
        ),
        none(),
      );
      await bootScreen(
        tester,
        const AppShell(),
        collection: {ownedPerfume},
        pro: free,
        overrides: [lostRecordProvider.overrideWithValue(lost)],
      );
      await settle(tester, 4);
      expect(find.byType(RecordSheet), findsNothing);
      splashVisible.value = false;
      await settle(tester);
      expect(find.byType(RecordSheet), findsOneWidget);
      expect((memoCard(tester).controller as TextEditingController).text, '첫눈');
      await tester.binding.handlePopRoute();
      await settle(tester, 4);
      await tester.tap(find.text('버리기'));
      await settle(tester);
      expect(find.byType(RecordSheet), findsNothing);
      await settle(tester, 30);
      expect(find.byType(RecordSheet), findsNothing);
      await closeScreen(tester);
    });
  });
}
