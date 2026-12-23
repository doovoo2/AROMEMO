import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../data/day_phrase.dart';
import '../../widgets/app_text.dart';
import 'day_dot.dart';

/// 2026년 12월 / December 2026 / 2026年12月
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
  builder: (_) => MonthCalendar(month: month, selected: selected, today: today, phrases: phrases),
);

/// 한 달을 노트 그림으로 모아 보는 달력.
class MonthCalendar extends StatefulWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.selected,
    required this.today,
    required this.phrases,
  });

  final DateTime month;
  final DateTime selected;
  final DateTime today;

  /// 기록이 있는 날과 그날의 한 줄.
  final Map<DateTime, DayPhrase?> phrases;

  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar> {
  late DateTime _month = DateTime(widget.month.year, widget.month.month);

  // 첫 기록이 있는 달부터 이번 달(기기 시계가 바뀌어 더 뒤의 기록이 있으면 그 달)까지 봅니다.
  late final DateTime _first = _edge((a, b) => a.isBefore(b));
  late final DateTime _last = _edge((a, b) => a.isAfter(b));

  /// 첫 기록이 있는 날. 그 전의 날은 빈 날로 표시하지 않습니다.
  late final DateTime _start = widget.phrases.keys.fold(
    widget.today,
    (best, day) => day.isBefore(best) ? day : best,
  );

  bool _outside(DateTime day) => day.isAfter(widget.today) || day.isBefore(_start);

  DateTime _edge(bool Function(DateTime a, DateTime b) better) {
    var best = DateTime(widget.today.year, widget.today.month);
    for (final day in widget.phrases.keys) {
      final month = DateTime(day.year, day.month);
      if (better(month, best)) best = month;
    }
    return best;
  }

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

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: _month.isAfter(_first) ? () => _move(-1) : null,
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
                  onPressed: _month.isBefore(_last) ? () => _move(1) : null,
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
              tr('날짜를 누르면 그날의 기록이 펼쳐져요', 'Tap a day to open its page', '日付をタップするとその日の記録が開きます'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
        ),
      ),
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
      Navigator.of(context).pop(day);
    },
  );
}
