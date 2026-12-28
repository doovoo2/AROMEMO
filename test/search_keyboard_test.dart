import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'support/foldable.dart';
import 'support/record_harness.dart' show closeScreen, settle;
import 'support/screen_boot.dart' show loadKoreanFont;

/// 향수 탭에서 검색하려고 키보드를 열면 아래 탭 막대가 키보드 위로 따라 올라와 결과를 가리던 문제
/// (12-28 Mac 점검).
void main() {
  setUpAll(loadKoreanFont);

  const small = FoldScreen(Size(375, 667), EdgeInsets.only(top: 20));
  const tall = FoldScreen(Size(411, 891), EdgeInsets.only(top: 40, bottom: 24));

  for (final (name, screen, keyboard) in [('작은 폰', small, 260.0), ('큰 폰', tall, 320.0)]) {
    testWidgets('$name: 검색 키보드가 열려도 탭 막대는 제자리고, 마지막 결과까지 보인다', (tester) async {
      await bootApp(tester, screen);
      await tester.tap(find.byIcon(Icons.local_florist_outlined).last);
      await settle(tester);
      final bar = find.byType(GlassTabBar);
      final closed = tester.getRect(bar);

      final field = find.descendant(
        of: find.byType(CatalogScreen),
        matching: find.byType(TextField),
      );
      await tester.showKeyboard(field);
      tester.view
        ..viewInsets = FakeViewPadding(bottom: keyboard)
        ..padding = FakeViewPadding(top: screen.padding.top);
      await settle(tester, 4);
      final top = screen.size.height - keyboard;
      expect(tester.getRect(bar).top, greaterThanOrEqualTo(top), reason: '키보드 위로 올라오지 않는다');

      // 목록은 키보드 위까지만 차지해서, 끝까지 내리면 마지막 카드가 다 보입니다.
      await tester.enterText(field, 'tf');
      await settle(tester, 4);
      final list = find.descendant(
        of: find.byType(CatalogScreen),
        matching: find.byType(CustomScrollView),
      );
      expect(tester.getRect(list).bottom, moreOrLessEquals(top, epsilon: 1));
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)).first,
          )
          .position;
      position.jumpTo(position.maxScrollExtent);
      await settle(tester, 4);
      position.jumpTo(position.maxScrollExtent);
      await settle(tester, 2);
      final cards = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PerfumeCard');
      expect(tester.getRect(cards.last).bottom, lessThanOrEqualTo(top));

      tester.view
        ..viewInsets = FakeViewPadding.zero
        ..padding = FakeViewPadding(top: screen.padding.top, bottom: screen.padding.bottom);
      await settle(tester, 4);
      expect(tester.getRect(bar), closed);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
  }

  testWidgets('iPhone Duo 바깥 화면: 오른쪽 탭 바와 뿌리기도 키보드를 따라 올라가지 않는다', (tester) async {
    await bootApp(tester, duoOuter);
    await tester.tap(find.byIcon(Icons.local_florist_outlined).last);
    await settle(tester);
    final spray = find.byKey(const Key('strip_spray_button'));
    final before = tester.getRect(spray);
    await tester.showKeyboard(
      find.descendant(of: find.byType(CatalogScreen), matching: find.byType(TextField)),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 264);
    await settle(tester, 4);
    expect(tester.getRect(spray), before);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
