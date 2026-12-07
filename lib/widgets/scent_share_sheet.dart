import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/card_share.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import '../core/photo_picker.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/tokens.dart';
import '../data/avatar.dart';
import '../data/diary_place.dart';
import '../data/models.dart';
import '../data/scent_stats.dart';
import '../pixel/diary_scene.dart';
import '../state/providers.dart';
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
          showAppToast(context, tr('카드를 준비하지 못했어요', 'Could not capture card'));
        }
        return;
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) return;

      final bytes = byteData.buffer.asUint8List();
      final now = widget.log?.sprayedAt ?? widget.report?.anchorDate ?? DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final prefix = widget.log != null ? 'scent_card' : 'scent_recap';
      final filename = 'fragrance_diary_${prefix}_$stamp.png';
      final ok = await shareOrDownloadCardPng(
        bytes: bytes,
        filename: filename,
        shareText: widget.log != null
            ? tr('오늘의 향기 카드 · Fragrance Diary', "Today's Scent Card · Fragrance Diary")
            : '${widget.report!.periodTitle} · Fragrance Diary',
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
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final avatar = ref.watch(avatarProvider) ?? const Avatar();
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
            Center(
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
                      child: RepaintBoundary(
                        key: _cardKey,
                        child: isLog
                            ? _LogPoster9x16(
                                log: widget.log!,
                                avatar: avatar,
                                byId: byId,
                                palette: palette,
                              )
                            : _StatsPoster9x16(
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
class _LogPoster9x16 extends StatelessWidget {
  const _LogPoster9x16({
    required this.log,
    required this.avatar,
    required this.byId,
    required this.palette,
  });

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
    final place = DiaryPlace.fromTags(log.tags, occasion: log.occasion);
    final spec = DiarySceneSpec(
      place: place,
      phase: DayPhase.of(log.sprayedAt),
      season: Season.of(log.sprayedAt),
      perfume: accent.toARGB32(),
    );
    final memo = log.memo?.trim() ?? '';
    final photo = sprayPhotoImage(log);
    final hasPhoto = photo != null;
    final headerSubColor = hasPhoto ? Colors.white.withValues(alpha: 0.88) : palette.inkSoft;
    final headerTitleColor = hasPhoto ? Colors.white : palette.ink;
    final headerShadows = hasPhoto
        ? const [Shadow(color: Color(0x88000000), blurRadius: 8, offset: Offset(0, 1))]
        : null;
    // 리퀴드 글래스 카드 위 텍스트가 높은 투명도에서도 어떤 사진 위에서든 또렷하게 읽히도록
    // 이중 헤일로(밝은 글로우 + 은은한 대비 그림자) 적용
    final glassInkShadows = hasPhoto
        ? [
            Shadow(color: Colors.white.withValues(alpha: 0.85), blurRadius: 8),
            Shadow(color: Colors.white.withValues(alpha: 0.55), blurRadius: 2),
          ]
        : null;

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1) 전면 배경: 첨부 사진이 있으면 사진을 풀블리드 메인 비주얼로, 없으면 수채화 배경 장면
        if (hasPhoto)
          Image(image: photo, fit: BoxFit.cover, gaplessPlayback: true)
        else
          SceneBackdrop(spec: spec, watercolor: avatar.usesWatercolorScene, radius: 0),
        // 2) 상·하단 가독성을 살리면서도 사진이 선명하게 드러나는 가벼운 에디토리얼 베일
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: hasPhoto
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.34),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.20),
                    ],
                    stops: const [0.0, 0.18, 0.68, 1.0],
                  )
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      palette.paper.withValues(alpha: 0.72),
                      palette.paper.withValues(alpha: 0.14),
                      palette.paper.withValues(alpha: 0.20),
                      palette.paper.withValues(alpha: 0.92),
                    ],
                    stops: const [0.0, 0.24, 0.56, 1.0],
                  ),
          ),
        ),
        // 3) 본문 레이아웃
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 상단 날짜 & 장소 칩
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SCENT OF THE DAY',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.6,
                          color: headerSubColor,
                          shadows: headerShadows,
                        ),
                      ),
                      Text(
                        '${formatDateLong(log.sprayedAt)} · ${formatTime(log.sprayedAt)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: headerTitleColor,
                          shadows: headerShadows,
                        ),
                      ),
                    ],
                  ),
                  if (hasPhoto)
                    _PosterGlassCard(
                      radius: 999,
                      blur: 8,
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      baseColor: Colors.white,
                      topAlpha: 0.36,
                      bottomAlpha: 0.22,
                      child: Text(
                        '#${place.label}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: palette.ink,
                          shadows: glassInkShadows,
                        ),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: palette.paper.withValues(alpha: 0.86),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '#${place.label}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: palette.accent,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              // 중앙 비주얼: 사진이 있으면 중앙 사진 영역을 최대한 열고 우하단에 반투명 리퀴드 글래스 향수병 포인트 배치,
              // 사진이 없으면 전신 수채화 아바타 + 향수병 배치
              Expanded(
                child: hasPhoto
                    ? Align(
                        alignment: Alignment.bottomRight,
                        child: p == null
                            ? const SizedBox.shrink()
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.accent.withValues(alpha: 0.82),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.48),
                                        width: 0.9,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.18),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      tr(
                                        '${log.total}회 분사',
                                        '${log.total} sprays',
                                        '${log.total}プッシュ',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  _PosterGlassCard(
                                    radius: 16,
                                    blur: 8,
                                    padding: const EdgeInsets.all(5),
                                    baseColor: Colors.white,
                                    topAlpha: 0.26,
                                    bottomAlpha: 0.12,
                                    child: PerfumeImage(perfume: p, size: 68),
                                  ),
                                  const SizedBox(height: 2),
                                ],
                              ),
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            flex: 6,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: AvatarView(avatar: avatar, ground: true),
                            ),
                          ),
                          if (p != null)
                            Expanded(
                              flex: 4,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: palette.accent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      tr(
                                        '${log.total}회 분사',
                                        '${log.total} sprays',
                                        '${log.total}プッシュ',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  PerfumeImage(perfume: p, size: 112),
                                  const SizedBox(height: 6),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
              // 하단 향수 카드 정보: 사진이 있으면 뒤가 더 투명하게 비치는 리퀴드 글래스, 없으면 페이퍼 카드
              _PosterGlassCard(
                radius: 18,
                blur: hasPhoto ? 12 : 0,
                padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
                baseColor: palette.paper,
                topAlpha: hasPhoto ? 0.38 : 0.94,
                bottomAlpha: hasPhoto ? 0.24 : 0.94,
                borderColor: hasPhoto
                    ? Colors.white.withValues(alpha: 0.72)
                    : palette.accent.withValues(alpha: 0.18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (p != null) ...[
                      Text(
                        p.brandLocal,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: hasPhoto ? palette.ink.withValues(alpha: 0.78) : palette.inkSoft,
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
                    if (layered.isNotEmpty) ...[
                      const SizedBox(height: 3),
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
                    ],
                    if (p != null && p.signatureNotes.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final note in p.signatureNotes)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: hasPhoto
                                    ? Colors.white.withValues(alpha: 0.36)
                                    : palette.accent.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(999),
                                border: hasPhoto
                                    ? Border.all(
                                        color: Colors.white.withValues(alpha: 0.62),
                                        width: 0.75,
                                      )
                                    : null,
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
                          color: hasPhoto ? palette.ink.withValues(alpha: 0.78) : palette.inkSoft,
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
                    color: hasPhoto ? Colors.white.withValues(alpha: 0.86) : palette.inkSoft,
                    shadows: headerShadows,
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

/// 9:16 월간 향기 결산(Wrapped) 포스터.
class _StatsPoster9x16 extends StatelessWidget {
  const _StatsPoster9x16({required this.report, required this.avatar, required this.palette});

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
                          '${report.activeDays}d · ${report.totalLogs} logs',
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
                                            '${top3[i].wearCount}회',
                                            '${top3[i].wearCount}×',
                                            '${top3[i].wearCount}回',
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
