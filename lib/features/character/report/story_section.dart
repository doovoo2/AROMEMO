import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/format.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/character_report.dart';
import '../../../data/character_report_text.dart';
import '../../../widgets/app_text.dart';
import '../../../widgets/character_card.dart';
import '../../../widgets/surface_card.dart';
import 'day_strip.dart';
import 'reveal.dart';
import 'story_paragraph.dart';

/// 2번 칸: '이렇게 지냈어요'.
///
/// PRO는 성격 소개(손글씨 한 단락 + 성격 세 줄)를 문장 위에 두고 모든 사실을,
/// 무료는 앞의 두 문장만 보입니다. 밑줄 친 말을 누르면 그 자리에서 그날들이 펼쳐집니다.
class StorySection extends StatefulWidget {
  const StorySection({super.key, required this.report, required this.pro});

  final CharacterReport report;
  final bool pro;

  @override
  State<StorySection> createState() => _StorySectionState();
}

class _StorySectionState extends State<StorySection> {
  int? _openIndex;

  @override
  void didUpdateWidget(StorySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report != widget.report || oldWidget.pro != widget.pro) {
      _openIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final facts = widget.pro ? widget.report.facts : widget.report.facts.take(2).toList();
    if (facts.isEmpty && !widget.pro) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final result = widget.report.result;
    final lines = ReportText.story(facts, months: result.months);
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 15,
      height: 1.65,
      color: palette.ink,
    );

    return RevealOnShow(
      child: Column(
        key: const Key('character_story'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportSectionHeader(
            title: ReportText.storyTitle(result.months),
            subtitle: ReportText.storyHint,
          ),
          const SizedBox(height: 12),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.pro) ...[
                  KeyedSubtree(
                    key: const Key('character_personality'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        HandLines(
                          '${result.introLead}\n${result.introPunch}',
                          size: 22,
                          maxLines: 3,
                          color: palette.accent,
                        ),
                        const SizedBox(height: 8),
                        for (final trait in result.character.traits)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: EdgeInsets.only(
                                    top: MediaQuery.textScalerOf(context).scale(7),
                                  ),
                                  child: Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: palette.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    markJapaneseCommas(trait),
                                    phrases: true,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      height: 1.5,
                                      color: palette.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (facts.isNotEmpty) Divider(height: 26, color: palette.paperLine),
                ],
                for (final (i, fact) in facts.indexed) ...[
                  if (i > 0) const SizedBox(height: 10),
                  StoryParagraph(
                    key: Key('story_line_$i'),
                    line: lines[i],
                    open: _openIndex == i ? 0 : null,
                    style: bodyStyle,
                    onTap: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _openIndex = _openIndex == i ? null : i);
                    },
                  ),
                  ReportExpand(
                    child: _openIndex == i
                        ? ReportDayStrip(key: Key('story_days_$i'), logs: fact.logs)
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
