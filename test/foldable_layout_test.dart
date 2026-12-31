import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/features/catalog/custom_perfume_screen.dart';
import 'package:fragrance_diary/features/history/diary_book.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/history/month_calendar_sheet.dart';
import 'package:fragrance_diary/features/history/week_strip.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/features/stickers/sticker_earned_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:fragrance_diary/widgets/sticker_view.dart';
import 'package:fragrance_diary/widgets/surface_card.dart';
import 'package:material_ui/material_ui.dart';

import 'support/foldable.dart';
import 'support/screen_boot.dart' show closeScreen, loadKoreanFont, settle;

/// 펼친 넓은 화면과 플립 바깥 화면에서 내용이 너무 퍼지거나 가려지지 않는지(12-27 점검).
void main() {
  setUpAll(loadKoreanFont);

  Future<void> openTab(WidgetTester tester, int tab) async {
    await tester.tap(
      find
          .byIcon(
            const [
              Icons.wb_sunny_outlined,
              Icons.local_florist_outlined,
              Icons.calendar_month_outlined,
            ][tab],
          )
          .last,
    );
    await settle(tester);
  }

  double shownHeight(WidgetTester tester, Finder finder) =>
      visibleRect(tester.renderObject<RenderBox>(finder.first)).height;

  for (final (name, screen, platform) in [
    ('펼친 iPhone Duo', duoInnerWide, TargetPlatform.iOS),
    ('펼친 폴드', fold8Inner, TargetPlatform.android),
  ]) {
    for (final lang in AppLang.values) {
      testWidgets(
        '$name ${lang.name}: 기록 탭은 왼쪽 달력, 오른쪽 일기로 나뉜다',
        variant: TargetPlatformVariant.only(platform),
        (tester) async {
          await bootApp(tester, screen, lang: lang);
          await openTab(tester, 2);
          final calendar = tester.getRect(find.byType(MonthCalendar));
          final card = tester.getRect(find.byType(DiaryEntryCard).first);
          expect(find.byType(WeekStrip), findsNothing);
          expect(calendar.right, lessThan(card.left));
          expect(shownHeight(tester, find.byType(DiaryEntryCard)), greaterThan(380));

          // 달력에서 다른 날을 누르면 그날의 장이 펼쳐지고, 달력은 그대로 있습니다.
          final now = DateTime.now();
          final before = tester.widget<DiaryEntryCard>(find.byType(DiaryEntryCard).first).log;
          final page = find.descendant(
            of: find.byType(HistoryScreen),
            matching: find.textContaining(' / '),
          );
          final first = tester.widget<Text>(page.first).data;
          await tester.tap(
            find
                .descendant(
                  of: find.byType(HistoryScreen),
                  matching: find.byIcon(Icons.chevron_left_rounded),
                )
                .last,
          );
          await settle(tester);
          expect(tester.widget<Text>(page.first).data, isNot(first));
          expect(find.byType(MonthCalendar), findsOneWidget);
          expect(before.sprayedAt.isAfter(DateTime(now.year - 1)), isTrue);
          expect(tester.takeException(), isNull);
          await closeScreen(tester);
        },
      );
    }
  }

  testWidgets('접으면 한 줄 달력으로, 펴면 다시 두 칸으로 바뀌고 보던 장은 그대로다', (tester) async {
    await bootApp(tester, fold8Inner);
    await openTab(tester, 2);
    final page = find.descendant(
      of: find.byType(HistoryScreen),
      matching: find.textContaining(' / '),
    );
    await tester.tap(find.text(tr('지난 기록', 'Previous', '前の記録')).last);
    await settle(tester);
    final open = tester.widget<Text>(page.first).data;
    useFoldScreen(tester, fold8Cover);
    await settle(tester);
    expect(find.byType(WeekStrip), findsOneWidget);
    expect(tester.widget<Text>(page.first).data, open);
    useFoldScreen(tester, fold8Inner);
    await settle(tester);
    expect(find.byType(MonthCalendar), findsOneWidget);
    expect(tester.widget<Text>(page.first).data, open);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('펼친 iPhone Duo: 탭 바가 옆으로 간 만큼 일기장이 아래까지 내려온다', (tester) async {
    await bootApp(tester, duoOuter);
    await openTab(tester, 2);
    final next = tester.getRect(find.text('다음 기록').last);
    expect(next.bottom, greaterThan(duoOuter.content.bottom - 50));
    await closeScreen(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('작은 폰(iPhone SE): 백업 권유 카드가 떠 있어도 일기장이 예전 높이라 한 줄까지 덜 밀린다', (tester) async {
    const phoneSE = FoldScreen(Size(375, 667), EdgeInsets.only(top: 20));
    await bootApp(tester, phoneSE, overrides: [backupReminderProvider.overrideWithValue(true)]);
    await openTab(tester, 2);
    expect(find.text('백업 파일 만들기'), findsOneWidget);
    expect(tester.getSize(find.byType(DiaryBook)).height, closeTo(358, 4));
    await closeScreen(tester);
  });

  testWidgets('플립 바깥 화면: 기록 탭 전체가 스크롤되어 일기 한 장을 다 볼 수 있다', (tester) async {
    await bootApp(tester, flip8Cover);
    await openTab(tester, 2);
    final card = find.byType(DiaryEntryCard);
    await tester.dragFrom(const Offset(223, 90), const Offset(0, -400));
    await settle(tester);
    expect(shownHeight(tester, card), greaterThan(230));
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  for (final (name, screen, keyboard) in [
    ('플립 바깥 화면', flip8Cover, 230.0),
    ('플립 바깥 화면(크게 보기)', FoldScreen(Size(340, 353), EdgeInsets.only(top: 24)), 170.0),
  ]) {
    testWidgets('$name: 향수를 직접 적을 때 키보드 위로 입력칸이 다 보인다', (tester) async {
      await bootApp(tester, screen);
      Navigator.of(tester.element(find.byType(AppShell))).push(CustomPerfumeScreen.route());
      await settle(tester);
      final field = find.byType(TextField).first;
      await tester.ensureVisible(field);
      await tester.tap(field);
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      addTearDown(tester.view.resetViewInsets);
      await settle(tester);
      final rect = tester.getRect(field);
      final shown = visibleRect(tester.renderObject<RenderBox>(field));
      expect(shown.height, moreOrLessEquals(rect.height, epsilon: 1));
      expect(rect.bottom, lessThanOrEqualTo(screen.size.height - keyboard));
      // 아래 단추가 그 칸을 덮지 않습니다.
      final button = tester.getRect(find.byType(FilledButton).last);
      expect(button.overlaps(rect), isFalse);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });
  }

  testWidgets('펼친 넓은 화면: 오늘·설정·PRO 안내가 가운데에 모이고 옆으로 길게 늘어나지 않는다', (tester) async {
    await bootApp(tester, fold8Inner);
    final middle = fold8Inner.size.width / 2;
    final hero = tester.getRect(
      find.descendant(of: find.byType(HomeScreen), matching: find.byType(SurfaceCard)).first,
    );
    expect(hero.width, lessThanOrEqualTo(760));
    expect(hero.center.dx, moreOrLessEquals(middle, epsilon: 1));

    for (final open in <void Function(BuildContext)>[showSettingsSheet, showPaywallSheet]) {
      open(tester.element(find.byType(AppShell)));
      await settle(tester);
      final wide = find.byWidgetPredicate(
        (w) => const {'_SettingsBody', '_PaywallSheet'}.contains(w.runtimeType.toString()),
      );
      final rows = find.descendant(of: wide, matching: find.byType(RichText));
      for (final e in rows.evaluate()) {
        final box = e.renderObject! as RenderBox;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        expect(rect.left, greaterThanOrEqualTo(middle - 330), reason: '$rect');
        expect(rect.right, lessThanOrEqualTo(middle + 330), reason: '$rect');
      }
      Navigator.of(tester.element(wide)).pop();
      await settle(tester);
    }
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('PRO 창은 상태 표시줄 높이를 창 안에서 또 비우지 않고, 창 자체는 상태 표시줄 아래에서 시작한다', (tester) async {
    const phone = FoldScreen(Size(411, 892), EdgeInsets.only(top: 40, bottom: 24));
    await bootApp(tester, phone);
    for (final screen in [phone, duoInnerTall, fold8Inner, flip8Cover]) {
      useFoldScreen(tester, screen);
      await settle(tester);
      showPaywallSheet(tester.element(find.byType(AppShell)));
      await settle(tester);
      final sheet = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PaywallSheet');
      final top = tester.getRect(sheet).top;
      final close = find.descendant(of: sheet, matching: find.byIcon(Icons.close_rounded));
      expect(top, greaterThan(screen.padding.top - 1), reason: '${screen.size}');
      expect(tester.getRect(close).top - top, inInclusiveRange(12, 40), reason: '${screen.size}');

      // 내려 읽을 때도 글이 시트 손잡이(위 5~10) 밑으로 지나가지 않습니다(12-31 Mac 점검).
      final scroll = find.descendant(of: sheet, matching: find.byType(SingleChildScrollView)).first;
      final handle = tester.getRect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == '_GlassDragIndicator'),
      );
      expect(
        tester.getRect(scroll).top,
        greaterThanOrEqualTo(handle.bottom),
        reason: '${screen.size}',
      );
      Navigator.of(tester.element(sheet)).pop();
      await settle(tester);
    }
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  for (final lang in AppLang.values) {
    testWidgets('플립 바깥 화면 ${lang.name}: 새 타이틀 창의 스티커와 단추가 한 화면에 보인다', (tester) async {
      await bootApp(tester, flip8Cover, lang: lang);
      unawaited(
        showStickerEarnedSheet(
          tester.element(find.byType(AppShell)),
          StickerNews.of(const {}, {
            for (final s in StickerGroup.diary.stickers.take(StickerTitle.diaryRookie.need))
              s: 20261227,
          })!,
        ),
      );
      await settle(tester);
      expect(tester.getRect(find.byType(StickerView).last).top, greaterThanOrEqualTo(0));
      expect(
        tester.getRect(find.byKey(const Key('sticker_title_later'))).bottom,
        lessThanOrEqualTo(493),
      );
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });
  }

  testWidgets('반으로 접은 플립: 위쪽 절반의 기록 창은 아래쪽 키보드에 자리를 빼앗기지 않는다', (tester) async {
    await bootApp(tester, flip8Main);
    useFoldScreen(tester, flip8Main, fold: const Rect.fromLTRB(0, 480, 411, 480));
    await settle(tester);
    showRecordSheet(tester.element(find.byType(AppShell)));
    await settle(tester);
    double saveBottom() => tester.getRect(find.byType(FilledButton).last).bottom;
    final before = saveBottom();
    tester.view.viewInsets = const FakeViewPadding(bottom: 330);
    addTearDown(tester.view.resetViewInsets);
    await settle(tester);
    expect(saveBottom(), moreOrLessEquals(before, epsilon: 30));
    expect(saveBottom(), lessThanOrEqualTo(480));
    await closeScreen(tester);
  });
}
