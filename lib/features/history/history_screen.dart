import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/day_phrase.dart';
import '../../data/models.dart';
import '../../data/stickers.dart' show StickerGroup, StickerTitle;
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/log_menu.dart';
import '../../widgets/scent_share_sheet.dart';
import '../../widgets/side_safe.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/title_plate.dart';
import '../character/scent_character_screen.dart';
import '../record/record_sheet.dart';
import '../settings/diary_file_buttons_stub.dart'
    if (dart.library.io) '../settings/diary_file_buttons.dart';
import 'backup_reminder_card.dart';
import 'day_dot.dart';
import 'diary_book.dart';
import 'diary_entry_card.dart';
import 'diary_open.dart';
import 'month_calendar_sheet.dart';
import 'scent_stats_sheet.dart';
import 'week_strip.dart';

DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// 기록: 밀어서 넘기는 주간 줄(달 이름을 누르면 한 달 달력) + 한 장씩 넘기는 다이어리.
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

  /// 펼친 장의 기록 번호. 날짜를 고쳐 차례가 바뀌어도 보던 기록을 그대로 펼쳐 둡니다.
  String? _openId;

  /// 장들의 차례가 바뀔 때마다 올라갑니다.
  int _order = 0;

  /// 이미 펼쳐 준 요청("기록했어요" 알림을 누른 것).
  DiaryOpenRequest? _opened;

  // 페이지 넘김 때마다 전체 로그 정렬·그루핑·한 줄 문구 생성을 반복하지 않도록 캐시합니다.
  Object? _cacheKey;
  List<SprayLog> _cachedPages = const [];
  Map<DateTime, DayPhrase?> _cachedPhrases = const {};
  Map<(int, int), int> _cachedMonthCounts = const {};

  void _ensureHistoryCache(List<SprayLog> logs, Map<String, Perfume> byId) {
    final key = (logs, byId, L.current);
    if (_cacheKey == key) return;
    _cacheKey = key;
    final pages = [...logs]..sort((a, b) => a.sprayedAt.compareTo(b.sprayedAt));
    if (!listEquals([for (final l in pages) l.id], [for (final l in _cachedPages) l.id])) _order++;
    final groups = <DateTime, List<SprayLog>>{};
    final monthCounts = <(int, int), int>{};
    for (final l in pages) {
      (groups[_dayOf(l.sprayedAt)] ??= []).add(l);
      monthCounts.update((l.sprayedAt.year, l.sprayedAt.month), (n) => n + 1, ifAbsent: () => 1);
    }
    final phrases = <DateTime, DayPhrase?>{
      for (final e in groups.entries) e.key: dayPhraseFor(e.value, (id) => byId[id]),
    };
    _cachedPages = pages;
    _cachedMonthCounts = monthCounts;
    _cachedPhrases = phrases;
  }

  /// 책장을 몇 번 넘기는지: 이틀까지는 한 번, 그 뒤로는 이틀에 한 번씩 네 번까지.
  static int _turnsBetween(DateTime a, DateTime b) =>
      (a.difference(b).inDays.abs() / 2).ceil().clamp(1, 4);

  /// 그 달에 남긴 장 수.
  String _monthCount(DateTime month, DateTime now) {
    final count = _cachedMonthCounts[(month.year, month.month)] ?? 0;
    return month.year == now.year && month.month == now.month
        ? tr('이번 달 $count장', '${enCount(count, 'page')} this month', '今月 $count枚')
        : tr('$count장', enCount(count, 'page'), '$count枚');
  }

  /// 주간 줄을 밀어 다른 주에 멈췄을 때.
  void _goWeek(DateTime nextMonday, DateTime from, List<SprayLog> pages) {
    HapticFeedback.selectionClick();
    // 그 주에 기록이 있으면 가장 최근 기록을 펼칩니다.
    final page = pages.lastIndexWhere((l) => mondayOf(l.sprayedAt) == nextMonday);
    setState(() {
      _visibleMonday = nextMonday;
      if (page >= 0) {
        _preferredTurns = _turnsBetween(_dayOf(pages[page].sprayedAt), from);
        _page = page;
      }
    });
  }

  /// 그날의 기록을 펼칩니다. 여러 장이면 가장 늦은 장으로 한 번만 이동합니다.
  void _openDay(DateTime day, DateTime from, List<SprayLog> pages) {
    final i = pages.lastIndexWhere((l) => _dayOf(l.sprayedAt) == day);
    if (i < 0) return;
    setState(() {
      _preferredTurns = _turnsBetween(day, from);
      _page = i;
      _visibleMonday = mondayOf(day);
    });
  }

  Future<void> _pickDay(DateTime month, DateTime from) async {
    HapticFeedback.selectionClick();
    final day = await showMonthCalendar(
      context,
      month: month,
      selected: from,
      today: _dayOf(ref.read(diaryClockProvider)()),
      phrases: _cachedPhrases,
    );
    if (day == null || !mounted) return;
    HapticFeedback.selectionClick();
    _openDay(day, from, _cachedPages);
  }

  void _turnTo(int page) {
    HapticFeedback.selectionClick();
    setState(() {
      _preferredTurns = 1;
      _page = page;
      _visibleMonday = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final logs = ref.watch(logsProvider);
    final byId = ref.watch(catalogByIdProvider);
    final pad = MediaQuery.paddingOf(context);
    final now = ref.watch(diaryClockProvider)();

    // 장은 오래된 순서, 새 기록이 생기면 가장 최근 장을 펼칩니다.
    final order = _order;
    _ensureHistoryCache(logs, byId);
    final pages = _cachedPages;
    if (logs.length > _lastCount && _lastCount >= 0) {
      _page = null;
      _visibleMonday = null;
    } else if (logs.length == _lastCount && order != _order) {
      final moved = pages.indexWhere((l) => l.id == _openId);
      if (moved >= 0) {
        _page = moved;
        _visibleMonday = null;
      }
    }
    _lastCount = logs.length;
    final open = ref.watch(diaryOpenProvider);
    if (!identical(open, _opened)) {
      _opened = open;
      final wanted = pages.indexWhere((l) => l.id == open?.logId);
      if (wanted >= 0) {
        _page = wanted;
        _visibleMonday = null;
      }
    }
    final index = pages.isEmpty ? 0 : (_page ?? pages.length - 1).clamp(0, pages.length - 1);
    _openId = pages.isEmpty ? null : pages[index].id;

    final phrases = _cachedPhrases;
    final today = _dayOf(now);
    final selectedDay = pages.isEmpty ? today : _dayOf(pages[index].sprayedAt);
    final monday = _visibleMonday ?? mondayOf(selectedDay);

    final firstDay = pages.isEmpty ? today : _dayOf(pages.first.sprayedAt);

    // 위에 적는 달: 펼친 날이 보이는 주에 있으면 그날의 달, 기록이 없는 주로 밀었으면 그 주 목요일의 달.
    final shownMonth = mondayOf(selectedDay) == monday
        ? selectedDay
        : DateTime(monday.year, monday.month, monday.day + 3);
    // 첫 기록이 있는 주부터 이번 주까지 밀어서 봅니다(기기 시계가 바뀌어 더 뒤의 기록이 있으면 그 주까지).
    final thisMonday = mondayOf(now);
    final firstMonday = pages.isEmpty ? thisMonday : mondayOf(pages.first.sprayedAt);
    final lastMonday = pages.isEmpty ? thisMonday : mondayOf(pages.last.sprayedAt);

    final showBackupReminder = !kIsWeb && ref.watch(backupReminderProvider);
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    final backupCard = BackupReminderCard(onCreate: () => runDiaryFileBackup(context, ref));

    final activeTitle = ref.watch(stickerTitleProvider);

    Widget header(double width) {
      final headingText = tr('기록', 'Diary');
      final headingStyle = theme.textTheme.headlineMedium?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        height: 1.1,
      );
      return Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 2),
        child: Row(
          children: [
            // 좁은 폰·큰 글씨에서는 제목이 살짝 줄어들고, 이름표는 한 줄에 못 들어가면 짧은 그림 이름표로 바뀝니다.
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final heading = Text(headingText, maxLines: 1, style: headingStyle);
                  if (activeTitle == null) {
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: heading,
                    );
                  }
                  const plateFont = 10.0;
                  final ruler = textRuler(context, headingStyle);
                  final headingW = rulerWidth(ruler, headingText);
                  ruler.dispose();
                  final em = MediaQuery.textScalerOf(context).scale(plateFont);
                  final plateRuler = textRuler(
                    context,
                    const TextStyle(fontSize: plateFont, fontWeight: FontWeight.w800),
                  );
                  final labelW = rulerWidth(plateRuler, activeTitle.label);
                  plateRuler.dispose();
                  final extra =
                      activeTitle == StickerTitle.legend || activeTitle.group == StickerGroup.places
                      ? em * 4.5
                      : em * 3.85;
                  final fullPlateW = labelW + extra;
                  final fitsFull = textScale < 1.3 && headingW + 8 + fullPlateW <= box.maxWidth;
                  return FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        heading,
                        const SizedBox(width: 8),
                        TitlePlate(
                          activeTitle,
                          key: const Key('history_title_plate'),
                          fontSize: plateFont,
                          compact: !fitsFull,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            _HeaderPill(
              key: const Key('open_character'),
              icon: Icons.theater_comedy_outlined,
              label: tr('캐릭터', 'Character', 'キャラ'),
              iconOnly: textScale >= 1.3 || width < 300,
              dot: ref.watch(arrivedCharacterProvider) != null,
              onTap: () => Navigator.of(context).push(ScentCharacterScreen.route()),
            ),
            _HeaderPill(
              icon: Icons.bar_chart_rounded,
              label: tr('통계', 'Stats'),
              onTap: () => showScentStatsSheet(context),
            ),
          ],
        ),
      );
    }

    final calendarCard = SurfaceCard(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MonthRow(
            month: shownMonth,
            count: _monthCount(shownMonth, now),
            onTap: () => _pickDay(shownMonth, selectedDay),
          ),
          WeekStrip(
            monday: monday,
            first: firstMonday.isBefore(thisMonday) ? firstMonday : thisMonday,
            last: lastMonday.isAfter(thisMonday) ? lastMonday : thisMonday,
            onWeekChanged: (next) => _goWeek(next, selectedDay, pages),
            dayBuilder: (day) => DayDot(
              day: day,
              phrase: phrases[day],
              recorded: phrases.containsKey(day),
              selected: day == selectedDay && phrases.containsKey(day),
              today: day == today,
              outside: day.isAfter(today) || day.isBefore(firstDay),
              onTap: () {
                if (phrases.containsKey(day)) HapticFeedback.selectionClick();
                _openDay(day, selectedDay, pages);
              },
            ),
          ),
        ],
      ),
    );

    final book = pages.isEmpty
        ? const _EmptyBook()
        : Padding(
            padding: const EdgeInsets.only(left: 6, right: 8, bottom: 2),
            child: DiaryBook(
              itemCount: pages.length,
              index: index,
              order: _order,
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
                onPrevPage: i > 0 ? () => _turnTo(i - 1) : null,
                onNextPage: i + 1 < pages.length ? () => _turnTo(i + 1) : null,
                onShare: () => showLogShareCardSheet(context, log: pages[i]),
                onEdit: ({bool memo = false}) =>
                    showEditLogSheet(context, pages[i], focusMemo: memo),
                onDelete: () => confirmDeleteLog(context, pages[i]),
              ),
            ),
          );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        pad.top + 2,
        AppSpace.screen,
        pad.bottom + tabBarRoom(context),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final BoxConstraints(maxWidth: width, maxHeight: height) = constraints;
          // 펼친 폴더블·눕힌 태블릿처럼 넓고 낮은 화면에서는 일기장이 납작해지지 않게 달력을 왼쪽에 둡니다.
          if (width >= 700 && width > height) {
            final side = (width * 0.4).clamp(320.0, 380.0);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: side,
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header(side),
                        backupCard,
                        SurfaceCard(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
                          child: MonthCalendar(
                            month: DateTime(selectedDay.year, selectedDay.month),
                            selected: selectedDay,
                            today: today,
                            phrases: phrases,
                            onPick: (day) => _openDay(day, selectedDay, pages),
                            footer: (month) => _monthCount(month, now),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(padding: const EdgeInsets.only(top: 6), child: book),
                ),
              ],
            );
          }
          // 작은 폰·큰 글씨에서는 백업 권유 카드가 일기장을 누르지 않게 함께 스크롤합니다.
          // 플립 바깥 화면처럼 아주 낮으면 카드가 없어도 함께 스크롤해, 일기 한 장이 화면을 거의 다 쓰게 합니다.
          final veryLow = height < 520;
          final scrollTogether =
              veryLow || (showBackupReminder && (height < 680 || textScale >= 1.4));
          if (scrollTogether) {
            final bookHeight = math.max(
              360.0,
              veryLow ? math.min(height - 8, 440.0) : height * 0.64,
            );
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header(width),
                  backupCard,
                  calendarCard,
                  const SizedBox(height: 8),
                  SizedBox(height: bookHeight, child: book),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header(width),
              backupCard,
              calendarCard,
              const SizedBox(height: 8),
              Expanded(child: book),
            ],
          );
        },
      ),
    );
  }
}

/// 머리줄 오른쪽의 알약 단추. 보이는 알약 둘레까지 눌립니다(높이 44).
class _HeaderPill extends StatelessWidget {
  const _HeaderPill({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconOnly = false,
    this.dot = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// 좁은 화면·큰 글씨에서는 그림만 보이고 이름은 화면 낭독기로 읽습니다.
  final bool iconOnly;

  /// 새 소식이 있다는 점.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Semantics(
      button: true,
      label: iconOnly ? label : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(7, 5, 0, 5),
          child: Badge(
            isLabelVisible: dot,
            smallSize: 9,
            backgroundColor: accent,
            child: Container(
              constraints: const BoxConstraints(minHeight: 34),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadii.chip),
                border: Border.all(color: accent.withValues(alpha: 0.28)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 17, color: accent),
                  if (!iconOnly) ...[
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 주간 줄 위: 누르면 한 달 달력이 열리는 달 이름과, 그 달에 남긴 장 수.
class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.month, required this.count, required this.onTap});

  final DateTime month;
  final String count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              button: true,
              hint: tr('한 달 달력 열기', 'Open the month calendar', '1か月のカレンダーを開く'),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.only(left: 16, right: 12),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          formatYearMonth(month),
                          maxLines: 1,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 2),
                        Icon(Icons.expand_more_rounded, size: 20, color: theme.colorScheme.primary),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // 글자를 크게 써도 달 이름 자리를 남기도록, 반보다 길면 글자를 줄입니다.
        Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.44),
          padding: const EdgeInsets.only(right: 16),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              count,
              maxLines: 1,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.64),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 다이어리 한 장: 날짜와 그날의 한 줄, 붙여 둔 기록 카드, 지난 기록·다음 기록.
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
    required this.onEdit,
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

  /// 고치기. `memo`면 한 줄 칸에 바로 적을 수 있게 엽니다.
  final void Function({bool memo}) onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final hand = TextStyle(fontFamily: 'NanumPen', color: palette.ink, height: 1);
    // 플립 커버처럼 아주 낮은 화면(320 미만)에선 한 화면 배치 대신 카드 높이를 정해 두고 스크롤합니다.
    return LayoutBuilder(
      builder: (context, constraints) {
        final cramped = constraints.maxHeight < 320;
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
    // 좁은 분할 화면에서는 날짜가 잘리지 않게 노트 그림을 빼고 두 줄로 둡니다.
    final tight = MediaQuery.sizeOf(context).width < 300;
    final dateStyle = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: palette.inkSoft, fontWeight: FontWeight.w600);
    final card = Padding(
      padding: const EdgeInsets.fromLTRB(0, 7, 2, 3),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(color: Color(0x1F2A1F25), blurRadius: 8, offset: Offset(0, 3)),
          ],
        ),
        child: DiaryEntryCard(log: log, onEditMemo: () => onEdit(memo: true)),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 4, 6, 0),
      child: Column(
        mainAxisSize: cramped ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 늘 자리를 차지하는 줄이라, 글자를 아주 크게 써도 사진을 밀어내지 않을 만큼만 키웁니다.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Row(
              children: [
                if (phrase != null && !tight) ...[
                  NoteBadge(phrase: phrase, size: 31),
                  const SizedBox(width: 7),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 'Wednesday, Dec 30 · Yesterday'처럼 길어도 끝까지 보이게, 넘칠 때만 줄입니다.
                      if (tight)
                        Text(_dateLine, style: dateStyle)
                      else
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(_dateLine, maxLines: 1, style: dateStyle),
                        ),
                      if (phrase != null) ...[
                        const SizedBox(height: 1),
                        // 한 줄은 이 자리에만 나오므로, 길면 자르지 않고 글자를 줄여 끝까지 보입니다.
                        if (tight)
                          Text(
                            phrase!.text,
                            style: hand.copyWith(fontSize: L.isJa ? 12 : 17, color: accent),
                          )
                        else
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              phrase!.text,
                              maxLines: 1,
                              // 손글씨 글꼴에 일본어 글자가 없어 기기 글꼴(더 넓음)로 보이므로 조금 줄입니다.
                              style: hand.copyWith(fontSize: L.isJa ? 15 : 21, color: accent),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onShare,
                  tooltip: tr('9:16 향기 카드 공유', 'Share 9:16 scent card'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
                  icon: Icon(Icons.ios_share_rounded, size: 19, color: accent),
                ),
                LogMenu(color: palette.inkSoft, onEdit: onEdit, onDelete: onDelete),
              ],
            ),
          ),
          if (cramped)
            ConstrainedBox(constraints: const BoxConstraints(minHeight: 420), child: card)
          else
            Expanded(
              child: LayoutBuilder(
                // 보통은 한 화면에 맞고, 작은 폰·큰 글씨·긴 글로 사진이 너무 작아질 때만 카드가 길어져
                // 위아래로 밀어 봅니다.
                builder: (context, box) => ClipRect(
                  clipper: const _AroundCard(),
                  child: SingleChildScrollView(
                    primary: false,
                    clipBehavior: Clip.none,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: card,
                    ),
                  ),
                ),
              ),
            ),
          _PageNav(
            number: number,
            count: count,
            counterStyle: hand.copyWith(fontSize: 17, color: palette.inkSoft),
            onPrev: onPrevPage,
            onNext: onNextPage,
          ),
        ],
      ),
    );
  }

  /// 12월 23일 수요일 · 오늘
  String get _dateLine {
    final date = formatDateLong(log.sprayedAt);
    final day = _dayOf(log.sprayedAt);
    final near = day == _dayOf(now) || day == DateTime(now.year, now.month, now.day - 1);
    return near ? '$date · ${formatDayHeader(log.sprayedAt, now)}' : date;
  }
}

/// 카드 밖으로 나온 마스킹 테이프와 그림자까지 보이게, 스크롤하는 자리보다 조금 넓게 자릅니다.
class _AroundCard extends CustomClipper<Rect> {
  const _AroundCard();

  @override
  Rect getClip(Size size) =>
      const EdgeInsets.fromLTRB(12, 6, 12, 8).inflateRect(Offset.zero & size);

  @override
  bool shouldReclip(_AroundCard oldClipper) => false;
}

/// 장 아래의 '‹ 지난 기록 · 15 / 15 · 다음 기록 ›'. 화면에 하나뿐인 넘김 단추라 글자로 씁니다.
class _PageNav extends StatelessWidget {
  const _PageNav({
    required this.number,
    required this.count,
    required this.counterStyle,
    required this.onPrev,
    required this.onNext,
  });

  final int number;
  final int count;
  final TextStyle counterStyle;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget button(String label, IconData icon, VoidCallback? onTap, {required bool left}) {
      final color = onTap == null
          ? theme.colorScheme.onSurface.withValues(alpha: 0.3)
          : theme.colorScheme.primary;
      final arrow = Icon(icon, size: 20, color: color);
      return Expanded(
        flex: 3,
        child: Semantics(
          button: true,
          enabled: onTap != null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              alignment: left ? Alignment.centerLeft : Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (left) arrow,
                    Text(
                      label,
                      maxLines: 1,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (!left) arrow,
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: Row(
        children: [
          button(tr('지난 기록', 'Previous', '前の記録'), Icons.chevron_left_rounded, onPrev, left: true),
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$number / $count', maxLines: 1, style: counterStyle),
            ),
          ),
          button(tr('다음 기록', 'Next', '次の記録'), Icons.chevron_right_rounded, onNext, left: false),
          const SizedBox(width: 4),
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
