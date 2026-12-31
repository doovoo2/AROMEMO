import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/notifications.dart';
import '../../data/models.dart';
import '../../data/sample_verdict.dart';
import '../../state/notification_settings.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/time_wheel.dart';
import '../settings/notification_outcome.dart';
import '../verdict/sample_verdict_screen.dart' show answersLeftLabel;

/// 묻는 때를 "오늘 오후 3:10"처럼 짧게. 이미 지난 때면 "지금 바로".
String askTimeLabel(DateTime askAt, DateTime now) {
  final at = askAt.toLocal();
  if (!at.isAfter(now)) return tr('지금 바로', 'right away', '今すぐ');
  final days = DateTime.utc(
    at.year,
    at.month,
    at.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  final time = formatTime(at);
  return switch (days) {
    0 => tr('오늘 $time', 'today at $time', '今日の$time'),
    1 => tr('내일 $time', 'tomorrow at $time', '明日の$time'),
    _ => tr(
      '${formatMonthDay(at)} $time',
      '${formatMonthDay(at)} at $time',
      '${formatMonthDay(at)} $time',
    ),
  };
}

/// 샘플을 뿌린 뒤 "언제 다시 물어볼까요?"를 고르는 창. 물을 것이 없는 기록이면 아무것도 하지 않습니다.
///
/// 고르지 않고 닫으면 정하지 않은 것으로 두어, 알림 없이 기본 시간 뒤부터 홈에서만 묻습니다.
/// 뿌린 지 24시간이 지나 적은 기록은 고를 수 있는 시간이 남지 않아 창 없이 홈에서 바로 묻습니다.
Future<void> pickAskTime(BuildContext context, String logId) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final log = container.read(openWearChecksProvider).where((l) => l.id == logId).firstOrNull;
  if (log == null) return;
  final latest = log.sprayedAt.add(const Duration(minutes: SprayLog.askAfterMax));
  if (!latest.isAfter(container.read(diaryClockProvider)())) return;
  final picked = await showModalBottomSheet<({int minutes, bool notify})>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AskTimeSheet(log: log),
  );
  if (picked == null) return;
  // 창을 띄운 사이 바뀐 내용을 덮어쓰지 않게 지금 기록에 시간만 붙입니다.
  final now = container.read(logsProvider).where((l) => l.id == logId).firstOrNull;
  if (now == null) return;
  container.read(logsProvider.notifier).update(now.withAskAfter(picked.minutes));
  unawaited(container.read(askAfterProvider.notifier).remember(picked.minutes));
  if (!container.read(notificationBridgeProvider).supported) return;
  // 꺼 둔 채 시간만 정했으면 휴대폰에 허용을 묻지 않습니다.
  if (!picked.notify && !container.read(notificationSettingsProvider).reask) return;
  final result = await container
      .read(notificationSettingsProvider.notifier)
      .setReask(picked.notify);
  if (context.mounted) showNotificationOutcome(context, result);
}

class AskTimeSheet extends ConsumerStatefulWidget {
  const AskTimeSheet({super.key, required this.log});

  final SprayLog log;

  @override
  ConsumerState<AskTimeSheet> createState() => _AskTimeSheetState();
}

class _AskTimeSheetState extends ConsumerState<AskTimeSheet> {
  static const _step = SprayLog.askAfterMin;
  static const _maxHour = SprayLog.askAfterMax ~/ 60;

  late int _hour;
  late int _minute;

  /// 처음에는 꺼진 채로 보여 줍니다. 한 번 켜면 모든 샘플에 적용되어 다음에도 켜진 채로 보입니다.
  late bool _notify;

  /// 휴대폰 설정에서 정각 알람을 켜고 돌아온 것을 알아챕니다.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(notificationSettingsProvider.notifier);
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(settings.refreshPermission()));
    final int start = widget.log.askAfterMinutes ?? ref.read(askAfterProvider);
    _hour = start ~/ 60;
    _minute = start % 60 ~/ _step * _step;
    _notify = ref.read(notificationSettingsProvider).reask;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// 시에 맞춰 고를 수 있는 분: 0시간이면 10분부터, 24시간이면 0분뿐입니다.
  List<int> get _minutes => [
    for (var m = 0; m < 60; m += _step)
      if (_hour * 60 + m >= SprayLog.askAfterMin && _hour * 60 + m <= SprayLog.askAfterMax) m,
  ];

  int get _total => _hour * 60 + _minute;

  void _set(VoidCallback change) {
    HapticFeedback.selectionClick();
    setState(() {
      change();
      _minute = _minute.clamp(_minutes.first, _minutes.last);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final extent = math.max(40.0, MediaQuery.textScalerOf(context).scale(16) * 1.9);
    final now = ref.watch(diaryClockProvider)();
    final when = askTimeLabel(widget.log.withAskAfter(_total).askAt, now);
    final verdict = sampleVerdictFor(widget.log.perfumeId, ref.watch(logsProvider));
    final minutes = _minutes;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      tr(
                        '언제 다시 물어볼까요?',
                        'When should we ask?',
                        keepJapanesePhrases('いつ\u200Bたずねましょうか？'),
                      ),
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr(
                      '$when, 이 향이 어땠는지 물어볼게요.',
                      'We’ll ask how it smells $when.',
                      '$when、この香りの感想をたずねます。',
                    ),
                    key: const Key('ask_time_when'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TimeWheelBand(
                    extent: extent,
                    wheels: [
                      TimeWheel(
                        name: tr('시간', 'Hours', '時間'),
                        count: _maxHour + 1,
                        index: _hour,
                        extent: extent,
                        labelOf: (i) => tr('$i시간', enCount(i, 'hour'), '$i時間'),
                        onChanged: (i) => _set(() => _hour = i),
                      ),
                      TimeWheel(
                        // 고를 수 있는 분이 달라지면 바퀴를 새로 만들어 자리를 맞춥니다.
                        key: ValueKey('${minutes.first}-${minutes.last}'),
                        name: tr('분', 'Minutes', '分'),
                        count: minutes.length,
                        index: minutes.indexOf(_minute),
                        extent: extent,
                        labelOf: (i) => tr('${minutes[i]}분', '${minutes[i]} min', '${minutes[i]}分'),
                        onChanged: (i) => _set(() => _minute = minutes[i]),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    tr(
                      '뿌린 지 24시간 안에서 정할 수 있어요. ${answersLeftLabel(verdict)} 답하면 살까 말까 결과가 나와요.',
                      'Pick any time within 24 hours of spraying. '
                          '${answersLeftLabel(verdict)} to see your verdict.',
                      keepJapanesePhrases(
                        'つけてから24時間以内で選べます。'
                        '${answersLeftLabel(verdict)}答えると「買う？やめる？」の結果が出ます。',
                      ),
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.45),
                  ),
                  if (ref.watch(notificationBridgeProvider).supported)
                    SwitchListTile(
                      key: const Key('ask_time_notify'),
                      value: _notify,
                      onChanged: (on) => _set(() => _notify = on),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        tr('정한 시간에 알림 받기', 'Notify me at the set time', '決めた時間に通知を受け取る'),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        tr(
                          '모든 샘플에 함께 적용돼요. 끄면 앱을 열었을 때 홈에서만 물어요.',
                          'Applies to all your samples. If off, Home asks when you open the app.',
                          keepJapanesePhrases(
                            'すべてのサンプルに適用されます。\u200Bオフのときは、アプリを開くとホームで\u200Bたずねます。',
                          ),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ),
                  if (_notify &&
                      ref.watch(notificationSettingsProvider.select((s) => s.exact)) == false)
                    ListTile(
                      key: const Key('ask_time_exact'),
                      contentPadding: EdgeInsets.zero,
                      onTap: () =>
                          unawaited(ref.read(notificationBridgeProvider).openExactSettings()),
                      title: Text(
                        tr('정각에 받기', 'Right on time', '時間どおりに受け取る'),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        tr(
                          '지금은 늦을 수 있어요. 휴대폰 설정에서 "알람 및 리마인더"를 켜 주세요.',
                          'It may arrive late for now. '
                              'Turn on “Alarms & reminders” in phone settings.',
                          keepJapanesePhrases(
                            '今は遅れることがあります。\u200B端末の設定で「アラームとリマインダー」を\u200Bオンにしてください。',
                          ),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, size: 21, color: muted),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: FilledButton(
              key: const Key('ask_time_done'),
              onPressed: () => Navigator.of(context).pop((minutes: _total, notify: _notify)),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 50),
                shape: const StadiumBorder(),
                textStyle: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              child: Text(tr('이 시간으로 정하기', 'Set this time', 'この時間にする')),
            ),
          ),
        ],
      ),
    );
  }
}
