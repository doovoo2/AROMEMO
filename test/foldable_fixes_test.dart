import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/settings/usage_consent_sheet.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'support/foldable.dart';
import 'support/record_harness.dart' show closeScreen, settle;
import 'support/screen_boot.dart' show loadKoreanFont;

void main() {
  setUpAll(loadKoreanFont);

  testWidgets('검색할 때 실제·화면 키보드 모두 시스템 막대 위에 탭이 고정된다', (tester) async {
    const screen = FoldScreen(Size(1024, 768), EdgeInsets.only(bottom: 56));
    await bootApp(tester, screen);
    await tester.tap(find.byIcon(Icons.local_florist_outlined).last);
    await settle(tester);
    final bar = find.byType(GlassTabBar);
    final closed = tester.getRect(bar);
    expect(closed.bottom, lessThanOrEqualTo(screen.content.bottom));
    await tester.showKeyboard(
      find.descendant(of: find.byType(CatalogScreen), matching: find.byType(TextField)),
    );
    for (final inset in [56.0, 28.0, 300.0, 0.0]) {
      tester.view
        ..viewInsets = FakeViewPadding(bottom: inset)
        ..padding = FakeViewPadding(bottom: (56 - inset).clamp(0, 56));
      await settle(tester, 4);
      expect(tester.getRect(bar), closed, reason: 'inset $inset');
    }
    await closeScreen(tester);
  });

  testWidgets('옆에 시스템 영역이 있어도 기록 메뉴는 선택할 때까지 열린다', (tester) async {
    await bootApp(tester, duoInnerWide);
    await tester.tap(find.byIcon(Icons.calendar_month_outlined).last);
    await settle(tester);
    await tester.tap(find.byTooltip('더 보기').hitTestable().first);
    await settle(tester);
    expect(find.text('이 기록 고치기'), findsOneWidget);
    await closeScreen(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('펼친 기록 메뉴는 접으면 닫히고 다시 열어 고치거나 삭제를 취소할 수 있다', (tester) async {
    await bootApp(tester, fold8Inner);
    await tester.tap(find.byIcon(Icons.calendar_month_outlined).last);
    await settle(tester);
    Future<void> open() async {
      await tester.tap(find.byTooltip('더 보기').hitTestable().first);
      await settle(tester, 3);
      expect(find.text('이 기록 고치기'), findsOneWidget);
    }

    await open();
    useFoldScreen(tester, fold8Cover);
    await settle(tester);
    expect(find.text('이 기록 고치기'), findsNothing);
    await open();
    await tester.tap(find.text('이 기록 지우기'));
    await settle(tester);
    expect(find.text('이 기록을 지울까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await settle(tester);
    await open();
    await tester.tap(find.text('이 기록 고치기'));
    await settle(tester);
    expect(find.text('기록 고치기'), findsOneWidget);
    await closeScreen(tester);
  });

  for (final lang in AppLang.values) {
    testWidgets('접은 화면의 동의 창에서 아래 링크까지 보인다 $lang', (tester) async {
      const screen = FoldScreen(Size(401, 713), EdgeInsets.only(top: 40, bottom: 56));
      await bootApp(tester, screen, lang: lang, seeded: false);
      showUsageConsentSheet(tester.element(find.byType(GlassTabBar)));
      await settle(tester);
      final sheet = find.byType(UsageConsentSheet);
      final scroll = find.descendant(of: sheet, matching: find.byType(Scrollable)).first;
      final position = tester.state<ScrollableState>(scroll).position;
      expect(position.maxScrollExtent, 0);
      for (final key in ['consent_choose_separately', 'consent_privacy_link']) {
        final link = find.byKey(Key(key));
        expect(tester.getBottomRight(link).dy, lessThanOrEqualTo(screen.content.bottom));
        expect(link.hitTestable(), findsOneWidget);
      }
      final decline = tester.getRect(find.byKey(const Key('consent_decline_button')));
      final accept = tester.getRect(find.byKey(const Key('consent_accept_button')));
      expect(accept.size, decline.size);
      expect(decline.height, greaterThanOrEqualTo(48));
      expect(decline.right, lessThan(accept.left));
      useFoldScreen(tester, flip8Cover);
      await settle(tester);
      expect(position.maxScrollExtent, greaterThan(0));
      final scrollbar = find.descendant(of: sheet, matching: find.byType(Scrollbar));
      expect(tester.widget<Scrollbar>(scrollbar).thumbVisibility, isTrue);
      position.jumpTo(position.maxScrollExtent);
      await settle(tester, 3);
      expect(find.byKey(const Key('consent_privacy_link')).hitTestable(), findsOneWidget);
      await closeScreen(tester);
    });
  }
}
