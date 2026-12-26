part of 'providers.dart';

/// 기록과 함께 내보내지 않는 기기별 상태입니다.
final diaryClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

void _refreshOnResume(Ref ref) {
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
}

bool canOpenVerdict(ProState pro, Set<String> opened, String perfumeId) =>
    pro.isPro || opened.contains(perfumeId) || opened.length < kFreeVerdicts;

class OpenedVerdictsController extends Notifier<Set<String>> {
  static const _key = 'opened_verdicts_v1';

  @override
  Set<String> build() => Set.unmodifiable({
    ...?ref.watch(sharedPreferencesProvider).getStringList(_key)?.map(currentPerfumeId),
  });

  /// 열기 버튼에서는 권한만 확인하고 결과 화면이 실제로 보일 때 부릅니다.
  Future<bool> markOpened(String perfumeId) async {
    if (state.contains(perfumeId)) return true;
    if (!canOpenVerdict(ref.read(proProvider), state, perfumeId)) return false;
    // 동시에 여러 결과를 열어도 한도를 넘기지 않도록 먼저 반영합니다.
    state = Set.unmodifiable({...state, perfumeId});
    return _savePreference(ref.read(sharedPreferencesProvider).setStringList(_key, state.toList()));
  }
}

final openedVerdictsProvider = NotifierProvider<OpenedVerdictsController, Set<String>>(
  OpenedVerdictsController.new,
);

Future<bool> _savePreference(Future<bool> write) async {
  try {
    return await write;
  } catch (_) {
    // 안내 설정을 쓰지 못해도 일기나 이미 저장한 백업을 실패로 처리하지 않습니다.
    return false;
  }
}

class WearCheckDismissedController extends Notifier<String?> {
  static const _key = 'wear_check_dismissed_v1';

  @override
  String? build() => ref.watch(sharedPreferencesProvider).getString(_key);

  Future<bool> dismiss(String logId) {
    state = logId;
    return _savePreference(ref.read(sharedPreferencesProvider).setString(_key, logId));
  }
}

final wearCheckDismissedProvider = NotifierProvider<WearCheckDismissedController, String?>(
  WearCheckDismissedController.new,
);

final pendingWearCheckProvider = Provider<SprayLog?>((ref) {
  _refreshOnResume(ref);
  return pendingWearCheck(
    ref.watch(logsProvider),
    ref.watch(bottleSettingsProvider),
    ref.watch(diaryClockProvider)(),
    dismissedLogId: ref.watch(wearCheckDismissedProvider),
  );
});

class LastBackupAtController extends Notifier<DateTime?> {
  static const storageKey = 'last_backup_at_v1';

  @override
  DateTime? build() =>
      DateTime.tryParse(ref.watch(sharedPreferencesProvider).getString(storageKey) ?? '');

  /// 파일 저장을 확인한 뒤, 파일에 실제로 포함된 기록 기준 시각을 남깁니다.
  Future<bool> record(DateTime at) async {
    final saved = await _savePreference(
      ref.read(sharedPreferencesProvider).setString(storageKey, at.toIso8601String()),
    );
    if (saved && ref.mounted) state = at;
    return saved;
  }
}

final lastBackupAtProvider = NotifierProvider<LastBackupAtController, DateTime?>(
  LastBackupAtController.new,
);

class BackupReminderDismissedAtController extends Notifier<DateTime?> {
  static const _key = 'backup_reminder_dismissed_at_v1';

  @override
  DateTime? build() =>
      DateTime.tryParse(ref.watch(sharedPreferencesProvider).getString(_key) ?? '');

  Future<bool> dismiss() {
    final now = ref.read(diaryClockProvider)();
    state = now;
    return _savePreference(
      ref.read(sharedPreferencesProvider).setString(_key, now.toIso8601String()),
    );
  }
}

final backupReminderDismissedAtProvider =
    NotifierProvider<BackupReminderDismissedAtController, DateTime?>(
      BackupReminderDismissedAtController.new,
    );

final backupReminderProvider = Provider<bool>((ref) {
  _refreshOnResume(ref);
  final logs = ref.watch(logsProvider);
  if (logs.length < 10) return false;
  final now = ref.watch(diaryClockProvider)();
  final last = ref.watch(lastBackupAtProvider);
  final dismissed = ref.watch(backupReminderDismissedAtProvider);
  bool due(DateTime? at) => at == null || now.difference(at) >= const Duration(days: 30);
  // 별도 작성 시각이 없어 뿌린 시각을 기준으로 합니다. 백업 전 날짜로 옮긴 기록은 제외됩니다.
  return due(last) && due(dismissed) && (last == null || logs.first.sprayedAt.isAfter(last));
});

class LoginNudgeClosedController extends Notifier<bool> {
  static const _key = 'login_nudge_closed_v1';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  Future<bool> close() {
    state = true;
    return _savePreference(ref.read(sharedPreferencesProvider).setBool(_key, true));
  }
}

final loginNudgeClosedProvider = NotifierProvider<LoginNudgeClosedController, bool>(
  LoginNudgeClosedController.new,
);

final loginNudgeProvider = Provider<bool>(
  (ref) =>
      ref.watch(logsProvider).length >= 3 &&
      !ref.watch(authProvider).isSignedIn &&
      !ref.watch(loginNudgeClosedProvider),
);

/// 지금까지 만난 향기 캐릭터와 다음 캐릭터까지 모인 기록. 기록이 바뀌거나 앱으로 돌아오면 다시 계산합니다.
final characterTimelineProvider = Provider<CharacterTimeline>((ref) {
  _refreshOnResume(ref);
  return characterTimeline(
    ref.watch(logsProvider),
    ref.watch(catalogByIdProvider),
    ref.watch(diaryClockProvider)(),
  );
});

/// 언제까지의 향기 캐릭터를 열어 봤는지(기간이 끝난 날, 20270101). 새 캐릭터가 도착했다고 알릴 때 씁니다.
/// 순번으로 기억하면 옛 기록을 불러오거나 지울 때 순번이 밀려 잘못 알리므로 날짜로 견줍니다.
class SeenCharacterController extends Notifier<int> {
  static const _key = 'scent_character_seen_v1';

  @override
  int build() => ref.watch(sharedPreferencesProvider).getInt(_key) ?? 0;

  static int _day(DateTime t) => t.year * 10000 + t.month * 100 + t.day;

  /// 열어 본 기간이 끝난 뒤의 기록이 들어 있으면 새 캐릭터입니다.
  bool isNew(CharacterResult result) => _day(result.logs.last.sprayedAt) >= state;

  Future<bool> mark(CharacterResult result) async {
    if (!isNew(result)) return true;
    state = _day(result.end);
    return _savePreference(ref.read(sharedPreferencesProvider).setInt(_key, state));
  }
}

final seenCharacterProvider = NotifierProvider<SeenCharacterController, int>(
  SeenCharacterController.new,
);

/// 아직 열어 보지 않은 새 캐릭터.
final arrivedCharacterProvider = Provider<CharacterResult?>((ref) {
  final latest = ref.watch(characterTimelineProvider).latest;
  ref.watch(seenCharacterProvider);
  return latest != null && ref.read(seenCharacterProvider.notifier).isNew(latest) ? latest : null;
});

/// 켜고 끈 것을 기억하는 스위치(처음에는 켜짐).
class RememberedSwitch extends Notifier<bool> {
  RememberedSwitch(this._key);

  final String _key;

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;

  Future<bool> set(bool on) {
    state = on;
    return _savePreference(ref.read(sharedPreferencesProvider).setBool(_key, on));
  }
}

/// 캐릭터 카드를 공유할 때 가라앉은 기분·장소를 넣을지.
final shareLowMoodProvider = NotifierProvider<RememberedSwitch, bool>(
  () => RememberedSwitch('character_share_low_mood_v1'),
);
final sharePlaceProvider = NotifierProvider<RememberedSwitch, bool>(
  () => RememberedSwitch('character_share_place_v1'),
);
