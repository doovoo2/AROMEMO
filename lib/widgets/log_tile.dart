import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/photo_picker.dart';
import '../core/theme/tokens.dart';
import '../data/models.dart';
import '../data/record_tags.dart';
import '../features/catalog/perfume_detail_screen.dart';
import '../features/record/record_sheet.dart';
import '../state/providers.dart';
import 'app_text.dart';
import 'perfume_image.dart';
import 'handwritten_text.dart';
import 'log_menu.dart';
import 'scent_share_sheet.dart';
import 'surface_card.dart';

/// 어디에 몇 번 뿌렸는지. 레이어링이면 향수마다 한 줄씩입니다.
List<String> sprayedPartLines(SprayLog log, Map<String, Perfume> byId) => log.hasPerfumeBreakdown
    ? [
        for (final id in log.allPerfumeIds)
          if (log.totalFor(id) > 0)
            '${byId[id]?.nameLocal ?? tr('알 수 없는 향수', 'Unknown perfume')} · ${log.partsSummaryFor(id)}',
      ]
    : [log.partsSummary];

/// 분사 기록 한 줄: 시각 · 시점 · 향수 · 부위별 횟수 · 해시태그 · 한 줄 메모 · 첨부 사진 · 총 횟수.
class LogTile extends ConsumerWidget {
  const LogTile({super.key, required this.log});

  final SprayLog log;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final byId = ref.watch(catalogByIdProvider);
    final p = byId[log.perfumeId];
    final layered = [for (final id in log.layeredPerfumeIds) ?byId[id]];
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.58);
    final photo = sprayPhotoImage(log);
    final hasExtra = log.tags.isNotEmpty || (log.memo?.isNotEmpty ?? false) || photo != null;

    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      onTap: p == null ? null : () => Navigator.of(context).push(perfumeDetailRoute(p)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (p != null)
                PerfumeImage(perfume: p, size: 54)
              else
                const SizedBox(width: 39, height: 54),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          formatTime(log.sprayedAt),
                          style: theme.textTheme.labelMedium?.copyWith(color: muted),
                        ),
                        OccasionBadge(occasion: log.occasion),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      p?.displayName ?? tr('알 수 없는 향수', 'Unknown perfume'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (layered.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 4,
                        runSpacing: 3,
                        children: [
                          for (final lp in layered)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.layers_rounded,
                                    size: 11,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      '+ ${lp.nameLocal}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 2),
                    for (final line in sprayedPartLines(log, byId))
                      Text(
                        line,
                        maxLines: log.hasPerfumeBreakdown ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${log.total}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    tr('회', log.total == 1 ? 'spray' : 'sprays'),
                    style: theme.textTheme.labelSmall?.copyWith(color: muted),
                  ),
                ],
              ),
              const SizedBox(width: 2),
              // 글자 자리를 줄이지 않게 고치기·공유를 위아래로 둡니다.
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LogMenu(
                    color: muted,
                    height: 38,
                    onEdit: () => showEditLogSheet(context, log),
                    onDelete: () => confirmDeleteLog(context, log),
                  ),
                  IconButton(
                    onPressed: () => showLogShareCardSheet(context, log: log),
                    tooltip: tr('9:16 향기 카드 공유', 'Share 9:16 scent card'),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 38),
                    icon: Icon(
                      Icons.ios_share_rounded,
                      size: 18,
                      color: theme.colorScheme.primary.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (hasExtra) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (log.tags.isNotEmpty)
                        Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: [for (final tag in log.tags) LogTagChip(tag: tag)],
                        ),
                      if (log.memo != null && log.memo!.isNotEmpty) ...[
                        if (log.tags.isNotEmpty) const SizedBox(height: 6),
                        Semantics(
                          button: true,
                          onTapHint: tr('한 줄 고치기', 'Edit this line', 'ひとことを編集'),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => showEditLogSheet(context, log, focusMemo: true),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.format_quote_rounded,
                                  size: 15,
                                  color: theme.colorScheme.primary.withValues(alpha: 0.7),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: HandwrittenText(log.memo!, fontSize: 21, maxLines: 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (photo != null) ...[
                  const SizedBox(width: 10),
                  Semantics(
                    container: true,
                    button: true,
                    label: tr('사진 크게 보기', 'View photo', '写真を大きく見る'),
                    child: GestureDetector(
                      onTap: () => showSprayPhotoDialog(
                        context,
                        photo,
                        title: p?.displayName,
                        memo: log.memo,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image(
                          image: ResizeImage(
                            photo,
                            width: (58 * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(
                              64,
                              240,
                            ),
                          ),
                          width: 58,
                          height: 58,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => Container(
                            width: 58,
                            height: 58,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                            child: Icon(Icons.broken_image_outlined, size: 22, color: muted),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 첨부 사진을 크게 봅니다(두 손가락으로 확대).
void showSprayPhotoDialog(
  BuildContext context,
  ImageProvider image, {
  String? title,
  String? memo,
}) {
  final theme = Theme.of(context);
  showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: InteractiveViewer(
                child: Image(
                  image: image,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => SizedBox(
                    height: 180,
                    child: Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 36,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (title != null)
                          Text(
                            title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        if (memo != null && memo.isNotEmpty)
                          Text(
                            memo,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: tr('닫기', 'Close'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 기록 해시태그 칩(분류 색으로).
class LogTagChip extends StatelessWidget {
  const LogTagChip({super.key, required this.tag});

  final String tag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = categoryOfRecordTag(tag)?.color ?? theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Text(
        '#${trData(tag)}',
        style: theme.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class OccasionBadge extends StatelessWidget {
  const OccasionBadge({super.key, required this.occasion});

  final Occasion occasion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(occasion.icon, size: 12, color: accent),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              occasion.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
