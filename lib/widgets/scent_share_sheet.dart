import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/card_share.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import '../core/photo_picker.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/tokens.dart';
import '../data/avatar.dart';
import '../data/models.dart';
import '../data/scent_stats.dart';
import '../state/providers.dart';
import 'app_text.dart';
import 'app_toast.dart';
import 'avatar_painter.dart';
import 'diary_scene_view.dart';
import 'handwritten_text.dart';
import 'perfume_image.dart';

/// 특정 분사 기록 한 건을 9:16 인스타 스토리용 향기 카드로 미리 보고 PNG로 저장/공유합니다.
Future<void> showLogShareCardSheet(BuildContext context, {required SprayLog log}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ScentShareSheet.log(log: log),
  );
}

/// 월간/전체 향기 통계 결산을 9:16 인스타 스토리용 리캡 카드로 미리 보고 PNG로 저장/공유합니다.
Future<void> showStatsShareCardSheet(BuildContext context, {required ScentStatsReport report}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ScentShareSheet.stats(report: report),
  );
}

class _ScentShareSheet extends ConsumerStatefulWidget {
  const _ScentShareSheet.log({required this.log}) : report = null;
  const _ScentShareSheet.stats({required this.report}) : log = null;

  final SprayLog? log;
  final ScentStatsReport? report;

  @override
  ConsumerState<_ScentShareSheet> createState() => _ScentShareSheetState();
}

class _ScentShareSheetState extends ConsumerState<_ScentShareSheet> {
  final GlobalKey _cardKey = GlobalKey();
  bool _exporting = false;

  Future<void> _exportPng() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) {
          showAppToast(context, tr('카드를 준비하지 못했어요', "Couldn't prepare the card"));
        }
        return;
      }
      final image = await boundary.toImage(
        pixelRatio: widget.log != null
            ? _LogPoster9x16.exportPixelRatio
            : _StatsPoster9x16.exportPixelRatio,
      );
      final ByteData? byteData;
      try {
        byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        image.dispose();
      }
      if (byteData == null) return;

      final bytes = byteData.buffer.asUint8List();
      final now = widget.log?.sprayedAt ?? widget.report?.anchorDate ?? DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final prefix = widget.log != null ? 'scent_card' : 'scent_recap';
      // 같은 날 카드를 두 번 공유해도 먼저 보낸 파일을 덮어쓰지 않게 이름을 다르게 합니다.
      final unique = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
      final filename = 'fragrance_diary_${prefix}_${stamp}_$unique.png';
      final ok = await shareOrDownloadCardPng(
        bytes: bytes,
        filename: filename,
        shareText: widget.log != null
            ? tr('오늘의 향기 카드 · AROMEMO', "Today's Scent Card · AROMEMO")
            : '${widget.report!.periodTitle} · AROMEMO',
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      showAppToast(
        context,
        ok
            ? (kIsWeb
                  ? tr('9:16 향기 카드 PNG를 저장했어요', 'Saved 9:16 scent card PNG')
                  : tr('공유 시트를 열었어요', 'Opened share sheet'))
            : tr('저장에 실패했어요. 다시 시도해 주세요.', 'Export failed. Please try again.'),
        icon: ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
      );
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          tr('저장에 실패했어요. 다시 시도해 주세요.', 'Export failed. Please try again.'),
          icon: Icons.error_outline_rounded,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    // 기록 카드는 그때 아바타, 통계 카드는 지금 아바타.
    final avatar = widget.log?.avatar ?? ref.watch(avatarProvider) ?? const Avatar();
    final byId = ref.watch(catalogByIdProvider);
    final isLog = widget.log != null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isLog
                            ? tr('오늘의 향기 카드 (9:16)', "Today's Scent Card (9:16)")
                            : tr('향기 결산 카드 (9:16)', 'Scent Recap Card (9:16)'),
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        tr(
                          '인스타 스토리·카카오톡에 바로 올릴 수 있는 고해상도 PNG',
                          'High-res 9:16 PNG ready for Instagram Stories & chat',
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 글자를 크게 써서 자리가 모자라면 미리보기가 줄어듭니다(내보내는 그림 크기는 그대로).
            Flexible(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.62,
                    maxWidth: 320,
                  ),
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.16),
                            blurRadius: 22,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: isLog
                            // 폰 크기·글자 크기 설정과 관계없이 늘 같은 그림(1080×1920)이 나오게
                            // 정해진 크기로 그리고, 미리보기는 그 그림을 맞춰 보여 줍니다.
                            ? FittedBox(
                                child: SizedBox.fromSize(
                                  size: _LogPoster9x16.designSize,
                                  child: MediaQuery(
                                    data: MediaQuery.of(context).copyWith(
                                      textScaler: TextScaler.noScaling,
                                      devicePixelRatio: _LogPoster9x16.exportPixelRatio,
                                    ),
                                    child: RepaintBoundary(
                                      key: _cardKey,
                                      child: _LogPoster9x16(
                                        log: widget.log!,
                                        avatar: avatar,
                                        byId: byId,
                                        palette: palette,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            // 결산 카드도 정해진 크기로 그려 작은 폰에서 넘치지 않게 합니다.
                            : FittedBox(
                                child: SizedBox.fromSize(
                                  size: _StatsPoster9x16.designSize,
                                  child: MediaQuery(
                                    data: MediaQuery.of(context).copyWith(
                                      textScaler: TextScaler.noScaling,
                                      devicePixelRatio: _StatsPoster9x16.exportPixelRatio,
                                    ),
                                    child: RepaintBoundary(
                                      key: _cardKey,
                                      child: _StatsPoster9x16(
                                        report: widget.report!,
                                        avatar: avatar,
                                        palette: palette,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _exporting ? null : _exportPng,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.chip)),
              ),
              icon: _exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Icon(kIsWeb ? Icons.download_rounded : Icons.ios_share_rounded),
              label: Text(
                kIsWeb
                    ? tr('9:16 PNG 이미지 저장', 'Save 9:16 PNG Image')
                    : tr('스토리·메신저로 공유하기', 'Share to Stories & Apps'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 9:16 오늘의 향기 카드 포스터.
///
/// 다이어리에서 보던 장면·사진을 액자에 그대로 담고, 남는 자리는 같은 그림을 흐리게 깔아 채웁니다.
/// (예전에는 가로 그림을 9:16에 꽉 채워 좌우가 크게 잘렸습니다.)
class _LogPoster9x16 extends StatelessWidget {
  const _LogPoster9x16({
    required this.log,
    required this.avatar,
    required this.byId,
    required this.palette,
  });

  /// 그리는 크기와 내보낼 배율: 270×480 × 4 = 1080×1920.
  static const designSize = Size(270, 480);
  static const exportPixelRatio = 4.0;

  final SprayLog log;
  final Avatar avatar;
  final Map<String, Perfume> byId;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = byId[log.perfumeId];
    final layered = [
      for (final lid in log.layeredPerfumeIds)
        if (byId[lid] != null) byId[lid]!,
    ];
    final accent = p?.color ?? palette.accent;
    final spec = diarySceneSpecFor(log, avatar, accent);
    final memo = log.memo?.trim() ?? '';
    final photo = sprayPhotoImage(log);
    final glassInkShadows = [
      Shadow(color: Colors.white.withValues(alpha: 0.78), blurRadius: 8),
      Shadow(color: Colors.white.withValues(alpha: 0.45), blurRadius: 2),
    ];

    // 가장자리가 비치지 않게 조금 키워서 흐립니다.
    Widget blurred(Widget child) => ClipRect(
      child: Transform.scale(
        scale: 1.2,
        child: ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 9, sigmaY: 9, tileMode: TileMode.clamp),
          child: child,
        ),
      ),
    );
    Widget backdrop() =>
        SceneBackdrop(spec: spec, watercolor: avatar.usesWatercolorScene, radius: 0);
    Widget scene() => DiarySceneView(log: log, avatar: avatar, perfumeColor: accent, expand: true);

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1) 바탕: 같은 사진·배경을 흐리게 채웁니다.
        blurred(
          photo != null
              ? Image(
                  image: ResizeImage(photo, width: 64, policy: ResizeImagePolicy.fit),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => backdrop(),
                )
              : backdrop(),
        ),
        // 2) 글자가 잘 읽히도록 종이색을 얇게 덮습니다.
        ColoredBox(color: palette.paper.withValues(alpha: photo != null ? 0.68 : 0.54)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 상단 날짜 & 장소 칩
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SCENT OF THE DAY',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                            color: palette.ink.withValues(alpha: 0.72),
                          ),
                        ),
                        Text(
                          '${formatDateLong(log.sprayedAt)} · ${formatTime(log.sprayedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: palette.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: _PosterGlassCard(
                      radius: 999,
                      blur: 8,
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      baseColor: Colors.white,
                      topAlpha: 0.42,
                      bottomAlpha: 0.28,
                      child: Text(
                        '#${spec.place.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: palette.accent,
                          shadows: glassInkShadows,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              // 다이어리에서 보던 그림: 사진은 원본 비율 그대로, 사진이 없으면 아바타 장면.
              Expanded(
                child: Center(
                  child: _PosterFrame(
                    child: photo != null
                        ? Image(
                            image: photo,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => scene(),
                          )
                        : scene(),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              // 하단 향수 카드
              _PosterGlassCard(
                radius: 18,
                blur: 12,
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                baseColor: palette.paper,
                topAlpha: 0.56,
                bottomAlpha: 0.40,
                borderColor: Colors.white.withValues(alpha: 0.72),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (p != null) ...[
                                Text(
                                  p.brandLocal,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: palette.inkSoft,
                                    shadows: glassInkShadows,
                                  ),
                                ),
                                Text(
                                  p.nameLocal,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w900,
                                    color: palette.ink,
                                    shadows: glassInkShadows,
                                  ),
                                ),
                              ],
                              if (layered.isNotEmpty)
                                Text(
                                  '${tr('레이어링', 'Layered')} × ${layered.map((e) => e.nameLocal).join(' · ')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: palette.accent,
                                    shadows: glassInkShadows,
                                  ),
                                ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: palette.accent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  tr(
                                    '${log.total}회 분사',
                                    enCount(log.total, 'spray'),
                                    '${log.total}プッシュ',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (p != null) ...[
                          const SizedBox(width: 8),
                          PerfumeImage(perfume: p, size: 58),
                        ],
                      ],
                    ),
                    // 사진이 있으면 노트 칩을 빼서 세로 사진도 크게 보이게 합니다(다이어리 카드와 같은 구성).
                    if (photo == null && p != null && p.signatureNotes.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final note in p.signatureNotes)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.40),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.62),
                                  width: 0.75,
                                ),
                              ),
                              child: Text(
                                trData(note),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.ink,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (memo.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      HandwrittenText('“$memo”', fontSize: 18, maxLines: 2, color: palette.ink),
                    ],
                    if (log.tags.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        log.tags.take(4).map((t) => '#${trData(t)}').join('  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: palette.inkSoft,
                          shadows: glassInkShadows,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'FRAGRANCE DIARY',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.2,
                    color: palette.ink.withValues(alpha: 0.72),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 공유 카드 속 사진·장면을 감싸는 흰 테두리 액자(그림 비율에 맞춰 크기가 정해집니다).
class _PosterFrame extends StatelessWidget {
  const _PosterFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: child),
    );
  }
}

/// 9:16 월간 향기 결산(Wrapped) 포스터.
class _StatsPoster9x16 extends StatelessWidget {
  const _StatsPoster9x16({required this.report, required this.avatar, required this.palette});

  /// 그리는 크기와 내보낼 배율: 306×544 × (1080/306) = 1080×1920.
  /// 화면 크기와 관계없이 같은 배치로 그려서 작은 폰(375×667)에서도 넘치지 않습니다.
  static const designSize = Size(306, 544);
  static const exportPixelRatio = 1080 / 306;

  final ScentStatsReport report;
  final Avatar avatar;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final top3 = report.topPerfumes.take(3).toList();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.bgTop,
            Color.lerp(palette.bgBottom, palette.blobs[0], 0.35)!,
            Color.lerp(palette.paper, palette.blobs[1], 0.25)!,
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'SCENT WRAPPED',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 2.0,
                color: palette.accent,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              report.periodTitle,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: palette.ink),
            ),
            const SizedBox(height: 10),
            // 아바타 + 핵심 수치 3종
            Row(
              children: [
                SizedBox(width: 78, height: 126, child: AvatarView(avatar: avatar, ground: true)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _PosterKpi(
                        label: tr('총 분사 횟수', 'Total sprays'),
                        value: tr(
                          '${report.totalSprays}회',
                          '${report.totalSprays}',
                          '${report.totalSprays}回',
                        ),
                        ink: palette.ink,
                        soft: palette.inkSoft,
                      ),
                      const SizedBox(height: 6),
                      _PosterKpi(
                        label: tr('향기로운 날 · 기록', 'Active days · Logs'),
                        value: tr(
                          '${report.activeDays}일 · ${report.totalLogs}건',
                          '${report.activeDays}d · ${enCount(report.totalLogs, 'log')}',
                          '${report.activeDays}日 · ${report.totalLogs}件',
                        ),
                        ink: palette.ink,
                        soft: palette.inkSoft,
                      ),
                      const SizedBox(height: 6),
                      _PosterKpi(
                        label: tr('착향한 향수 · 레이어링', 'Perfumes · Layered'),
                        value: tr(
                          '${report.uniquePerfumes}종 · ${report.layeredLogs}회',
                          '${report.uniquePerfumes} · ${report.layeredLogs} layered',
                          '${report.uniquePerfumes}種 · レイヤリング${report.layeredLogs}回',
                        ),
                        ink: palette.ink,
                        soft: palette.inkSoft,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // 향조 DNA 미니 도넛 + 범례
            if (report.familyDna.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.paper.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      height: 64,
                      child: CustomPaint(painter: _MiniDonutPainter(report.familyDna)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('나의 향조 DNA', 'My Scent DNA'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          for (final f in report.familyDna.take(3))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Row(
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: f.color,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      f.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: palette.ink,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${(f.share * 100).round()}%',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: palette.inkSoft,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            // 가장 많이 뿌린 Top 3 보틀
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                decoration: BoxDecoration(
                  color: palette.paper.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('가장 많이 뿌린 향수 TOP 3', 'Top 3 Most Worn'),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: top3.isEmpty
                          ? Center(
                              child: Text(
                                tr('아직 기록이 없어요', 'No logs yet'),
                                style: TextStyle(fontSize: 11, color: palette.inkSoft),
                              ),
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (var i = 0; i < top3.length; i++)
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        Expanded(
                                          child: Center(
                                            child: PerfumeImage(
                                              perfume: top3[i].perfume,
                                              size: i == 0 ? 74 : 62,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '#${i + 1} ${top3[i].perfume.nameLocal}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            color: palette.ink,
                                          ),
                                        ),
                                        Text(
                                          tr(
                                            '${top3[i].sprayCount}회',
                                            enCount(top3[i].sprayCount, 'spray'),
                                            '${top3[i].sprayCount}回',
                                          ),
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            color: palette.accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'FRAGRANCE DIARY',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.2,
                  color: palette.inkSoft,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 9:16 포스터 위에서 뒤 사진이 은은하게 비치는 반투명 리퀴드 글래스 카드.
class _PosterGlassCard extends StatelessWidget {
  const _PosterGlassCard({
    required this.radius,
    required this.blur,
    required this.padding,
    required this.baseColor,
    required this.topAlpha,
    required this.bottomAlpha,
    required this.child,
    this.borderColor,
  });

  final double radius;
  final double blur;
  final EdgeInsets padding;
  final Color baseColor;
  final double topAlpha;
  final double bottomAlpha;
  final Color? borderColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rim = borderColor ?? Colors.white.withValues(alpha: 0.64);
    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            baseColor.withValues(alpha: topAlpha),
            baseColor.withValues(alpha: bottomAlpha),
          ],
        ),
        border: Border.all(color: rim, width: 1.05),
      ),
      child: child,
    );

    if (blur <= 0) return inner;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: inner,
        ),
      ),
    );
  }
}

class _PosterKpi extends StatelessWidget {
  const _PosterKpi({
    required this.label,
    required this.value,
    required this.ink,
    required this.soft,
  });

  final String label;
  final String value;
  final Color ink;
  final Color soft;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: soft),
        ),
        Text(
          value,
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: ink),
        ),
      ],
    );
  }
}

class _MiniDonutPainter extends CustomPainter {
  _MiniDonutPainter(this.items);
  final List<FamilyDnaStat> items;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.20;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    var start = -math.pi / 2;
    for (final item in items) {
      final sweep = math.pi * 2 * item.share;
      if (sweep <= 0) continue;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = item.color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_MiniDonutPainter old) => old.items != items;
}
