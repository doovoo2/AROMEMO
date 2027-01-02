import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/format.dart';
import '../../../core/i18n.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/character_letters_text.dart';
import '../../../data/character_report_text.dart';
import '../../../data/models.dart';
import '../../../data/record_tags.dart';
import '../../../data/weather_recommender.dart';
import '../../../widgets/app_text.dart';
import '../../../widgets/scent_globe_art.dart';
import '../../../widgets/surface_card.dart';
import '../../history/diary_open.dart';

/// 밑줄 친 말이나 순위 줄을 누르면 그 자리에서 펼쳐지는 일기 쪽지들.
///
/// 날짜·날씨와 기온·때와 장소·기분 점·한 줄을 작은 종이에 담아 가로로 놓습니다.
/// 쪽지를 누르면 기록 탭의 그날 일기로 바로 갑니다.
class ReportDayStrip extends ConsumerStatefulWidget {
  const ReportDayStrip({super.key, required this.logs, this.title, this.framed = true});

  final List<SprayLog> logs;
  final String? title;

  /// 문장 아래 여백을 넉넉히 둘지(이야기·장면 아래는 true, Top 5 안쪽은 false).
  final bool framed;

  static const pageSize = 12;

  static String? moodOf(SprayLog log) {
    for (final raw in log.tags) {
      final tag = normalizeRecordTag(raw);
      if (RecordTagCategory.mood.presets.contains(tag)) return tag;
    }
    return null;
  }

  @override
  ConsumerState<ReportDayStrip> createState() => _ReportDayStripState();
}

class _ReportDayStripState extends ConsumerState<ReportDayStrip>
    with SingleTickerProviderStateMixin {
  int _shown = ReportDayStrip.pageSize;
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void initState() {
    super.initState();
    _enter.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _enter.value = 1;
    }
  }

  @override
  void didUpdateWidget(ReportDayStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.logs, widget.logs) && oldWidget.logs.length != widget.logs.length) {
      _shown = ReportDayStrip.pageSize;
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.logs.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final cardWidth = (142 * scale.clamp(1.0, 1.45)).clamp(142.0, 210.0);
    final visible = widget.logs.take(_shown).toList();
    final remaining = widget.logs.length - visible.length;

    final strip = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
      child: AnimatedBuilder(
        animation: _enter,
        builder: (context, _) {
          final rawT = still ? 1.0 : _enter.value;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, log) in visible.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                _buildAnimatedPaper(i, rawT, still, cardWidth, log),
              ],
              if (remaining > 0) ...[
                const SizedBox(width: 10),
                _MorePapersCard(
                  remaining: remaining,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _shown += ReportDayStrip.pageSize);
                  },
                ),
              ],
            ],
          );
        },
      ),
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.title case final title?) ...[
          Text(
            title,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 4),
        ],
        strip,
      ],
    );

    return Padding(
      padding: widget.framed
          ? const EdgeInsets.only(top: 4, bottom: 4)
          : const EdgeInsets.only(top: 4),
      child: content,
    );
  }

  Widget _buildAnimatedPaper(int i, double rawT, bool still, double width, SprayLog log) {
    final delay = (i.clamp(0, 5) * 0.08);
    final t = still
        ? 1.0
        : Curves.easeOutBack.transform(((rawT - delay) / (1 - delay)).clamp(0.0, 1.0));
    final paper = _DiaryPaper(
      log: log,
      index: i,
      width: width,
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(diaryOpenProvider.notifier).open(log.id);
      },
    );
    if (still || rawT >= 1.0) return paper;
    return Opacity(
      opacity: t.clamp(0.0, 1.0),
      child: Transform.translate(offset: Offset(0, -12 * (1 - t)), child: paper),
    );
  }
}

class _DiaryPaper extends StatelessWidget {
  const _DiaryPaper({
    required this.log,
    required this.index,
    required this.width,
    required this.onTap,
  });

  final SprayLog log;
  final int index;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final dateText = formatMonthDay(log.sprayedAt);
    final mood = ReportDayStrip.moodOf(log);
    final weather = WeatherKind.ofLog(log);
    final temp = log.weatherTempC;
    final weatherLine = [
      if (weather != null) weather.label,
      if (temp != null) '${temp.round()}°',
    ].join(', ');
    final places = [
      for (final raw in log.tags)
        if (!RecordTagCategory.mood.presets.contains(normalizeRecordTag(raw)) &&
            normalizeRecordTag(raw).isNotEmpty)
          trData(normalizeRecordTag(raw)),
    ];
    final contextLine = ReportText.list([
      if (log.occasion != Occasion.custom) log.occasion.label,
      ...places.take(2),
    ]);
    final memo = log.memo?.trim();
    final hasMemo = memo != null && memo.isNotEmpty;
    final angle = index.isEven ? -0.022 : 0.019;

    final semanticsParts = [
      dateText,
      if (weatherLine.isNotEmpty) weatherLine,
      if (contextLine.isNotEmpty) contextLine,
      if (mood != null) trData(mood),
      if (hasMemo) memo,
    ];

    return Transform.rotate(
      angle: angle,
      child: Semantics(
        button: true,
        label: semanticsParts.join(', '),
        child: Pressable(
          key: Key('diary_paper_${log.id}'),
          onTap: onTap,
          child: Container(
            width: width,
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
            decoration: BoxDecoration(
              color: dark ? palette.paper : const Color(0xFFFFFDF8),
              borderRadius: BorderRadius.circular(4),
              border: dark ? Border.all(color: palette.paperLine) : null,
              boxShadow: [
                BoxShadow(
                  color: (dark ? Colors.black : const Color(0xFF4A3222)).withValues(
                    alpha: dark ? 0.34 : 0.13,
                  ),
                  blurRadius: 9,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Text(
                    dateText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontFamily: L.isJa ? null : 'NanumPen',
                      fontFamilyFallback: L.isJa ? null : const ['Pretendard', 'Roboto'],
                      fontSize: L.isJa ? 15.5 : 23,
                      fontWeight: L.isJa ? FontWeight.w800 : FontWeight.w400,
                      height: 1.12,
                      color: palette.ink,
                    ),
                  ),
                ),
                if (weatherLine.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  ExcludeSemantics(
                    child: Text(
                      weatherLine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        height: 1.4,
                        color: palette.inkSoft,
                      ),
                    ),
                  ),
                ],
                if (contextLine.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  ExcludeSemantics(
                    child: Text(
                      contextLine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        height: 1.4,
                        color: palette.inkSoft,
                      ),
                    ),
                  ),
                ],
                if (mood != null) ...[
                  const SizedBox(height: 3),
                  ExcludeSemantics(
                    child: Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: kMoodHills[mood]?.fill ?? palette.accent,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            trData(mood),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12.5,
                              height: 1.35,
                              color: palette.inkSoft,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (hasMemo) ...[
                  const SizedBox(height: 5),
                  ExcludeSemantics(
                    child: Text(
                      '“$memo”',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFamily: L.isJa ? null : 'NanumPen',
                        fontFamilyFallback: L.isJa ? null : const ['Pretendard', 'Roboto'],
                        fontSize: L.isJa ? 13 : 19,
                        height: 1.15,
                        color: palette.accent,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MorePapersCard extends StatelessWidget {
  const _MorePapersCard({required this.remaining, required this.onTap});

  final int remaining;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: LetterText.morePapers(remaining),
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        key: const Key('day_strip_more'),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 74, minHeight: 88),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: dark ? palette.paper : const Color(0xFFFFFDF8),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: palette.paperLine),
            boxShadow: [
              BoxShadow(
                color: (dark ? Colors.black : const Color(0xFF4A3222)).withValues(
                  alpha: dark ? 0.3 : 0.1,
                ),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.arrow_forward_rounded, size: 18, color: palette.accent),
              const SizedBox(height: 4),
              Text(
                '+$remaining',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: palette.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
