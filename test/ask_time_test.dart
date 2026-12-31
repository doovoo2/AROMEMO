import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/record/ask_time_sheet.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/features/verdict/sample_verdict_screen.dart';
import 'package:fragrance_diary/state/notification_settings.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_notifications.dart';
import 'support/record_harness.dart' show performSemantics, semanticsNamed;
import 'support/screen_boot.dart';

/// 샘플을 뿌린 뒤 언제 다시 물을지 직접 정하고, 세 번 답하면 결과가 나온다(12-27 사용자 결정).
void main() {
  final perfume = sampleCatalog.first;
  var now = DateTime(2026, 12, 27, 13);

  setUp(() => now = DateTime(2026, 12, 27, 13));

  SprayLog wear(int minutesAgo, {int? after}) => SprayLog(
    id: 'wear-$minutesAgo',
    perfumeId: perfume.id,
    sprayedAt: now.subtract(Duration(minutes: minutesAgo)),
    occasion: Occasion.goingOut,
    points: const {BodyPart.wristL: 1},
    askAfterMinutes: after,
  );

  Future<(ProviderContainer, FakeNotifications)> boot(
    WidgetTester tester, {
    BottleKind kind = BottleKind.sample,
    bool realClock = false,
    AppLang lang = AppLang.ko,
    Size size = const Size(390, 844),
    double text = 1,
    FakeNotifications? bridge,
  }) async {
    final fake = bridge ?? FakeNotifications();
    final c = await bootScreen(
      tester,
      const AppShell(),
      collection: {perfume.id},
      lang: lang,
      size: size,
      text: text,
      overrides: [
        notificationBridgeProvider.overrideWithValue(fake),
        if (!realClock) diaryClockProvider.overrideWithValue(() => now),
      ],
    );
    c.read(bottleSettingsProvider.notifier).set(perfume.id, BottleSetting(kind: kind));
    await settle(tester);
    return (c, fake);
  }

  Future<void> record(WidgetTester tester) async {
    unawaited(showRecordSheet(tester.element(find.byType(AppShell)), initial: perfume));
    await settle(tester);
    await tester.ensureVisible(find.text('옷'));
    await settle(tester, 2);
    await tester.tap(find.text('옷'));
    await settle(tester, 2);
    await tester.tap(find.text('저장 · 1회'));
    await settle(tester, 4);
    expect(find.byType(RecordSheet), findsNothing);
  }

  Future<void> roll(WidgetTester tester, String name, SemanticsAction action, int times) async {
    for (var i = 0; i < times; i++) {
      performSemantics(tester, semanticsNamed(tester, name).single, action);
      await settle(tester, 3);
    }
  }

  /// 두 질문에 답합니다. 아래 메뉴에 가리지 않게 화면 가운데로 옮겨 누릅니다.
  Future<void> answer(WidgetTester tester) async {
    final yes = find.byKey(const Key('wear_check_again_yes')).last;
    await Scrollable.ensureVisible(tester.element(yes), alignment: 0.5);
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('wear_check_stay_soft')).last);
    await settle(tester, 2);
    await tester.tap(yes);
    await settle(tester, 4);
  }

  testWidgets('샘플을 기록하면 시간을 고르고, 정한 시간에 알림이 예약되며 다음에도 그 시간이 처음 값이다', (tester) async {
    final (c, bridge) = await boot(tester, realClock: true);
    c.listen(notificationSchedulerProvider, (_, _) {});
    await record(tester);
    expect(find.byType(AskTimeSheet), findsOneWidget);
    expect(shownText('기록했어요'), findsNothing, reason: '시간을 정한 뒤에 알린다');
    await roll(tester, '시간', SemanticsAction.increase, 1);
    await roll(tester, '분', SemanticsAction.increase, 2);
    await tester.tap(find.byKey(const Key('ask_time_notify')));
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('ask_time_done')));
    await settle(tester, 5);
    expect(find.byType(AskTimeSheet), findsNothing);
    expect(shownText('기록했어요'), findsOneWidget);
    final log = c.read(logsProvider).single;
    expect(log.askAfterMinutes, 200);
    expect(bridge.requests, 1);
    expect(c.read(notificationSettingsProvider).reask, isTrue);
    expect(bridge.lastItems.single['kind'], 'reask');
    expect(c.read(askAfterProvider), 200);
    await closeScreen(tester);
  });

  testWidgets('고르지 않고 닫으면 기록은 남고 알림은 예약하지 않는다', (tester) async {
    final (c, bridge) = await boot(tester, realClock: true);
    await record(tester);
    Navigator.of(tester.element(find.byType(AskTimeSheet))).pop();
    await settle(tester, 4);
    expect(c.read(logsProvider).single.askAfterMinutes, isNull);
    expect(bridge.requests, 0);
    expect(bridge.plans, isEmpty);
    await closeScreen(tester);
  });

  testWidgets('알림은 꺼진 채로 시작해 시간만 정하면 허용을 묻지 않고, 한 번 켜면 다음 샘플에서도 켜져 있다', (tester) async {
    final (c, bridge) = await boot(tester, realClock: true);
    bool shownOn() => tester.widget<SwitchListTile>(find.byKey(const Key('ask_time_notify'))).value;
    await record(tester);
    expect(shownOn(), isFalse);
    expect(shownText('모든 샘플에 함께 적용돼요'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ask_time_done')));
    await settle(tester, 4);
    expect(c.read(logsProvider).single.askAfterMinutes, 120);
    expect(bridge.requests, 0);
    await record(tester);
    expect(shownOn(), isFalse);
    await tester.tap(find.byKey(const Key('ask_time_notify')));
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('ask_time_done')));
    await settle(tester, 4);
    expect(bridge.requests, 1);
    await record(tester);
    expect(shownOn(), isTrue);
    await closeScreen(tester);
  });

  testWidgets('알림을 켜면 정각에 받는 길을 알려 주고, 휴대폰 설정에서 켜고 오면 사라진다', (tester) async {
    final fake = FakeNotifications()..exact = false;
    final (_, bridge) = await boot(tester, realClock: true, bridge: fake);
    await record(tester);
    final row = find.byKey(const Key('ask_time_exact'));
    expect(row, findsNothing, reason: '알림을 끈 채로는 권하지 않는다');
    await tester.tap(find.byKey(const Key('ask_time_notify')));
    await settle(tester, 2);
    expect(row, findsOneWidget);
    await tester.ensureVisible(row);
    await settle(tester, 2);
    await tester.tap(row);
    await settle(tester, 2);
    expect(bridge.exactSettingsOpened, 1);
    expect(find.byType(AskTimeSheet), findsOneWidget);
    bridge.exact = true;
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester, 3);
    expect(row, findsNothing);
    expect(bridge.requests, 0, reason: '알림 허용은 시간을 정한 뒤에 묻는다');
    await closeScreen(tester);
  });

  testWidgets('본품이면 시간을 묻지 않는다', (tester) async {
    await boot(tester, kind: BottleKind.full, realClock: true);
    await record(tester);
    expect(find.byType(AskTimeSheet), findsNothing);
    expect(shownText('기록했어요'), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('뿌린 지 하루가 지나 적은 기록은 시간을 묻지 않고 바로 홈에서 묻는다', (tester) async {
    final (c, _) = await boot(tester);
    c.read(logsProvider.notifier).add(wear(25 * 60));
    await settle(tester, 2);
    unawaited(pickAskTime(tester.element(find.byType(AppShell)), 'wear-1500'));
    await settle(tester);
    // 여기서 10분을 고르면 답할 수 있는 하루가 이미 지나 질문이 사라집니다.
    expect(find.byType(AskTimeSheet), findsNothing);
    expect(c.read(pendingWearCheckProvider)?.id, 'wear-1500');
    await closeScreen(tester);
  });

  testWidgets('24시간을 넘길 수 없고 10분보다 짧을 수도 없다', (tester) async {
    final (c, _) = await boot(tester);
    c.read(logsProvider.notifier).add(wear(0, after: 23 * 60 + 40));
    await settle(tester, 2);
    unawaited(pickAskTime(tester.element(find.byType(AppShell)), 'wear-0'));
    await settle(tester);
    await roll(tester, '시간', SemanticsAction.increase, 1);
    expect(shownText('내일 오후 1:00'), findsOneWidget);
    expect(semanticsNamed(tester, '분').single.getSemanticsData().value, '0분');
    expect(
      semanticsNamed(tester, '시간').single.getSemanticsData().hasAction(SemanticsAction.increase),
      isFalse,
    );
    await roll(tester, '시간', SemanticsAction.decrease, 24);
    expect(semanticsNamed(tester, '분').single.getSemanticsData().value, '10분');
    expect(shownText('오늘 오후 1:10'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ask_time_done')));
    await settle(tester, 4);
    expect(c.read(logsProvider).single.askAfterMinutes, 10);
    await closeScreen(tester);
  });

  testWidgets('연달아 세 번 뿌려도 기록마다 답하고, 세 번 답하면 결과 보기가 나온다', (tester) async {
    final (c, _) = await boot(tester);
    c.read(logsProvider.notifier)
      ..add(wear(40, after: 10))
      ..add(wear(30, after: 10))
      ..add(wear(20, after: 10));
    await settle(tester, 4);
    for (final (i, time) in ['오후 12:20', '오후 12:30', '오후 12:40'].indexed) {
      expect(shownText(time), findsWidgets, reason: '$i');
      expect(find.byKey(const Key('wear_check_verdict_button')), findsNothing);
      await answer(tester);
      expect(shownText('답을 남겼어요'), i < 2 ? findsOneWidget : findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await settle(tester, 3);
    }
    expect(c.read(logsProvider).where((l) => l.check != null), hasLength(3));
    await tester.tap(find.byKey(const Key('wear_check_verdict_button')));
    await settle(tester, 4);
    expect(find.byType(SampleVerdictScreen), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('앱을 켜 둔 채로도 정한 때가 되면 홈에 질문이 나온다', (tester) async {
    final (c, _) = await boot(tester);
    c.read(logsProvider.notifier).add(wear(0, after: 10));
    await settle(tester, 3);
    expect(find.byKey(const Key('wear_check_card')), findsNothing);
    now = now.add(const Duration(minutes: 10, seconds: 1));
    await tester.pump(const Duration(minutes: 10, seconds: 1));
    await settle(tester, 3);
    expect(find.byKey(const Key('wear_check_card')), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('향수 상세에서 언제 물을지 보고 바꾸며, 때가 되면 바로 답할 수 있다', (tester) async {
    final (c, _) = await boot(tester);
    c.read(logsProvider.notifier).add(wear(30, after: 120));
    unawaited(
      Navigator.of(tester.element(find.byType(AppShell)))
          .push(MaterialPageRoute<void>(builder: (_) => PerfumeDetailScreen(perfume: perfume))),
    );
    await settle(tester);
    final change = find.byKey(const Key('my_bottle_ask_time'));
    await tester.scrollUntilVisible(change, 300, scrollable: find.byType(Scrollable).last);
    await settle(tester, 3);
    expect(shownText('오늘 오후 2:30에 물어볼게요'), findsOneWidget);
    await tester.tap(change);
    await settle(tester);
    await roll(tester, '시간', SemanticsAction.decrease, 2);
    expect(shownText('지금 바로'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ask_time_done')));
    await settle(tester, 4);
    await answer(tester);
    expect(c.read(logsProvider).single.check?.again, WearAgain.yes);
    expect(shownText('두 번 더 답하면 나와요'), findsOneWidget);
    await closeScreen(tester);
  });

  for (final lang in AppLang.values) {
    for (final (size, text) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 780), 1.6),
      (const Size(673, 841), 1.0),
    ]) {
      testWidgets('${lang.name} $size ×$text: 시간 창과 상세 칸이 넘치지 않고 한글이 섞이지 않는다', (tester) async {
        final (c, _) = await boot(
          tester,
          lang: lang,
          size: size,
          text: text,
          bridge: FakeNotifications()..exact = false,
        );
        c.read(logsProvider.notifier).add(wear(5, after: 120));
        await settle(tester, 2);
        unawaited(
          Navigator.of(tester.element(find.byType(AppShell)))
              .push(MaterialPageRoute<void>(builder: (_) => PerfumeDetailScreen(perfume: perfume))),
        );
        await settle(tester);
        final change = find.byKey(const Key('my_bottle_ask_time'));
        await tester.scrollUntilVisible(change, 200, scrollable: find.byType(Scrollable).last);
        await settle(tester, 3);
        await tester.tap(change);
        await settle(tester);
        final notify = find.byKey(const Key('ask_time_notify'));
        await tester.ensureVisible(notify);
        await settle(tester, 2);
        await tester.tap(notify);
        await settle(tester, 2);
        await tester.ensureVisible(find.byKey(const Key('ask_time_exact')));
        await settle(tester, 2);
        expect(tester.takeException(), isNull);
        if (lang != AppLang.ko) {
          for (final element in find.byType(RichText).evaluate()) {
            final shown = (element.widget as RichText).text.toPlainText();
            if (find
                .descendant(of: find.byType(AskTimeSheet), matching: find.byWidget(element.widget))
                .evaluate()
                .isEmpty) {
              continue;
            }
            expect(shown, isNot(matches(RegExp('[가-힣]'))));
          }
        }
        await closeScreen(tester);
      });
    }
  }
}
