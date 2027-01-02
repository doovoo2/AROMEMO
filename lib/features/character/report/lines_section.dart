import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/format.dart';
import '../../../core/i18n.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/character_report.dart';
import '../../../data/character_report_text.dart';
import '../../../data/record_tags.dart';
import '../../../widgets/app_text.dart';
import '../../../widgets/character_card.dart';
import '../../../widgets/surface_card.dart';
import '../../history/diary_open.dart';
import 'reveal.dart';

/// 7번 칸(PRO): 내가 쓴 말.
///
/// 일기에서 한 줄을 적은 기록을 손글씨 메모 카드로 보여 줍니다.
/// 적은 말이 없으면 통째로 나오지 않습니다.
class LinesSection extends ConsumerStatefulWidget {
  const LinesSection({super.key, required this.report});

  final CharacterReport report;

  @override
  ConsumerState<LinesSection> createState() => _LinesSectionState();
}

class _LinesSectionState extends ConsumerState<LinesSection> {
  int _index = 0;

  @override
  void didUpdateWidget(LinesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= widget.report.lines.length) _index = 0;
  }

  void _step(int delta, int count) {
    if (count <= 1) return;
    HapticFeedback.selectionClick();
    setState(() => _index = ((_index + delta) % count + count) % count);
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.report.lines.take(10).toList();
    if (lines.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final log = lines[_index.clamp(0, lines.length - 1)];
    final tags = [
      for (final raw in log.tags)
        if (normalizeRecordTag(raw).isNotEmpty) trData(normalizeRecordTag(raw)),
    ];
    final meta = [formatMonthDay(log.sprayedAt), ...tags.take(3)].join(' · ');

    return RevealOnShow(
      child: Column(
        key: const Key('character_lines'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportSectionHeader(title: ReportText.linesTitle, subtitle: ReportText.linesHint),
          const SizedBox(height: 16),
          GestureDetector(
            onHorizontalDragEnd: lines.length <= 1
                ? null
                : (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v < -180) _step(1, lines.length);
                    if (v > 180) _step(-1, lines.length);
                  },
            child: PressableButton(
              onTap: () {
                HapticFeedback.selectionClick();
                ref.read(diaryOpenProvider.notifier).open(log.id);
              },
              child: TapedPaper(
                seed: _index + 11,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      HandLines(
                        '“${log.memo!.trim()}”',
                        size: 25,
                        maxLines: 5,
                        center: true,
                        color: palette.ink,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        meta,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(color: palette.inkSoft),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (lines.length > 1) ...[
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 2,
              runSpacing: 2,
              children: [
                for (var i = 0; i < lines.length; i++)
                  Semantics(
                    button: true,
                    selected: i == _index,
                    label: tr('${i + 1}번째 한 줄', 'Line ${i + 1}', '${i + 1}つ目の言葉'),
                    child: GestureDetector(
                      key: Key('line_dot_$i'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _index = i);
                      },
                      child: SizedBox(
                        width: 26,
                        height: 26,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: i == _index ? 10 : 7,
                            height: i == _index ? 10 : 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i == _index
                                  ? palette.accent
                                  : palette.inkSoft.withValues(alpha: 0.3),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
