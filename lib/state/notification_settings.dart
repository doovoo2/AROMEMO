import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/notifications.dart';
import '../data/avatar_news.dart';
import '../data/reminder_plan.dart';
import 'providers.dart';

/// 알림 설정. 허용 여부처럼 휴대폰마다 다른 값이라 백업 파일에 넣지 않습니다.
@immutable
class NotificationSettings {
  const NotificationSettings({
    this.reminder = false,
    this.minuteOfDay = defaultReminderMinute,
    this.reask = false,
    this.news = false,
    this.permission = NotificationPermission.ask,
    this.blockedKinds = const {},
    this.exact,
  });

  /// 기록 알림을 켰는지.
  final bool reminder;

  /// 기록 알림 시각(0시부터 센 분).
  final int minuteOfDay;

  /// 샘플을 뿌리고 정한 때에 다시 묻는 알림을 켰는지.
  final bool reask;

  /// 새 옷 소식을 받기로 했는지.
  final bool news;

  bool get any => reminder || reask || news;

  /// 휴대폰의 허용 상태. 아직 확인하기 전이면 [NotificationPermission.ask]입니다.
  final NotificationPermission permission;

  /// 휴대폰 설정에서 종류별로 꺼 둔 것(앱에서 켜지 않은 종류도 들어 있을 수 있음).
  final Set<NotificationKind> blockedKinds;

  /// 정각 알람을 허용했는지. 물을 것이 없는 휴대폰이거나 아직 확인하기 전이면 null입니다.
  final bool? exact;

  /// 정각에 받기를 고를 수 있는지. 시각을 직접 정하는 알림에만 뜻이 있습니다.
  bool get offersExact => exact != null && (reminder || reask) && !blocked;

  bool isOn(NotificationKind kind) => switch (kind) {
    NotificationKind.reminder => reminder,
    NotificationKind.reask => reask,
    NotificationKind.news => news,
  };

  /// 켜 두었지만 휴대폰 설정에서 알림 전체가 막혀 오지 않는 상태.
  bool get blocked => any && permission == NotificationPermission.denied;

  /// 켜 두었지만 휴대폰 설정에서 그 종류만 막혀 오지 않는 것들.
  List<NotificationKind> get blockedOn => blocked
      ? const []
      : [
          for (final kind in NotificationKind.values)
            if (isOn(kind) && blockedKinds.contains(kind)) kind,
        ];

  NotificationSettings copyWith({
    bool? reminder,
    int? minuteOfDay,
    bool? reask,
    bool? news,
    NotificationPermission? permission,
    Set<NotificationKind>? blockedKinds,
    bool? exact,
  }) => NotificationSettings(
    reminder: reminder ?? this.reminder,
    minuteOfDay: minuteOfDay ?? this.minuteOfDay,
    reask: reask ?? this.reask,
    news: news ?? this.news,
    permission: permission ?? this.permission,
    blockedKinds: blockedKinds ?? this.blockedKinds,
    exact: exact ?? this.exact,
  );
}

/// 스위치를 누른 결과. [blocked]는 휴대폰 설정에서 막혀 켜지 못한 것입니다.
enum NotificationToggle { saved, blocked, failed }

class NotificationSettingsController extends Notifier<NotificationSettings> {
  static const reminderKey = 'reminder_on_v1';
  static const minuteKey = 'reminder_minute_v1';
  static const reaskKey = 'reask_on_v1';
  static const newsKey = 'avatar_news_on_v1';

  /// 새 옷 소식에 동의한 때(광고성 정보 수신 동의 기록).
  static const newsAgreedAtKey = 'avatar_news_agreed_at_v1';

  @override
  NotificationSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final minute = prefs.getInt(minuteKey) ?? defaultReminderMinute;
    // 소식을 켜기 전에도 지켜봐야, 켠 뒤에 바뀐 나이 답으로 소식을 끕니다.
    final under14 = ref.watch(under14Provider);
    final settings = NotificationSettings(
      reminder: prefs.getBool(reminderKey) ?? false,
      minuteOfDay: minute >= 0 && minute < 24 * 60 ? minute : defaultReminderMinute,
      reask: prefs.getBool(reaskKey) ?? false,
      news: (prefs.getBool(newsKey) ?? false) && !under14,
    );
    final listener = AppLifecycleListener(
      onResume: () {
        if (state.any) unawaited(refreshPermission());
      },
    );
    ref.onDispose(listener.dispose);
    unawaited(Future.microtask(refreshPermission));
    return settings;
  }

  /// 휴대폰 설정에서 허용을 바꾸고 돌아왔을 때도 부릅니다.
  Future<void> refreshPermission() async {
    if (!ref.mounted) return;
    final bridge = ref.read(notificationBridgeProvider);
    final (permission, kinds, exact) = await (
      bridge.status(),
      bridge.blockedKinds(),
      bridge.exactAllowed(),
    ).wait;
    if (!ref.mounted) return;
    if (state.permission != permission ||
        !setEquals(state.blockedKinds, kinds) ||
        state.exact != exact) {
      state = state.copyWith(permission: permission, blockedKinds: kinds, exact: exact);
    }
  }

  Future<bool> _save(Future<bool> write) async {
    try {
      return await write;
    } catch (_) {
      return false;
    }
  }

  /// 켤 때만 휴대폰의 허용 창을 띄웁니다. 허용하지 않으면 꺼진 채로 둡니다.
  Future<bool> _allowed() async {
    final bridge = ref.read(notificationBridgeProvider);
    final permission = await bridge.request();
    final kinds = await bridge.blockedKinds();
    if (!ref.mounted) return false;
    state = state.copyWith(permission: permission, blockedKinds: kinds);
    return permission == NotificationPermission.granted;
  }

  Future<NotificationToggle> setReminder(bool on) =>
      _set(reminderKey, on, () => state.copyWith(reminder: on));

  Future<NotificationToggle> setReask(bool on) =>
      _set(reaskKey, on, () => state.copyWith(reask: on));

  Future<NotificationToggle> _set(String key, bool on, NotificationSettings Function() next) async {
    if (on && !await _allowed()) return NotificationToggle.blocked;
    if (!await _save(ref.read(sharedPreferencesProvider).setBool(key, on))) {
      return NotificationToggle.failed;
    }
    if (ref.mounted) state = next();
    return NotificationToggle.saved;
  }

  Future<NotificationToggle> setMinuteOfDay(int minute) async {
    if (!await _save(ref.read(sharedPreferencesProvider).setInt(minuteKey, minute))) {
      return NotificationToggle.failed;
    }
    if (ref.mounted) state = state.copyWith(minuteOfDay: minute);
    return NotificationToggle.saved;
  }

  /// 켜기 전에 화면에서 광고성 정보 수신에 동의를 받아야 합니다.
  Future<NotificationToggle> setNews(bool on) async {
    if (on && (ref.read(under14Provider) || !await _allowed() || ref.read(under14Provider))) {
      return NotificationToggle.blocked;
    }
    final prefs = ref.read(sharedPreferencesProvider);
    final saved = await _save(() async {
      if (on) {
        final now = ref.read(diaryClockProvider)();
        if (!await prefs.setString(newsAgreedAtKey, now.toIso8601String())) return false;
      } else {
        await prefs.remove(newsAgreedAtKey);
      }
      return prefs.setBool(newsKey, on);
    }());
    if (!saved) return NotificationToggle.failed;
    if (ref.mounted) state = state.copyWith(news: on);
    return NotificationToggle.saved;
  }
}

final notificationSettingsProvider =
    NotifierProvider<NotificationSettingsController, NotificationSettings>(
      NotificationSettingsController.new,
    );

/// 앱에 들어 있는 새 옷 소식.
final avatarNewsProvider = FutureProvider<AvatarNews>((_) async {
  try {
    return AvatarNews.parse(await rootBundle.loadString(AvatarNews.asset));
  } catch (_) {
    return AvatarNews.none;
  }
});

/// 아바타 화면에서 이미 본 새 소식의 id.
class SeenAvatarNewsController extends Notifier<int> {
  static const _key = 'avatar_news_seen_v1';

  @override
  int build() => ref.watch(sharedPreferencesProvider).getInt(_key) ?? 0;

  /// 아바타 화면을 열면 부릅니다.
  Future<void> markSeen() async {
    final news = ref.read(avatarNewsProvider).value ?? AvatarNews.none;
    final id = news.freshId(ref.read(diaryClockProvider)());
    if (id <= state) return;
    state = id;
    try {
      await ref.read(sharedPreferencesProvider).setInt(_key, id);
    } catch (_) {
      // 저장하지 못하면 다음에 점이 한 번 더 보일 뿐입니다.
    }
  }
}

final seenAvatarNewsProvider = NotifierProvider<SeenAvatarNewsController, int>(
  SeenAvatarNewsController.new,
);

/// 홈의 '꾸미기'에 점을 보일지.
final unseenAvatarNewsProvider = Provider<bool>((ref) {
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
  final news = ref.watch(avatarNewsProvider).value ?? AvatarNews.none;
  return news.freshId(ref.watch(diaryClockProvider)()) > ref.watch(seenAvatarNewsProvider);
});

/// 예약을 하나씩 차례로 보냅니다. 기다리는 동안 바뀌면 마지막 것만 보냅니다.
class _ScheduleQueue {
  _ScheduleQueue(this._send);

  final Future<bool> Function(Map<String, Object?> plan) _send;
  String? _sent;
  ({String signature, Map<String, Object?> plan, void Function() done})? _next;
  bool _busy = false;

  /// [done]은 보냈고 뒤에 기다리는 것이 없을 때만 부릅니다.
  Future<void> add(String signature, Map<String, Object?> plan, void Function() done) async {
    _next = (signature: signature, plan: plan, done: done);
    if (_busy) return;
    _busy = true;
    try {
      for (var next = _next; next != null; next = _next) {
        _next = null;
        if (next.signature == _sent) continue;
        final ok = await _send(next.plan);
        // 실패하면 다음에 앱으로 돌아왔을 때 다시 보냅니다.
        _sent = ok ? next.signature : null;
        if (ok && _next == null) next.done();
      }
    } finally {
      _busy = false;
    }
  }
}

final _scheduleQueueProvider = Provider<_ScheduleQueue>(
  (ref) => _ScheduleQueue(ref.watch(notificationBridgeProvider).schedule),
);

/// 기록·설정·언어가 바뀌거나 앱으로 돌아올 때 알림을 다시 예약합니다. 앱이 켜져 있는 동안 지켜봅니다.
final notificationSchedulerProvider = Provider<void>((ref) {
  final bridge = ref.watch(notificationBridgeProvider);
  if (!bridge.supported) return;
  final prefs = ref.watch(sharedPreferencesProvider);
  final (reminder, minute, reaskOn, newsOn, exact) = ref.watch(
    notificationSettingsProvider.select(
      (s) => (s.reminder, s.minuteOfDay, s.reask, s.news, s.exact == true),
    ),
  );
  final on = reminder || reaskOn || newsOn;
  // 한 번도 켜지 않은 사람에게는 아무 일도 하지 않습니다.
  const usedKey = 'notifications_scheduled_v1';
  if (!on && prefs.getBool(usedKey) != true) return;
  // 보내기 전에 적어 둬야, 첫 예약이 끝나기 전에 끄더라도 지우는 요청이 나갑니다.
  if (on) unawaited(prefs.setBool(usedKey, true).catchError((_) => false));

  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
  final news = ref.watch(avatarNewsProvider);
  if (news.isLoading) return;
  final lang = ref.watch(appLangProvider);
  final clock = ref.watch(diaryClockProvider);
  // 앱을 켜 둔 채 자정을 넘기면 '오늘'도 바뀌므로, 기록이 바뀔 때마다 날짜부터 다시 봅니다.
  final (_, loggedToday) = ref.watch(
    logsProvider.select((logs) {
      final now = clock(), today = DateTime(now.year, now.month, now.day);
      return (
        today,
        logs.any((log) {
          final at = log.sprayedAt;
          return DateTime(at.year, at.month, at.day) == today;
        }),
      );
    }),
  );
  final now = clock();
  final bundled = news.value ?? AvatarNews.none;
  final plan = {
    'items': [
      if (reminder)
        for (final item in planReminders(
          now: now,
          minuteOfDay: minute,
          loggedToday: loggedToday,
          lang: lang,
        ))
          item.toMap(),
      if (reaskOn)
        for (final item in planReasks(
          now: now,
          logs: ref.watch(logsProvider),
          bottles: ref.watch(bottleSettingsProvider),
          lang: lang,
          dismissed: ref.watch(wearCheckDismissedProvider),
        ))
          item.toMap(),
      if (newsOn)
        for (final item in bundled.plan(now, lang)) item.toMap(),
    ],
    'channels': {
      for (final kind in NotificationKind.values) kind.name: notificationKindName(kind, lang),
    },
    'news': {
      'enabled': newsOn,
      'lang': lang.name,
      'known': bundled.known,
      'adPrefix': newsAdPrefix(lang),
      'offHint': newsOffHint(lang),
    },
  };
  // 알림이 온 뒤에 기록하거나 답하면 예약 목록은 그대로지만, 떠 있는 알림을 치워야 해 다시 보냅니다.
  final asking = reaskOn ? ref.watch(pendingWearCheckProvider)?.id : null;
  // 정각 알람을 막 허용했으면 같은 목록이라도 정각으로 다시 걸어야 합니다.
  final signature = '$loggedToday $asking $exact ${jsonEncode(plan)}';
  unawaited(
    ref.read(_scheduleQueueProvider).add(signature, plan, () {
      if (!on) unawaited(prefs.setBool(usedKey, false).catchError((_) => false));
    }),
  );
});

/// 휴대폰 설정에 보이는 알림 종류 이름이자 앱 설정의 제목.
String notificationKindName(NotificationKind kind, AppLang lang) => switch (kind) {
  NotificationKind.reminder => switch (lang) {
    AppLang.ko => '기록 알림',
    AppLang.en => 'Diary reminder',
    AppLang.ja => '記録のお知らせ',
  },
  NotificationKind.reask => switch (lang) {
    AppLang.ko => '살까 말까 알림',
    AppLang.en => 'Buy-or-skip check-in',
    AppLang.ja => '「買う？やめる？」のお知らせ',
  },
  NotificationKind.news => switch (lang) {
    AppLang.ko => '새 옷 소식',
    AppLang.en => 'New outfit news',
    AppLang.ja => '新しい服のお知らせ',
  },
};
