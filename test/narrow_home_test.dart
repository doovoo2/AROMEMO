import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/stickers/sticker_book_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/sticker_view.dart';
import 'package:material_ui/material_ui.dart';

import 'support/foldable.dart';
import 'support/record_harness.dart' show closeScreen, settle;
import 'support/screen_boot.dart' show loadKoreanFont;

Finder _type(String name) => find.byWidgetPredicate((w) => w.runtimeType.toString() == name);
Finder get _hero => _type('_AvatarHeroCard');
Finder _textIn(Finder parent) => find.descendant(of: parent, matching: find.byType(RichText));
FoldScreen _screen(double width) => FoldScreen(Size(width, 800), EdgeInsets.zero);

void main() {
  setUpAll(loadKoreanFont);
  testWidgets('360dp 이상 기존 카드의 배치', (tester) async {
    await bootApp(tester, _screen(360), seeded: false);
    for (final w in [360.0, 396.0, 600.0]) {
      useFoldScreen(tester, _screen(w));
      await settle(tester, 2);
      // 수정 전 360/396/600dp에서 측정한 좌표입니다.
      expect(tester.getRect(_hero), Rect.fromLTRB(20, 178, w - 20, 412));
      expect(tester.getRect(_type('_SprayNowButton')), Rect.fromLTRB(170, 358, w - 36, 396));
      final ring = tester.getRect(_type('_CountRing'));
      expect(ring.left, 170);
      expect(tester.getSize(_type('_CountRing')), const Size.square(58));
    }
    await closeScreen(tester);
  });

  for (final lang in AppLang.values) {
    // 영어에서 가장 긴 요일이 '어제'인 날입니다.
    testWidgets('일기 날짜 줄은 요일이 길어도 끝까지 보인다 $lang', (tester) async {
      final now = DateTime(2026, 12, 31, 15);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await bootApp(tester, _screen(259), lang: lang, now: now);
      await tester.tap(find.byIcon(Icons.calendar_month_outlined).last);
      final date = formatDateLong(DateTime(2026, 12, 30));
      for (final scale in [1.0, 1.3, 1.5]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        for (final width in [250.0, 259.0, 299.0, 300.0, 320.0, 360.0, 412.0]) {
          useFoldScreen(tester, _screen(width));
          await settle(tester, 2);
          final lines = tester.renderObjectList<RenderParagraph>(
            find.byWidgetPredicate(
              (w) =>
                  w is RichText && w.text.toPlainText().replaceAll('\u2060', '').startsWith(date),
            ),
          );
          expect(lines, isNotEmpty);
          for (final p in lines) {
            expect(p.didExceedMaxLines, isFalse, reason: '$width × $scale');
          }
        }
      }
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });
    for (final scale in [1.0, 1.3]) {
      for (final logged in [true, false]) {
        testWidgets('좁은 오늘 카드 $lang × $scale 기록 $logged', (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final c = await bootApp(tester, _screen(259), lang: lang, seeded: logged);
          final log = demoLogs(DateTime.now().copyWith(hour: 13, minute: 56)).first;
          if (logged) c.read(logsProvider.notifier).add(log);
          await settle(tester);
          for (final width in [259.0, 280.0, 300.0, 333.0, 345.0, 250.0]) {
            useFoldScreen(tester, _screen(width));
            await settle(tester, 2);
            expect(tester.takeException(), isNull, reason: '$width');
            final button = tester.renderObject<RenderParagraph>(
              _textIn(_type('_SprayNowButton')).last,
            );
            final size = button.textScaler.scale(button.text.style!.fontSize!);
            expect(size * button.getTransformTo(null).entry(1, 1), greaterThanOrEqualTo(12));
            final summary = find.descendant(of: _hero, matching: _type('_FitLine'));
            final count = tester.renderObject<RenderParagraph>(_textIn(summary));
            expect(count.didExceedMaxLines, isFalse, reason: '$width');
            final paragraphs = tester.renderObjectList<RenderParagraph>(_textIn(_hero));
            final title = paragraphs.firstWhere(
              (p) =>
                  p.text.toPlainText().replaceAll('\u2060', '').contains(RegExp('오늘|fragrant|今日')),
            );
            expect(title.didExceedMaxLines, isFalse, reason: '$width');
            if (logged) {
              final time = formatTime(log.sprayedAt).replaceAll(' ', '\u00a0');
              final p = paragraphs.firstWhere((p) => p.text.toPlainText().contains(time));
              final start = p.text.toPlainText().indexOf(time);
              final boxes = p.getBoxesForSelection(
                TextSelection(baseOffset: start, extentOffset: start + time.length),
              );
              expect(boxes.map((b) => b.top).toSet(), hasLength(1));
              expect(p.didExceedMaxLines, isFalse);
            }
          }
          await closeScreen(tester);
        });
      }
      testWidgets('259dp 통계·스티커북·기록·뿌리기의 짧은 글이 잘리지 않는다 $lang × $scale', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await bootApp(tester, _screen(259), lang: lang);
        void whole(Finder texts) {
          final found = tester.renderObjectList<RenderParagraph>(texts).toList();
          expect(found, isNotEmpty);
          for (final p in found) {
            expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
          }
        }

        await tester.tap(find.byIcon(Icons.calendar_month_outlined).last);
        await settle(tester);
        final date = formatDateLong(DateTime.now().subtract(const Duration(days: 1)));
        whole(
          find.byWidgetPredicate(
            (w) => w is RichText && w.text.toPlainText().replaceAll('\u2060', '').startsWith(date),
          ),
        );
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        showScentStatsSheet(nav.context);
        await settle(tester);
        expect(_type('_StatKpiTile'), findsNWidgets(4));
        whole(_textIn(_type('_StatKpiTile')));
        nav.pop();
        await settle(tester);
        nav.push(StickerBookScreen.route());
        await settle(tester);
        // 그림을 한 장만 두어, 글 자리가 화면의 절반 가까이 됩니다.
        expect(
          find.descendant(
            of: find.byKey(const Key('sticker_group_diary')),
            matching: find.byType(StickerView),
          ),
          findsOneWidget,
        );
        nav.pop();
        await settle(tester);
        await tester.tap(find.byIcon(Icons.water_drop_rounded).last);
        await settle(tester);
        await tester.tap(find.textContaining(RegExp('Miss Dior|미스|ミス')).last);
        await settle(tester);
        whole(_textIn(_type('_SelectedSummary')));
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
      testWidgets('259dp 나머지 카드, 향수, 기록, 뿌리기 $lang × $scale', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await bootApp(tester, _screen(259), lang: lang);
        for (final icon in [
          null,
          Icons.local_florist_outlined,
          Icons.calendar_month_outlined,
          Icons.water_drop_rounded,
        ]) {
          if (icon != null) {
            await tester.tap(find.byIcon(icon).last);
            await settle(tester);
          }
          for (var i = 0; i < 3; i++) {
            await tester.dragFrom(const Offset(120, 560), const Offset(0, -390));
            await settle(tester, 3);
          }
          expect(tester.takeException(), isNull, reason: '$icon');
        }
        await closeScreen(tester);
      });
    }
  }
}
