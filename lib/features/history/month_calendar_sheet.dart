import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../data/day_phrase.dart';
import '../../widgets/app_text.dart';
import 'day_dot.dart';

/// 2026년 12월 / Dec 2026 / 2026年12月
String formatYearMonth(DateTime month) {
  if (L.isEn) return '${monthShortEn(month.month)} ${month.year}';
  return L.isJa ? '${month.year}年${month.month}月' : '${month.year}년 ${month.month}월';
}

/// 한 달 달력을 띄웁니다. 기록이 있는 날을 고르면 그 날짜를 돌려줍니다.
Future<DateTime?> showMonthCalendar(
  BuildContext context, {
  required DateTime month,
  required DateTime selected,
  required DateTime today,
  required Map<DateTime, DayPhrase?> phrases,
}) => showModalBottomSheet<DateTime>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheet) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
      child: MonthCalendar(
        month: month,
        selected: selected,
        today: today,
        phrases: phrases,
        onPick: (day) => Navigator.of(sheet).pop(day),
        footer: (_) =>
            tr('날짜를 누르면 그날의 기록이 펼쳐져요', 'Tap a day to open its page', '日付をタップするとその日の記録が開きます'),
      ),
    ),
  ),
);

/// 한 달을 노트 그림으로 모아 보는 달력. 아래에서 올라오는 창과, 펼친 넓은 화면의 기록 탭 왼쪽에서 씁니다.
class MonthCalendar extends StatefulWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.selected,
    required this.today,
    required this.phrases,
    required this.onPick,
    required this.footer,
  });

  /// 처음 펼칠 달. 이 달이나 [selected]가 바뀌면 다시 이 달을 보여 줍니다.
  final DateTime month;
  final DateTime selected;
  final DateTime today;

  /// 기록이 있는 날과 그날의 한 줄.
  final Map<DateTime, DayPhrase?> phrases;

  final ValueChanged<DateTime> onPick;

  /// 보고 있는 달 아래에 적는 한 줄.
  final String Function(DateTime month) footer;

  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar> {
  late DateTime _month = DateTime(widget.month.year, widget.month.month);

  // 첫 기록이 있는 날(_start)의 달부터 오늘(기기 시계가 바뀌어 더 뒤의 기록이 있으면 그날, _end)의 달까지
  // 봅니다. _start 전의 날은 빈 날로 표시하지 않습니다.
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(MonthCalendar old) {
    super.didUpdateWidget(old);
    if (old.phrases != widget.phrases || old.today != widget.today) _measure();
    if (old.month != widget.month || old.selected != widget.selected) {
      _month = DateTime(widget.month.year, widget.month.month);
    }
  }

  void _measure() {
    _start = _end = widget.today;
    for (final day in widget.phrases.keys) {
      if (day.isBefore(_start)) _start = day;
      if (day.isAfter(_end)) _end = day;
    }
  }

  bool _outside(DateTime day) => day.isAfter(widget.today) || day.isBefore(_start);

  void _move(int months) {
    HapticFeedback.selectionClick();
    setState(() => _month = DateTime(_month.year, _month.month + months));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.64);
    final lead = _month.weekday - 1;
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final rows = ((lead + days) / 7).ceil();
    DateTime dayAt(int row, int column) =>
        DateTime(_month.year, _month.month, row * 7 + column - lead + 1);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: _month.isAfter(_start) ? () => _move(-1) : null,
              icon: const Icon(Icons.chevron_left_rounded),
              color: theme.colorScheme.primary,
              tooltip: tr('이전 달', 'Previous month', '前の月'),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  formatYearMonth(_month),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            IconButton(
              onPressed: DateTime(_month.year, _month.month + 1).isAfter(_end)
                  ? null
                  : () => _move(1),
              icon: const Icon(Icons.chevron_right_rounded),
              color: theme.colorScheme.primary,
              tooltip: tr('다음 달', 'Next month', '次の月'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Text(
                    // 2024-01-01은 월요일입니다.
                    weekdayShort(DateTime(2024, 1, 1 + i)),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: DayDot.labelStyle(context)?.copyWith(color: muted),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        for (var row = 0; row < rows; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: dayAt(row, column).month != _month.month
                        ? const SizedBox.shrink()
                        : _cell(
                            dayAt(row, column),
                            showDot: [for (var i = 0; i < 7; i++) dayAt(row, i)]
                                .any((d) => d.month == _month.month && !_outside(d)),
                          ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text(
          widget.footer(_month),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }

  Widget _cell(DateTime day, {required bool showDot}) => DayDot(
    day: day,
    phrase: widget.phrases[day],
    recorded: widget.phrases.containsKey(day),
    selected: day == widget.selected && widget.phrases.containsKey(day),
    today: day == widget.today,
    outside: _outside(day) && !widget.phrases.containsKey(day),
    showWeekday: false,
    showDot: showDot || widget.phrases.containsKey(day),
    onTap: () {
      HapticFeedback.selectionClick();
      widget.onPick(day);
    },
  );
}
