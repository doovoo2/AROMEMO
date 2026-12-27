import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/home/wear_check_card.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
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
