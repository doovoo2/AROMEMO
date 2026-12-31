import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/data/avatar_news.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/reminder_plan.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/sample_verdict.dart';
import 'package:fragrance_diary/state/notification_settings.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_notifications.dart';

final _korean = RegExp('[가-힣]');

AvatarRelease _release(int id, DateTime opens) => AvatarRelease(
  id: id,
  opens: opens,
  looks: {'look$id'},
  hairs: {'hair$id'},
  title: const {AppLang.ko: '여름 옷이 도착했어요', AppLang.en: 'Summer outfits', AppLang.ja: '夏の服です'},
  body: const {AppLang.ko: '입어 보세요.', AppLang.en: 'Try them on.', AppLang.ja: '着てみてください。'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('기록 알림 계획', () {
    List<PlannedNotification> plan(
      DateTime now, {
      int minute = 21 * 60,
      bool logged = false,
      AppLang lang = AppLang.ko,
    }) => planReminders(now: now, minuteOfDay: minute, loggedToday: logged, lang: lang);

    test('오늘부터 14일치를 고른 시각에 하나씩 잡는다', () {
      final items = plan(DateTime(2026, 12, 27, 12, 30));
      expect(items, hasLength(reminderDays));
      expect(items.first.at, '2026-12-27T21:00');
      expect(items.first.key, 'reminder-20261227');
      expect(items.last.at, '2027-01-09T21:00');
      expect(items.map((i) => i.key).toSet(), hasLength(items.length));
    });

    test('오늘 이미 기록했거나 시각이 지났으면 내일부터 잡는다', () {
      expect(plan(DateTime(2026, 12, 27, 12), logged: true).first.at, '2026-12-28T21:00');
      expect(plan(DateTime(2026, 12, 27, 21)).first.at, '2026-12-28T21:00');
      expect(plan(DateTime(2026, 12, 27, 20, 59)).first.at, '2026-12-27T21:00');
      expect(plan(DateTime(2026, 12, 27, 23, 59)).last.at, '2027-01-09T21:00');
    });

    test('자정과 한 자리 시각도 두 자리로 적는다', () {
      expect(plan(DateTime(2026, 3, 4, 5), minute: 0).first.at, '2026-03-05T00:00');
      expect(plan(DateTime(2026, 3, 4, 5), minute: 6 * 60 + 5).first.at, '2026-03-04T06:05');
    });

    test('같은 날은 언어만 다르고 이웃한 날은 문구가 다르다', () {
      for (final lang in AppLang.values) {
        final items = plan(DateTime(2026, 12, 27, 12), lang: lang);
        for (var i = 1; i < items.length; i++) {
          expect(items[i].title, isNot(items[i - 1].title));
        }
      }
    });

    test('문구는 3개 언어가 있고, 재촉하거나 한국어가 섞이지 않는다', () {
      for (final text in reminderTexts) {
        for (final map in [text.title, text.body]) {
          expect(map.keys.toSet(), AppLang.values.toSet());
          expect(map[AppLang.en], isNot(contains(_korean)));
          expect(map[AppLang.ja], isNot(contains(_korean)));
          for (final value in map.values) {
            expect(value, isNot(matches(RegExp('연속|끊|streak|連続|途切|!|！', caseSensitive: false))));
          }
        }
        for (final value in text.title.values) {
          expect(value.length, lessThanOrEqualTo(40), reason: value);
        }
      }
    });
  });

  group('새 옷 소식', () {
    final news = AvatarNews([_release(1, DateTime(2027, 3, 1)), _release(2, DateTime(2027, 6, 1))]);

    test('공개일 0시부터 보이고, 30일 동안 새것으로 표시한다', () {
      expect(news.hiddenLooks(DateTime(2027, 5, 31, 23, 59)), {'look2'});
      expect(news.hiddenHairs(DateTime(2027, 5, 31, 23, 59)), {'hair2'});
      expect(news.hiddenLooks(DateTime(2027, 6, 1)), isEmpty);
      expect(news.freshLooks(DateTime(2027, 6, 1)), {'look2'});
      expect(news.freshLooks(DateTime(2027, 6, 30, 23, 59)), {'look2'});
      expect(news.freshLooks(DateTime(2027, 7, 1)), isEmpty);
      expect(news.freshId(DateTime(2027, 6, 1)), 2);
      expect(news.freshId(DateTime(2027, 5, 1)), 0);
      expect(news.known, 2);
    });

    test('앞으로 공개할 것만 오전 11시에 알린다', () {
      expect(news.plan(DateTime(2027, 5, 1), AppLang.ko).single.at, '2027-06-01T11:00');
      expect(news.plan(DateTime(2027, 5, 31, 23, 59), AppLang.ko).single.key, 'news-2');
      expect(news.plan(DateTime(2027, 6, 1), AppLang.ko), isEmpty);
    });

    test('한국어에만 제목과 본문에 광고 표시를, 본문 끝에 끄는 방법을 붙인다', () {
      final ko = news.plan(DateTime(2027, 5, 1), AppLang.ko).single;
      expect(ko.title, startsWith('(광고) '));
      expect(ko.body, allOf(startsWith('(광고) '), contains('끄기: 앱 설정 > 알림')));
      for (final lang in [AppLang.en, AppLang.ja]) {
        final item = news.plan(DateTime(2027, 5, 1), lang).single;
        expect('${item.title}${item.body}', isNot(contains(_korean)));
      }
    });

    test('틀린 파일이나 항목은 건너뛴다', () {
      expect(AvatarNews.parse('').releases, isEmpty);
      expect(AvatarNews.parse('[]').releases, isEmpty);
      expect(AvatarNews.parse('{"releases": 3}').releases, isEmpty);
      const good =
          '{"id": 2, "opens": "2027-06-01", "looks": ["a"], "hairs": [], '
          '"title": {"ko": "가", "en": "a", "ja": "あ"}, "body": {"ko": "가", "en": "a", "ja": "あ"}}';
      final parsed = AvatarNews.parse(
        '{"releases": [$good, 1, {"id": 1}, '
        '${good.replaceFirst('2027-06-01', 'soon')}, ${good.replaceFirst('"ja": "あ"', '"ja": ""')}]}',
      );
      expect(parsed.releases.single.id, 2);
      expect(parsed.releases.single.opens, DateTime(2027, 6));
    });
  });

  group('살까 말까 알림', () {
    const id = 'sample_perfume';
    const samples = {id: BottleSetting(kind: BottleKind.sample)};
    SprayLog wear(DateTime at, {int? after = 90, WearCheck? check}) => SprayLog(
      id: at.toIso8601String(),
      perfumeId: id,
      sprayedAt: at,
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 1},
      check: check,
      askAfterMinutes: after,
    );
    List<PlannedNotification> plan(
      List<SprayLog> logs,
      DateTime now, {
      Map<String, BottleSetting> bottles = samples,
      AppLang lang = AppLang.ko,
      String? dismissed,
    }) => planReasks(now: now, logs: logs, bottles: bottles, lang: lang, dismissed: {?dismissed});

    test('샘플마다 정한 때에 한 번, 그때 다시 묻기 카드가 뜨는 기록만 알린다', () {
      final at = DateTime(2026, 12, 27, 13, 10, 50);
      final log = wear(at);
      final item = plan([log], at).single;
      expect(item.at, '2026-12-27T14:40');
      expect(item.kind, NotificationKind.reask);
      expect(pendingWearCheck([log], samples, DateTime.parse(item.at))?.id, log.id);

      expect(plan([wear(at, after: null)], at), isEmpty, reason: '시간을 정하지 않은 기록은 홈에서만');
      expect(plan([log], at.add(const Duration(hours: 3))), isEmpty, reason: '지난 것');
      expect(plan([log], at, bottles: const {}), isEmpty, reason: '본품');
      expect(plan([log], at, dismissed: log.id), isEmpty, reason: '닫은 질문');
      final answered = wear(
        at,
        check: WearCheck(stay: ScentStay.soft, again: WearAgain.yes, answeredAt: at),
      );
      expect(plan([answered], at), isEmpty, reason: '이미 답함');
    });

    test('직접 정한 시간이라 밤이어도 그대로 알린다', () {
      final late = wear(DateTime(2026, 12, 31, 23, 30));
      expect(plan([late], late.sprayedAt).single.at, '2027-01-01T01:00');
      final day = wear(DateTime(2026, 12, 31, 23, 30), after: 24 * 60);
      expect(plan([day], day.sprayedAt).single.at, '2027-01-01T23:30');
    });

    test('시각이 붙어 있어도 기록마다 하나씩 알린다', () {
      final start = DateTime(2026, 12, 27, 10);
      List<String> times(List<int> minutes) => [
        for (final item in plan([
          for (final m in minutes) wear(start.add(Duration(minutes: m))),
        ], start.add(const Duration(hours: 1))))
          item.at,
      ];
      // 12-27 갤럭시: 1분 안에 샘플 여러 개를 뿌렸더니 마지막 하나만 울렸습니다.
      expect(times([0, 4, 8]), ['2026-12-27T11:30', '2026-12-27T11:34', '2026-12-27T11:38']);
      expect(times([0, 20, 40]), ['2026-12-27T11:30', '2026-12-27T11:50', '2026-12-27T12:10']);
      expect(times([0, 20, 40, 60]), hasLength(3), reason: '세 번까지만 묻는다');
    });

    test('뿌린 때를 똑같이 적은 두 기록도 따로 예약되고, 누르면 어느 기록인지 안다', () {
      final at = DateTime(2026, 12, 27, 13);
      final logs = [
        for (final (i, after) in [10, 10, 30].indexed)
          SprayLog(
            id: 'log-$i',
            perfumeId: id,
            sprayedAt: at,
            occasion: Occasion.goingOut,
            points: const {BodyPart.wristL: 1},
            askAfterMinutes: after,
          ),
      ];
      final items = plan(logs, at);
      expect([for (final item in items) item.key], ['reask-log-0', 'reask-log-1', 'reask-log-2']);
      expect(NotificationTaps.parse(items[1].key), (kind: NotificationKind.reask, logId: 'log-1'));
      expect(NotificationTaps.parse('reminder-20261227'), (
        kind: NotificationKind.reminder,
        logId: null,
      ));
      expect(NotificationTaps.parse('other-1'), isNull);
      expect(NotificationTaps.parse(null), isNull);
    });

    test('여러 개가 와도 구별되게 뿌린 시각을 적는다', () {
      final log = wear(DateTime(2026, 12, 27, 15, 26));
      String body(AppLang lang) => plan([log], log.sprayedAt, lang: lang).single.body;
      expect(body(AppLang.ko), startsWith('오후 3:26에 뿌린 샘플이에요.'));
      expect(body(AppLang.en), startsWith('You sprayed it at 3:26 PM.'));
      expect(body(AppLang.ja), startsWith('午後 3:26につけたサンプルです。'));
      final late = wear(DateTime(2026, 12, 27, 23, 30));
      expect(plan([late], late.sprayedAt).single.body, startsWith('어제 오후 11:30에 뿌린'));
    });

    test('잠금 화면에 향수 이름이 나오지 않고, 영어·일본어에 한국어가 없다', () {
      final log = wear(DateTime(2026, 12, 27, 23, 30));
      for (final lang in AppLang.values) {
        final item = plan([log], log.sprayedAt, lang: lang).single;
        expect('${item.title}${item.body}', isNot(contains(id)));
        if (lang != AppLang.ko) expect('${item.title}${item.body}', isNot(contains(_korean)));
      }
    });
  });

  group('예약', () {
    late SharedPreferences prefs;
    late FakeNotifications bridge;
    var now = DateTime(2026, 12, 27, 12);

    Future<ProviderContainer> boot(
      Map<String, Object> values, {
      AvatarNews news = AvatarNews.none,
      NotificationPermission permission = NotificationPermission.granted,
    }) async {
      SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko', ...values});
      prefs = await SharedPreferences.getInstance();
      bridge = FakeNotifications(permission: permission);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          notificationBridgeProvider.overrideWithValue(bridge),
          diaryClockProvider.overrideWithValue(() => now),
          avatarNewsProvider.overrideWith((_) async => news),
        ],
      );
      addTearDown(container.dispose);
      container.listen(notificationSchedulerProvider, (_, _) {});
      await pumpEventQueue();
      return container;
    }

    SprayLog log(DateTime at) => SprayLog(
      id: 'l${at.microsecondsSinceEpoch}',
      perfumeId: sampleCatalog.first.id,
      sprayedAt: at,
      occasion: Occasion.beforeWork,
      points: const {BodyPart.wristL: 1},
    );

    setUp(() => now = DateTime(2026, 12, 27, 12));

    test('켜지 않은 사람에게는 휴대폰에 아무것도 보내지 않는다', () async {
      final container = await boot({});
      container.read(logsProvider.notifier).add(log(now));
      await pumpEventQueue();
      expect(bridge.plans, isEmpty);
      expect(bridge.requests, 0);
    });

    test('켜면 묻고 예약하며, 기록하면 오늘을 빼고, 끄면 모두 지운다', () async {
      final container = await boot({}, permission: NotificationPermission.ask);
      final settings = container.read(notificationSettingsProvider.notifier);
      expect(await settings.setReminder(true), NotificationToggle.saved);
      await pumpEventQueue();
      expect(bridge.requests, 1);
      expect(bridge.lastItems, hasLength(14));
      expect(bridge.lastItems.first['at'], '2026-12-27T21:00');

      container.read(logsProvider.notifier).add(log(now));
      await pumpEventQueue();
      expect(bridge.lastItems.first['at'], '2026-12-28T21:00');

      await settings.setMinuteOfDay(8 * 60 + 30);
      await pumpEventQueue();
      expect(bridge.lastItems.first['at'], '2026-12-28T08:30');

      await settings.setReminder(false);
      await pumpEventQueue();
      expect(bridge.lastItems, isEmpty);
      final sent = bridge.plans.length;
      container.invalidate(notificationSchedulerProvider);
      await pumpEventQueue();
      expect(bridge.plans, hasLength(sent), reason: '모두 지운 뒤에는 다시 보내지 않는다');
    });

    test('처음 켠 예약이 끝나기 전에 꺼도, 휴대폰에 남은 예약을 지운다', () async {
      final container = await boot({});
      final settings = container.read(notificationSettingsProvider.notifier);
      bridge.scheduleGate = Completer();
      await settings.setReminder(true);
      await pumpEventQueue();
      expect(bridge.lastItems, hasLength(14));
      await settings.setReminder(false);
      await pumpEventQueue();
      bridge.scheduleGate!.complete();
      await pumpEventQueue();
      expect(bridge.lastItems, isEmpty);
    });

    test('예약을 지우는 사이 다시 켜도, 그 뒤에 끄면 또 지운다', () async {
      final container = await boot({NotificationSettingsController.reminderKey: true});
      final settings = container.read(notificationSettingsProvider.notifier);
      bridge.scheduleGate = Completer();
      await settings.setReminder(false);
      await pumpEventQueue();
      await settings.setReminder(true);
      await pumpEventQueue();
      final gate = bridge.scheduleGate!;
      bridge.scheduleGate = null;
      gate.complete();
      await pumpEventQueue();
      expect(bridge.lastItems, hasLength(14));
      await settings.setReminder(false);
      await pumpEventQueue();
      expect(bridge.lastItems, isEmpty);
    });

    test('켠 뒤 휴대폰 설정에서 막고 돌아오면 바로 안다', () async {
      final container = await boot({});
      await container.read(notificationSettingsProvider.notifier).setReminder(true);
      await pumpEventQueue();
      bridge.permission = NotificationPermission.denied;
      final binding = TestWidgetsFlutterBinding.instance;
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      await pumpEventQueue();
      expect(container.read(notificationSettingsProvider).blocked, isTrue);
    });

    test('알림이 온 뒤에 기록하면 떠 있는 알림을 치우도록 한 번 더 보낸다', () async {
      now = DateTime(2026, 12, 27, 21, 30);
      final container = await boot({NotificationSettingsController.reminderKey: true});
      expect(bridge.plans, hasLength(1));
      container.read(logsProvider.notifier).add(log(now));
      await pumpEventQueue();
      expect(bridge.plans, hasLength(2));
    });

    test('살까 말까 알림을 켜면 샘플을 뿌린 뒤 예약하고, 답하면 떠 있는 알림을 치운다', () async {
      final container = await boot({NotificationSettingsController.reaskKey: true});
      container
          .read(bottleSettingsProvider.notifier)
          .set(sampleCatalog.first.id, const BottleSetting(kind: BottleKind.sample));
      final logs = container.read(logsProvider.notifier);
      final wear = log(now).withAskAfter(120);
      logs.add(wear);
      await pumpEventQueue();
      expect(bridge.lastItems.single['at'], '2026-12-27T14:00');
      expect(bridge.lastItems.single['kind'], 'reask');

      now = DateTime(2026, 12, 27, 14, 5);
      container
        ..invalidate(openWearChecksProvider)
        ..invalidate(notificationSchedulerProvider);
      await pumpEventQueue();
      expect(bridge.lastItems, isEmpty);
      final sent = bridge.plans.length;
      await logs.saveWearCheck(
        wear.id,
        WearCheck(stay: ScentStay.soft, again: WearAgain.yes, answeredAt: now),
      );
      await pumpEventQueue();
      expect(bridge.plans.length, greaterThan(sent));

      await container.read(notificationSettingsProvider.notifier).setReask(false);
      await pumpEventQueue();
      expect(prefs.getBool(NotificationSettingsController.reaskKey), isFalse);
    });

    test('같은 내용은 다시 보내지 않고, 실패했으면 다시 보낸다', () async {
      final container = await boot({NotificationSettingsController.reminderKey: true});
      container.invalidate(notificationSchedulerProvider);
      await pumpEventQueue();
      expect(bridge.plans, hasLength(1));

      bridge.scheduleOk = false;
      await container.read(notificationSettingsProvider.notifier).setMinuteOfDay(600);
      await pumpEventQueue();
      expect(bridge.plans, hasLength(2));
      bridge.scheduleOk = true;
      container.invalidate(notificationSchedulerProvider);
      await pumpEventQueue();
      expect(bridge.plans, hasLength(3));
    });

    test('휴대폰 설정에서 정각 알람을 허용하면, 같은 내용이라도 정각으로 다시 걸게 한 번 더 보낸다', () async {
      final container = await boot({NotificationSettingsController.reminderKey: true});
      final controller = container.read(notificationSettingsProvider.notifier);
      expect(container.read(notificationSettingsProvider).offersExact, isFalse);
      bridge.exact = false;
      await controller.refreshPermission();
      await pumpEventQueue();
      expect(container.read(notificationSettingsProvider).offersExact, isTrue);
      expect(bridge.plans, hasLength(1), reason: '걸 수 있는 알람은 그대로');

      bridge.exact = true;
      await controller.refreshPermission();
      await pumpEventQueue();
      expect(bridge.plans, hasLength(2));
      expect(bridge.plans.last, bridge.plans.first);
    });

    test('허용하지 않으면 꺼진 채로 둔다', () async {
      final container = await boot({}, permission: NotificationPermission.denied);
      final settings = container.read(notificationSettingsProvider.notifier);
      expect(await settings.setReminder(true), NotificationToggle.blocked);
      expect(await settings.setNews(true), NotificationToggle.blocked);
      final state = container.read(notificationSettingsProvider);
      expect((state.reminder, state.news), (false, false));
      expect(prefs.getBool(NotificationSettingsController.reminderKey), isNull);
      expect(bridge.plans, isEmpty);
    });

    test('새 옷 소식은 동의한 때를 남기고, 끄면 지운다', () async {
      final container = await boot({}, news: AvatarNews([_release(3, DateTime(2027, 6, 1))]));
      final settings = container.read(notificationSettingsProvider.notifier);
      expect(await settings.setNews(true), NotificationToggle.saved);
      await pumpEventQueue();
      expect(
        prefs.getString(NotificationSettingsController.newsAgreedAtKey),
        now.toIso8601String(),
      );
      expect(bridge.lastItems.single['key'], 'news-3');
      expect(bridge.plans.last['news'], {
        'enabled': true,
        'lang': 'ko',
        'known': 3,
        'adPrefix': '(광고) ',
        'offHint': ' (끄기: 앱 설정 > 알림)',
      });
      await settings.setNews(false);
      await pumpEventQueue();
      expect(prefs.getString(NotificationSettingsController.newsAgreedAtKey), isNull);
      expect((bridge.plans.last['news']! as Map)['enabled'], isFalse);
    });

    test('만 14세 미만 표시가 있으면 새 옷 소식을 보내지 않는다', () async {
      final container = await boot({
        NotificationSettingsController.newsKey: true,
        Under14Controller.storageKey: true,
      }, news: AvatarNews([_release(3, DateTime(2027, 6, 1))]));
      expect(container.read(notificationSettingsProvider).news, isFalse);
      expect(bridge.plans, isEmpty);
      expect(
        await container.read(notificationSettingsProvider.notifier).setNews(true),
        NotificationToggle.blocked,
      );
    });

    test('새 옷 소식을 켠 뒤 만 14세 미만으로 답하면 예약도 지운다', () async {
      final container = await boot({}, news: AvatarNews([_release(3, DateTime(2027, 6, 1))]));
      await container.read(notificationSettingsProvider.notifier).setNews(true);
      await pumpEventQueue();
      expect(bridge.lastItems, hasLength(1));
      await container.read(under14Provider.notifier).set(true);
      await pumpEventQueue();
      expect(container.read(notificationSettingsProvider).news, isFalse);
      expect(bridge.lastItems, isEmpty);
      expect((bridge.plans.last['news']! as Map)['enabled'], isFalse);
    });

    test('저장된 시각이 틀리면 기본 시각을 쓴다', () async {
      final container = await boot({NotificationSettingsController.minuteKey: 5000});
      expect(container.read(notificationSettingsProvider).minuteOfDay, defaultReminderMinute);
    });

    test('본 소식은 홈의 점이 사라진다', () async {
      now = DateTime(2027, 6, 2);
      final container = await boot({}, news: AvatarNews([_release(3, DateTime(2027, 6, 1))]));
      await container.read(avatarNewsProvider.future);
      expect(container.read(unseenAvatarNewsProvider), isTrue);
      await container.read(seenAvatarNewsProvider.notifier).markSeen();
      expect(container.read(unseenAvatarNewsProvider), isFalse);
    });
  });
}
