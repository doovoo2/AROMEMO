import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_news.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/settings/settings_rows.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/notification_settings.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/fake_notifications.dart';
import 'support/record_harness.dart';
import 'support/screen_boot.dart' show loadKoreanFont;

class _ControlledNotifications extends FakeNotifications {
  _ControlledNotifications({super.permission, super.answer});

  Completer<NotificationPermission>? statusGate;
  Completer<void>? requestGate;

  @override
  Future<NotificationPermission> status() async {
    if (statusGate != null) return statusGate!.future;
    return super.status();
  }

  @override
  Future<NotificationPermission> request() async {
    requests++;
    if (requestGate != null) await requestGate!.future;
    if (permission == NotificationPermission.ask) permission = answer;
    return permission;
  }
}

final _opener = Builder(
  builder: (context) => Scaffold(
    body: Center(
      child: TextButton(onPressed: () => showSettingsSheet(context), child: const Text('open')),
    ),
  ),
);

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(find.byType(SettingsFrame), findsOneWidget);
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _rollWheel(WidgetTester tester, String name, int steps) async {
  for (var i = 0; i < steps.abs(); i++) {
    performSemantics(
      tester,
      semanticsNamed(tester, name).single,
      steps > 0 ? SemanticsAction.increase : SemanticsAction.decrease,
    );
    await settle(tester, 3);
  }
}

/// 처음 아바타가 보는 카테고리와 얼굴의 맨 끝 옷·머리.
final _newLook = AvatarLook.forCategory(LookCategory.daily).last;
final _newHair = HairStyle.forFace(FaceStyle.women.first).last;

AvatarRelease _release({
  int id = 1,
  required DateTime opens,
  Set<String>? looks,
  Set<String>? hairs,
}) => AvatarRelease(
  id: id,
  opens: opens,
  looks: looks ?? {_newLook.id},
  hairs: hairs ?? {_newHair.id},
  title: const {AppLang.ko: '새 옷 도착', AppLang.en: 'New outfits', AppLang.ja: '新しい服'},
  body: const {AppLang.ko: '입어 보세요', AppLang.en: 'Try them on', AppLang.ja: '着てみてください'},
);

void main() {
  setUpAll(loadKoreanFont);

  group('설정 알림 묶음', () {
    testWidgets('기록 알림을 허용하면 켜지고 알림 시간 줄이 나타나며, 끄면 사라진다', (tester) async {
      final bridge = FakeNotifications(
        permission: NotificationPermission.ask,
        answer: NotificationPermission.granted,
      );
      final c = await bootScreen(
        tester,
        _opener,
        pro: free,
        overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
      );
      await _openSettings(tester);
      expect(shown('알림'), findsOneWidget);
      expect(shown('알림 시간'), findsNothing);

      await _tapVisible(tester, shown('기록 알림'));
      expect(bridge.requests, 1);
      expect(c.read(notificationSettingsProvider).reminder, isTrue);
      expect(shown('알림 시간'), findsOneWidget);
      expect(shown('오후 9:00'), findsOneWidget);

      await _tapVisible(tester, shown('기록 알림'));
      expect(c.read(notificationSettingsProvider).reminder, isFalse);
      expect(shown('알림 시간'), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('기록 알림 허용이 거절되면 꺼진 채로 남고 설정 열기 토스트가 뜬다', (tester) async {
      final bridge = FakeNotifications(
        permission: NotificationPermission.ask,
        answer: NotificationPermission.denied,
      );
      final c = await bootScreen(
        tester,
        _opener,
        pro: free,
        overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
      );
      await _openSettings(tester);

      await _tapVisible(tester, shown('기록 알림'));
      expect(bridge.requests, 1);
      expect(c.read(notificationSettingsProvider).reminder, isFalse);
      expect(shown('알림 시간'), findsNothing);
      expect(shown('휴대폰 설정에서 Aromemo 알림을 허용해 주세요'), findsOneWidget);
      expect(shown('설정 열기'), findsOneWidget);

      await tester.tap(shown('설정 열기'));
      await tester.pumpAndSettle();
      expect(bridge.settingsOpened, 1);
      await closeScreen(tester);
    });

    testWidgets('살까 말까 알림은 따로 켜고 끄며, 동의 창 없이 휴대폰 허용만 묻는다', (tester) async {
      final bridge = FakeNotifications(
        permission: NotificationPermission.ask,
        answer: NotificationPermission.granted,
      );
      final c = await bootScreen(
        tester,
        _opener,
        pro: free,
        overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
      );
      await _openSettings(tester);
      await _tapVisible(tester, shown('살까 말까 알림'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(bridge.requests, 1);
      final on = c.read(notificationSettingsProvider);
      expect((on.reask, on.reminder, on.news), (true, false, false));
      expect(shown('알림 시간'), findsNothing);

      await _tapVisible(tester, shown('살까 말까 알림'));
      expect(c.read(notificationSettingsProvider).reask, isFalse);
      await closeScreen(tester);
    });

    testWidgets('알림 시간 바퀴로 5분 단위 시각을 바꾸어 저장하고, 영어는 시·분·AM/PM 순서다', (tester) async {
      final handle = tester.ensureSemantics();
      final bridge = FakeNotifications(permission: NotificationPermission.granted);
      final c = await bootScreen(
        tester,
        _opener,
        pro: free,
        overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
      );
      await c.read(notificationSettingsProvider.notifier).setReminder(true);
      await _openSettings(tester);

      await _tapVisible(tester, shown('알림 시간'));
      expect(find.byType(ListWheelScrollView), findsNWidgets(3));
      // 오후 9:00 -> 오전 10:10
      await _rollWheel(tester, '오전·오후', -1);
      await _rollWheel(tester, '시', 1);
      await _rollWheel(tester, '분', 2);
      await tester.tap(shown('저장'));
      await tester.pumpAndSettle();

      expect(c.read(notificationSettingsProvider).minuteOfDay, 10 * 60 + 10);
      expect(shown('오전 10:10'), findsOneWidget);
      handle.dispose();
      await closeScreen(tester);

      // 영어는 시·분·AM/PM 순서.
      final cEn = await bootScreen(
        tester,
        _opener,
        lang: AppLang.en,
        pro: free,
        overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
      );
      await cEn.read(notificationSettingsProvider.notifier).setReminder(true);
      await _openSettings(tester);
      await _tapVisible(tester, shown('Reminder time'));
      expect(
        tester.getCenter(find.text('PM')).dx,
        greaterThan(tester.getCenter(find.text('00')).dx),
      );
      expect(
        tester.getCenter(find.text('00')).dx,
        greaterThan(tester.getCenter(find.text('9')).dx),
      );
      await closeScreen(tester);
    });

    testWidgets('새 옷 소식 동의 창에서 취소하면 그대로 꺼져 있고, 동의·해제하면 실제 날짜 토스트가 뜬다', (tester) async {
      final bridge = FakeNotifications(
        permission: NotificationPermission.ask,
        answer: NotificationPermission.granted,
      );
      final c = await bootScreen(
        tester,
        _opener,
        pro: free,
        overrides: [
          notificationBridgeProvider.overrideWithValue(bridge),
          diaryClockProvider.overrideWithValue(() => DateTime(2026, 12, 27, 14, 0)),
        ],
      );
      await _openSettings(tester);

      await _tapVisible(tester, shown('새 옷 소식'));
      expect(shown('새 옷 소식을 받을까요?'), findsOneWidget);
      expect(shownContaining('광고성 정보'), findsOneWidget);
      expect(shownContaining('PRO 스페셜'), findsOneWidget);
      expect(shownContaining('오전 10시~오후 8시'), findsOneWidget);
      expect(shownContaining('언제든'), findsOneWidget);

      await tester.tap(shown('취소'));
      await tester.pumpAndSettle();
      expect(c.read(notificationSettingsProvider).news, isFalse);
      expect(bridge.requests, 0);

      await _tapVisible(tester, shown('새 옷 소식'));
      await tester.tap(shown('동의하고 받기'));
      await tester.pumpAndSettle();
      expect(bridge.requests, 1);
      expect(c.read(notificationSettingsProvider).news, isTrue);
      expect(shown('2026년 12월 27일, Aromemo의 새 옷 소식(광고성 정보) 받기에 동의했어요'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await _tapVisible(tester, shown('새 옷 소식'));
      expect(c.read(notificationSettingsProvider).news, isFalse);
      expect(shown('2026년 12월 27일, Aromemo의 새 옷 소식 받기를 그만뒀어요'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('만 14세 미만이면 새 옷 소식 줄이 보이지 않는다', (tester) async {
      final bridge = FakeNotifications(permission: NotificationPermission.granted);
      final c = await bootScreen(
        tester,
        _opener,
        pro: free,
        overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
      );
      await c.read(under14Provider.notifier).set(true);
      await _openSettings(tester);
      expect(shown('알림'), findsOneWidget);
      expect(shown('기록 알림'), findsOneWidget);
      expect(shown('새 옷 소식'), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('supported가 false면 알림 묶음 전체가 숨는다', (tester) async {
      final bridge = FakeNotifications(supported: false);
      await bootScreen(
        tester,
        _opener,
        pro: free,
        overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
      );
      await _openSettings(tester);
      expect(shown('알림'), findsNothing);
      expect(shown('기록 알림'), findsNothing);
      expect(shown('새 옷 소식'), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('알림이 켜져 있어도 ask 상태에서는 막힘 줄이 깜빡이지 않고, denied일 때만 보인다', (tester) async {
      final bridge = _ControlledNotifications()..statusGate = Completer<NotificationPermission>();
      final c = await bootScreen(
        tester,
        _opener,
        pro: free,
        overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
      );
      await c
          .read(sharedPreferencesProvider)
          .setBool(NotificationSettingsController.reminderKey, true);
      c.invalidate(notificationSettingsProvider);
      await _openSettings(tester);
      expect(shown('휴대폰 설정에서 알림이 꺼져 있어요'), findsNothing);

      bridge.statusGate!.complete(NotificationPermission.denied);
      await tester.pumpAndSettle();
      expect(shown('휴대폰 설정에서 알림이 꺼져 있어요'), findsOneWidget);

      await _tapVisible(tester, shown('휴대폰 설정에서 알림이 꺼져 있어요'));
      expect(bridge.settingsOpened, 1);
      await closeScreen(tester);
    });

    testWidgets('휴대폰 설정에서 한 종류만 꺼 두면 그 종류 이름으로 알려 준다', (tester) async {
      for (final (lang, line) in const [
        (AppLang.ko, '휴대폰 설정에서 "살까 말까 알림"만 꺼져 있어요'),
        (AppLang.en, '“Buy-or-skip check-in” is off in phone settings'),
        (AppLang.ja, '端末の設定で「買う？やめる？」のお知らせがオフです'),
      ]) {
        final bridge = FakeNotifications(permission: NotificationPermission.granted)
          ..blocked = {NotificationKind.reask, NotificationKind.reminder};
        final c = await bootScreen(
          tester,
          _opener,
          pro: free,
          lang: lang,
          overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
        );
        await c
            .read(sharedPreferencesProvider)
            .setBool(NotificationSettingsController.reaskKey, true);
        c.invalidate(notificationSettingsProvider);
        await _openSettings(tester);
        await tester.pumpAndSettle();
        expect(shown(line), findsOneWidget, reason: lang.name);
        await _tapVisible(tester, shown(line));
        expect(bridge.settingsOpened, 1);
        await closeScreen(tester);
      }
    });

    testWidgets('정각에 받기는 알림을 켠 사람에게만 보이고, 누르면 휴대폰 설정이 열리며 켜고 오면 바뀐다', (tester) async {
      for (final (lang, title, off, on, late) in const [
        (AppLang.ko, '정각에 받기', '꺼짐', '켜짐', '절전 중'),
        (AppLang.en, 'Right on time', 'Off', 'On', 'saving power'),
        (AppLang.ja, '時間どおりに受け取る', 'オフ', 'オン', '省電力中'),
      ]) {
        final bridge = FakeNotifications(permission: NotificationPermission.granted)..exact = false;
        final c = await bootScreen(
          tester,
          _opener,
          pro: free,
          lang: lang,
          overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
        );
        await _openSettings(tester);
        expect(shown(title), findsNothing, reason: '${lang.name}: 켠 알림이 없음');
        await _tapVisible(tester, shown(notificationKindName(NotificationKind.reask, lang)));
        expect(shown(title), findsOneWidget, reason: lang.name);
        Finder inRow(String text) => find.descendant(
          of: find.ancestor(of: shown(title), matching: find.byType(SettingsRow)),
          matching: find.byWidgetPredicate(
            (w) => w is RichText && plain(w.text.toPlainText()).contains(text),
          ),
        );
        expect(inRow(off), findsOneWidget, reason: lang.name);
        expect(inRow(late), findsOneWidget, reason: lang.name);

        await _tapVisible(tester, shown(title));
        expect(bridge.exactSettingsOpened, 1);
        bridge.exact = true;
        for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pumpAndSettle();
        expect(inRow(on), findsOneWidget, reason: lang.name);
        expect(inRow(late), findsNothing, reason: lang.name);
        expect(c.read(notificationSettingsProvider).exact, isTrue);
        await closeScreen(tester);
      }
    });

    testWidgets('정각에 받기는 물을 것이 없는 휴대폰, 새 옷 소식만 켠 때, 알림이 막힌 때에는 보이지 않는다', (tester) async {
      for (final (why, exact, permission, key) in const [
        ('iPhone·Android 11', null, NotificationPermission.granted, 'reminder_on_v1'),
        ('새 옷 소식만', false, NotificationPermission.granted, 'avatar_news_on_v1'),
        ('알림이 막힘', false, NotificationPermission.denied, 'reminder_on_v1'),
      ]) {
        final bridge = FakeNotifications(permission: permission)..exact = exact;
        final c = await bootScreen(
          tester,
          _opener,
          pro: free,
          overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
        );
        await c.read(sharedPreferencesProvider).setBool(key, true);
        c.invalidate(notificationSettingsProvider);
        await _openSettings(tester);
        expect(c.read(notificationSettingsProvider).any, isTrue, reason: why);
        expect(shown('정각에 받기'), findsNothing, reason: why);
        await closeScreen(tester);
      }
    });

    testWidgets('스위치를 빠르게 두 번 눌러도 요청이 두 번 나가거나 동의 창이 겹치지 않는다', (tester) async {
      final bridge = _ControlledNotifications(
        permission: NotificationPermission.ask,
        answer: NotificationPermission.granted,
      )..requestGate = Completer<void>();
      await bootScreen(
        tester,
        _opener,
        pro: free,
        overrides: [notificationBridgeProvider.overrideWithValue(bridge)],
      );
      await _openSettings(tester);

      final reminder = shown('기록 알림');
      await tester.ensureVisible(reminder);
      await tester.pumpAndSettle();
      await tester.tap(reminder);
      await tester.tap(reminder);
      await tester.pump();
      expect(bridge.requests, 1);
      bridge.requestGate!.complete();
      await tester.pumpAndSettle();

      final news = shown('새 옷 소식');
      await tester.ensureVisible(news);
      await tester.pumpAndSettle();
      final center = tester.getCenter(news);
      await tester.tapAt(center);
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(shown('취소'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      await closeScreen(tester);
    });
  });

  group('새 옷 공개·NEW·홈 점', () {
    testWidgets('공개 전에는 목록과 랜덤에서 빠지되, 지금 입고 있는 것은 그대로 보이고 카테고리가 비지 않는다', (tester) async {
      final (hiddenLook, hiddenHair) = (_newLook, _newHair);
      final looks = AvatarLook.forCategory(LookCategory.daily).length;
      final hairs = HairStyle.forFace(FaceStyle.women.first).length;
      final news = AvatarNews([
        _release(opens: DateTime(2027, 1, 10), looks: {hiddenLook.id}, hairs: {hiddenHair.id}),
      ]);
      final now = DateTime(2026, 12, 27, 12);

      // 다른 옷을 입고 열면 공개 전 옷·머리가 목록에서 빠집니다.
      await bootScreen(
        tester,
        const AvatarEditorScreen(),
        pro: free,
        overrides: [
          diaryClockProvider.overrideWithValue(() => now),
          avatarNewsProvider.overrideWith((_) async => news),
        ],
      );
      await settle(tester, 4);
      // 카테고리별 보기로 전환.
      await tester.tap(find.byKey(const ValueKey('avatar-looks-toggle')));
      await settle(tester, 3);
      // 하나뿐이면 비지 않게 그대로 둡니다.
      expect(shownContaining('${looks > 1 ? looks - 1 : 1}종'), findsOneWidget);

      await tester.tap(shown('헤어'));
      await settle(tester, 3);
      expect(shownContaining('${hairs > 1 ? hairs - 1 : 1}종'), findsOneWidget);
      await closeScreen(tester);

      // 지금 입고 있는 옷·머리는 공개 전이어도 목록에 그대로 보입니다.
      final container = await bootScreen(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(AvatarEditorScreen.route()),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        pro: free,
        overrides: [
          diaryClockProvider.overrideWithValue(() => now),
          avatarNewsProvider.overrideWith((_) async => news),
        ],
      );
      container
          .read(avatarProvider.notifier)
          .save(Avatar(lookId: hiddenLook.id, hairId: hiddenHair.id));
      await tester.tap(find.text('open'));
      await settle(tester, 4);
      expect(shownContaining('$looks종'), findsOneWidget);
      await tester.tap(shown('헤어'));
      await settle(tester, 3);
      expect(shownContaining('$hairs종'), findsOneWidget);
      await closeScreen(tester);

      // 카테고리의 모든 옷이 공개 전이어도 비지 않고, 랜덤도 공개 전 옷·머리를 고르지 않습니다.
      final openLook = AvatarLook.forCategory(LookCategory.office).first.id;
      final openHair = FaceStyle.women.first.firstHair;
      final allOtherFemale = {
        for (final p in AvatarLook.all)
          if (!p.male && p.id != openLook) p.id,
      };
      final allFemaleHairsExceptOne = {
        for (final h in HairStyle.women)
          if (h.id != openHair) h.id,
      };
      final mostlyHidden = AvatarNews([
        _release(
          opens: DateTime(2027, 1, 10),
          looks: allOtherFemale,
          hairs: allFemaleHairsExceptOne,
        ),
      ]);
      await bootScreen(
        tester,
        const AvatarEditorScreen(),
        pro: free,
        overrides: [
          diaryClockProvider.overrideWithValue(() => now),
          avatarNewsProvider.overrideWith((_) async => mostlyHidden),
        ],
      );
      await settle(tester, 4);
      // 데이트룩 카테고리의 모든 옷이 공개 전이어도 폴백으로 비지 않습니다.
      await tester.tap(shown('데이트룩'));
      await settle(tester, 3);
      expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == '_WcPresetCard'),
        findsWidgets,
      );
      expect(shownContaining('${LookCategory.date.label} · '), findsOneWidget);

      // 랜덤을 여러 번 눌러도 공개된 옷·머리만 나옵니다.
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('랜덤').first);
        await settle(tester, 3);
        final stage = tester
            .widgetList<AvatarView>(find.byType(AvatarView))
            .firstWhere((v) => v.ground)
            .avatar;
        expect(stage.lookId, openLook);
        expect(stage.hairId, openHair);
      }
      await closeScreen(tester);
    });

    testWidgets('공개 뒤에는 홈에 점이 보이고, 아바타 화면에 NEW가 맨 앞에 붙으며 연 뒤 점이 사라진다', (tester) async {
      final handle = tester.ensureSemantics();
      final news = AvatarNews([_release(id: 1, opens: DateTime(2026, 12, 20))]);
      final now = DateTime(2026, 12, 27, 12);

      final c = await bootScreen(
        tester,
        const Scaffold(body: HomeScreen()),
        pro: free,
        overrides: [
          diaryClockProvider.overrideWithValue(() => now),
          avatarNewsProvider.overrideWith((_) async => news),
        ],
      );
      await settle(tester, 4);
      expect(find.byKey(const Key('home_avatar_news_dot')), findsOneWidget);
      expect(semanticsNamed(tester, RegExp('새 옷이 있어요')), isNotEmpty);

      // '꾸미기'를 눌러 아바타 화면으로 이동.
      await tester.tap(shown('꾸미기'));
      await settle(tester, 5);
      expect(find.byType(AvatarEditorScreen), findsOneWidget);
      expect(c.read(seenAvatarNewsProvider), 1);

      // 카테고리별 보기에서 새 옷이 맨 앞에 오고 NEW 표시가 붙습니다.
      await tester.tap(find.byKey(const ValueKey('avatar-looks-toggle')));
      await settle(tester, 3);
      expect(find.text('NEW'), findsAtLeastNWidgets(1));
      expect(semanticsNamed(tester, RegExp('새로 나왔어요')), isNotEmpty);
      final newCard = find.ancestor(
        of: find.text('NEW').first,
        matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_WcPresetCard'),
      );
      final firstCard = find
          .byWidgetPredicate((w) => w.runtimeType.toString() == '_WcPresetCard')
          .first;
      expect(tester.getTopLeft(newCard).dx, closeTo(tester.getTopLeft(firstCard).dx, 1));

      // 헤어 탭에서도 새 머리에 NEW 표시가 붙습니다.
      await tester.tap(shown('헤어'));
      await settle(tester, 3);
      expect(find.text('NEW'), findsAtLeastNWidgets(1));

      // 홈으로 돌아오면 점이 사라집니다.
      await tester.binding.handlePopRoute();
      await settle(tester, 4);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byKey(const Key('home_avatar_news_dot')), findsNothing);
      expect(c.read(unseenAvatarNewsProvider), isFalse);
      handle.dispose();
      await closeScreen(tester);
    });
  });

  group('3개 언어 × 작은 폰·폴더블·큰 글자 넘침 없음', () {
    const sizes = {
      'small': Size(320, 568),
      'phone': Size(360, 740),
      'fold_inner': Size(714, 832),
      'flip_cover': Size(340, 330),
    };
    final freshNews = AvatarNews([_release(id: 1, opens: DateTime(2026, 12, 20))]);
    final now = DateTime(2026, 12, 27, 12);

    for (final lang in AppLang.values) {
      for (final MapEntry(key: name, value: size) in sizes.entries) {
        testWidgets('${lang.name} $name (×1, ×2): 설정·시간·동의·아바타·홈에서 넘치거나 한글이 섞이지 않는다', (
          tester,
        ) async {
          for (final text in const [1.0, 2.0]) {
            final bridge = FakeNotifications(permission: NotificationPermission.denied);
            // 정각에 받기 줄까지 함께 볼 때입니다.
            final onTime = FakeNotifications(permission: NotificationPermission.granted)
              ..exact = false;
            final c = await bootScreen(
              tester,
              _opener,
              lang: lang,
              pro: free,
              size: size,
              text: text,
              overrides: [
                notificationBridgeProvider.overrideWithValue(bridge),
                diaryClockProvider.overrideWithValue(() => now),
              ],
            );
            await c
                .read(sharedPreferencesProvider)
                .setBool(NotificationSettingsController.reminderKey, true);
            c.invalidate(notificationSettingsProvider);
            await _openSettings(tester);
            expect(tester.takeException(), isNull, reason: 'settings $name ×$text');

            void checkNoHangul(String stage) {
              if (lang == AppLang.ko) return;
              for (final e in find.byType(RichText).evaluate()) {
                final value = plain((e.widget as RichText).text.toPlainText());
                if (value == '언어 · Language · 言語') continue;
                expect(value, isNot(matches('[가-힣]')), reason: '$stage: $value');
              }
            }

            checkNoHangul('settings $name ×$text');

            // 시간 고르는 창.
            final timeRow = shown(tr('알림 시간', 'Reminder time', 'お知らせの時間'));
            await _tapVisible(tester, timeRow);
            expect(tester.takeException(), isNull, reason: 'time sheet $name ×$text');
            checkNoHangul('time sheet $name ×$text');
            await tester.tap(shown(tr('저장', 'Save', '保存')));
            await tester.pumpAndSettle();

            // 새 옷 동의 창.
            final newsRow = shown(notificationKindName(NotificationKind.news, lang));
            await _tapVisible(tester, newsRow);
            expect(tester.takeException(), isNull, reason: 'news dialog $name ×$text');
            checkNoHangul('news dialog $name ×$text');
            await tester.tap(shown(tr('취소', 'Cancel', 'キャンセル')));
            await tester.pumpAndSettle();
            await closeScreen(tester);

            final d = await bootScreen(
              tester,
              _opener,
              lang: lang,
              pro: free,
              size: size,
              text: text,
              overrides: [notificationBridgeProvider.overrideWithValue(onTime)],
            );
            await d
                .read(sharedPreferencesProvider)
                .setBool(NotificationSettingsController.reminderKey, true);
            d.invalidate(notificationSettingsProvider);
            await _openSettings(tester);
            await tester.ensureVisible(shown(tr('정각에 받기', 'Right on time', '時間どおりに受け取る')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'on time $name ×$text');
            checkNoHangul('on time $name ×$text');
            await closeScreen(tester);

            // 아바타 화면(NEW 표시) + 홈(점).
            await bootScreen(
              tester,
              const Scaffold(body: HomeScreen()),
              lang: lang,
              pro: free,
              size: size,
              text: text,
              overrides: [
                diaryClockProvider.overrideWithValue(() => now),
                avatarNewsProvider.overrideWith((_) async => freshNews),
              ],
            );
            await settle(tester, 4);
            expect(find.byKey(const Key('home_avatar_news_dot')), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'home $name ×$text');
            await closeScreen(tester);

            await bootScreen(
              tester,
              const AvatarEditorScreen(),
              lang: lang,
              pro: free,
              size: size,
              text: text,
              overrides: [
                diaryClockProvider.overrideWithValue(() => now),
                avatarNewsProvider.overrideWith((_) async => freshNews),
              ],
            );
            await settle(tester, 4);
            final toggle = find.byKey(const ValueKey('avatar-looks-toggle'));
            await tester.ensureVisible(toggle);
            await settle(tester, 2);
            await tester.tap(toggle);
            await settle(tester, 3);
            expect(find.text('NEW'), findsAtLeastNWidgets(1));
            expect(tester.takeException(), isNull, reason: 'avatar $name ×$text');
            await closeScreen(tester);
          }
        });
      }
    }
  });
}
