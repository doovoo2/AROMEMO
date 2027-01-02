import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/format.dart';
import '../../../core/i18n.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/avatar.dart';
import '../../../data/character_report.dart';
import '../../../data/character_report_text.dart';
import '../../../data/models.dart';
import '../../../data/record_tags.dart';
import '../../../widgets/app_text.dart';
import '../../../widgets/diary_scene_view.dart';
import '../../../widgets/scent_globe_art.dart';
import '../../../widgets/surface_card.dart';
import '../../history/diary_open.dart';
import 'reveal.dart';

/// 5번 칸(PRO): 마음 달력.
///
/// 기간의 날들을 기분 색(`kMoodHills`)으로 보여 줍니다.
/// 기분 이름표로 거르거나 날짜를 눌러 그날의 나를 보고 일기로 이동할 수 있습니다.
class MoodCalendarSection extends ConsumerStatefulWidget {
  const MoodCalendarSection({super.key, required this.report, required this.avatar});

  final CharacterReport report;
  final Avatar avatar;

  @override
  ConsumerState<MoodCalendarSection> createState() => _MoodCalendarSectionState();
}

class _MoodCalendarSectionState extends ConsumerState<MoodCalendarSection>
    with SingleTickerProviderStateMixin {
  ReportDay? _selected;
  String? _filterMood;
  bool _revealed = false;
  late final AnimationController _popCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  @override
  void initState() {
    super.initState();
    _selected = _defaultDay(widget.report.days);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _revealed = true;
      _popCtrl.value = 1;
    }
  }

  @override
  void didUpdateWidget(MoodCalendarSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report != widget.report) {
      _selected = _defaultDay(widget.report.days);
      _filterMood = null;
    }
  }

  @override
  void dispose() {
    _popCtrl.dispose();
    super.dispose();
  }

  static ReportDay? _defaultDay(List<ReportDay> days) {
    if (days.isEmpty) return null;
    for (final d in days.reversed) {
      if (d.logs.any((l) => l.memo?.trim().isNotEmpty ?? false)) return d;
    }
    for (final d in days.reversed) {
      if (d.mood != null) return d;
    }
    return days.last;
  }

  void _onReveal() {
    if (_revealed) return;
    _revealed = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _popCtrl.value = 1;
    } else {
      _popCtrl.forward(from: 0);
    }
  }

  List<DateTime> _months() {
    final days = widget.report.days;
    if (days.isEmpty) return const [];
    final first = DateTime(days.first.date.year, days.first.date.month);
    final last = DateTime(days.last.date.year, days.last.date.month);
    final out = <DateTime>[];
    var cur = first;
    while (!cur.isAfter(last)) {
      out.add(cur);
      cur = DateTime(cur.year, cur.month + 1);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.report.days;
    if (days.isEmpty) return const SizedBox.shrink();

    final palette = AppPalette.of(context);
    final byDate = {for (final d in days) d.date: d};
    final months = _months();
    final moods = widget.report.moods;
    final selected = _selected ?? days.last;

    return RevealOnShow(
      onReveal: _onReveal,
      child: Column(
        key: const Key('character_calendar'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportSectionHeader(title: ReportText.calendarTitle, subtitle: ReportText.calendarHint),
          const SizedBox(height: 12),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedBuilder(
                  animation: _popCtrl,
                  builder: (context, _) {
                    final popT = MediaQuery.disableAnimationsOf(context) ? 1.0 : _popCtrl.value;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, month) in months.indexed) ...[
                          if (i > 0) const SizedBox(height: 16),
                          _MonthGrid(
                            month: month,
                            showHeader: months.length > 1,
                            byDate: byDate,
                            selected: selected,
                            filterMood: _filterMood,
                            popT: popT,
                            onSelect: (day) {
                              HapticFeedback.selectionClick();
                              setState(() => _selected = day);
                            },
                          ),
                        ],
                      ],
                    );
                  },
                ),
                if (moods.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (mood, logs) in moods)
                        _MoodFilterChip(
                          mood: mood,
                          count: logs.length,
                          selected: _filterMood == mood,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _filterMood = _filterMood == mood ? null : mood;
                              // 흐려진 날이 아래 칸에 남아 있지 않게, 고른 마음의 마지막 날을 보여 줍니다.
                              if (_filterMood != null && selected.mood != mood) {
                                _selected =
                                    days.where((d) => d.mood == mood).lastOrNull ?? _selected;
                              }
                            });
                          },
                        ),
                    ],
                  ),
                ],
                Divider(height: 24, color: palette.paperLine),
                _SelectedDaySummary(
                  day: selected,
                  avatar: widget.avatar,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(diaryOpenProvider.notifier).open(selected.logs.last.id);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.showHeader,
    required this.byDate,
    required this.selected,
    required this.filterMood,
    required this.popT,
    required this.onSelect,
  });

  final DateTime month;
  final bool showHeader;
  final Map<DateTime, ReportDay> byDate;
  final ReportDay selected;
  final String? filterMood;
  final double popT;
  final ValueChanged<ReportDay> onSelect;

  static List<String> get _weekdays => [
    tr('일', 'S', '日'),
    tr('월', 'M', '月'),
    tr('화', 'T', '火'),
    tr('수', 'W', '水'),
    tr('목', 'T', '木'),
    tr('금', 'F', '金'),
    tr('토', 'S', '土'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingBlanks = month.weekday % 7; // 일요일=0 .. 토요일=6
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;
    final weeks = totalCells ~/ 7;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader) ...[
          Text(
            tr(
              '${month.year}년 ${month.month}월',
              '${monthShortEn(month.month)} ${month.year}',
              '${month.year}年${month.month}月',
            ),
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            for (final wd in _weekdays)
              Expanded(
                child: Text(
                  wd,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.inkSoft,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var w = 0; w < weeks; w++)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(child: _buildCell(context, w * 7 + c - leadingBlanks + 1, daysInMonth)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCell(BuildContext context, int dayNum, int daysInMonth) {
    if (dayNum < 1 || dayNum > daysInMonth) return const SizedBox.shrink();
    final date = DateTime(month.year, month.month, dayNum);
    final entry = byDate[date];
    final palette = AppPalette.of(context);
    final theme = Theme.of(context);

    if (entry == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$dayNum',
              maxLines: 1,
              style: theme.textTheme.labelSmall?.copyWith(
                color: palette.inkSoft.withValues(alpha: 0.45),
              ),
            ),
          ),
        ),
      );
    }

    final fill = entry.mood != null ? kMoodHills[entry.mood]!.fill : palette.paperLine;
    final fg = entry.mood != null ? kMoodInk : palette.ink;
    final dimmed = filterMood != null && entry.mood != filterMood;
    final isSelected = selected.date == entry.date;
    final delay = ((dayNum - 1) / daysInMonth) * 0.45;
    final localT = ((popT - delay) / 0.55).clamp(0.0, 1.0);
    final scale = Curves.easeOutBack.transform(localT).clamp(0.0, 1.15);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: AspectRatio(
        aspectRatio: 1,
        child: Semantics(
          button: true,
          selected: isSelected,
          label:
              '${formatMonthDay(date)} ${entry.mood != null ? trData(entry.mood!) : ReportText.noMood}',
          excludeSemantics: true,
          child: GestureDetector(
            key: Key('cal_day_${date.year}_${date.month}_${date.day}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelect(entry),
            child: Transform.scale(
              scale: scale,
              child: AnimatedOpacity(
                opacity: dimmed ? 0.22 : 1.0,
                duration: const Duration(milliseconds: 180),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fill,
                    border: isSelected ? Border.all(color: palette.ink, width: 2.2) : null,
                  ),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$dayNum',
                      maxLines: 1,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: fg),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoodFilterChip extends StatelessWidget {
  const _MoodFilterChip({
    required this.mood,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String mood;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final dot = kMoodHills[mood]!.fill;
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        key: Key('cal_mood_$mood'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: selected ? dot.withValues(alpha: 0.24) : palette.paper,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? palette.ink : palette.paperLine, width: 1.4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(shape: BoxShape.circle, color: dot),
              ),
              const SizedBox(width: 6),
              Text(
                '${trData(mood)} $count',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w700, color: palette.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedDaySummary extends StatelessWidget {
  const _SelectedDaySummary({required this.day, required this.avatar, required this.onTap});

  final ReportDay day;
  final Avatar avatar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final primary = day.logs.last;
    final extras = <String>{
      for (final log in day.logs)
        for (final raw in log.tags)
          if (!RecordTagCategory.mood.presets.contains(normalizeRecordTag(raw)))
            trData(normalizeRecordTag(raw)),
    }.where((s) => s.isNotEmpty).toList();
    final memo = day.logs.reversed
        .map((l) => l.memo?.trim())
        .where((m) => m != null && m.isNotEmpty)
        .firstOrNull;
    final sub = extras.isNotEmpty
        ? extras.join(' · ')
        : primary.occasion != Occasion.custom
        ? primary.occasion.label
        : '';

    return PressableButton(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 52,
              height: 62,
              child: DiarySceneView(log: primary, avatar: primary.avatar ?? avatar),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatMonthDay(day.date)} · ${day.mood != null ? trData(day.mood!) : ReportText.noMood}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: palette.ink,
                  ),
                ),
                if (sub.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(sub, style: theme.textTheme.bodySmall?.copyWith(color: palette.inkSoft)),
                ],
                if (memo != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    '“$memo”',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: palette.ink, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 18, color: palette.inkSoft),
        ],
      ),
    );
  }
}
