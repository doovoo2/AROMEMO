import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 12-22 점검 P5: 키보드가 움직이는 동안 기록 시트 전체를 매 프레임 다시 만들던 문제.
void main() {
  testWidgets('키보드가 오르내리는 동안 시트 내용은 다시 만들지 않고, 자리만 매 프레임 따라간다', (tester) async {
    await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: paid);
    await openRecordSheet(tester);
    final sheet = find.byType(RecordSheet);
    final memo = find.descendant(of: sheet, matching: find.byType(TextField)).last;
    final save = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SaveButton');
    await tester.ensureVisible(memo);
    await settle(tester, 3);
    await tester.showKeyboard(memo);
    await settle(tester, 3);

    BodyMap map() => tester.widget<BodyMap>(find.byType(BodyMap, skipOffstage: false).last);
    var last = map();
    var rebuilt = 0;
    final times = <int>[];
    final saveTops = <double>[tester.getRect(save).top];
    Future<void> slide(double from, double to) async {
      for (var i = 1; i <= 15; i++) {
        final watch = Stopwatch()..start();
        tester.view.viewInsets = FakeViewPadding(bottom: from + (to - from) * i / 15);
        await tester.pump(const Duration(milliseconds: 16));
        times.add(watch.elapsedMicroseconds);
        if (!identical(map(), last)) rebuilt++;
        last = map();
        saveTops.add(tester.getRect(save).top);
      }
    }

    await slide(0, 300);
    expect(tester.getRect(save).bottom, lessThanOrEqualTo(844 - 300));
    expect(tester.getRect(memo).bottom, lessThan(tester.getRect(save).top));
    for (var i = 1; i < 16; i++) {
      expect(saveTops[i], lessThan(saveTops[i - 1]), reason: '저장 버튼이 매 프레임 따라 올라감($i)');
    }
    await slide(300, 0);
    times.sort();
    debugPrint(
      '키보드 프레임 중앙값(디버그) ${(times[times.length ~/ 2] / 1000).toStringAsFixed(1)}ms, '
      '30프레임 중 다시 만든 횟수 $rebuilt',
    );
    // 닫힐 때 포커스가 풀리며 한두 번은 다시 만듭니다.
    expect(rebuilt, lessThanOrEqualTo(3));
    await closeScreen(tester);
  });

  testWidgets('키보드가 올라온 채 바뀐 내용(횟수·메모)은 바로 보인다', (tester) async {
    await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: paid);
    await openRecordSheet(tester);
    final memo = find
        .descendant(of: find.byType(RecordSheet), matching: find.byType(TextField))
        .last;
    await tester.ensureVisible(memo);
    await settle(tester, 3);
    await tester.showKeyboard(memo);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await settle(tester, 3);
    expect(shown('부위를 탭해 횟수를 더하세요'), findsOneWidget);
    (tester.widget(find.byType(BodyMap, skipOffstage: false).last) as BodyMap).onTapPart(
      BodyPart.neckL,
    );
    // 같은 프레임에 키보드도 움직이게 합니다.
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(shown('저장 · 총 1회'), findsOneWidget);
    await tester.enterText(memo, '좋은 날');
    await tester.pump();
    expect(shown('4/${SprayLog.memoMaxLength}'), findsOneWidget);
    await closeScreen(tester);
  });
}
