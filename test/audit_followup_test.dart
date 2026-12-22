import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 12-22 점검의 마무리: 낮은 화면의 조합 메뉴, 화면 읽기로 누르기, 영어 소유격.
void main() {
  group('조합', () {
    Future<void> bootCombo(WidgetTester tester, Size size) async {
      final c = await bootScreen(
        tester,
        recordOpener(perfume: null),
        collection: {ownedPerfume, 'byredo_blanche'},
        pro: paid,
        size: size,
      );
      c
          .read(layeringCombosProvider.notifier)
          .save(perfumeIds: const [ownedPerfume, 'byredo_blanche'], name: '데이트');
      await openRecordSheet(tester);
      await Scrollable.ensureVisible(tester.element(shown('데이트')), alignment: 0.5);
      await settle(tester, 3);
    }

    testWidgets('가로로 눕힌 폰에서도 길게 누른 메뉴의 "조합 삭제"가 화면 안에 있다', (tester) async {
      await bootCombo(tester, const Size(740, 360));
      await tester.longPress(shown('데이트'));
      await settle(tester, 5);
      final delete = find.text('조합 삭제');
      await tester.ensureVisible(delete);
      await settle(tester, 2);
      expect(tester.getRect(delete).bottom, lessThanOrEqualTo(360));
      await tester.tap(delete);
      await settle(tester, 3);
      expect(shown('‘데이트’ 조합을 지웠어요'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });

    testWidgets('화면 읽기로 조합을 불러오고, 길게 눌러 메뉴를 열 수 있다', (tester) async {
      final handle = tester.ensureSemantics();
      await bootCombo(tester, const Size(390, 844));
      SemanticsNode chip() => semanticsNamed(tester, '내 조합 데이트 불러오기').single;
      expect(chip().getSemanticsData().hasAction(SemanticsAction.longPress), isTrue);
      performSemantics(tester, chip(), SemanticsAction.longPress);
      await settle(tester, 5);
      expect(find.text('이름 바꾸기'), findsOneWidget);
      await tester.tapAt(const Offset(195, 20));
      await settle(tester, 5);

      performSemantics(tester, chip(), SemanticsAction.tap);
      await settle(tester, 4);
      expect(shown('‘데이트’ 조합을 불러왔어요'), findsOneWidget);
      // 레이어링 향수 칩도 화면 읽기로 고를 수 있습니다.
      final layer = semanticsNamed(tester, RegExp(r'^2번 ')).single;
      expect(layer.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
      await closeScreen(tester);
    });
  });

  testWidgets('기록 탭의 날짜는 화면 읽기로 고를 수 있고, 기록 없는 날은 눌리지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    final c = await bootScreen(
      tester,
      const Scaffold(body: HistoryScreen()),
      collection: {ownedPerfume},
      pro: paid,
    );
    for (final day in [14, 16]) {
      c
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'd$day',
              perfumeId: ownedPerfume,
              sprayedAt: DateTime(2026, 12, day, 9),
              occasion: Occasion.values.first,
              points: const {BodyPart.chest: 2},
            ),
          );
    }
    await settle(tester, 6);
    SemanticsNode dot(int day) =>
        semanticsNamed(tester, RegExp('^12월 $day일 .요일, ')).firstWhere((n) => n.rect.width < 80);
    expect(dot(15).getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    performSemantics(tester, dot(14), SemanticsAction.tap);
    await settle(tester, 5);
    expect(dot(14).getSemanticsData().flagsCollection.isSelected.toBoolOrNull(), isTrue);
    expect(dot(16).getSemanticsData().flagsCollection.isSelected.toBoolOrNull(), isFalse);
    handle.dispose();
    await closeScreen(tester);
  });

  test("영어에서 기본 별명은 Me's가 아니라 My", () {
    addTearDown(() => L.current = AppLang.ko);
    L.current = AppLang.en;
    expect(enOwner(const Avatar().nickname), 'My');
    expect(enOwner('Juno'), "Juno's");
  });
}
