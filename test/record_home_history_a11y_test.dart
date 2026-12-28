import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/history/month_calendar_sheet.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 12-22 점검에서 나온 기록·홈·기록 탭의 화면 읽기·누르는 칸 문제(13~15번)의 회귀 테스트.
Map<BodyPart, int> _counts(WidgetTester tester) =>
    tester.widget<BodyMap>(find.byType(BodyMap).last).counts;

void main() {
  group('13번 몸 그림', () {
    testWidgets('화면 읽기로 부위마다 이름과 횟수를 듣고, 두 번 탭으로 더하고 길게 눌러 뺀다', (tester) async {
      final handle = tester.ensureSemantics();
      await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
      await openRecordSheet(tester);
      await tester.ensureVisible(find.byType(BodyMap));
      await settle(tester, 3);

      final front = [
        for (final p in BodyPart.values)
          if (p.view == BodyView.front) p,
      ];
      expect(front, isNotEmpty);
      for (final (i, part) in front.indexed) {
        final node = semanticsNamed(tester, part.label).single;
        final data = node.getSemanticsData();
        expect(data.value, '0회', reason: part.label);
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        expect(data.hasAction(SemanticsAction.longPress), isFalse, reason: '뺄 것이 없음');
        performSemantics(tester, node, SemanticsAction.tap);
        await settle(tester, 4);
        expect(_counts(tester)[part], 1, reason: part.label);
        expect(semanticsNamed(tester, part.label).first.getSemanticsData().value, '1회');
        expect(shown('저장 · ${i + 1}회'), findsOneWidget);
      }

      SemanticsNode spot() => semanticsNamed(tester, front.first.label).single;
      performSemantics(tester, spot(), SemanticsAction.longPress);
      await settle(tester, 4);
      expect(_counts(tester)[front.first], isNull);
      expect(spot().value, '0회');

      // 그림 전체를 두 번 탭하면 엉뚱한 부위가 더해지던 동작은 없어졌습니다.
      final whole = semanticsNamed(tester, '앞모습 아바타 분사 부위').single;
      expect(whole.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      handle.dispose();
      await closeScreen(tester);
    });

    testWidgets('부위 칸은 서로 겹치지 않고 그림 안에 있다(앞·뒤, 작은 폰)', (tester) async {
      final handle = tester.ensureSemantics();
      await bootScreen(
        tester,
        recordOpener(),
        collection: {ownedPerfume},
        pro: free,
        size: const Size(320, 568),
      );
      await openRecordSheet(tester);
      for (final view in [BodyView.front, BodyView.back]) {
        if (view == BodyView.back) {
          await tester.ensureVisible(find.text('뒷모습'));
          await settle(tester, 3);
          await tester.tap(find.text('뒷모습'));
          await settle(tester, 4);
        }
        await tester.ensureVisible(find.byType(BodyMap));
        await settle(tester, 3);
        final rects = {
          for (final p in BodyPart.values)
            if (p.view == view)
              p: tester.getRect(
                find.byWidgetPredicate((w) => w is Semantics && w.properties.label == p.label),
              ),
        };
        final map = tester.getRect(find.byType(BodyMap));
        for (final a in rects.entries) {
          expect(map.inflate(0.5).contains(a.value.center), isTrue, reason: '${a.key}');
          // 양쪽 발목은 그림에서 서로 붙어 있어 작은 폰에서 폭 15px 남짓이 겹치지 않는 한계입니다.
          expect(a.value.shortestSide, greaterThanOrEqualTo(15), reason: '${a.key} ${a.value}');
          expect(a.value.longestSide, greaterThanOrEqualTo(22), reason: '${a.key} ${a.value}');
          for (final b in rects.entries) {
            if (a.key == b.key) continue;
            expect(
              a.value.deflate(0.5).overlaps(b.value.deflate(0.5)),
              isFalse,
              reason: '${a.key} ${b.key}',
            );
          }
        }
      }
      handle.dispose();
      await closeScreen(tester);
    });

    testWidgets('손가락으로는 전과 같이 누른 자리의 부위가 더해지고 길게 누르면 빠진다', (tester) async {
      await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
      await openRecordSheet(tester);
      await tester.ensureVisible(find.byType(BodyMap));
      await settle(tester, 3);
      final spots = {
        for (final p in BodyPart.values)
          if (p.view == BodyView.front)
            p: tester.getCenter(
              find.byWidgetPredicate((w) => w is Semantics && w.properties.label == p.label),
            ),
      };
      for (final e in spots.entries) {
        await tester.tapAt(e.value + const Offset(4, 3));
        await settle(tester, 4);
        expect(_counts(tester)[e.key], 1, reason: e.key.label);
      }
      await tester.longPressAt(spots.values.first);
      await settle(tester, 4);
      expect(_counts(tester)[spots.keys.first], isNull);
      await closeScreen(tester);
    });

    testWidgets('영어·일본어로도 횟수를 읽는다', (tester) async {
      final handle = tester.ensureSemantics();
      for (final (lang, one, zero) in [
        (AppLang.en, '1 spray', '0 sprays'),
        (AppLang.ja, '1回', '0回'),
      ]) {
        await bootScreen(tester, recordOpener(), lang: lang, collection: {ownedPerfume}, pro: free);
        await openRecordSheet(tester);
        await tester.ensureVisible(find.byType(BodyMap));
        await settle(tester, 3);
        final part = BodyPart.values.firstWhere((p) => p.view == BodyView.front);
        final node = semanticsNamed(tester, part.label).single;
        expect(node.getSemanticsData().value, zero);
        performSemantics(tester, node, SemanticsAction.tap);
        await settle(tester, 4);
        expect(semanticsNamed(tester, part.label).map((n) => n.value), contains(one));
        await closeScreen(tester);
      }
      handle.dispose();
    });
  });

  group('14번 누르는 칸', () {
    /// [center]에서 왼쪽·오른쪽·위·아래로 [reach]만큼 떨어진 자리를 차례로 누르며 [check]합니다.
    Future<void> tapAround(
      WidgetTester tester,
      Offset center,
      EdgeInsets reach,
      Future<void> Function(Offset at) check,
    ) async {
      for (final at in [
        center,
        center - Offset(reach.left, 0),
        center + Offset(reach.right, 0),
        center - Offset(0, reach.top),
        center + Offset(0, reach.bottom),
      ]) {
        await tester.tapAt(at);
        await settle(tester, 4);
        await check(at);
      }
    }

    List<SprayLog> weeklyLogs(int n) => [
      for (var i = 0; i < n; i++)
        SprayLog(
          id: 'w$i',
          perfumeId: ownedPerfume,
          sprayedAt: DateTime(2026, 11, 28 - i * 7, 9),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.chest: 2},
        ),
    ];

    testWidgets('고른 태그는 알약 어디를 눌러도 빠지고, 화면 읽기에 이름이 있다', (tester) async {
      final handle = tester.ensureSemantics();
      await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
      await openRecordSheet(tester);
      final preset = shown('#설레임');
      Finder pill() =>
          find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SelectedTagPill');
      await tester.ensureVisible(preset);
      await settle(tester, 3);
      Future<void> category(String label) async {
        await tester.tap(find.text(label));
        await settle(tester, 3);
      }

      // 고른 태그가 지금 보이는 추천 칩에 있으면 그 칩으로 보이고, 다른 분류로 넘기면 알약으로 남습니다.
      // 글자 쪽, X 쪽, 보이는 알약의 위·아래 끝을 눌러 봅니다.
      for (final spot in [
        (Rect r) => r.centerLeft + const Offset(6, 0),
        (Rect r) => r.centerRight - const Offset(4, 0),
        (Rect r) => r.topCenter + const Offset(0, 1),
        (Rect r) => r.bottomCenter - const Offset(0, 1),
      ]) {
        await tester.tap(preset);
        await settle(tester, 3);
        expect(pill(), findsNothing);
        await category('장소');
        expect(pill(), findsOneWidget);
        expect(tester.getSize(pill()).height, greaterThanOrEqualTo(32));
        await tester.tapAt(spot(tester.getRect(pill())));
        await settle(tester, 3);
        expect(pill(), findsNothing);
        await category('기분');
      }
      await tester.tap(preset);
      await settle(tester, 3);
      await category('장소');
      final node = semanticsNamed(tester, '설레임 태그 빼기').single;
      expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
      performSemantics(tester, node, SemanticsAction.tap);
      await settle(tester, 3);
      expect(pill(), findsNothing);
      handle.dispose();
      await closeScreen(tester);
    });

    testWidgets('기록 탭의 지난·다음 기록과 달 이름은 둘레를 눌러도 눌린다', (tester) async {
      final c = await bootScreen(
        tester,
        const Scaffold(body: HistoryScreen()),
        collection: {ownedPerfume},
        pro: paid,
      );
      for (final l in weeklyLogs(20)) {
        c.read(logsProvider.notifier).add(l);
      }
      await settle(tester);

      String page() => plain(
        tester
            .widgetList<RichText>(find.byType(RichText))
            .map((w) => plain(w.text.toPlainText()))
            .firstWhere((t) => RegExp(r'^\d+ / \d+$').hasMatch(t)),
      );

      var before = page();
      expect(before, '20 / 20');
      await tapAround(
        tester,
        tester.getCenter(shown('지난 기록')),
        const EdgeInsets.fromLTRB(40, 18, 30, 18),
        (at) async {
          expect(page(), isNot(before), reason: '지난 기록 $at');
          before = page();
          await settle(tester, 6);
        },
      );
      expect(before, '15 / 20');
      await tapAround(
        tester,
        tester.getCenter(shown('다음 기록')),
        const EdgeInsets.fromLTRB(30, 18, 40, 18),
        (at) async {
          expect(page(), isNot(before), reason: '다음 기록 $at');
          before = page();
          await settle(tester, 6);
        },
      );
      expect(before, '20 / 20');

      // 달 이름을 누르면 한 달 달력이 열리고, 달 화살표도 둘레까지 눌립니다.
      await tapAround(
        tester,
        tester.getCenter(shown('2026년 11월')),
        const EdgeInsets.fromLTRB(40, 20, 50, 20),
        (at) async {
          expect(find.byType(MonthCalendar), findsOneWidget, reason: '달 이름 $at');
          Navigator.of(tester.element(find.byType(MonthCalendar))).pop();
          await settle(tester, 4);
        },
      );
      await tester.tap(shown('2026년 11월'));
      await settle(tester, 4);
      String month() => plain(
        tester
            .widget<RichText>(
              find
                  .descendant(of: find.byType(MonthCalendar), matching: shownContaining('년 '))
                  .first,
            )
            .text
            .toPlainText(),
      );
      // 달마다 주 수가 달라 창 높이가 바뀌므로, 누를 때마다 자리를 다시 찾습니다.
      for (final (tooltip, by) in [
        ('이전 달', Offset.zero),
        ('이전 달', const Offset(-22, 0)),
        ('이전 달', const Offset(0, -22)),
        ('다음 달', Offset.zero),
        ('다음 달', const Offset(22, 0)),
        ('다음 달', const Offset(0, 22)),
      ]) {
        before = month();
        await tester.tapAt(tester.getCenter(find.byTooltip(tooltip)) + by);
        await settle(tester, 2);
        expect(month(), isNot(before), reason: '$tooltip $by');
      }
      expect(month(), '2026년 11월');
      await closeScreen(tester);
    });

    testWidgets('앞·뒤로 돌리는 알약은 위아래 끝을 눌러도 바뀐다(누르는 높이 48)', (tester) async {
      await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
      await openRecordSheet(tester);
      await Scrollable.ensureVisible(tester.element(shown('뒷모습')), alignment: 0.4);
      await settle(tester, 3);
      BodyView view() => tester.widget<BodyMap>(find.byType(BodyMap).last).view;
      final pill = tester.getCenter(shown('뒷모습'));
      for (final dy in [-23.0, 0.0, 23.0]) {
        await tester.tapAt(pill + Offset(0, dy));
        await settle(tester, 4);
        expect(view(), BodyView.back, reason: '$dy');
        await tester.tapAt(pill + Offset(0, dy));
        await settle(tester, 4);
        expect(view(), BodyView.front, reason: '$dy');
      }
      await tester.tapAt(pill + const Offset(0, 30));
      await settle(tester, 4);
      expect(view(), BodyView.front);
      await closeScreen(tester);
    });

    testWidgets('첫 화면 날씨 위치 칩은 위아래로 넉넉히 눌리고, 새로고침 버튼과 겹치지 않는다', (tester) async {
      final weather = _CountingWeather();
      await bootScreen(
        tester,
        const Scaffold(body: HomeScreen()),
        collection: {ownedPerfume},
        pro: paid,
        weather: () => weather,
      );
      final chip = find.ancestor(
        of: find.byIcon(Icons.keyboard_arrow_down_rounded),
        matching: find.byType(InkWell),
      );
      await Scrollable.ensureVisible(tester.element(chip), alignment: 0.5);
      await settle(tester, 4);
      final r = tester.getRect(chip);
      expect(r.height, lessThan(24), reason: '보이는 크기는 그대로');
      Future<bool> opens(Offset at) async {
        await tester.tapAt(at);
        await settle(tester, 5);
        final open =
            find.byType(BottomSheet).evaluate().isNotEmpty || shown('날씨 위치').evaluate().isNotEmpty;
        if (open) {
          Navigator.of(tester.element(find.byType(HomeScreen)), rootNavigator: true).pop();
          await settle(tester, 5);
        }
        return open;
      }

      expect(await opens(r.center), isTrue);
      expect(await opens(r.topCenter - const Offset(0, 11)), isTrue, reason: '위');
      expect(await opens(r.bottomCenter + const Offset(0, 11)), isTrue, reason: '아래');
      expect(await opens(r.centerLeft - const Offset(30, 0)), isFalse, reason: '제목 글자');
      final refresh = tester.getRect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == '_WeatherRefreshButton'),
      );
      expect(await opens(refresh.centerLeft + const Offset(2, 0)), isFalse);
      expect(weather.refreshes, 1);
      await closeScreen(tester);
    });
  });

  group('15번 고른 상태', () {
    testWidgets('향수·"언제?" 칩과 무드 분류가 버튼·고른 상태로 읽히고, 앞·뒤 전환은 버튼으로 읽힌다', (tester) async {
      final handle = tester.ensureSemantics();
      await bootScreen(
        tester,
        recordOpener(),
        collection: {ownedPerfume, 'byredo_blanche'},
        pro: paid,
        size: const Size(412, 1800),
      );
      await openRecordSheet(tester);
      _expectChoice(tester, '어벤투스', selected: true);
      _expectChoice(tester, '블랑쉬', selected: false);
      performSemantics(tester, semanticsNamed(tester, '블랑쉬').first, SemanticsAction.tap);
      await settle(tester, 3);
      _expectChoice(tester, '어벤투스', selected: false);
      _expectChoice(tester, '블랑쉬', selected: true);

      performSemantics(tester, semanticsNamed(tester, '샤워 후').first, SemanticsAction.tap);
      // 밤에는 줄이 '취침 전' 쪽에 가 있어, 고른 칩까지 넘어오는 동안은 누를 수 없습니다.
      await settle(tester, 6);
      _expectChoice(tester, '샤워 후', selected: true);
      _expectChoice(tester, '출근 전', selected: false);

      final flip = semanticsNamed(tester, '뒷모습').single;
      expect(flip.getSemanticsData().flagsCollection.isButton, isTrue);
      performSemantics(tester, flip, SemanticsAction.tap);
      await settle(tester, 4);
      expect(semanticsNamed(tester, '뒷모습'), isEmpty);
      expect(
        semanticsNamed(tester, '앞모습').single.getSemanticsData().flagsCollection.isButton,
        isTrue,
      );
      expect(tester.widget<BodyMap>(find.byType(BodyMap).last).view, BodyView.back);

      _expectChoice(tester, '기분', selected: true);
      _expectChoice(tester, '장소', selected: false);
      handle.dispose();
      await closeScreen(tester);
    });
  });
}

void _expectChoice(
  WidgetTester tester,
  Pattern label, {
  required bool selected,
  bool canTap = true,
}) {
  final node = semanticsNamed(tester, label).first;
  final data = node.getSemanticsData();
  expect(data.flagsCollection.isButton, isTrue, reason: '$label 버튼');
  expect(
    data.flagsCollection.isSelected,
    selected ? Tristate.isTrue : Tristate.isFalse,
    reason: '$label 고른 상태',
  );
  expect(data.hasAction(SemanticsAction.tap), canTap, reason: '$label 탭');
}

class _CountingWeather extends StaticWeather {
  int refreshes = 0;

  @override
  Future<bool> refresh({bool ask = true}) async {
    refreshes++;
    return true;
  }
}
