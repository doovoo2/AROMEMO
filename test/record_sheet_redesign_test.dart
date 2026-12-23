import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 12-23 새 기록 창: 지난번과 똑같이, 최근 쓴 순, 몸 그림 위 단추, 붙박이 제목·저장 줄, 일기 종이 메모.
const _lazy = 'mm_lazy_sunday';
const _blanche = 'byredo_blanche';
const _sage = 'jm_wood_sage';

Finder _type(String name) => find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

SprayLog _log(
  String id,
  int day, {
  Map<BodyPart, int> points = const {BodyPart.chest: 1, BodyPart.wristR: 2},
  Map<String, Map<BodyPart, int>> layered = const {},
}) => SprayLog(
  id: 'log-$id-$day',
  perfumeId: id,
  sprayedAt: DateTime(2026, 12, day, 9),
  occasion: Occasion.beforeWork,
  points: layered.isEmpty ? points : SprayLog.mergePerfumePoints(layered),
  layeredPerfumeIds: [
    for (final k in layered.keys)
      if (k != id) k,
  ],
  perfumePoints: layered,
);

Future<ProviderContainer> _open(
  WidgetTester tester, {
  required List<SprayLog> logs,
  Set<String> collection = const {ownedPerfume, _lazy, _blanche},
  ProState? pro,
  AppLang lang = AppLang.ko,
  Size size = const Size(390, 844),
  double text = 1,
  Avatar? avatar,
  String? perfume,
}) async {
  final c = await bootScreen(
    tester,
    recordOpener(perfume: perfume),
    collection: collection,
    pro: pro ?? free,
    lang: lang,
    size: size,
    text: text,
  );
  for (final log in logs) {
    c.read(logsProvider.notifier).add(log);
  }
  if (avatar != null) c.read(avatarProvider.notifier).save(avatar);
  await openRecordSheet(tester);
  return c;
}

Map<BodyPart, int> _counts(WidgetTester tester) =>
    tester.widget<BodyMap>(find.byType(BodyMap, skipOffstage: false).last).counts;

List<String> _picks(WidgetTester tester) => [
  for (final e in _type('_PerfumePick').evaluate()) (e.widget as dynamic).perfume.id as String,
];

class _OnePhoto extends ImagePickerPlatform {
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => XFile.fromData(
    Uint8List.fromList(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      ),
    ),
    mimeType: 'image/png',
    name: 'p.png',
  );
}

void main() {
  // 메모 칸은 실제 손글씨 글꼴로 재야 합니다.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final font = File('assets/fonts/NanumPenScript-Regular.ttf').readAsBytesSync();
    await (FontLoader('NanumPen')..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  group('지난번과 똑같이', () {
    testWidgets('한 번에 향수와 부위·횟수를 채우고, 되돌리면 카드가 다시 나온다', (tester) async {
      final c = await _open(tester, logs: [_log(ownedPerfume, 20), _log(_lazy, 22)]);
      expect(_type('_RepeatCard'), findsOneWidget);
      expect(shownContaining('레이지 선데이 모닝 · '), findsOneWidget);
      expect(shown('향수를 먼저 골라 주세요'), findsOneWidget);

      await tester.tap(find.text('채우기'));
      await settle(tester, 4);
      expect(_counts(tester), {BodyPart.chest: 1, BodyPart.wristR: 2});
      expect(_type('_RepeatCard'), findsNothing);
      expect(shown('저장 · 3회'), findsOneWidget);

      await tester.tap(find.byTooltip('되돌리기'));
      await settle(tester, 4);
      expect(_counts(tester), isEmpty);
      expect(_type('_RepeatCard'), findsOneWidget);

      await tester.tap(find.text('채우기'));
      await settle(tester, 4);
      await tester.tap(find.text('저장 · 3회'));
      await settle(tester);
      expect(find.byType(RecordSheet), findsNothing);
      final saved = c.read(logsProvider).first;
      expect(saved.perfumeId, _lazy);
      expect(saved.points, {BodyPart.chest: 1, BodyPart.wristR: 2});
      expect(saved.memo, isNull);
      expect(saved.tags, isEmpty);
      await closeScreen(tester);
    });

    testWidgets('기록이 없거나 향수를 골라 열었으면 나오지 않는다', (tester) async {
      await _open(tester, logs: const []);
      expect(_type('_RepeatCard'), findsNothing);
      await closeScreen(tester);
      await _open(tester, logs: [_log(_lazy, 22)], perfume: ownedPerfume);
      expect(_type('_RepeatCard'), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('무료는 컬렉션에 없는 향수를 건너뛰고, 레이어링 기록이면 메인 향수만 채운다', (tester) async {
      final layered = _log(
        _lazy,
        21,
        layered: const {
          _lazy: {BodyPart.chest: 1},
          _blanche: {BodyPart.neckL: 2},
        },
      );
      await _open(tester, logs: [layered, _log(_sage, 22)]);
      await tester.tap(find.text('채우기'));
      await settle(tester, 4);
      expect(_counts(tester), {BodyPart.chest: 1});
      expect(_type('_SprayingNow'), findsNothing);
      expect(shown('저장 · 1회'), findsOneWidget);
      await closeScreen(tester);

      // PRO는 담지 않은 향수도 기록할 수 있어 가장 최근 기록을, 레이어링도 함께 채웁니다.
      await _open(tester, logs: [layered, _log(_sage, 22)], pro: paid);
      expect(shownContaining(perfumeById(_sage)!.nameLocal), findsWidgets);
      await tester.tap(find.text('채우기'));
      await settle(tester, 4);
      expect(_picks(tester).first, _sage);
      expect(shown('저장 · 3회'), findsOneWidget);
      await closeScreen(tester);

      await _open(tester, logs: [_log(_sage, 20), layered], pro: paid);
      await tester.tap(find.text('채우기'));
      await settle(tester, 4);
      expect(_counts(tester), {BodyPart.chest: 1, BodyPart.neckL: 2});
      expect(_type('_SprayingNow'), findsOneWidget);
      expect(shown('저장 · 3회'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('등 쪽에만 뿌린 기록을 채우면 뒷모습부터 보인다', (tester) async {
      await _open(
        tester,
        logs: [
          _log(_lazy, 22, points: const {BodyPart.nape: 2}),
        ],
      );
      await tester.tap(find.text('채우기'));
      await settle(tester, 4);
      expect(tester.widget<BodyMap>(find.byType(BodyMap).last).view, BodyView.back);
      expect(shown('앞모습'), findsOneWidget);
      await closeScreen(tester);
    });
  });

  testWidgets('향수는 최근에 뿌린 순, 그다음 최근에 담은 순으로 놓인다', (tester) async {
    final c = await _open(
      tester,
      logs: [_log(_blanche, 18), _log(ownedPerfume, 20), _log(_blanche, 21)],
      collection: {ownedPerfume, _lazy, _blanche, _sage},
      size: const Size(700, 900),
    );
    expect(c.read(collectionProvider).toList(), [ownedPerfume, _lazy, _blanche, _sage]);
    expect(_picks(tester), [_blanche, ownedPerfume, _sage, _lazy]);
    await closeScreen(tester);
  });

  group('몸 그림 위 단추', () {
    const avatars = {
      '기본': Avatar(),
      '남성형': Avatar(silhouette: AvatarSilhouette.masculine, build: AvatarBuild.sturdy),
    };
    for (final (size, text) in const [
      (Size(280, 653), 1.0),
      (Size(320, 568), 1.0),
      (Size(360, 740), 2.0),
      (Size(390, 844), 1.0),
      (Size(884, 1104), 1.0),
    ]) {
      testWidgets('부위를 하나도 가리지 않는다 (${size.width.round()}×${size.height.round()} ×$text)', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        for (final MapEntry(key: who, value: avatar) in avatars.entries) {
          for (final lang in [AppLang.ko, AppLang.ja]) {
            await _open(
              tester,
              logs: [_log(_lazy, 22)],
              perfume: _lazy,
              size: size,
              text: text,
              lang: lang,
              avatar: avatar,
            );
            await tester.ensureVisible(find.byType(BodyMap));
            await settle(tester, 2);
            for (final view in [BodyView.front, BodyView.back]) {
              final where = '$who $lang $view';
              expect(tester.widget<BodyMap>(find.byType(BodyMap).last).view, view);
              final map = tester.getRect(find.byType(BodyMap));
              final pills = [
                for (final e in _type('_FloatingPill').evaluate())
                  tester.getRect(find.byElementPredicate((x) => x == e)),
              ];
              expect(pills, hasLength(4));
              for (final (i, a) in pills.indexed) {
                expect(map.inflate(0.5).contains(a.topLeft), isTrue, reason: '$where $a $map');
                expect(map.inflate(0.5).contains(a.bottomRight), isTrue, reason: '$where $a $map');
                for (final b in pills.skip(i + 1)) {
                  expect(a.overlaps(b), isFalse, reason: '$where 단추끼리 $a $b');
                }
                for (final part in BodyPart.values) {
                  if (part.view != view) continue;
                  final dot = tester.getCenter(
                    find.byWidgetPredicate(
                      (w) => w is Semantics && w.properties.label == part.label,
                    ),
                  );
                  final gap =
                      (Offset(dot.dx.clamp(a.left, a.right), dot.dy.clamp(a.top, a.bottom)) - dot)
                          .distance;
                  expect(gap, greaterThanOrEqualTo(14), reason: '$where ${part.label} $dot $a');
                }
              }
              if (view == BodyView.front) {
                await tester.tap(shown(tr('뒷모습', 'Back')));
                await settle(tester, 4);
              }
            }
            await closeScreen(tester);
          }
        }
        handle.dispose();
      });
    }
  });

  testWidgets('제목과 저장 줄은 붙박이고, 끝까지 내려도 내용이 그 밑으로 숨지 않는다', (tester) async {
    await _open(tester, logs: [_log(_lazy, 22)]);
    final title = find.text('뿌리기 기록');
    final scroll = find.descendant(
      of: find.byType(RecordSheet),
      matching: find.byWidgetPredicate(
        (w) => w is SingleChildScrollView && w.scrollDirection == Axis.vertical,
      ),
    );
    final before = (tester.getRect(title), tester.getRect(_type('_SaveBar')));
    final view = tester.getRect(scroll);
    expect(tester.getRect(_type('_SheetHeader')).bottom, lessThanOrEqualTo(view.top + 0.1));
    expect(before.$2.top, greaterThanOrEqualTo(view.bottom - 0.1));
    await tester.drag(scroll, const Offset(0, -3000));
    await settle(tester, 6);
    expect((tester.getRect(title), tester.getRect(_type('_SaveBar'))), before);
    expect(
      tester.getRect(find.text('+ 직접 쓰기')).bottom,
      lessThan(before.$2.top),
      reason: '맨 아래 칩이 저장 줄 위에 있다',
    );
    await closeScreen(tester);
  });

  testWidgets('좁은 폰에서도 저장 줄의 안내와 메모 안내가 잘리지 않고, "요?"만 다음 줄에 남지 않는다', (tester) async {
    for (final width in [280.0, 320.0, 360.0]) {
      await _open(tester, logs: [_log(_lazy, 22)], size: Size(width, 740));
      void whole(String text) {
        final p = tester.renderObject<RenderParagraph>(
          find.descendant(of: _type('_SaveBar'), matching: shown(text)),
        );
        expect(p.didExceedMaxLines, isFalse, reason: '$width $text');
      }

      whole('향수를 먼저 골라 주세요');
      await tester.tap(_type('_PerfumePick').first);
      await settle(tester, 3);
      whole('부위를 탭해 횟수를 더하세요');
      final hint = tester.renderObject<RenderParagraph>(
        find.descendant(of: _type('_MemoCard'), matching: shown('오늘 향은 어땠나요?')),
      );
      expect(hint.size.height, lessThan(21 * 1.25 * 1.5), reason: '$width 한 줄');
      await closeScreen(tester);
    }
  });

  testWidgets('작은 폰에서 키보드가 올라와도 메모 칸이 다 보이고, 저장 줄과 겹치지 않는다', (tester) async {
    for (final (size, keyboard) in const [
      (Size(360, 640), 290.0),
      (Size(320, 568), 260.0),
      (Size(390, 844), 336.0),
    ]) {
      await _open(tester, logs: [_log(_lazy, 22)], size: size);
      final memo = find.byWidgetPredicate(
        (w) => w is TextField && w.maxLength == SprayLog.memoMaxLength,
      );
      await tester.ensureVisible(memo);
      await settle(tester, 2);
      await tester.showKeyboard(memo);
      final element = tester.element(memo);
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await settle(tester, 6);
      await tester.enterText(memo, '퇴근길 카페에서 라떼 향이랑 섞여서 하루 종일 포근했던 날, 내일도');
      await settle(tester, 3);
      expect(tester.element(memo), same(element), reason: '$size 입력칸이 새로 만들어지면 키보드가 닫힌다');
      expect(tester.testTextInput.isVisible, isTrue);
      final field = tester.getRect(memo);
      // 시트 손잡이(위 14) 아래에서만 내용이 보입니다.
      final sheetTop = tester.getTopLeft(find.byType(RecordSheet)).dy;
      final scrollTop = tester
          .getTopLeft(find.ancestor(of: memo, matching: find.byType(SingleChildScrollView)).last)
          .dy;
      expect(scrollTop, greaterThanOrEqualTo(sheetTop + 14), reason: '$size');
      final bar = _type('_SaveBar');
      final bottom = bar.evaluate().isEmpty ? size.height - keyboard : tester.getRect(bar).top;
      expect(field.bottom, lessThanOrEqualTo(bottom + 0.1), reason: '$size');
      expect(field.top, greaterThanOrEqualTo(0), reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
      await closeScreen(tester);
    }
  });

  for (final lang in AppLang.values) {
    for (final (size, text) in const [
      (Size(280, 653), 1.0),
      (Size(360, 740), 2.0),
      (Size(884, 1104), 1.3),
    ]) {
      // 테스트 글꼴은 영어가 실제보다 두 배 가까이 넓어 2배에서는 재지 않습니다.
      if (lang == AppLang.en && text > 1.5) continue;
      testWidgets('채우고·쓰고·사진을 붙여도 넘치지 않는다 (${lang.name} ${size.width.round()} ×$text)', (
        tester,
      ) async {
        final before = ImagePickerPlatform.instance;
        ImagePickerPlatform.instance = _OnePhoto();
        addTearDown(() => ImagePickerPlatform.instance = before);
        Future<void> tap(Finder f) async {
          await tester.ensureVisible(f);
          await settle(tester, 2);
          await tester.tap(f);
          await settle(tester, 3);
        }

        final c = await _open(
          tester,
          logs: [
            _log(
              _lazy,
              22,
              layered: const {
                _lazy: {BodyPart.chest: 3, BodyPart.clothes: 4},
                ownedPerfume: {BodyPart.neckL: 2, BodyPart.clothes: 5},
                _blanche: {BodyPart.wristR: 1, BodyPart.clothes: 3, BodyPart.mist: 2},
              },
            ),
          ],
          pro: paid,
          lang: lang,
          size: size,
          text: text,
        );
        await tap(_type('_RepeatCard'));
        expect(tester.takeException(), isNull);
        await tap(find.text(tr('사진 붙이기', 'Add photo', '写真を貼る')));
        await tester.runAsync(() async {
          await tester.tap(find.byType(ListTile).first);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester, 4);
        expect(find.byTooltip(tr('사진 지우기', 'Remove photo')), findsOneWidget);
        final memo = find.byWidgetPredicate(
          (w) => w is TextField && w.maxLength == SprayLog.memoMaxLength,
        );
        await tester.ensureVisible(memo);
        await tester.enterText(memo, '❤️' * SprayLog.memoMaxLength);
        await settle(tester, 2);
        await tap(find.text('#${trData('설레임')}'));
        await tap(find.text(tr('+ 직접 쓰기', '+ Write my own', '＋ 自分で書く')));
        expect(tester.takeException(), isNull);
        await tester.tap(_type('_SaveButton'));
        await settle(tester);
        final saved = c.read(logsProvider).first;
        expect(saved.total, 20);
        expect(saved.layeredPerfumeIds, hasLength(2));
        expect(saved.memo!.characters.length, SprayLog.memoMaxLength);
        expect(saved.photoBase64, isNotNull);
        await closeScreen(tester);
      });
    }
  }
}
