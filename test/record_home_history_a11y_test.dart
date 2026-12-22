import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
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
        expect(shown('저장 · 총 ${i + 1}회'), findsOneWidget);
      }

      // 고른 부위 이름은 아래 −/+ 줄에도 나오므로 몸 그림 쪽(횟수를 읽는 항목)만 고릅니다.
      SemanticsNode spot() =>
          semanticsNamed(tester, front.first.label).firstWhere((n) => n.value.isNotEmpty);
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
      // 글자 쪽, X 쪽, 보이는 알약의 위·아래 끝을 눌러 봅니다.
      for (final spot in [
        (Rect r) => r.centerLeft + const Offset(6, 0),
        (Rect r) => r.centerRight - const Offset(4, 0),
        (Rect r) => r.topCenter + const Offset(0, 1),
        (Rect r) => r.bottomCenter - const Offset(0, 1),
      ]) {
        await tester.tap(preset.last);
        await settle(tester, 3);
        expect(pill(), findsOneWidget);
        expect(tester.getSize(pill()).height, greaterThanOrEqualTo(32));
        await tester.tapAt(spot(tester.getRect(pill())));
        await settle(tester, 3);
        expect(pill(), findsNothing);
      }
      await tester.tap(preset.last);
      await settle(tester, 3);
      final node = semanticsNamed(tester, '설레임 태그 빼기').single;
      expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
      performSemantics(tester, node, SemanticsAction.tap);
      await settle(tester, 3);
      expect(pill(), findsNothing);
      handle.dispose();
      await closeScreen(tester);
    });

    testWidgets('기록 탭의 달·주·장 화살표는 둘레를 눌러도 눌린다', (tester) async {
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

      String month() => RegExp(r'^\d\d\.\d\d$').stringMatch(
        plain(
          tester
              .widgetList<RichText>(find.byType(RichText))
              .map((w) => w.text.toPlainText())
              .firstWhere((t) => RegExp(r'^\d\d\.\d\d$').hasMatch(plain(t))),
        ),
      )!;
      String week() => plain(
        tester
            .widgetList<RichText>(find.byType(RichText))
            .map((w) => plain(w.text.toPlainText()))
            .firstWhere((t) => t.contains('주차')),
      );
      String page() => plain(
        tester
            .widgetList<RichText>(find.byType(RichText))
            .map((w) => plain(w.text.toPlainText()))
            .firstWhere((t) => RegExp(r'^\d+ / \d+$').hasMatch(t)),
      );
      Offset iconOf(String tooltip) => tester.getCenter(
        find.descendant(of: find.byTooltip(tooltip), matching: find.byType(Icon)).last,
      );

      var before = page();
      await tapAround(tester, iconOf('이전 장'), const EdgeInsets.fromLTRB(26, 11, 16, 14), (
        at,
      ) async {
        expect(page(), isNot(before), reason: '이전 장 $at');
        before = page();
        await settle(tester, 6);
      });
      await tapAround(tester, iconOf('다음 장'), const EdgeInsets.fromLTRB(16, 11, 26, 14), (
        at,
      ) async {
        expect(page(), isNot(before), reason: '다음 장 $at');
        before = page();
        await settle(tester, 6);
      });
      expect(before, '20 / 20');

      before = week();
      await tapAround(tester, iconOf('이전 주'), const EdgeInsets.fromLTRB(21, 23, 11, 23), (
        at,
      ) async {
        expect(week(), isNot(before), reason: '이전 주 $at');
        before = week();
      });
      await tapAround(tester, iconOf('다음 주'), const EdgeInsets.fromLTRB(11, 23, 21, 23), (
        at,
      ) async {
        expect(week(), isNot(before), reason: '다음 주 $at');
        before = week();
      });

      before = month();
      await tapAround(
        tester,
        tester.getCenter(find.byIcon(Icons.chevron_left_rounded).first),
        const EdgeInsets.fromLTRB(22, 18, 24, 18),
        (at) async {
          expect(month(), isNot(before), reason: '이전 달 $at');
          before = month();
        },
      );
      await tapAround(
        tester,
        tester.getCenter(find.byIcon(Icons.chevron_right_rounded).first),
        const EdgeInsets.fromLTRB(24, 18, 22, 18),
        (at) async {
          expect(month(), isNot(before), reason: '다음 달 $at');
          before = month();
        },
      );
      await closeScreen(tester);
    });

    testWidgets('앞모습·뒷모습은 알약 위아래를 눌러도 바뀌고, 몸 그림을 가리지 않는다', (tester) async {
      await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
      await openRecordSheet(tester);
      await Scrollable.ensureVisible(tester.element(shown('앞모습')), alignment: 0.4);
      await settle(tester, 3);
      BodyView view() => tester.widget<BodyMap>(find.byType(BodyMap).last).view;
      final front = tester.getCenter(shown('앞모습'));
      final back = tester.getCenter(shown('뒷모습'));
      for (final dy in [-24.0, -15.0, 0.0, 15.0, 17.0]) {
        await tester.tapAt(back + Offset(0, dy));
        await settle(tester, 4);
        expect(view(), BodyView.back, reason: '$dy');
        await tester.tapAt(front + Offset(0, dy));
        await settle(tester, 4);
        expect(view(), BodyView.front, reason: '$dy');
      }
      // 알약 아래 2px부터는 몸 그림이라 바뀌지 않습니다.
      await tester.tapAt(back + const Offset(0, 20));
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
    testWidgets('정렬·분류·"언제?" 칩과 앞·뒤 전환이 버튼·고른 상태로 읽힌다', (tester) async {
      final handle = tester.ensureSemantics();
      await bootScreen(
        tester,
        recordOpener(),
        collection: {ownedPerfume, 'byredo_blanche'},
        pro: paid,
        size: const Size(412, 1800),
      );
      await openRecordSheet(tester);
      _expectChoice(tester, '기본순', selected: true);
      _expectChoice(tester, '브랜드', selected: false);
      performSemantics(tester, semanticsNamed(tester, '브랜드').first, SemanticsAction.tap);
      await settle(tester, 3);
      _expectChoice(tester, '기본순', selected: false);
      _expectChoice(tester, '브랜드', selected: true);
      _expectChoice(tester, '전체 2', selected: true);
      final category = RegExp(r'^크리드 1$');
      _expectChoice(tester, category, selected: false);
      performSemantics(tester, semanticsNamed(tester, category).first, SemanticsAction.tap);
      await settle(tester, 3);
      _expectChoice(tester, '전체 2', selected: false);
      _expectChoice(tester, category, selected: true);

      performSemantics(tester, semanticsNamed(tester, '샤워 후').first, SemanticsAction.tap);
      await settle(tester, 3);
      _expectChoice(tester, '샤워 후', selected: true);
      _expectChoice(tester, '출근 전', selected: false);

      _expectChoice(tester, '앞모습', selected: true);
      _expectChoice(tester, '뒷모습', selected: false);
      performSemantics(tester, semanticsNamed(tester, '뒷모습').first, SemanticsAction.tap);
      await settle(tester, 4);
      _expectChoice(tester, '앞모습', selected: false);
      _expectChoice(tester, '뒷모습', selected: true);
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
  Future<bool> refresh() async {
    refreshes++;
    return true;
  }
}
