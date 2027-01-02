import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/format.dart';
import '../../../core/i18n.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/avatar.dart';
import '../../../data/models.dart';
import '../../../data/record_tags.dart';
import '../../../state/providers.dart';
import '../../../widgets/app_text.dart';
import '../../../widgets/avatar_painter.dart';
import '../../../widgets/scent_globe_art.dart';
import '../../../widgets/surface_card.dart';
import '../../history/diary_open.dart';

/// 숫자를 누르거나 순위 줄을 누르면 그 자리에서 펼쳐지는 날들(날짜, 작은 아바타, 기분).
/// 날을 누르면 기록 탭의 그날 일기로 바로 갑니다.
class ReportDayStrip extends ConsumerWidget {
  const ReportDayStrip({super.key, required this.logs, this.title, this.framed = true});

  final List<SprayLog> logs;
  final String? title;

  /// 카드 테두리로 감쌀지(이야기 문장 아래는 true, Top 5 줄 안쪽은 false).
  final bool framed;

  static String? moodOf(SprayLog log) {
    for (final raw in log.tags) {
      final tag = normalizeRecordTag(raw);
      if (RecordTagCategory.mood.presets.contains(tag)) return tag;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (logs.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final fallbackAvatar = ref.watch(avatarProvider) ?? const Avatar();
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final chipWidth = (66 * scale).clamp(66.0, 118.0);

    final strip = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, log) in logs.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            _DayChip(
              log: log,
              avatar: log.avatar ?? fallbackAvatar,
              width: chipWidth,
              onTap: () {
                HapticFeedback.selectionClick();
                ref.read(diaryOpenProvider.notifier).open(log.id);
              },
            ),
          ],
        ],
      ),
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title case final title?) ...[
          Text(
            title,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 8),
        ],
        strip,
      ],
    );

    if (!framed) {
      return Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: content);
    }
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: palette.paper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.paperLine),
      ),
      child: content,
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.log,
    required this.avatar,
    required this.width,
    required this.onTap,
  });

  final SprayLog log;
  final Avatar avatar;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final mood = ReportDayStrip.moodOf(log);
    final fill = mood != null
        ? kMoodHills[mood]!.fill.withValues(alpha: 0.34)
        : palette.paperLine.withValues(alpha: 0.7);
    final dateText = formatMonthDay(log.sprayedAt);
    final subText = mood != null
        ? trData(mood)
        : log.occasion != Occasion.custom
        ? log.occasion.label
        : '';

    return Semantics(
      button: true,
      label: subText.isEmpty ? dateText : '$dateText · $subText',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fill,
                  border: Border.all(
                    color: mood != null
                        ? kMoodHills[mood]!.fill
                        : palette.inkSoft.withValues(alpha: 0.25),
                    width: 1.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: AvatarView(avatar: avatar, viewport: AvatarViewport.head),
              ),
              const SizedBox(height: 4),
              Text(
                dateText,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: palette.ink,
                  height: 1.2,
                ),
              ),
              if (subText.isNotEmpty)
                Text(
                  subText,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    color: palette.inkSoft,
                    height: 1.2,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
