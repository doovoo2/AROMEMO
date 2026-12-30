import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../crash_reporting.dart';
import 'usage_session.dart';

export 'usage_session.dart';
export 'usage_stub.dart' if (dart.library.io) 'usage_io.dart';

enum UsageMilestone {
  consented,
  firstLogDay0,
  firstLogFast,
  active30,
  sampleRechecked,
  verdictOpened,
  backupMade,
  paywallSeen,
  purchased35,
  firstSearchEmpty,
}

enum UsageConsent { unknown, enabled, disabled }

/// 첫 동의 창의 답을 저장한 결과.
enum UsageAnswer { saved, crashOff, failed }

class UsageState {
  const UsageState(this.consent, {this.ask = false, this.available = true});
  final UsageConsent consent;
  final bool ask;
  final bool available;
  bool get enabled => available && consent == UsageConsent.enabled;
}

final usageSessionProvider = Provider<UsageSession?>((ref) => null);
final usageCrashProvider = Provider<CrashReporting>((ref) => CrashReporting.instance);
final usageProvider = NotifierProvider<UsageConsentController, UsageState>(
  UsageConsentController.new,
);
final usageConsentAskProvider = Provider<bool>((ref) => ref.watch(usageProvider).ask);

/// 기기 전용. 일기 복원, 사용자 계정, 검색어와 독립적으로 유지한다.
class UsageConsentController extends Notifier<UsageState> {
  late final UsageSession? _session;
  late final CrashReporting _crash;
  late DateTime _opened;
  late DateTime _day;
  DateTime? _pausedAt;
  final _pending = <UsageMilestone>{};
  final _sent = <UsageMilestone>{};
  bool _logged = false;
  bool _searched = false;
  bool _dismissed = false;
  bool _snoozed = false;
  Timer? _search;
  Future<bool> _writes = Future.value(true);
  Future<void>? _sending;
  int _generation = 0;

  @override
  UsageState build() {
    _session = ref.read(usageSessionProvider);
    _crash = ref.read(usageCrashProvider);
    ref.onDispose(() {
      _generation++;
      _search?.cancel();
    });
    ref.listen(under14Provider, (_, under14) {
      _crash.setUnder14(under14);
      if (under14) {
        if (_session != null) unawaited(setEnabled(false));
      } else if (_session != null) {
        state = UsageState(state.consent);
      }
    });
    final blocked = ref.read(under14Provider);
    _crash.setUnder14(blocked);
    final session = _session;
    if (session == null) return const UsageState(UsageConsent.disabled, available: false);
    var firstRun = session.saved == null;
    var consent = UsageConsent.unknown;
    try {
      if (firstRun) {
        _opened = session.started;
        _day = calendarDay(_opened);
      } else {
        final saved = jsonDecode(session.saved!) as Map<String, dynamic>;
        _opened = DateTime.fromMillisecondsSinceEpoch(saved['opened'] as int);
        _day = DateTime.parse(saved['day'] as String);
        if (!_day.isUtc ||
            _day != calendarDay(_day) ||
            _day.difference(_opened.toUtc()).inHours.abs() > 38) {
          throw const FormatException();
        }
        _logged = saved['logged'] as bool;
        _searched = saved['searched'] as bool;
        _dismissed = saved['dismissed'] as bool;
        consent = UsageConsent.values.byName(saved['consent'] as String);
        for (final name in (saved['sent'] as List).cast<String>()) {
          _sent.add(UsageMilestone.values.byName(name));
        }
        for (final name in (saved['pending'] as List).cast<String>()) {
          final milestone = UsageMilestone.values.byName(name);
          if (!_sent.contains(milestone)) _pending.add(milestone);
        }
      }
    } catch (_) {
      // 손상된 동의를 폐기하고 새로 시작한다. 이전 단계를 복구하거나 보내지 않는다.
      _opened = session.started;
      _day = calendarDay(_opened);
      firstRun = true;
      _logged = _searched = _dismissed = false;
      consent = UsageConsent.unknown;
      _pending.clear();
      _sent.clear();
    }
    if (blocked) consent = UsageConsent.disabled;
    if (consent == UsageConsent.disabled) _pending.clear();
    if (firstRun || blocked) unawaited(_persist(consent));
    if (consent == UsageConsent.enabled) {
      Future.microtask(_drain);
    }
    return UsageState(
      consent,
      available: !blocked,
      ask: !firstRun && consent == UsageConsent.unknown,
    );
  }

  /// 답변을 받은 뒤에는 설정에서만 바꾼다. 이미 켠 오류 보고는 첫 창에서 끄지 않는다.
  ///
  /// [UsageAnswer.crashOff]는 사용 숫자의 답은 저장했지만 오류 보고를 켜지 못한 것이다. 이때 실패로만
  /// 알리면 창은 남고 사용 숫자는 켜진 채여서, 이어서 거절해도 듣지 않았다(12-30).
  Future<UsageAnswer> answer({required bool usage, required bool crash}) async {
    if (!state.available || state.consent != UsageConsent.unknown) return UsageAnswer.failed;
    final saved = await setEnabled(usage);
    if (!saved || !ref.mounted || ref.read(under14Provider)) return UsageAnswer.failed;
    if (!crash || _crash.enabled || await _crash.setEnabled(true)) return UsageAnswer.saved;
    return UsageAnswer.crashOff;
  }

  Future<bool> setEnabled(bool enabled) async {
    if (_session == null || (enabled && (!state.available || ref.read(under14Provider)))) {
      return false;
    }
    _generation++;
    if (!enabled) {
      _pending.clear();
      _search?.cancel();
    } else if (!_sent.contains(UsageMilestone.consented)) {
      _pending.add(UsageMilestone.consented);
    }
    final next = enabled ? UsageConsent.enabled : UsageConsent.disabled;
    state = UsageState(next, available: !ref.read(under14Provider));
    final generation = _generation;
    final saved = await _persist(next);
    if (!ref.mounted || generation != _generation || !saved) return false;
    _drain();
    return true;
  }

  /// 밖을 눌러 처음 닫으면 다음 실행까지 보류, 또 닫으면 거절로 처리한다.
  Future<bool> dismiss() async {
    if (!state.ask) return false;
    if (_dismissed) return setEnabled(false);
    _dismissed = _snoozed = true;
    state = const UsageState(UsageConsent.unknown);
    return _persist(state.consent);
  }

  void pause() => _pausedAt ??= _session?.now();

  void reopen() {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (ref.read(under14Provider)) _crash.setUnder14(true);
    if (!state.available) return;
    // 카메라·사진 선택·공유도 앱을 일시 중지한다. 음수나 짧은 외출은 재방문이 아니다.
    if (pausedAt != null && _session!.now().difference(pausedAt) >= const Duration(minutes: 30)) {
      _snoozed = false;
      if (state.consent == UsageConsent.unknown && !state.ask) {
        state = const UsageState(UsageConsent.unknown, ask: true);
      }
    }
    _drain();
  }

  /// [saved]는 기록과 사진을 기기에 다 쓴 뒤 끝나는 `LogsController.addAndWait`의 결과다.
  Future<void> afterLogWrite(Future<bool> saved) async {
    if (await saved && ref.mounted) logSaved();
  }

  // 절전 중 경과 시계가 멈출 수 있어 벽시계가 앞서는 것은 정상이다.
  DateTime? _trustedNow() {
    final session = _session!;
    final now = session.now();
    final drift = now.difference(session.started) - session.elapsed();
    return now.isBefore(_opened) || drift < const Duration(seconds: -2) ? null : now;
  }

  void logSaved() {
    if (!state.available) return;
    final first = !_logged;
    if (!first && state.consent == UsageConsent.disabled) return;
    _logged = true;
    if (state.consent == UsageConsent.unknown && !_snoozed && !state.ask) {
      state = const UsageState(UsageConsent.unknown, ask: true);
    }
    final now = _trustedNow();
    if (now != null && state.consent != UsageConsent.disabled) {
      final days = calendarDay(now).difference(_day).inDays;
      if (first && days == 0) _enqueue(UsageMilestone.firstLogDay0);
      const fast = Duration(seconds: 60);
      if (first && now.difference(_opened) <= fast && _session!.elapsed() <= fast) {
        _enqueue(UsageMilestone.firstLogFast);
      }
      if (days >= 30 && days <= 36) _enqueue(UsageMilestone.active30);
    }
    _saveAndSend();
  }

  bool get needsSearch => state.available && !_searched;

  /// 빈 입력은 null. 600ms 동안 입력이 더 없을 때의 결과 여부만 본다.
  void searchChanged({required bool? empty}) {
    if (!needsSearch) return;
    _search?.cancel();
    if (empty == null) return;
    _search = Timer(const Duration(milliseconds: 600), () {
      _searched = true;
      if (empty && state.consent != UsageConsent.disabled) {
        _enqueue(UsageMilestone.firstSearchEmpty);
      }
      _saveAndSend();
    });
  }

  void mark(UsageMilestone milestone) {
    if (!ref.mounted || !state.available || state.consent == UsageConsent.disabled) return;
    if (milestone == UsageMilestone.consented && !state.enabled) return;
    if (milestone == UsageMilestone.purchased35) {
      final now = _trustedNow();
      if (now == null || now.difference(_opened) > const Duration(days: 35)) return;
    }
    if (_enqueue(milestone)) _saveAndSend();
  }

  bool _enqueue(UsageMilestone milestone) => !_sent.contains(milestone) && _pending.add(milestone);

  void _saveAndSend() {
    unawaited(
      _persist(state.consent).then((ok) {
        if (ok && ref.mounted) _drain();
      }),
    );
  }

  Future<bool> _persist(UsageConsent consent) {
    final json = jsonEncode({
      'opened': _opened.millisecondsSinceEpoch,
      'day': _day.toIso8601String(),
      'logged': _logged,
      'searched': _searched,
      'dismissed': _dismissed,
      'consent': consent.name,
      'sent': _sent.map((m) => m.name).toList(),
      'pending': _pending.map((m) => m.name).toList(),
    });
    return _writes = _writes.then((ok) async {
      if (!ok) return false;
      try {
        await _session!.save(json);
        return true;
      } catch (_) {
        if (ref.mounted) {
          _generation++;
          _pending.clear();
          state = const UsageState(UsageConsent.disabled, available: false);
        }
        return false;
      }
    });
  }

  bool _allowed(int generation) =>
      ref.mounted && generation == _generation && state.enabled && !ref.read(under14Provider);

  void _drain() {
    if (!ref.mounted ||
        !state.enabled ||
        _session!.major <= 0 ||
        _sending != null ||
        _pending.isEmpty) {
      return;
    }
    final generation = _generation;
    _sending = _sendPending(generation).whenComplete(() {
      _sending = null;
      if (ref.mounted && generation != _generation) _drain();
    });
  }

  Future<void> _sendPending(int generation) async {
    while (_allowed(generation) && _pending.isNotEmpty) {
      final milestone = _pending.first;
      final data = <String, Object>{
        'milestone': milestone.name,
        'week': isoWeek(_day),
        'platform': _session!.platform.name,
        'language': ref.read(appLangProvider).name,
        'version': _session.major,
      };
      try {
        await _session.send(data, () async {
          // 연결 실패는 다음 실행에 재시도한다. 본문을 쓰기 전에 기기에 먼저 기록해
          // 응답을 잃거나 앱을 닫아도 중복 집계하지 않는다. 이 사이 중단되면 누락될 수 있다.
          if (!_allowed(generation) || !_pending.remove(milestone)) return false;
          _sent.add(milestone);
          return await _persist(state.consent) && _allowed(generation);
        });
      } catch (_) {
        // 요청과 오류는 로그·충돌 보고에 넣지 않는다.
      }
      if (_pending.contains(milestone)) return;
    }
  }

  @visibleForTesting
  Future<void> settled() async {
    do {
      final writes = _writes;
      await writes;
      await _sending;
      if (_sending == null && writes == _writes) return;
    } while (ref.mounted);
  }
}
