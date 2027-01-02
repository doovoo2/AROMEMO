import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' as fw show Text;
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

/// 2번 칸: '이렇게 지냈어요'.
///
/// PRO는 성격 소개(손글씨 한 단락 + 성격 세 줄)를 문장 위에 두고 모든 사실을,
/// 무료는 앞의 두 문장만 보입니다. 점선 친 숫자를 누르면 그 자리에서 그날들이 펼쳐집니다.
class StorySection extends StatefulWidget {
  const StorySection({super.key, required this.report, required this.pro});

  final CharacterReport report;
  final bool pro;

  @override
  State<StorySection> createState() => _StorySectionState();
}

class _StorySectionState extends State<StorySection> {
  int? _openIndex;
  bool _revealed = false;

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
    final lines = ReportText.story(facts);
    final result = widget.report.result;
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 15,
      height: 1.65,
      color: palette.ink,
    );

    return RevealOnShow(
      onReveal: () {
        if (!_revealed && mounted) setState(() => _revealed = true);
      },
      child: Column(
        key: const Key('character_story'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportSectionHeader(title: ReportText.storyTitle, subtitle: ReportText.storyHint),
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
                                    trait,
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
                  _StoryParagraph(
                    line: lines[i],
                    fact: fact,
                    index: i,
                    expanded: _openIndex == i,
                    revealed: _revealed,
                    style: bodyStyle,
                    onToggle: () {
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

class _StoryParagraph extends StatelessWidget {
  const _StoryParagraph({
    required this.line,
    required this.fact,
    required this.index,
    required this.expanded,
    required this.revealed,
    required this.style,
    required this.onToggle,
  });

  final String line;
  final StoryFact fact;
  final int index;
  final bool expanded;
  final bool revealed;
  final TextStyle? style;
  final VoidCallback onToggle;

  static String _formatAnimated(String template, int value) {
    final digits = RegExp(r'\d+');
    if (digits.hasMatch(template)) return template.replaceFirst(digits, '$value');
    return value == 0 ? '0' : template;
  }

  /// 숫자에 붙여 둘 바로 뒤의 조사·마침표('은', '.', 'は、'). 떼어 두면 그 글자만 다음 줄로 넘어갈 수 있습니다.
  static final _tail = RegExp(r'^(?:[^\sぁ-んァ-ヶ一-龠]{1,4}(?=\s|$)|[ぁ-ん]?[、。」]?)');

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final parts = storyParts(line);
    final tails = [
      for (final (i, part) in parts.indexed)
        part.tap && i + 1 < parts.length ? _tail.stringMatch(parts[i + 1].text) ?? '' : '',
    ];
    return fw.Text.rich(
      TextSpan(
        style: style,
        children: [
          for (final (i, part) in parts.indexed)
            if (!part.tap)
              TextSpan(text: safeWrap(part.text.substring(i == 0 ? 0 : tails[i - 1].length)))
            else
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                // 문장 안의 위젯은 문장이 글자 크기에 맞춰 키워 줍니다. 안에서 또 키우면 두 배가 됩니다.
                child: MediaQuery.withNoTextScaling(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Semantics(
                        button: true,
                        expanded: expanded,
                        label: part.text,
                        child: GestureDetector(
                          key: Key('story_num_$index'),
                          behavior: HitTestBehavior.opaque,
                          onTap: onToggle,
                          child: Container(
                            padding: expanded
                                ? const EdgeInsets.symmetric(horizontal: 2)
                                : EdgeInsets.zero,
                            decoration: BoxDecoration(
                              color: expanded ? palette.accent.withValues(alpha: 0.16) : null,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: CustomPaint(
                              painter: _DottedUnderlinePainter(color: palette.accent),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: CountUpText(
                                  target: fact.logs.length,
                                  finalText: part.text,
                                  format: (v) => _formatAnimated(part.text, v),
                                  active: revealed,
                                  style: style?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: palette.accent,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (tails[i].isNotEmpty) fw.Text(tails[i], style: style),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _DottedUnderlinePainter extends CustomPainter {
  const _DottedUnderlinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final y = size.height - 1;
    for (var x = 1.0; x < size.width - 1; x += 4.5) {
      canvas.drawCircle(Offset(x, y), 0.9, paint);
    }
  }

  @override
  bool shouldRepaint(_DottedUnderlinePainter old) => old.color != color;
}
