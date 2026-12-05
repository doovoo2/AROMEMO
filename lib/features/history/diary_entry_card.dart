import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/app_palette.dart';
import '../../data/avatar.dart';
import '../../data/diary_place.dart';
import '../../data/models.dart';
import '../../data/record_tags.dart';
import '../../state/providers.dart';
import '../../widgets/diary_scene_view.dart';
import '../../widgets/handwritten_text.dart';
import '../../widgets/log_tile.dart';
import '../../widgets/perfume_image.dart';
import '../catalog/perfume_detail_screen.dart';

/// 다이어리 한 장(단일 화면 맞춤): 마스킹 테이프, 시각·장소, 내 아바타 장면,
/// 왼쪽 아래 2배 확대 폴라로이드 사진, 오른쪽 손글씨 한 줄·해시태그·향수 정보.
class DiaryEntryCard extends ConsumerWidget {
  const DiaryEntryCard({super.key, required this.log});

  final SprayLog log;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final p = ref.watch(catalogByIdProvider)[log.perfumeId];
    final avatar = ref.watch(avatarProvider) ?? const Avatar();
    final photo = sprayPhotoImage(log);
    final place = DiaryPlace.fromTags(log.tags, occasion: log.occasion);
    final seed = log.id.hashCode & 0x7fffffff;
    final tilt = ((seed % 7) - 3) * 0.012;
    final tape = palette.tapes[seed % palette.tapes.length];
    final memo = log.memo?.trim() ?? '';
    final placeColor = RecordTagCategory.place.color;
    final hand = TextStyle(fontFamily: 'NanumPen', color: palette.ink, height: 1);

    final perfumeRow = Row(
      children: [
        if (p != null)
          PerfumeImage(perfume: p, size: photo != null ? 30 : 36)
        else
          SizedBox(width: photo != null ? 22 : 26, height: photo != null ? 30 : 36),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                p?.displayName ?? tr('알 수 없는 향수', 'Unknown perfume'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: palette.ink,
                ),
              ),
              Text(
                log.partsSummary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(color: palette.inkSoft),
              ),
            ],
          ),
        ),
        if (p != null) Icon(Icons.chevron_right_rounded, size: 18, color: palette.inkSoft),
      ],
    );

    final memoWidget = memo.isNotEmpty
        ? HandwrittenText(memo, fontSize: 19, maxLines: 3, color: palette.ink)
        : Text(
            tr('${p?.nameKo ?? '향수'} 뿌린 날', "The day I wore ${p?.nameLocal ?? 'perfume'}"),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: hand.copyWith(fontSize: 19, color: palette.inkSoft),
          );

    final tagsWidget = log.tags.isEmpty
        ? null
        : Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final (i, tag) in log.tags.take(4).indexed)
                Transform.rotate(
                  angle: (((seed >> i) % 5) - 2) * 0.015,
                  child: LogTagChip(tag: tag),
                ),
            ],
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        final boundedH = constraints.hasBoundedHeight && constraints.maxHeight.isFinite;
        // 왼쪽 아래 사진 크기: 기존 70×70 대비 가로·세로 약 2배(최대 126×126, 화면 높이에 맞춰 자동 보정)
        final photoSize = boundedH
            ? math.min(126.0, math.max(96.0, constraints.maxHeight * 0.29))
            : 124.0;

        Widget sceneBox = Stack(
          fit: boundedH ? StackFit.expand : StackFit.loose,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: DiarySceneView(
                log: log,
                avatar: avatar,
                perfumeColor: p?.color ?? theme.colorScheme.primary,
                expand: boundedH,
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: _CountStamp(
                total: log.total,
                color: theme.colorScheme.primary,
                paper: palette.paper,
              ),
            ),
          ],
        );

        final bottomSection = photo != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // 왼쪽 아래 2배 확대 폴라로이드 사진(탭하면 크게 보기)
                      Transform.rotate(
                        angle: -0.032,
                        child: Semantics(
                          button: true,
                          label: tr('첨부 사진 크게 보기', 'View attached photo larger'),
                          child: GestureDetector(
                            onTap: () => showSprayPhotoDialog(
                              context,
                              photo,
                              title: p?.displayName,
                              memo: log.memo,
                            ),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(5, 5, 5, 11),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x30000000),
                                    blurRadius: 8,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Image(
                                image: photo,
                                width: photoSize,
                                height: photoSize,
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // 오른쪽: 손글씨 한 줄(3줄까지 넉넉히) + 해시태그 스티커
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            memoWidget,
                            if (tagsWidget != null) ...[const SizedBox(height: 6), tagsWidget],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // 하단 전체 너비 향수 정보(향수 이름·분사 부위가 잘리지 않고 한눈에 보임)
                  perfumeRow,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  memoWidget,
                  if (tagsWidget != null) ...[const SizedBox(height: 6), tagsWidget],
                  const SizedBox(height: 8),
                  perfumeRow,
                ],
              );

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: palette.paper,
              elevation: 0,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: p == null ? null : () => Navigator.of(context).push(perfumeDetailRoute(p)),
                child: CustomPaint(
                  painter: _RuledPaper(line: palette.paperLine, margin: palette.tapes.first),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: boundedH ? MainAxisSize.max : MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Transform.rotate(
                                      angle: -0.025,
                                      child: Text(
                                        formatTime(log.sprayedAt),
                                        style: hand.copyWith(fontSize: 23),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    OccasionBadge(occasion: log.occasion),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.place_outlined, size: 14, color: placeColor),
                                const SizedBox(width: 2),
                                Text(
                                  place.label,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: placeColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (boundedH) Expanded(child: sceneBox) else sceneBox,
                        const SizedBox(height: 10),
                        bottomSection,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // 마스킹 테이프
            Positioned(
              top: -8,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Transform.rotate(
                    angle: tilt,
                    child: Container(
                      width: 72,
                      height: 18,
                      decoration: BoxDecoration(
                        color: tape.withValues(alpha: 0.82),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 노트 줄과 왼쪽 여백선.
class _RuledPaper extends CustomPainter {
  _RuledPaper({required this.line, required this.margin});

  final Color line;
  final Color margin;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var y = 42.0; y < size.height - 6; y += 26) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    canvas.drawLine(
      const Offset(8, 0),
      Offset(8, size.height),
      Paint()
        ..color = margin.withValues(alpha: 0.5)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_RuledPaper old) => old.line != line || old.margin != margin;
}

/// 고무도장처럼 찍힌 뿌린 횟수.
class _CountStamp extends StatelessWidget {
  const _CountStamp({required this.total, required this.color, required this.paper});

  final int total;
  final Color color;
  final Color paper;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -math.pi / 14,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: paper.withValues(alpha: 0.88),
          border: Border.all(color: color.withValues(alpha: 0.85), width: 1.8),
        ),
        child: Text(
          tr('$total회', '×$total'),
          style: TextStyle(
            fontFamily: 'NanumPen',
            fontSize: 19,
            height: 1,
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
