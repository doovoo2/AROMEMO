import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/day_phrase.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/scent_share_sheet.dart';
import '../../widgets/surface_card.dart';
import '../record/newest_per_key.dart';
import '../record/record_sheet.dart';
import 'diary_book.dart';
import 'diary_entry_card.dart';
import 'scent_stats_sheet.dart';

DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
DateTime _mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// 기록: 월별·주간 탐색 달력 + 그날의 한 줄 + 한 장씩 넘기는 다이어리.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// 펼친 장(0 = 가장 오래된 기록). null이면 가장 최근 장.
  int? _page;

  /// 주간 달력에서 사용자가 직접 이동해 보고 있는 주의 월요일. null이면 현재 펼친 장의 주.
  DateTime? _visibleMonday;
  int? _preferredTurns;
  int _lastCount = -1;

  // 페이지 넘김 때마다 전체 로그 정렬·그루핑·한 줄 문구 생성을 반복하지 않도록 캐시합니다.
  List<SprayLog>? _cachedLogsRef;
  Map<String, Perfume>? _cachedByIdRef;
  AppLang? _cachedLang;
  List<SprayLog> _cachedPages = const [];
  Map<DateTime, List<SprayLog>> _cachedGroups = const {};
  Map<DateTime, DayPhrase?> _cachedPhrases = const {};

  void _ensureHistoryCache(List<SprayLog> logs, Map<String, Perfume> byId) {
    if (identical(_cachedLogsRef, logs) &&
        identical(_cachedByIdRef, byId) &&
        _cachedLang == L.current) {
      return;
    }
    _cachedLogsRef = logs;
    _cachedByIdRef = byId;
    _cachedLang = L.current;
    final pages = [...logs]..sort((a, b) => a.sprayedAt.compareTo(b.sprayedAt));
    final groups = <DateTime, List<SprayLog>>{};
    for (final l in pages) {
      (groups[_dayOf(l.sprayedAt)] ??= []).add(l);
    }
    final phrases = <DateTime, DayPhrase?>{
      for (final e in groups.entries) e.key: dayPhraseFor(e.value, (id) => byId[id]),
    };
    _cachedPages = pages;
    _cachedGroups = groups;
    _cachedPhrases = phrases;
  }

  /// 하루 이동은 1페이지, 주차 이동은 2일에 1페이지씩 넘기도록 횟수를 계산합니다.
  static int turnsForDayDelta(int dayDiff, {bool isWeekOrMonthJump = false}) {
    if (!isWeekOrMonthJump && dayDiff <= 1) return 1;
    if (dayDiff <= 2) return 1;
    return (dayDiff / 2).ceil().clamp(1, 4);
  }

  Future<void> _confirmDelete(SprayLog log) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('이 기록을 지울까요?', 'Delete this log?')),
        content: Text(
          tr(
            '${formatDateLong(log.sprayedAt)} ${formatTime(log.sprayedAt)} 기록이 사라져요.',
            'The log from ${formatDateLong(log.sprayedAt)} ${formatTime(log.sprayedAt)} will be removed.',
            '${formatDateLong(log.sprayedAt)} ${formatTime(log.sprayedAt)}の記録が削除されます。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('취소', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            child: Text(tr('지우기', 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    ref.read(logsProvider.notifier).remove(log.id);
    showAppToast(context, tr('기록을 지웠어요', 'Log deleted'), icon: Icons.delete_outline_rounded);
  }

  void _shiftWeek(int deltaWeeks, DateTime currentMonday, List<SprayLog> pages) {
    final nextMonday = DateTime(
      currentMonday.year,
      currentMonday.month,
      currentMonday.day + deltaWeeks * 7,
    );
    final nextSunday = DateTime(nextMonday.year, nextMonday.month, nextMonday.day + 6);
    HapticFeedback.selectionClick();
    // 그 주에 기록이 있으면 가장 최근 기록 페이지로 자동 이동!
    int? targetPage;
    for (var i = pages.length - 1; i >= 0; i--) {
      final d = _dayOf(pages[i].sprayedAt);
      if (!d.isBefore(nextMonday) && !d.isAfter(nextSunday)) {
        targetPage = i;
        break;
      }
    }
    final currentDay = pages.isEmpty
        ? currentMonday
        : _dayOf(pages[(_page ?? pages.length - 1).clamp(0, pages.length - 1)].sprayedAt);
    final int? turns = targetPage == null
        ? null
        : turnsForDayDelta(
            _dayOf(pages[targetPage].sprayedAt).difference(currentDay).inDays.abs(),
            isWeekOrMonthJump: true,
          );
    setState(() {
      _visibleMonday = nextMonday;
      if (targetPage != null) {
        _preferredTurns = turns;
        _page = targetPage;
      }
    });
  }

  void _shiftMonth(int deltaMonths, DateTime currentAnchor, List<SprayLog> pages) {
    final targetMonth = DateTime(currentAnchor.year, currentAnchor.month + deltaMonths, 1);
    HapticFeedback.selectionClick();
    // 해당 월에 속하고 달력 기준 주(목요일)도 같은 달인 가장 최근 기록을 우선 선택
    int? targetPage;
    for (var i = pages.length - 1; i >= 0; i--) {
      final d = _dayOf(pages[i].sprayedAt);
      if (d.year == targetMonth.year && d.month == targetMonth.month) {
        final m = _mondayOf(d);
        final mid = DateTime(m.year, m.month, m.day + 3);
        if (mid.year == targetMonth.year && mid.month == targetMonth.month) {
          targetPage = i;
          break;
        }
        targetPage ??= i;
      }
    }
    setState(() {
      if (targetPage != null) {
        final currentDay = pages.isEmpty
            ? currentAnchor
            : _dayOf(pages[(_page ?? pages.length - 1).clamp(0, pages.length - 1)].sprayedAt);
        _preferredTurns = turnsForDayDelta(
          _dayOf(pages[targetPage].sprayedAt).difference(currentDay).inDays.abs(),
          isWeekOrMonthJump: true,
        );
        _page = targetPage;
        var mon = _mondayOf(pages[targetPage].sprayedAt);
        final mid = DateTime(mon.year, mon.month, mon.day + 3);
        if (mid.month != targetMonth.month) {
          mon = DateTime(mon.year, mon.month, mon.day + (mid.isAfter(targetMonth) ? -7 : 7));
        }
        _visibleMonday = mon;
      } else {
        var mon = _mondayOf(targetMonth);
        if (DateTime(mon.year, mon.month, mon.day + 3).month != targetMonth.month) {
          mon = DateTime(mon.year, mon.month, mon.day + 7);
        }
        _visibleMonday = mon;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final logs = ref.watch(logsProvider);
    final byId = ref.watch(catalogByIdProvider);
    final pad = MediaQuery.paddingOf(context);
    final now = DateTime.now();

    // 장은 오래된 순서, 새 기록이 생기면 가장 최근 장을 펼칩니다.
    _ensureHistoryCache(logs, byId);
    final pages = _cachedPages;
    if (logs.length > _lastCount && _lastCount >= 0) {
      _page = null;
      _visibleMonday = null;
    }
    _lastCount = logs.length;
    final index = pages.isEmpty ? 0 : (_page ?? pages.length - 1).clamp(0, pages.length - 1);

    final groups = _cachedGroups;
    final phrases = _cachedPhrases;
    final selectedDay = pages.isEmpty ? _dayOf(now) : _dayOf(pages[index].sprayedAt);
    final monday = _visibleMonday ?? _mondayOf(selectedDay);
    final weekEnd = DateTime(monday.year, monday.month, monday.day + 6);
    final weekRecordedCount = groups.keys
        .where((d) => !d.isBefore(monday) && !d.isAfter(weekEnd))
        .length;

    // 달력에 표시할 기준 월(그 주의 목요일 기준 ISO 주차 월)
    final weekMid = DateTime(monday.year, monday.month, monday.day + 3);
    final canGoNextWeek = monday.isBefore(_mondayOf(now));
    final canGoNextMonth =
        weekMid.year < now.year || (weekMid.year == now.year && weekMid.month < now.month);

    return Padding(
      // 머리줄 위아래 간격 가운데 6씩은 달 화살표를 누르기 쉽게 머리줄이 품습니다(_MonthPill.tapGap).
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        pad.top + 8 - _MonthPill.tapGap,
        AppSpace.screen,
        pad.bottom + 94,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 좁은 폰·큰 글씨에서는 제목도 살짝 줄어들 수 있게(오른쪽 개수 글자가 먼저 줄어듭니다).
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: _MonthPill.tapGap),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        tr('기록', 'Diary'),
                        maxLines: 1,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                ),
                // 월별 넘김 컨트롤 (◀ 26.12 ▶). 양옆 간격(8)도 알약이 품습니다.
                _MonthPill(
                  anchor: weekMid,
                  canNext: canGoNextMonth,
                  onPrev: () => _shiftMonth(-1, weekMid, pages),
                  onNext: () => _shiftMonth(1, weekMid, pages),
                ),
                // 언어에 따라 길어져도 잘리지 않게, 자리가 모자라면 글자를 줄입니다.
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        pages.isEmpty
                            ? tr('빈 다이어리', 'Empty diary')
                            : tr(
                                '$weekRecordedCount일 · 총 ${pages.length}장',
                                '${weekRecordedCount}d · ${enCount(pages.length, 'page')}',
                                '$weekRecordedCount日 · ${pages.length}枚',
                              ),
                        maxLines: 1,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => showScentStatsSheet(context),
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                  child: Container(
                    height: _headerPillHeight(context),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.chip),
                      border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.28)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bar_chart_rounded, size: 15, color: theme.colorScheme.primary),
                        const SizedBox(width: 3),
                        Text(
                          tr('통계', 'Stats'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          _PhraseCard(
            day: selectedDay,
            monday: monday,
            now: now,
            phrases: phrases,
            canNextWeek: canGoNextWeek,
            onPrevWeek: () => _shiftWeek(-1, monday, pages),
            onNextWeek: () => _shiftWeek(1, monday, pages),
            onDayTap: (day) {
              // 해당 날짜에 기록이 여러 개 있어도 가장 대표(최근) 장으로 1회만 깔끔히 이동
              final i = pages.lastIndexWhere((l) => _dayOf(l.sprayedAt) == day);
              if (i < 0) return;
              final dayDiff = day.difference(selectedDay).inDays.abs();
              HapticFeedback.selectionClick();
              setState(() {
                _preferredTurns = turnsForDayDelta(dayDiff);
                _page = i;
                _visibleMonday = _mondayOf(day);
              });
            },
          ),
          const SizedBox(height: 8),
          Expanded(
            child: pages.isEmpty
                ? const _EmptyBook()
                : Padding(
                    padding: const EdgeInsets.only(left: 6, right: 8, bottom: 2),
                    child: DiaryBook(
                      itemCount: pages.length,
                      index: index,
                      preferredTurns: _preferredTurns,
                      onIndexChanged: (i) => setState(() {
                        _page = i;
                        _preferredTurns = null;
                        _visibleMonday = null;
                      }),
                      itemBuilder: (context, i) => _DiaryPage(
                        log: pages[i],
                        phrase: phrases[_dayOf(pages[i].sprayedAt)],
                        number: i + 1,
                        count: pages.length,
                        now: now,
                        onPrevPage: i > 0
                            ? () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _preferredTurns = 1;
                                  _page = i - 1;
                                  _visibleMonday = null;
                                });
                              }
                            : null,
                        onNextPage: i + 1 < pages.length
                            ? () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _preferredTurns = 1;
                                  _page = i + 1;
                                  _visibleMonday = null;
                                });
                              }
                            : null,
                        onShare: () => showLogShareCardSheet(context, log: pages[i]),
                        onDelete: () => _confirmDelete(pages[i]),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// 머리줄 알약(달·통계)의 높이. 휴대폰 글자를 크게 쓰면 글자가 잘리지 않게 자랍니다(기본 28).
double _headerPillHeight(BuildContext context) =>
    math.max(28, MediaQuery.textScalerOf(context).scale(12) / 12 * 16 + 6);

/// 월별 이동 알약(◀ 12월 ▶).
class _MonthPill extends StatelessWidget {
  const _MonthPill({
    required this.anchor,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
  });

  /// 보이는 알약 위아래·양옆으로 더 눌리는 여백.
  static const double tapGap = 6;
  static const double _sideGap = 8;

  final DateTime anchor;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final pill = Container(
      height: _headerPillHeight(context),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(AppRadii.chip),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ArrowIcon(icon: Icons.chevron_left_rounded, color: accent),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              '${anchor.year % 100}.${anchor.month.toString().padLeft(2, '0')}',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ),
          _ArrowIcon(
            icon: Icons.chevron_right_rounded,
            color: canNext ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.24),
          ),
        ],
      ),
    );
    // 화살표만 누르기에는 작아, 알약의 왼쪽 절반은 이전 달, 오른쪽 절반은 다음 달로 눌립니다.
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _sideGap, vertical: tapGap),
          child: pill,
        ),
        Positioned.fill(
          child: Row(
            children: [
              Expanded(
                child: _TapHalf(tooltip: tr('이전 달', 'Previous month'), onTap: onPrev),
              ),
              Expanded(
                child: _TapHalf(tooltip: tr('다음 달', 'Next month'), onTap: canNext ? onNext : null),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 그림 없이 누르는 자리만 있는 칸.
class _TapHalf extends StatelessWidget {
  const _TapHalf({required this.tooltip, required this.onTap});

  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _ArrowIcon extends StatelessWidget {
  const _ArrowIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 24, height: 24, child: Icon(icon, size: 18, color: color));
}

/// 장 넘김 화살표. [tapPadding]만큼 그림 둘레도 눌립니다.
class _TinyArrowButton extends StatelessWidget {
  const _TinyArrowButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
    required this.tapPadding,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onTap;
  final EdgeInsets tapPadding;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: tapPadding,
          child: _ArrowIcon(icon: icon, color: color),
        ),
      ),
    );
  }
}

/// 그날의 한 줄 + 주차 넘김 화살표(`‹` / `›`)가 붙은 7일 노트 동그라미.
class _PhraseCard extends StatelessWidget {
  const _PhraseCard({
    required this.day,
    required this.monday,
    required this.now,
    required this.phrases,
    required this.canNextWeek,
    required this.onPrevWeek,
    required this.onNextWeek,
    required this.onDayTap,
  });

  final DateTime day;
  final DateTime monday;
  final DateTime now;
  final Map<DateTime, DayPhrase?> phrases;
  final bool canNextWeek;
  final VoidCallback onPrevWeek;
  final VoidCallback onNextWeek;
  final ValueChanged<DateTime> onDayTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final accent = theme.colorScheme.primary;
    final phrase = phrases[day];
    final week = [for (var i = 0; i < 7; i++) DateTime(monday.year, monday.month, monday.day + i)];
    final hasDay = phrases.containsKey(day);
    final label = hasDay
        ? tr(
            '${formatDayHeader(day, now)}의 한 줄',
            "${formatDayHeader(day, now)}'s line",
            '${formatDayHeader(day, now)}のひとこと',
          )
        : tr('오늘의 한 줄', "Today's line");
    final weekMid = DateTime(monday.year, monday.month, monday.day + 3);
    final weekOfMonth = ((weekMid.day - 1) ~/ 7) + 1;

    return SurfaceCard(
      // 양옆 간격(10)은 주 화살표를 누르기 쉽게 화살표가 품습니다.
      padding: const EdgeInsets.fromLTRB(0, 9, 0, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Semantics(
              liveRegion: true,
              label: tr(
                '$label: ${phrase?.text ?? '아직 기록이 없어요'}',
                "$label: ${phrase?.text ?? 'No logs yet'}",
                '$label: ${phrase?.text ?? 'まだ記録がありません'}',
              ),
              excludeSemantics: true,
              child: Row(
                children: [
                  _NoteBadge(phrase: phrase, size: 34),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              tr(
                                '${weekMid.month}월 $weekOfMonth주차',
                                '${monthShortEn(weekMid.month)}, week $weekOfMonth',
                                '${weekMid.month}月 第$weekOfMonth週',
                              ),
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                color: accent.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.centerLeft,
                            // 날짜를 빠르게 오가면 같은 문장의 키가 겹칩니다.
                            children: [...newestPerKey(previous), ?current],
                          ),
                          child: Text(
                            keepWords(
                              phrase?.text ??
                                  tr(
                                    '뿌리고 기록하면 그날의 한 줄이 생겨요',
                                    "Spray and log to get the day's line",
                                  ),
                            ),
                            key: ValueKey(phrase?.text),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'NanumPen',
                              // 손글씨 글꼴에 일본어 글자가 없어 기기 글꼴(더 넓음)로 보이므로 조금 줄입니다.
                              fontSize: L.isJa ? 16 : 21,
                              height: 1.05,
                              color: phrase == null ? palette.inkSoft : palette.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          // 주차 넘김(‹ 이전 주 | 월~일 7일 | 다음 주 ›)
          Row(
            children: [
              _WeekNavButton(
                icon: Icons.chevron_left_rounded,
                tooltip: tr('이전 주', 'Previous week'),
                color: accent,
                tapPadding: const EdgeInsets.fromLTRB(10, 2, 0, 2),
                onTap: onPrevWeek,
              ),
              Expanded(
                child: Row(
                  children: [
                    for (final d in week)
                      Expanded(
                        child: _DayDot(
                          day: d,
                          phrase: phrases[d],
                          recorded: phrases.containsKey(d),
                          selected: d == day,
                          today: d == _dayOf(now),
                          accent: accent,
                          onTap: () => onDayTap(d),
                        ),
                      ),
                  ],
                ),
              ),
              _WeekNavButton(
                icon: Icons.chevron_right_rounded,
                tooltip: tr('다음 주', 'Next week'),
                color: canNextWeek ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.22),
                tapPadding: const EdgeInsets.fromLTRB(0, 2, 10, 2),
                onTap: canNextWeek ? onNextWeek : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekNavButton extends StatelessWidget {
  const _WeekNavButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
    required this.tapPadding,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onTap;

  /// 보이는 칸 바깥으로 더 눌리는 여백. 안쪽은 날짜 칸과 맞닿아 있어 바깥·위아래만 넓힙니다.
  final EdgeInsets tapPadding;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: tapPadding,
          child: Container(
            width: 26,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: onTap != null ? color.withValues(alpha: 0.08) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
        ),
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.day,
    required this.phrase,
    required this.recorded,
    required this.selected,
    required this.today,
    required this.accent,
    required this.onTap,
  });

  final DateTime day;
  final DayPhrase? phrase;
  final bool recorded;
  final bool selected;
  final bool today;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.5);
    return Semantics(
      button: recorded,
      selected: selected,
      label: tr(
        '${day.month}월 ${day.day}일 ${weekdayShort(day)}요일, '
            '${recorded ? phrase?.text ?? '기록 있음' : '기록 없음'}',
        '${weekdayShort(day)}, ${formatMonthDay(day)}, '
            "${recorded ? phrase?.text ?? 'Logged' : 'No log'}",
        '${formatDateLong(day)}、${recorded ? phrase?.text ?? '記録あり' : '記録なし'}',
      ),
      onTap: recorded ? onTap : null,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: recorded ? onTap : null,
        behavior: HitTestBehavior.opaque,
        child: Column(
          children: [
            Text(
              weekdayShort(day),
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                color: today ? accent : muted,
                fontWeight: today ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 28,
              height: 28,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: selected ? accent : Colors.transparent, width: 2),
              ),
              child: recorded
                  ? _NoteBadge(phrase: phrase, size: 20)
                  : CustomPaint(painter: _DashedCircle(muted.withValues(alpha: 0.4))),
            ),
            const SizedBox(height: 1),
            Text(
              '${day.day}',
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                color: selected ? accent : muted,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 노트 그림 동그라미(계열 색 바탕).
class _NoteBadge extends StatelessWidget {
  const _NoteBadge({required this.phrase, required this.size});

  final DayPhrase? phrase;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = phrase;
    final color = p?.kind.color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.16),
      decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.22)),
      child: p == null
          ? Icon(Icons.edit_note_rounded, size: size * 0.6, color: color)
          : Image.asset(p.info.assetPath, fit: BoxFit.contain, gaplessPlayback: true),
    );
  }
}

class _DashedCircle extends CustomPainter {
  _DashedCircle(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final r = size.shortestSide / 2 - 2;
    final c = size.center(Offset.zero);
    const n = 12;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, math.pi / n, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
}

/// 다이어리 한 장: 손글씨 날짜, 그날의 한 줄, 붙여 둔 기록 카드, 클릭 가능한 페이지 넘김 바.
class _DiaryPage extends StatelessWidget {
  const _DiaryPage({
    required this.log,
    required this.phrase,
    required this.number,
    required this.count,
    required this.now,
    required this.onPrevPage,
    required this.onNextPage,
    required this.onShare,
    required this.onDelete,
  });

  final SprayLog log;
  final DayPhrase? phrase;
  final int number;
  final int count;
  final DateTime now;
  final VoidCallback? onPrevPage;
  final VoidCallback? onNextPage;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final hand = TextStyle(fontFamily: 'NanumPen', color: palette.ink, height: 1);
    // 플립 커버처럼 아주 낮은 화면(320 미만)에선 한 화면 배치 대신 카드 높이를 정해 두고 스크롤합니다.
    return LayoutBuilder(
      builder: (context, constraints) {
        final cramped = constraints.hasBoundedHeight && constraints.maxHeight < 320;
        final page = _page(context, palette, accent, hand, cramped);
        return cramped ? SingleChildScrollView(child: page) : page;
      },
    );
  }

  Widget _page(
    BuildContext context,
    AppPalette palette,
    Color accent,
    TextStyle hand,
    bool cramped,
  ) {
    final card = Padding(
      padding: const EdgeInsets.fromLTRB(0, 6, 4, 3),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(color: Color(0x1F2A1F25), blurRadius: 8, offset: Offset(0, 3)),
          ],
        ),
        child: DiaryEntryCard(log: log),
      ),
    );
    // 아래 간격(3)은 장 넘김 화살표를 누르기 쉽게 화살표가 품습니다.
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 6, 8, 0),
      child: Column(
        mainAxisSize: cramped ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final maxW = constraints.maxWidth;
                    final showPhrase = phrase != null && maxW >= 55;
                    final dateMax = showPhrase ? math.min(145.0, math.max(0.0, maxW - 55)) : maxW;
                    return Row(
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: dateMax),
                          child: Text(
                            formatDayHeader(log.sprayedAt, now),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: hand.copyWith(fontSize: 20),
                          ),
                        ),
                        if (showPhrase) ...[
                          const SizedBox(width: 6),
                          SizedBox.square(
                            dimension: 17,
                            child: Image.asset(phrase!.info.assetPath),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              phrase!.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: hand.copyWith(fontSize: L.isJa ? 14 : 17, color: accent),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
              IconButton(
                onPressed: onShare,
                tooltip: tr('9:16 향기 카드 공유', 'Share 9:16 scent card'),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                icon: Icon(Icons.ios_share_rounded, size: 17, color: accent),
              ),
              IconButton(
                onPressed: onDelete,
                tooltip: tr('이 기록 지우기', 'Delete this log'),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                icon: Icon(Icons.delete_outline_rounded, size: 18, color: palette.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: 5),
          // 위·아래 스크롤 없이 한 화면에 장면 + 2배 사진 + 메모·태그·향수 정보 모두 표시!
          if (cramped)
            SizedBox(height: 420, child: card)
          else
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  // 글자를 아주 크게 쓰면 카드 내용이 칸보다 길어집니다. 그때는 카드를 넉넉한 높이로 두고
                  // 위아래로 밀어 봅니다(보통 글자 크기에서는 지금처럼 한 화면에 맞춥니다).
                  final scale = MediaQuery.textScalerOf(context).scale(1);
                  if (scale <= 1.2 || box.maxHeight >= 170 * scale) return card;
                  return SingleChildScrollView(
                    child: SizedBox(height: math.max(420, 240 * scale), child: card),
                  );
                },
              ),
            ),
          // 하단 페이지 넘김 바(‹ 이전 장  ·  N / M  ·  다음 장 ›)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _TinyArrowButton(
                icon: Icons.chevron_left_rounded,
                tooltip: tr('이전 장', 'Previous page'),
                color: onPrevPage != null ? accent : palette.inkSoft.withValues(alpha: 0.25),
                tapPadding: const EdgeInsets.fromLTRB(20, 0, 10, 3),
                onTap: onPrevPage,
              ),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$number / $count',
                      maxLines: 1,
                      style: hand.copyWith(fontSize: 16, color: palette.inkSoft),
                    ),
                  ),
                ),
              ),
              _TinyArrowButton(
                icon: Icons.chevron_right_rounded,
                tooltip: tr('다음 장', 'Next page'),
                color: onNextPage != null ? accent : palette.inkSoft.withValues(alpha: 0.25),
                tapPadding: const EdgeInsets.fromLTRB(10, 0, 20, 3),
                onTap: onNextPage,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 기록이 없을 때의 빈 다이어리. 첫 기록을 바로 시작할 수 있게 합니다.
class _EmptyBook extends ConsumerWidget {
  const _EmptyBook();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final addFirst = ref.watch(collectionProvider.select((c) => c.isEmpty));
    return SingleChildScrollView(
      child: SurfaceCard(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
        child: Column(
          children: [
            Icon(Icons.auto_stories_outlined, size: 34, color: theme.colorScheme.primary),
            const SizedBox(height: 10),
            Text(
              tr('아직 기록이 없어요', 'No logs yet'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              addFirst
                  ? tr(
                      '가진 향수를 하나 담으면\n뿌린 순간이 이곳에 한 장씩 쌓여요.',
                      'Add a perfume you own,\nand each spray becomes a page here.',
                      'お持ちの香水を1本追加すると、\nまとった瞬間がここに1枚ずつ残ります。',
                    )
                  : tr(
                      '향수를 뿌린 순간을 남기면\n이곳에 한 장씩 쌓여요.',
                      'Each spray you log becomes a page here.',
                      '香水をまとった瞬間を残すと、\nここに1枚ずつ増えていきます。',
                    ),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => showRecordSheet(context),
              icon: Icon(
                addFirst ? Icons.bookmark_add_rounded : Icons.water_drop_rounded,
                size: 18,
              ),
              label: Text(
                addFirst
                    ? tr('내 향수 담기', 'Add my perfume', '香水を追加')
                    : tr('첫 기록 남기기', 'Make my first log', '最初の記録を残す'),
              ),
            ),
            if (showSampleTools) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => ref.read(logsProvider.notifier).addDemoData(),
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(tr('샘플 기록 넣어 보기', 'Try adding sample logs')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
