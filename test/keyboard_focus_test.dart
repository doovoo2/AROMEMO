import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/foldable.dart';
import 'support/record_harness.dart' show closeScreen, settle;

void main() {
  final ring = find.byKey(const Key('keyboard_focus_ring'));
  final first = find.byKey(const Key('first'));
  final second = find.byKey(const Key('second'));

  Future<NavigatorState> open(WidgetTester tester, VoidCallback tap) async {
    await bootApp(tester, fold8Inner, seeded: false);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 100),
                TextButton(key: const Key('first'), onPressed: tap, child: const Text('first')),
                TextButton(key: const Key('second'), onPressed: tap, child: const Text('second')),
                const TextField(),
                const SizedBox(height: 900),
              ],
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    return nav;
  }

  Future<void> tab(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await settle(tester, 3);
  }

  testWidgets('실제 홈에서 Tab을 누르면 강조색 2dp 테두리가 포커스 위치에 있다', (tester) async {
    await bootApp(tester, fold8Cover, seeded: false);
    await tab(tester);
    expect(ring, findsOneWidget);
    final decoration = tester.widget<DecoratedBox>(ring).decoration as BoxDecoration;
    final side = (decoration.border! as Border).top;
    expect(side.width, 2);
    expect(side.color, Theme.of(tester.element(ring)).colorScheme.primary);
    expect(tester.getCenter(ring), FocusManager.instance.primaryFocus!.rect.center);
    await closeScreen(tester);
  });

  // 제목 줄·탭 막대는 내용 위에 떠 있어, 스크롤 끝에 겨우 걸친 단추는 그 뒤에 숨습니다.
  for (final (name, screen) in [
    ('802×802', const FoldScreen(Size(802, 802), EdgeInsets.only(top: 40, bottom: 24))),
    ('접은 화면', fold8Cover),
    ('좁고 짧은 화면', const FoldScreen(Size(259, 520), EdgeInsets.only(top: 30, bottom: 24))),
  ]) {
    for (final back in [false, true]) {
      testWidgets('홈에서 ${back ? 'Shift+' : ''}Tab으로 옮긴 단추가 막대 뒤에 숨지 않는다 ($name)', (tester) async {
        await bootApp(tester, screen);
        if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        final hidden = <String>[];
        var inPage = 0;
        for (var i = 0; i < 45; i++) {
          await tab(tester);
          final target = FocusManager.instance.primaryFocus!.context!;
          final box = target.findRenderObject()! as RenderBox;
          final scrollable = Scrollable.maybeOf(target, axis: Axis.vertical);
          if (scrollable == null) continue;
          inPage++;
          final rect = box.localToGlobal(Offset.zero) & box.size;
          final view = Offset.zero & screen.size;
          for (final y in [rect.top + 4, rect.center.dy, rect.bottom - 4]) {
            final at = Offset(rect.intersect(view).center.dx, y);
            if (rect.height > screen.size.height * .4) continue;
            if (!tester.hitTestOnBinding(at).path.any((e) => e.target == box)) {
              hidden.add('$i ${rect.top.round()}~${rect.bottom.round()} y=${y.round()}');
            }
          }
        }
        if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        expect(inPage, greaterThan(8));
        expect(hidden, isEmpty);
        await closeScreen(tester);
      });
    }
  }

  testWidgets('손가락으로만 누르면 표시가 없고 단추와 입력칸은 그대로 동작한다', (tester) async {
    var taps = 0;
    await open(tester, () => taps++);
    expect(ring, findsNothing);
    final rect = tester.getRect(first);
    await tester.tap(first);
    await settle(tester, 2);
    expect(ring, findsNothing);
    expect(taps, 1);
    expect(tester.getRect(first), rect);
    await tester.tap(find.byType(TextField));
    await settle(tester, 2);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(ring, findsNothing);
    await closeScreen(tester);
  });

  testWidgets('Tab 표시가 단추·스크롤·접기를 따라가고 손가락으로 누르면 사라진다', (tester) async {
    var taps = 0;
    await open(tester, () => taps++);
    await tab(tester);
    expect(ring, findsOneWidget);
    expect(tester.getCenter(ring), tester.getCenter(first));
    await tab(tester);
    expect(tester.getCenter(ring), tester.getCenter(second));
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(60);
    await settle(tester, 3);
    expect(tester.getCenter(ring), tester.getCenter(second));
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(300);
    await settle(tester, 3);
    expect(ring, findsNothing);
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(60);
    useFoldScreen(tester, fold8Cover);
    await settle(tester, 3);
    expect(tester.getCenter(ring), tester.getCenter(second));
    await tester.tap(second);
    await settle(tester, 3);
    expect(taps, 1);
    expect(ring, findsNothing);
    await closeScreen(tester);
  });

  testWidgets('입력칸과 새 화면에는 이전 단추의 표시가 남지 않는다', (tester) async {
    final nav = await open(tester, () {});
    await tab(tester);
    expect(ring, findsOneWidget);
    await tab(tester);
    await tab(tester);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(ring, findsNothing);
    await tab(tester);
    expect(ring, findsOneWidget);
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await settle(tester);
    expect(ring, findsNothing);
    await closeScreen(tester);
  });
}
