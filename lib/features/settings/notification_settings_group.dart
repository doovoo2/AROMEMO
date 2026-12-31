import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/notifications.dart';
import '../../state/notification_settings.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/time_wheel.dart';
import 'notification_outcome.dart';
import 'settings_rows.dart';

/// 설정의 '알림' 묶음: 기록 알림·시간, 살까 말까 알림, 정각에 받기(Android), 새 옷 소식(만 14세 미만 숨김),
/// 막힘 안내.
class NotificationSettingsGroup extends ConsumerStatefulWidget {
  const NotificationSettingsGroup({super.key});

  @override
  ConsumerState<NotificationSettingsGroup> createState() => _NotificationSettingsGroupState();
}

class _NotificationSettingsGroupState extends ConsumerState<NotificationSettingsGroup> {
  bool _busy = false;

  Future<void> _runGuarded(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  void _showOutcome(NotificationToggle result) {
    if (!mounted) return;
    showNotificationOutcome(context, result);
  }

  Future<void> _toggleReminder(bool on) => _runGuarded(() async {
    final result = await ref.read(notificationSettingsProvider.notifier).setReminder(on);
    _showOutcome(result);
  });

  Future<void> _toggleReask(bool on) => _runGuarded(() async {
    final result = await ref.read(notificationSettingsProvider.notifier).setReask(on);
    _showOutcome(result);
  });

  Future<void> _pickTime(int currentMinute) => _runGuarded(() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ReminderTimeSheet(initialMinute: currentMinute),
    );
    if (picked == null || !mounted) return;
    final result = await ref.read(notificationSettingsProvider.notifier).setMinuteOfDay(picked);
    _showOutcome(result);
  });

  Future<void> _toggleNews(bool on) => _runGuarded(() async {
    if (on) {
      final agreed = await confirmDialog(
        context,
        title: tr('새 옷 소식을 받을까요?', 'Get new outfit news?', '新しい服のお知らせを受け取りますか？'),
        action: tr('동의하고 받기', 'Agree and turn on', '同意して受け取る'),
        content: Text(
          tr(
            '새 옷·머리 모양과 PRO 스페셜 소식을 휴대폰 알림(광고성 정보)으로 알려 드려요.\n\n'
                '· 알림은 오전 10시~오후 8시에만 와요.\n'
                '· 언제든 여기 설정에서 끌 수 있어요.\n'
                '· 받지 않아도 앱의 모든 기능을 그대로 쓸 수 있어요.',
            'We’ll send phone notifications (promotional updates) when new outfits, hairstyles, '
                'or PRO specials arrive.\n\n'
                '· Notifications are sent only between 10:00 AM and 8:00 PM.\n'
                '· You can turn this off here anytime.\n'
                '· Every feature works the same even if you opt out.',
            keepJapanesePhrases(
              '新しい服・ヘアスタイルやPROスペシャルの案内を、通知でお届けします。広告も含まれます。\n\n'
              '・お知らせが届くのは午前10時〜午後8時だけです。\n'
              '・いつでもここでオフにできます。\n'
              '・受け取らなくても、すべての機能を使えます。',
            ),
          ),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5),
        ),
      );
      if (!agreed || !mounted) return;
    }
    final result = await ref.read(notificationSettingsProvider.notifier).setNews(on);
    if (!mounted) return;
    if (result != NotificationToggle.saved) {
      _showOutcome(result);
      return;
    }
    final date = formatDateYear(ref.read(diaryClockProvider)());
    showAppToast(
      context,
      on
          ? tr(
              '$date, Aromemo의 새 옷 소식(광고성 정보) 받기에 동의했어요',
              'On $date, you agreed to receive new outfit news (promotional updates) from Aromemo',
              '$date、Aromemoからの新しい服のお知らせ（広告を含む）の受け取りに同意しました',
            )
          : tr(
              '$date, Aromemo의 새 옷 소식 받기를 그만뒀어요',
              'On $date, you turned off new outfit news from Aromemo',
              '$date、Aromemoからの新しい服のお知らせをオフにしました',
            ),
    );
  });

  static String _formatMinute(int minuteOfDay) =>
      formatTime(DateTime(2000, 1, 1, minuteOfDay ~/ 60, minuteOfDay % 60));

  @override
  Widget build(BuildContext context) {
    final bridge = ref.watch(notificationBridgeProvider);
    if (!bridge.supported) return const SizedBox.shrink();
    final settings = ref.watch(notificationSettingsProvider);
    final lang = ref.watch(appLangProvider);
    final under14 = ref.watch(under14Provider);
    final theme = Theme.of(context);

    return SettingsGroup(
      title: tr('알림', 'Notifications', 'お知らせ'),
      note: tr(
        '알림은 이 휴대폰 안에서만 예약돼요. 조금 늦게 올 수 있고, 2주 동안 앱을 열지 않으면 기록 알림도 쉬어요.',
        'Notifications are scheduled only on this phone. They may arrive a little late, '
            'and diary reminders pause if you don’t open the app for 2 weeks.',
        'お知らせはこの端末内でのみ予約されます。少し遅れることがあり、2週間アプリを開かないと記録のお知らせもお休みします。',
      ),
      children: [
        SettingsSwitchRow(
          icon: Icons.notifications_none_rounded,
          title: notificationKindName(NotificationKind.reminder, lang),
          subtitle: tr(
            '정한 시간에 알려 드려요. 이미 기록한 날은 쉬어요.',
            'Reminds you at your chosen time. Skips days you already logged.',
            '決めた時間にお知らせします。すでに記録した日はお休みします。',
          ),
          value: settings.reminder,
          onChanged: _toggleReminder,
        ),
        if (settings.reminder)
          SettingsRow(
            icon: Icons.schedule_rounded,
            title: tr('알림 시간', 'Reminder time', 'お知らせの時間'),
            value: _formatMinute(settings.minuteOfDay),
            onTap: () => _pickTime(settings.minuteOfDay),
          ),
        SettingsSwitchRow(
          icon: Icons.water_drop_outlined,
          title: notificationKindName(NotificationKind.reask, lang),
          subtitle: tr(
            '샘플을 뿌릴 때 정한 시간에 한 번 물어요.',
            'Asks once about a sample, at the time you picked.',
            'サンプルをつけたときに決めた時間に、一度たずねます。',
          ),
          value: settings.reask,
          onChanged: _toggleReask,
        ),
        // 켜고 끄는 곳은 휴대폰 설정이라, 여기서는 지금 상태를 보여 주고 그 화면을 열어 줍니다.
        if (settings.offersExact)
          SettingsRow(
            icon: Icons.alarm_rounded,
            title: tr('정각에 받기', 'Right on time', '時間どおりに受け取る'),
            subtitle: settings.exact!
                ? tr(
                    '기록 알림과 살까 말까 알림이 정한 시간에 와요.',
                    'Your reminders and check-ins arrive at the time you set.',
                    keepJapanesePhrases('記録と「買う？やめる？」の\u200Bお知らせが、\u200B決めた時間に\u200B届きます。'),
                  )
                : tr(
                    '휴대폰이 절전 중이면 많이 늦을 수 있어요. '
                        '휴대폰 설정에서 "알람 및 리마인더"를 켜면 제때 와요.',
                    'Notifications can be quite late while your phone is saving power. '
                        'Turn on “Alarms & reminders” in phone settings to get them on time.',
                    keepJapanesePhrases(
                      '省電力中は\u200B大きく遅れることが\u200Bあります。\u200B端末の設定で\u200B'
                      '「アラームとリマインダー」を\u200Bオンにすると、\u200B時間どおりに\u200B届きます。',
                    ),
                  ),
            value: settings.exact! ? tr('켜짐', 'On', 'オン') : tr('꺼짐', 'Off', 'オフ'),
            onTap: () => unawaited(bridge.openExactSettings()),
          ),
        if (!under14)
          SettingsSwitchRow(
            icon: Icons.checkroom_rounded,
            title: notificationKindName(NotificationKind.news, lang),
            subtitle: tr(
              '새 옷이나 머리 모양이 나오면 알려요.',
              'Lets you know during the day when new outfits or hairstyles arrive.',
              '新しい服やヘアスタイルが出たとき、日中にお知らせします。',
            ),
            value: settings.news,
            onChanged: _toggleNews,
          ),
        for (final name in [
          if (settings.blocked) null,
          for (final kind in settings.blockedOn) notificationKindName(kind, lang),
        ])
          SettingsRow(
            icon: Icons.notifications_off_outlined,
            title: name == null
                ? tr(
                    '휴대폰 설정에서 알림이 꺼져 있어요',
                    'Notifications are off in phone settings',
                    '端末の設定でお知らせがオフです',
                  )
                : tr(
                    '휴대폰 설정에서 "$name"만 꺼져 있어요',
                    '“$name” is off in phone settings',
                    '端末の設定で$nameがオフです',
                  ),
            subtitle: tr('휴대폰 설정 열기', 'Open phone settings', '端末の設定を開く'),
            color: theme.colorScheme.error,
            onTap: () => unawaited(bridge.openSettings()),
          ),
      ],
    );
  }
}

class _ReminderTimeSheet extends StatefulWidget {
  const _ReminderTimeSheet({required this.initialMinute});

  final int initialMinute;

  @override
  State<_ReminderTimeSheet> createState() => _ReminderTimeSheetState();
}

class _ReminderTimeSheetState extends State<_ReminderTimeSheet> {
  late int _half = (widget.initialMinute ~/ 60) ~/ 12;
  late int _hour = (widget.initialMinute ~/ 60) % 12;
  late int _minuteStep = ((widget.initialMinute % 60) ~/ 5).clamp(0, 11);

  int get _minuteOfDay => (_half * 12 + _hour) * 60 + _minuteStep * 5;

  void _set(VoidCallback change) {
    HapticFeedback.selectionClick();
    setState(change);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = settingsMuted(theme);
    final extent = math.max(40.0, MediaQuery.textScalerOf(context).scale(16) * 1.9);
    final picked = _minuteOfDay;

    Widget wheel(
      String name,
      int count,
      int index,
      String Function(int i) labelOf,
      ValueChanged<int> onChanged, {
      bool loops = false,
    }) => TimeWheel(
      name: name,
      count: count,
      index: index,
      loops: loops,
      extent: extent,
      labelOf: labelOf,
      onChanged: (i) => _set(() => onChanged(i)),
    );

    final half = wheel(
      tr('오전·오후', 'AM or PM', '午前・午後'),
      2,
      _half,
      (i) => i == 0 ? tr('오전', 'AM', '午前') : tr('오후', 'PM', '午後'),
      (i) => _half = i,
    );
    final hour = wheel(
      tr('시', 'Hour', '時'),
      12,
      _hour,
      (i) => '${i == 0 ? 12 : i}',
      (i) => _hour = i,
      loops: true,
    );
    final minute = wheel(
      tr('분', 'Minute', '分'),
      12,
      _minuteStep,
      (i) => '${i * 5}'.padLeft(2, '0'),
      (i) => _minuteStep = i,
      loops: true,
    );
    // 한국어·일본어는 '오후 9:00', 영어는 '9:00 PM' 순서입니다.
    final wheels = L.isEn ? [hour, minute, half] : [half, hour, minute];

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
                      tr('알림 시간', 'Reminder time', 'お知らせの時間'),
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatTime(DateTime(2000, 1, 1, picked ~/ 60, picked % 60)),
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                  const SizedBox(height: 10),
                  TimeWheelBand(extent: extent, wheels: wheels),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(picked),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 50),
                shape: const StadiumBorder(),
                textStyle: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              child: Text(tr('저장', 'Save', '保存')),
            ),
          ),
        ],
      ),
    );
  }
}
