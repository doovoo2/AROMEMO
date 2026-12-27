import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/home/wear_check_card.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/notification_settings.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/app_splash_overlay.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_notifications.dart';
import 'support/screen_boot.dart';

/// 알림을 눌러 앱에 들어왔을 때 열리는 화면.
void main() {
  Future<FakeNotifications> boot(WidgetTester tester, {NotificationKind? tap}) async {
    final bridge = FakeNotifications(tap: tap);
    await bootScreen(
      tester,
      const AppShell(),
      collection: {sampleCatalog.first.id},
      overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
    );
    return bridge;
  }

  testWidgets('기록 알림으로 앱을 켜면 기록 창이 한 번만 뜬다', (tester) async {
    await boot(tester, tap: NotificationKind.reminder);
    expect(find.byType(RecordSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(RecordSheet))).pop();
    await settle(tester);
    expect(find.byType(RecordSheet), findsNothing);
  });

  testWidgets('새 옷 소식으로 앱을 켜면 아바타 화면이 열린다', (tester) async {
    await boot(tester, tap: NotificationKind.news);
    expect(find.byType(AvatarEditorScreen), findsOneWidget);
  });

  testWidgets('살까 말까 알림을 누르면 다른 탭에 있어도 홈의 다시 묻기 카드가 보인다', (tester) async {
    final bridge = FakeNotifications();
    final id = sampleCatalog.first.id;
    final c = await bootScreen(
      tester,
      const AppShell(),
      collection: {id},
      overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
    );
    c.read(bottleSettingsProvider.notifier).set(id, const BottleSetting(kind: BottleKind.sample));
    c
        .read(logsProvider.notifier)
        .add(
          SprayLog(
            id: 'try',
            perfumeId: id,
            sprayedAt: DateTime.now().subtract(const Duration(hours: 3)),
            occasion: Occasion.goingOut,
            points: const {BodyPart.wristL: 1},
          ),
        );
    await settle(tester);
    final card = find.byKey(const Key('wear_check_card'));
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -700));
    await settle(tester);
    await tester.tap(find.text('기록').last);
    await settle(tester);
    expect(card.hitTestable(), findsNothing);

    bridge.press(NotificationKind.reask);
    await settle(tester);
    expect(find.byKey(homeWearCheckKey), findsOneWidget);
    expect(card, findsOneWidget);
    expect(tester.getRect(card).top, inInclusiveRange(0, 600));
    expect(find.byType(RecordSheet), findsNothing);
  });

  group('샘플 여러 개', () {
    final [first, second, third] = sampleCatalog.take(3).toList();
    var now = DateTime(2026, 12, 27, 15, 26);
    setUp(() => now = DateTime(2026, 12, 27, 15, 26));
    SprayLog wear(Perfume perfume, Duration ago) => SprayLog(
      id: perfume.id,
      perfumeId: perfume.id,
      sprayedAt: now.subtract(ago),
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 1},
      askAfterMinutes: 10,
    );
    final card = find.byKey(const Key('wear_check_card'));
    Finder inCard(String text) => find.descendant(of: card, matching: shownText(text));

    Future<(ProviderContainer, FakeNotifications)> open(
      WidgetTester tester,
      List<SprayLog> logs, {
      bool reask = true,
    }) async {
      final bridge = FakeNotifications(permission: NotificationPermission.granted);
      final c = await bootScreen(
        tester,
        const AppShell(),
        collection: {first.id, second.id, third.id},
        overrides: [
          notificationBridgeProvider.overrideWithValue(bridge),
          diaryClockProvider.overrideWithValue(() => now),
        ],
      );
      await c.read(notificationSettingsProvider.notifier).setReask(reask);
      for (final p in [first, second, third]) {
        c
            .read(bottleSettingsProvider.notifier)
            .set(p.id, const BottleSetting(kind: BottleKind.sample));
      }
      logs.forEach(c.read(logsProvider.notifier).add);
      await settle(tester);
      // 기록이 한꺼번에 생겨 차례로 뜨는 창(사용 숫자 동의, 새 타이틀)을 닫습니다.
      for (var i = 0; i < 3; i++) {
        Navigator.of(tester.element(find.byType(AppShell))).popUntil((route) => route.isFirst);
        await settle(tester, 20);
      }
      return (c, bridge);
    }

    testWidgets('누른 알림의 샘플부터 묻고, 닫으면 나머지를 이어서 묻는다', (tester) async {
      final (c, bridge) = await open(tester, [
        wear(first, const Duration(minutes: 40)),
        wear(second, const Duration(minutes: 30)),
        wear(third, const Duration(minutes: 20)),
      ]);
      expect(inCard(first.displayName), findsOneWidget);
      expect(inCard('2개 더'), findsOneWidget, reason: '물을 것이 더 있다고 알려 준다');

      bridge.press(NotificationKind.reask, logId: third.id);
      await settle(tester);
      expect(inCard(third.displayName), findsOneWidget);

      await c.read(wearCheckDismissedProvider.notifier).dismiss(third.id);
      await settle(tester);
      expect(inCard(first.displayName), findsOneWidget);
      expect(inCard('1개 더'), findsOneWidget);
    });

    testWidgets('앱을 보고 있을 때 정한 시간이 되면 알약으로 알리고, 누르면 카드로 간다', (tester) async {
      await open(tester, [
        wear(first, const Duration(minutes: 9)),
        wear(second, const Duration(hours: 1)),
      ]);
      await tester.tap(find.text('향수').last);
      await settle(tester);
      expect(shownText('보기'), findsNothing, reason: '앱을 켜기 전에 지난 것은 홈에서만');

      now = now.add(const Duration(seconds: 61));
      await tester.pump(const Duration(seconds: 61));
      await settle(tester, 5);
      expect(shownText('보기'), findsOneWidget);
      await tester.tap(shownText('보기'));
      await settle(tester);
      expect(card.hitTestable(), findsOneWidget);
      expect(inCard(first.displayName), findsOneWidget, reason: '방금 때가 된 것부터');
    });

    testWidgets('알림을 끄고 쓰면 알약도 뜨지 않는다', (tester) async {
      await open(tester, [wear(first, const Duration(minutes: 9))], reask: false);
      await tester.tap(find.text('향수').last);
      await settle(tester);
      now = now.add(const Duration(seconds: 61));
      await tester.pump(const Duration(seconds: 61));
      await settle(tester, 5);
      expect(shownText('보기'), findsNothing);
    });
  });

  testWidgets('시작 그림이 떠 있는 동안에는 기다렸다가 연다', (tester) async {
    splashVisible.value = true;
    addTearDown(() => splashVisible.value = false);
    await boot(tester, tap: NotificationKind.reminder);
    expect(find.byType(RecordSheet), findsNothing);
    splashVisible.value = false;
    await settle(tester);
    expect(find.byType(RecordSheet), findsOneWidget);
  });

  testWidgets('켜져 있을 때 눌러도 열리고, 다른 화면을 보고 있으면 가리지 않는다', (tester) async {
    final bridge = await boot(tester);
    expect(find.byType(RecordSheet), findsNothing);

    final navigator = Navigator.of(tester.element(find.byType(AppShell)));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Text('다른 화면')));
    await settle(tester);
    bridge.press(NotificationKind.reminder);
    await settle(tester);
    expect(find.byType(RecordSheet), findsNothing);
    navigator.pop();
    await settle(tester);
    expect(find.byType(RecordSheet), findsNothing, reason: '돌아온 뒤에 뒤늦게 뜨지 않는다');

    bridge.press(NotificationKind.reminder);
    await settle(tester);
    expect(find.byType(RecordSheet), findsOneWidget);
    bridge.press(NotificationKind.reminder);
    await settle(tester);
    expect(find.byType(RecordSheet), findsOneWidget, reason: '이미 떠 있으면 겹치지 않는다');
  });
}
