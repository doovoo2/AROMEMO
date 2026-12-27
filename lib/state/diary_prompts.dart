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

/// 답하지 않고 닫은 질문의 기록 번호들. 질문은 이틀이면 끝나므로 최근 것만 남깁니다.
class WearCheckDismissedController extends Notifier<Set<String>> {
  static const _key = 'wear_check_dismissed_v2';
  static const _kept = 30;

  @override
  Set<String> build() =>
      Set.unmodifiable(ref.watch(sharedPreferencesProvider).getStringList(_key) ?? const []);

  Future<bool> dismiss(String logId) {
    final all = [...state.where((id) => id != logId), logId];
    final kept = all.length > _kept ? all.sublist(all.length - _kept) : all;
    state = Set.unmodifiable(kept);
    return _savePreference(ref.read(sharedPreferencesProvider).setStringList(_key, kept));
  }
}

final wearCheckDismissedProvider = NotifierProvider<WearCheckDismissedController, Set<String>>(
  WearCheckDismissedController.new,
);

/// 아직 답하지 않은 샘플 기록들(물을 때가 된 것과 기다리는 것, 이른 순).
final openWearChecksProvider = Provider<List<SprayLog>>((ref) {
  _refreshOnResume(ref);
  return openWearChecks(
    ref.watch(logsProvider),
    ref.watch(bottleSettingsProvider),
    ref.watch(diaryClockProvider)(),
    dismissed: ref.watch(wearCheckDismissedProvider),
  );
});

/// 정한 때가 되어 지금 물을 기록들(이른 순).
final dueWearChecksProvider = Provider<List<SprayLog>>((ref) {
  final now = ref.watch(diaryClockProvider)();
  return [
    for (final log in ref.watch(openWearChecksProvider))
      if (!log.askAt.isAfter(now)) log,
  ];
});

/// 알림을 누른 기록. 물을 것이 여럿이면 이것부터 묻고, 답하거나 닫으면 나머지를 이른 순으로 묻습니다.
class AskFirstController extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? logId) => state = logId;
}

final askFirstProvider = NotifierProvider<AskFirstController, String?>(AskFirstController.new);

/// 지금 물을 기록 하나.
final pendingWearCheckProvider = Provider<SprayLog?>((ref) {
  final due = ref.watch(dueWearChecksProvider);
  final first = ref.watch(askFirstProvider);
  return due.where((log) => log.id == first).firstOrNull ?? due.firstOrNull;
});

/// 다시 물을 시간을 마지막에 어떻게 골랐는지(분). 다음 샘플을 뿌릴 때 처음 값이 됩니다.
class AskAfterController extends Notifier<int> {
  static const _key = 'wear_ask_after_v1';

  @override
  int build() => (ref.watch(sharedPreferencesProvider).getInt(_key) ?? SprayLog.askAfterDefault)
      .clamp(SprayLog.askAfterMin, SprayLog.askAfterMax);

  Future<bool> remember(int minutes) {
    state = minutes;
    return _savePreference(ref.read(sharedPreferencesProvider).setInt(_key, minutes));
  }
}

final askAfterProvider = NotifierProvider<AskAfterController, int>(AskAfterController.new);

/// 다 쓴 샘플 안내를 닫은 때의 향수와 뿌린 횟수. 그 뒤에 또 뿌리면 다시 묻습니다.
class SampleEndDismissedController extends Notifier<Set<String>> {
  static const _key = 'sample_end_dismissed_v1';
  static const _kept = 30;

  @override
  Set<String> build() =>
      Set.unmodifiable(ref.watch(sharedPreferencesProvider).getStringList(_key) ?? const []);

  Future<bool> dismiss(EndedSample ended) {
    final all = [...state.where((key) => key != ended.key), ended.key];
    final kept = all.length > _kept ? all.sublist(all.length - _kept) : all;
    state = Set.unmodifiable(kept);
    return _savePreference(ref.read(sharedPreferencesProvider).setStringList(_key, kept));
  }
}

final sampleEndDismissedProvider = NotifierProvider<SampleEndDismissedController, Set<String>>(
  SampleEndDismissedController.new,
);

/// 홈에서 "본품으로 들일까요, 보내 줄까요?"를 물을 샘플 하나(없으면 null).
///
/// 기록상 다 쓴 컬렉션의 샘플 가운데 가장 최근에 뿌린 것입니다. 그 향수에 아직 답할 질문이 남아 있으면
/// 그 답부터 받습니다.
final endedSampleProvider = Provider<EndedSample?>((ref) {
  final asking = {for (final log in ref.watch(openWearChecksProvider)) log.perfumeId};
  final dismissed = ref.watch(sampleEndDismissedProvider);
  return endedSamples(
    ref.watch(collectionProvider),
    ref.watch(bottleSettingsProvider),
    ref.watch(logsProvider),
    ref.watch(diaryClockProvider)(),
  ).where((e) => !asking.contains(e.perfumeId) && !dismissed.contains(e.key)).firstOrNull;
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
