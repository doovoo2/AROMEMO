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
