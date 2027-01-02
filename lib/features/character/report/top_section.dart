import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/theme/app_palette.dart';
import '../../../data/character_report.dart';
import '../../../data/character_report_text.dart';
import '../../../widgets/app_text.dart';
import '../../../widgets/perfume_image.dart';
import '../../../widgets/scent_globe_art.dart';
import '../../../widgets/surface_card.dart';
import 'day_strip.dart';
import 'reveal.dart';

/// 8번 칸(PRO): 나의 Top 5.
///
/// 마음·자리·순간·옷차림·향 다섯 이름표 가운데 비어 있지 않은 것만 보입니다.
/// 줄을 누르면 그날들이 아래로 펼쳐집니다.
class TopSection extends StatefulWidget {
  const TopSection({super.key, required this.report});

  final CharacterReport report;

  @override
  State<TopSection> createState() => _TopSectionState();
}

class _TopSectionState extends State<TopSection> with SingleTickerProviderStateMixin {
  ReportTop? _tab;
  int? _openRow;
  bool _revealed = false;
  late final AnimationController _barCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  List<ReportTop> get _available => [
    for (final kind in ReportTop.values)
      if (widget.report.top(kind).isNotEmpty) kind,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _revealed = true;
      _barCtrl.value = 1;
    }
  }

  @override
  void didUpdateWidget(TopSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report != widget.report) {
      _tab = null;
      _openRow = null;
    }
  }

  @override
  void dispose() {
    _barCtrl.dispose();
    super.dispose();
  }

  void _onReveal() {
    if (_revealed) return;
    _revealed = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _barCtrl.value = 1;
    } else {
      _barCtrl.forward(from: 0);
    }
  }

  static String _labelOf(ReportTop kind) => switch (kind) {
    ReportTop.mood => ReportText.tabMood,
    ReportTop.place => ReportText.tabPlace,
    ReportTop.moment => ReportText.tabMoment,
    ReportTop.look => ReportText.tabLook,
    ReportTop.scent => ReportText.tabScent,
  };

  @override
  Widget build(BuildContext context) {
    final tabs = _available;
    if (tabs.isEmpty) return const SizedBox.shrink();

    final current = tabs.contains(_tab) ? _tab! : tabs.first;
    final ranks = widget.report.top(current);
    final maxCount = math.max(1, ranks.first.logs.length);
    final still = MediaQuery.disableAnimationsOf(context);

    return RevealOnShow(
      onReveal: _onReveal,
      child: Column(
        key: const Key('character_top'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportSectionHeader(title: ReportText.topTitle, subtitle: ReportText.topHint),
          const SizedBox(height: 12),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (tabs.length > 1) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (i, kind) in tabs.indexed) ...[
                          if (i > 0) const SizedBox(width: 5),
                          _TopTab(
                            kind: kind,
                            label: _labelOf(kind),
                            selected: kind == current,
                            onTap: () {
                              if (kind == current) return;
                              HapticFeedback.selectionClick();
                              setState(() {
                                _tab = kind;
                                _openRow = null;
                              });
                              if (!still) _barCtrl.forward(from: 0);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                AnimatedBuilder(
                  animation: _barCtrl,
                  builder: (context, _) {
                    final t = still ? 1.0 : _barCtrl.value;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, rank) in ranks.indexed) ...[
                          if (i > 0) const SizedBox(height: 6),
                          _TopRow(
                            rank: rank,
                            index: i,
                            fraction: rank.logs.length / maxCount,
                            progress: Curves.easeOutCubic.transform(
                              ((t - i * 0.08) / 0.68).clamp(0.0, 1.0),
                            ),
                            revealed: _revealed,
                            expanded: _openRow == i,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _openRow = _openRow == i ? null : i);
                            },
                          ),
                          ReportExpand(
                            child: _openRow == i
                                ? Padding(
                                    padding: const EdgeInsets.only(left: 44),
                                    child: ReportDayStrip(
                                      key: Key('top_days_${current.name}_$i'),
                                      logs: rank.logs,
                                      framed: false,
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    );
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

class _TopTab extends StatelessWidget {
  const _TopTab({
    required this.kind,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ReportTop kind;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        key: Key('top_tab_${kind.name}'),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? palette.accent : palette.paper,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? palette.accent : palette.paperLine),
          ),
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: selected ? theme.colorScheme.onPrimary : palette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.rank,
    required this.index,
    required this.fraction,
    required this.progress,
    required this.revealed,
    required this.expanded,
    required this.onTap,
  });

  final ReportRank rank;
  final int index;
  final double fraction;
  final double progress;
  final bool revealed;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final moodFill = rank.mood != null ? kMoodHills[rank.mood]?.fill : null;
    final badgeBg = moodFill ?? palette.accent.withValues(alpha: 0.14);
    final badgeFg = moodFill != null ? kMoodInk : palette.accent;

    // 글자를 크게 쓰면 이름이 낱말 가운데서 끊기지 않게 횟수를 막대 옆으로 내립니다.
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final count = CountUpText(
      target: rank.logs.length,
      finalText: ReportText.count(rank.logs.length),
      format: ReportText.count,
      active: revealed,
      textAlign: TextAlign.end,
      style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800, color: palette.ink),
    );
    final bar = ClipRRect(
      borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
      child: Container(
        height: 8,
        color: palette.paperLine.withValues(alpha: 0.7),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: (fraction * progress).clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              color: moodFill ?? palette.accent,
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      expanded: expanded,
      child: InkWell(
        key: Key('top_row_$index'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (rank.perfume case final perfume?)
                SizedBox(
                  width: 34,
                  height: 38,
                  child: Center(child: PerfumeImage(perfume: perfume, size: 36)),
                )
              else
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: badgeBg),
                  alignment: Alignment.center,
                  child: Text(
                    '${index + 1}',
                    maxLines: 1,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: badgeFg),
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      rank.label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 5),
                    if (large)
                      Row(
                        children: [
                          Expanded(child: bar),
                          const SizedBox(width: 10),
                          count,
                        ],
                      )
                    else
                      bar,
                  ],
                ),
              ),
              if (!large) ...[const SizedBox(width: 10), count],
              const SizedBox(width: 2),
              Icon(
                expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                size: 18,
                color: palette.inkSoft,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
