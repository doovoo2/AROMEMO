import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/history/day_dot.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/history/month_calendar_sheet.dart';
import 'package:fragrance_diary/features/history/week_strip.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/masking_tape.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 2026-12-23 기록 탭 새 배치: 밀어서 넘기는 주, 한 달 달력, 손으로 찢은 테이프.
final _today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

DateTime _daysAgo(int days) => DateTime(_today.year, _today.month, _today.day - days);

SprayLog _log(int daysAgo) {
  final day = _daysAgo(daysAgo);
  return SprayLog(
    id: 'd$daysAgo',
    perfumeId: ownedPerfume,
    sprayedAt: DateTime(day.year, day.month, day.day, 0, 1),
    occasion: Occasion.beforeWork,
    points: const {BodyPart.chest: 2},
  );
}

/// [days]일 전마다 한 장씩 있는 기록 탭을 엽니다.
Future<void> _boot(
  WidgetTester tester,
  List<int> days, {
  AppLang lang = AppLang.ko,
  Size size = const Size(390, 844),
  double text = 1,
}) async {
  final c = await bootScreen(
    tester,
    const Scaffold(body: HistoryScreen()),
    lang: lang,
    collection: {ownedPerfume},
    pro: paid,
    size: size,
    text: text,
  );
  for (final d in days) {
    c.read(logsProvider.notifier).add(_log(d));
  }
  await settle(tester);
}

String _page(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((w) => plain(w.text.toPlainText()))
    .firstWhere((t) => RegExp(r'^\d+ / \d+$').hasMatch(t));

/// 주간 줄에 보이는 월요일.
DateTime _monday(WidgetTester tester) => tester
    .widget<DayDot>(
      find.descendant(of: find.byType(WeekStrip), matching: find.byType(DayDot)).first,
    )
    .day;

Future<void> _swipeWeek(WidgetTester tester, double dx) async {
  await tester.fling(find.byType(WeekStrip), Offset(dx, 0), 1200);
  await tester.pumpAndSettle();
}

void main() {
  final thisMonday = mondayOf(_today);
  int daysTo(DateTime day) => _today.difference(day).inHours ~/ 24;
  // 지난주 수요일과 3주 전 월요일. 2주 전에는 기록이 없습니다.
  final lastWeek = daysTo(DateTime(thisMonday.year, thisMonday.month, thisMonday.day - 5));
  final threeWeeks = daysTo(DateTime(thisMonday.year, thisMonday.month, thisMonday.day - 21));

  testWidgets('주간 줄을 밀면 그 주의 가장 늦은 기록이 펼쳐지고, 기록이 없는 주에서는 장이 그대로다', (tester) async {
    await _boot(tester, [threeWeeks, lastWeek, 0]);
    expect(_page(tester), '3 / 3');
    expect(_monday(tester), thisMonday);
    await _swipeWeek(tester, -200);
    expect(_monday(tester), thisMonday, reason: '이번 주 다음으로는 가지 않는다');

    await _swipeWeek(tester, 200);
    expect(_page(tester), '2 / 3');
    await _swipeWeek(tester, 200);
    expect(_page(tester), '2 / 3', reason: '2주 전에는 기록이 없다');
    expect(_monday(tester), DateTime(thisMonday.year, thisMonday.month, thisMonday.day - 14));
    await _swipeWeek(tester, 200);
    expect(_page(tester), '1 / 3');
    final first = _monday(tester);
    await _swipeWeek(tester, 200);
    expect(_monday(tester), first, reason: '첫 기록이 있는 주보다 앞으로는 가지 않는다');

    // 장을 넘기면 주간 줄이 그 주로 따라옵니다.
    await tester.tap(shown('다음 기록'));
    await tester.pumpAndSettle();
    expect(_page(tester), '2 / 3');
    expect(_monday(tester), DateTime(thisMonday.year, thisMonday.month, thisMonday.day - 7));
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('한 달 달력은 첫 기록의 달부터 이번 달까지 가고, 기록이 있는 날만 눌린다', (tester) async {
    // 두 달 전의 1일.
    final old = daysTo(DateTime(_today.year, _today.month - 2));
    await _boot(tester, [old, 0]);
    await tester.tap(shown(formatYearMonth(_today)));
    await tester.pumpAndSettle();
    IconButton arrow(String tooltip) => tester.widget<IconButton>(
      find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton)).first,
    );
    expect(arrow('다음 달').onPressed, isNull);
    for (var i = 0; i < 2; i++) {
      expect(arrow('이전 달').onPressed, isNotNull);
      await tester.tap(find.byTooltip('이전 달'));
      await tester.pumpAndSettle();
    }
    expect(arrow('이전 달').onPressed, isNull);

    Finder day(int number) => find.descendant(
      of: find.byType(MonthCalendar),
      matching: find.byWidgetPredicate((w) => w is DayDot && w.day.day == number),
    );
    await tester.tap(day(2), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(MonthCalendar), findsOneWidget, reason: '기록이 없는 날');
    await tester.tap(day(1));
    await tester.pumpAndSettle();
    expect(find.byType(MonthCalendar), findsNothing);
    expect(_page(tester), '1 / 2');
    await closeScreen(tester);
  });

  testWidgets('달이 바뀌는 주에도 위에는 펼친 날의 달과 그 달의 장 수가 나온다', (tester) async {
    // 27-01-01(금)이 든 주의 목요일은 12월, 27-03-31(수)이 든 주의 목요일은 4월입니다.
    for (final (today, before) in [
      (DateTime(2027, 1, 1, 12), DateTime(2026, 12, 30, 9)),
      (DateTime(2027, 3, 31, 12), DateTime(2027, 2, 26, 9)),
    ]) {
      final c = await bootScreen(
        tester,
        const Scaffold(body: HistoryScreen()),
        collection: {ownedPerfume},
        pro: paid,
        overrides: [diaryClockProvider.overrideWithValue(() => today)],
      );
      for (final at in [before, today]) {
        c
            .read(logsProvider.notifier)
            .add(
              SprayLog(
                id: 'at-$at',
                perfumeId: ownedPerfume,
                sprayedAt: at,
                occasion: Occasion.beforeWork,
                points: const {BodyPart.chest: 2},
              ),
            );
      }
      await settle(tester);
      expect(shown(formatYearMonth(today)), findsOneWidget, reason: '$today');
      expect(shown('이번 달 1장'), findsOneWidget, reason: '$today');
      await tester.tap(shown('지난 기록'));
      await tester.pumpAndSettle();
      expect(shown(formatYearMonth(before)), findsOneWidget, reason: '$before');
      await closeScreen(tester);
    }
  });

  testWidgets('작은 폰·폴더블·큰 글자에서도 한 줄이 잘리지 않고 달력이 넘치지 않는다', (tester) async {
    for (final (size, text) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 740), 1.5),
      (const Size(360, 740), 2.0),
      (const Size(832, 714), 1.0),
      (const Size(340, 330), 1.0),
    ]) {
      for (final lang in AppLang.values) {
        final where = '$size ×$text ${lang.name}';
        await _boot(tester, [lastWeek, 0], lang: lang, size: size, text: text);
        expect(tester.takeException(), isNull, reason: where);
        final dot = tester
            .widgetList<DayDot>(find.byType(DayDot))
            .firstWhere((d) => d.day == _today);
        final phrase = shown(plain(dot.phrase!.text));
        expect(phrase, findsOneWidget, reason: where);
        final p = tester.renderObject<RenderParagraph>(phrase);
        expect(p.didExceedMaxLines, isFalse, reason: where);
        expect(p.size.width + 0.5, greaterThanOrEqualTo(p.textSize.width), reason: where);
        await tester.tap(shown(formatYearMonth(DateTime(_today.year, _today.month))));
        await tester.pumpAndSettle();
        expect(find.byType(MonthCalendar), findsOneWidget, reason: where);
        expect(tester.takeException(), isNull, reason: where);
        await closeScreen(tester);
      }
    }
  });

  testWidgets('테이프 끝은 반듯하지 않고, 같은 기록에서는 늘 같은 모양이다', (tester) async {
    Future<ui.Image> draw(int seed) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 120,
              height: 48,
              child: Center(
                child: MaskingTape(color: const Color(0xFF8FC7B5), seed: seed),
              ),
            ),
          ),
        ),
      );
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() => boundary.toImage(pixelRatio: 2)))!;
    }

    Future<List<int>> bytes(ui.Image image) async =>
        (await tester.runAsync(image.toByteData))!.buffer.asUint8List();

    final pictures = <int, List<int>>{};
    for (final seed in [3, 11, 42]) {
      final image = await draw(seed);
      final data = pictures[seed] = await bytes(image);
      for (final fromLeft in [true, false]) {
        // 줄마다 테이프가 시작하는 곳. 그림자는 옅으므로 진한 곳만 셉니다.
        final edge = <int>[];
        for (var y = 0; y < image.height; y++) {
          for (var i = 0; i < image.width; i++) {
            final x = fromLeft ? i : image.width - 1 - i;
            if (data[(y * image.width + x) * 4 + 3] > 150) {
              edge.add(i);
              break;
            }
          }
        }
        expect(edge.length, greaterThan(30));
        final body = edge.sublist(6, edge.length - 6);
        final spread = body.reduce((a, b) => a > b ? a : b) - body.reduce((a, b) => a < b ? a : b);
        expect(spread, greaterThanOrEqualTo(4), reason: '$seed ${fromLeft ? '왼쪽' : '오른쪽'} 끝');
      }
    }
    expect(pictures[3], isNot(pictures[11]));
    expect(pictures[11], isNot(pictures[42]));
    expect(await bytes(await draw(3)), pictures[3]);
  });
}
