import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 12-22 점검 1번(D3): 기록 시트를 닫을 때 적던 내용이 묻지 않고 사라지던 문제.
const _memo = '첫 데이트 날 뿌린 향수';

final _memoField = find.byWidgetPredicate(
  (w) => w is TextField && plain(w.decoration?.hintText ?? '').contains('오늘 향은 어땠나요'),
);
final _tagField = find.byWidgetPredicate(
  (w) => w is TextField && plain(w.decoration?.hintText ?? '').contains('태그 직접'),
);
final _clothes = find.byWidgetPredicate(
  (w) => w.runtimeType.toString() == '_ExtraCounter' && (w as dynamic).part == BodyPart.clothes,
);
final _question = shown('적던 내용을 버릴까요?');

const _hinge = [
  ui.DisplayFeature(
    bounds: Rect.fromLTRB(390, 0, 410, 700),
    type: ui.DisplayFeatureType.hinge,
    state: ui.DisplayFeatureState.postureHalfOpened,
  ),
];

enum _Way { closeButton, back, outside, drag }

class _OnePhoto extends ImagePickerPlatform {
  _OnePhoto(this.bytes);

  final Uint8List bytes;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => XFile.fromData(bytes, mimeType: 'image/png', name: 'p.png');
}

Future<void> _leave(WidgetTester tester, _Way way) async {
  switch (way) {
    case _Way.closeButton:
      final b = find.byTooltip('닫기').first;
      await tester.ensureVisible(b);
      await settle(tester, 2);
      await tester.tap(b);
    case _Way.back:
      await tester.binding.handlePopRoute();
    case _Way.outside:
      await tester.tapAt(const Offset(195, 8));
    case _Way.drag:
      await tester.timedDragFrom(
        tester.getTopLeft(find.byType(RecordSheet)) + const Offset(195, 6),
        const Offset(0, 700),
        const Duration(milliseconds: 300),
      );
  }
  await settle(tester);
}

Future<void> _type(WidgetTester tester, Finder field, String text) async {
  await tester.ensureVisible(field);
  await settle(tester, 3);
  await tester.enterText(field, text);
  await settle(tester, 2);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await settle(tester, 3);
  await tester.tap(f);
  await settle(tester, 3);
}

String _memoText(WidgetTester tester) => tester.widget<TextField>(_memoField).controller!.text;

void main() {
  Future<ProviderContainer> open(WidgetTester tester) async {
    final c = await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
    await openRecordSheet(tester);
    return c;
  }

  for (final way in _Way.values) {
    testWidgets('적던 메모가 있으면 ${way.name}(으)로 닫아도 사라지지 않는다', (tester) async {
      final c = await open(tester);
      await _type(tester, _memoField, _memo);
      await _leave(tester, way);

      expect(find.byType(RecordSheet), findsOneWidget);
      expect(_memoText(tester), _memo);
      if (way == _Way.drag) {
        // 끌어내리기는 묻지 않고 제자리로 되튑니다.
        expect(_question, findsNothing);
        expect(tester.getTopLeft(find.byType(RecordSheet)).dy, lessThan(120));
      } else {
        expect(_question, findsOneWidget);
        await tester.tap(find.text('계속 쓰기'));
        await settle(tester);
        expect(_question, findsNothing);
        expect(find.byType(RecordSheet), findsOneWidget);
        expect(tester.getTopLeft(find.byType(RecordSheet)).dy, lessThan(120));
        expect(_memoText(tester), _memo);

        await _leave(tester, way);
        await tester.tap(find.text('버리기'));
        await settle(tester);
        expect(find.byType(RecordSheet), findsNothing);
      }
      expect(c.read(logsProvider), isEmpty);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });

    testWidgets('향수만 고른 시트는 ${way.name}(으)로 묻지 않고 닫힌다', (tester) async {
      await open(tester);
      await _leave(tester, way);
      expect(_question, findsNothing);
      expect(find.byType(RecordSheet), findsNothing);
      // 화면을 가리는 것이 남지 않아 다시 열 수 있습니다.
      await openRecordSheet(tester);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });
  }

  testWidgets('분사 횟수·태그·쓰는 중인 태그도 적던 내용으로 보고, 비우면 묻지 않는다', (tester) async {
    await open(tester);

    await _tap(tester, _clothes);
    await _leave(tester, _Way.back);
    expect(_question, findsOneWidget, reason: '분사 1회');
    await tester.tap(find.text('계속 쓰기'));
    await settle(tester);
    await _tap(tester, find.byTooltip('초기화'));

    await _tap(tester, find.text('#설레임').first);
    await _leave(tester, _Way.back);
    expect(_question, findsOneWidget, reason: '고른 태그');
    await tester.tap(find.text('계속 쓰기'));
    await settle(tester);
    await _tap(tester, find.text('#설레임').last);

    await _tap(tester, find.text('+ 직접 쓰기'));
    await _type(tester, _tagField, '성수동');
    await _leave(tester, _Way.back);
    expect(_question, findsOneWidget, reason: '아직 추가하지 않은 태그');
    await tester.tap(find.text('계속 쓰기'));
    await settle(tester);
    await _type(tester, _tagField, '  ');

    await _leave(tester, _Way.back);
    expect(_question, findsNothing);
    expect(find.byType(RecordSheet), findsNothing);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('붙인 사진과 저장 전 레이어링 향수도 적던 내용이다', (tester) async {
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
    final before = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = _OnePhoto(png);
    addTearDown(() => ImagePickerPlatform.instance = before);
    await bootScreen(
      tester,
      recordOpener(),
      collection: {ownedPerfume, 'byredo_blanche'},
      pro: paid,
    );
    await openRecordSheet(tester);

    await _tap(tester, find.text('사진 붙이기'));
    await tester.runAsync(() async {
      await tester.tap(find.text('앨범에서 선택'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await settle(tester, 3);
    expect(find.byTooltip('사진 지우기'), findsOneWidget);
    expect(find.text('사진 붙이기'), findsNothing);
    await _leave(tester, _Way.back);
    expect(_question, findsOneWidget, reason: '사진');
    await tester.tap(find.text('계속 쓰기'));
    await settle(tester);
    await _tap(tester, find.byTooltip('사진 지우기'));
    expect(find.text('사진 붙이기'), findsOneWidget);

    await _tap(tester, find.text('레이어링'));
    await tester.tap(find.byType(ListTile).first);
    await settle(tester);
    await _leave(tester, _Way.back);
    expect(_question, findsOneWidget, reason: '레이어링 향수');
    await tester.tap(find.text('버리기'));
    await settle(tester);
    expect(find.byType(RecordSheet), findsNothing);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('저장하면 묻지 않고 닫히고 기록이 남는다', (tester) async {
    final c = await open(tester);
    await _tap(tester, _clothes);
    await _type(tester, _memoField, _memo);
    await tester.tap(shown('저장 · 1회').last);
    await settle(tester);
    expect(_question, findsNothing);
    expect(find.byType(RecordSheet), findsNothing);
    expect(c.read(logsProvider).single.memo, _memo);
    await closeScreen(tester);
  });

  testWidgets('화면 읽기로 손잡이를 눌러도 묻고, 계속 쓰면 시트가 제자리로 돌아온다', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    await _type(tester, _memoField, _memo);
    await tester.ensureVisible(find.byTooltip('닫기').first);
    await settle(tester, 3);
    performSemantics(tester, semanticsNamed(tester, 'Drag handle').single, SemanticsAction.tap);
    await settle(tester);
    expect(_question, findsOneWidget);
    await tester.tap(find.text('계속 쓰기'));
    await settle(tester);
    expect(tester.getTopLeft(find.byType(RecordSheet)).dy, lessThan(120));
    expect(_memoText(tester), _memo);
    handle.dispose();
    await closeScreen(tester);
  });

  testWidgets('적던 내용이 있어도 스크롤한 채 손가락을 내리면 시트가 아니라 내용이 움직인다', (tester) async {
    await open(tester);
    await tester.ensureVisible(_clothes);
    await settle(tester, 3);
    final top = tester.getTopLeft(find.byType(RecordSheet)).dy;
    final before = tester.getTopLeft(_clothes).dy;
    // 첫 분사로 '적던 내용 있음'이 된 바로 뒤에 끕니다.
    await tester.tap(_clothes);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final gesture = await tester.startGesture(const Offset(195, 420));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(0, 14));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.getTopLeft(find.byType(RecordSheet)).dy, closeTo(top, 1));
    expect(tester.getTopLeft(_clothes).dy, greaterThan(before + 60));
    await gesture.up();
    await settle(tester);
    expect(find.byType(RecordSheet), findsOneWidget);
    await closeScreen(tester);
  });

  for (final (name, size, features) in [
    ('폰', const Size(390, 844), const <ui.DisplayFeature>[]),
    ('반으로 접은 폴더블', const Size(800, 700), _hinge),
  ]) {
    testWidgets('여닫는 위치·배경색이 패키지의 show와 같다($name)', (tester) async {
      Future<List<String>> record(VoidCallback Function(BuildContext) opener) async {
        await bootScreen(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: Align(
                alignment: const Alignment(-0.7, -0.9),
                child: TextButton(onPressed: opener(context), child: const Text('open')),
              ),
            ),
          ),
          collection: {ownedPerfume},
          size: size,
          displayFeatures: features,
        );
        final seen = <String>[];
        void look() {
          final sheet = find.byType(RecordSheet);
          if (sheet.evaluate().isEmpty) {
            seen.add('없음');
            return;
          }
          final barrier = tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).last;
          final r = tester.getRect(sheet);
          String f(double v) => v.toStringAsFixed(1);
          seen.add('${f(r.left)},${f(r.top)},${f(r.width)},${f(r.height)} ${barrier.color}');
        }

        await tester.tap(find.text('open'));
        for (var i = 0; i < 14; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          look();
        }
        await settle(tester);
        look();
        await tester.tapAt(const Offset(100, 8));
        for (var i = 0; i < 14; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          look();
        }
        expect(seen.last, '없음');
        await closeScreen(tester);
        return seen;
      }

      final initial = perfumeById(ownedPerfume);
      final package = await record(
        (context) =>
            () => GlassModalSheet.show<void>(
              context: context,
              initialState: GlassSheetState.full,
              detents: const {GlassSheetDetent.large},
              quality: GlassQuality.standard,
              builder: (_) => RepaintBoundary(child: RecordSheet(initial: initial)),
            ),
      );
      final ours = await record(
        (context) =>
            () => showRecordSheet(context, initial: initial),
      );
      expect(ours, package);
    });
  }

  testWidgets('반으로 접은 폴더블에서는 접힌 선의 한쪽에만 열린다', (tester) async {
    await bootScreen(
      tester,
      recordOpener(),
      collection: {ownedPerfume},
      size: const Size(800, 700),
      displayFeatures: _hinge,
    );
    await openRecordSheet(tester);
    final sheet = tester.getRect(find.byType(RecordSheet));
    expect(sheet.left, greaterThanOrEqualTo(-1));
    expect(sheet.right, lessThanOrEqualTo(391));
    // 시트 안쪽도 화면 전체가 아니라 한쪽의 폭으로 자리를 잡아야 합니다.
    final inside = MediaQuery.of(tester.element(find.byType(RecordSheet)));
    expect(inside.size.width, 390);
    expect(inside.displayFeatures, isEmpty);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });
}
