import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/theme/app_palette.dart';
import '../../../data/character_report.dart';
import '../../../data/character_report_text.dart';
import '../../../data/models.dart';
import '../../../data/scent_character.dart';
import '../../../state/taste_card_providers.dart';
import '../../../widgets/app_text.dart';
import '../../../widgets/character_card.dart';
import '../../../widgets/scent_globe_art.dart';
import '../../../widgets/surface_card.dart';
import '../taste_survey_screen.dart';
import 'day_strip.dart';
import 'reveal.dart';

/// 6번 칸(PRO): 되고 싶은 나, 지금의 나.
///
/// 취향 카드에 적어 둔 답과 실제 일기를 나란히 보여 줍니다.
/// 아직 답이 없으면 짧은 권유와 취향 카드 만들기 단추를 보입니다.
class WishSection extends ConsumerStatefulWidget {
  const WishSection({super.key, required this.report});

  final CharacterReport report;

  @override
  ConsumerState<WishSection> createState() => _WishSectionState();
}

class _WishSectionState extends ConsumerState<WishSection> {
  String? _openKey;

  void _toggle(String key, List<SprayLog> logs) {
    if (logs.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _openKey = _openKey == key ? null : key);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final taste = ref.watch(tasteCardProvider);
    final wishes = widget.report.wishes(taste);
    final answers = widget.report.answers(taste);

    String? shyMood;
    if (wishes.isNotEmpty) {
      final sorted = [...wishes]..sort((a, b) => a.$2.length.compareTo(b.$2.length));
      if (sorted.first.$2.length <= 2) shyMood = sorted.first.$1;
    }

    return RevealOnShow(
      child: Column(
        key: const Key('character_wish'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportSectionHeader(title: ReportText.wishTitle, subtitle: ReportText.wishHint),
          const SizedBox(height: 12),
          SurfaceCard(
            child: taste.isEmpty
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        ReportText.wishInvite,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: palette.ink,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonal(
                        key: const Key('wish_make_taste_card'),
                        onPressed: () => Navigator.of(context).push(TasteSurveyScreen.route()),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(double.infinity, 46),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(TasteText.make),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (wishes.isNotEmpty) ...[
                        for (final (i, (mood, logs, place)) in wishes.indexed) ...[
                          if (i > 0) Divider(height: 18, color: palette.paperLine),
                          _WishRow(
                            mood: mood,
                            logs: logs,
                            place: place == null ? null : characterPlaceLabel(place),
                            expanded: _openKey == 'w_$mood',
                            onTap: () => _toggle('w_$mood', logs),
                          ),
                          if (_openKey == 'w_$mood') ReportDayStrip(logs: logs, framed: false),
                        ],
                        const SizedBox(height: 12),
                        HandLines(
                          ReportText.wishLine(shyMood),
                          size: 22,
                          maxLines: 3,
                          color: palette.accent,
                        ),
                      ],
                      if (answers.isNotEmpty) ...[
                        if (wishes.isNotEmpty) Divider(height: 24, color: palette.paperLine),
                        Text(
                          ReportText.answersTitle,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: palette.inkSoft,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final (i, item) in answers.indexed) ...[
                          _AnswerRow(
                            label: ReportText.cap(item.label),
                            count: item.logs.length,
                            expanded: _openKey == 'a_$i',
                            onTap: item.logs.isEmpty ? null : () => _toggle('a_$i', item.logs),
                          ),
                          if (_openKey == 'a_$i') ReportDayStrip(logs: item.logs, framed: false),
                        ],
                      ],
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          key: const Key('wish_edit_taste_card'),
                          onPressed: () => Navigator.of(context).push(TasteSurveyScreen.route()),
                          child: Text(TasteText.edit),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _WishRow extends StatelessWidget {
  const _WishRow({
    required this.mood,
    required this.logs,
    required this.place,
    required this.expanded,
    required this.onTap,
  });

  final String mood;
  final List<SprayLog> logs;
  final String? place;
  final bool expanded;
  final VoidCallback onTap;

  /// 점 하나가 기록 한 번. 더 많으면 점 없이 숫자로만 말합니다.
  static const _maxPips = 40;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final color = kMoodHills[mood]?.fill ?? palette.accent;
    final pipCount = logs.length <= _maxPips ? logs.length : 0;
    final countText = ReportText.wishCount(logs.length, place);

    return Semantics(
      button: logs.isNotEmpty,
      expanded: logs.isNotEmpty ? expanded : null,
      child: InkWell(
        onTap: logs.isEmpty ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      ReportText.meAs(mood),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  if (logs.isNotEmpty)
                    Icon(
                      expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      size: 18,
                      color: palette.inkSoft,
                    ),
                ],
              ),
              const SizedBox(height: 5),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < pipCount; i++)
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                    ),
                  if (pipCount > 0) const SizedBox(width: 4),
                  Text(
                    countText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: palette.inkSoft,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnswerRow extends StatelessWidget {
  const _AnswerRow({
    required this.label,
    required this.count,
    required this.expanded,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        // 글자를 크게 쓰면 횟수가 다음 줄로 내려갑니다.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 10,
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: palette.ink,
              ),
            ),
            Text(
              ReportText.answerCount(count),
              style: theme.textTheme.bodySmall?.copyWith(
                color: count > 0 ? palette.accent : palette.inkSoft,
                fontWeight: count > 0 ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
