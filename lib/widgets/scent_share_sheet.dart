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
import '../data/day_phrase.dart';
import '../data/diary_place.dart';
import '../data/models.dart';
import '../data/record_tags.dart';
import '../data/sample_verdict.dart';
import '../data/scent_character.dart';
import '../data/scent_stats.dart';
import '../data/stickers.dart' show StickerTitle;
import '../features/history/day_dot.dart' show NoteBadge;
import '../features/history/diary_book.dart' show DiaryPaperSheet;
import '../features/verdict/sample_verdict_screen.dart' show VerdictPaperBody;
import '../state/providers.dart';
import 'app_text.dart';
import 'app_toast.dart';
import 'avatar_painter.dart';
import 'bottle_badges.dart';
import 'brand_wordmark.dart';
import 'character_card.dart';
import 'diary_scene_view.dart';
import 'handwritten_text.dart';
import 'perfume_image.dart';
import 'sticker_view.dart' show TitleRibbon;

/// 특정 분사 기록 한 건을 9:16 인스타 스토리용 향기 카드로 미리 보고 PNG로 저장/공유합니다.
Future<void> showLogShareCardSheet(BuildContext context, {required SprayLog log}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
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
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ScentShareSheet.stats(report: report),
  );
}

/// 샘플 살까 말까 결과를 9:16 일기장 카드로 미리 보고 PNG로 저장/공유합니다(산 값은 절대 포함하지 않음).
Future<void> showVerdictShareCardSheet(
  BuildContext context, {
  required Perfume perfume,
  required SampleVerdict verdict,
}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ScentShareSheet.verdict(perfume: perfume, verdict: verdict),
  );
}

/// 이달의 향기 캐릭터를 9:16 카드로 미리 보고 PNG로 저장/공유합니다. 가라앉은 기분과 장소는 따로 뺄 수 있습니다.
Future<void> showCharacterShareCardSheet(BuildContext context, {required CharacterResult result}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ScentShareSheet.character(character: result),
  );
}

class _ScentShareSheet extends ConsumerStatefulWidget {
  const _ScentShareSheet.log({required this.log})
    : report = null,
      verdictPerfume = null,
      verdict = null,
      character = null;
  const _ScentShareSheet.stats({required this.report})
    : log = null,
      verdictPerfume = null,
      verdict = null,
      character = null;
  const _ScentShareSheet.verdict({required Perfume perfume, required this.verdict})
    : log = null,
      report = null,
      verdictPerfume = perfume,
      character = null;
  const _ScentShareSheet.character({required this.character})
    : log = null,
      report = null,
      verdictPerfume = null,
      verdict = null;

  final SprayLog? log;
  final ScentStatsReport? report;
  final Perfume? verdictPerfume;
  final SampleVerdict? verdict;
  final CharacterResult? character;

  @override
  ConsumerState<_ScentShareSheet> createState() => _ScentShareSheetState();
}

class _ScentShareSheetState extends ConsumerState<_ScentShareSheet> {
  final GlobalKey _cardKey = GlobalKey();
  final ScrollController _scroll = ScrollController();
  bool _exporting = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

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
            : widget.verdict != null
            ? _VerdictPoster9x16.exportPixelRatio
            : widget.character != null
            ? _CharacterPoster9x16.exportPixelRatio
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
      final now =
          widget.log?.sprayedAt ?? widget.report?.anchorDate ?? ref.read(diaryClockProvider)();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final prefix = widget.log != null
          ? 'scent_card'
          : widget.verdict != null
          ? 'sample_verdict'
          : widget.character != null
          ? 'scent_character'
          : 'scent_recap';
      // 같은 날 카드를 두 번 공유해도 먼저 보낸 파일을 덮어쓰지 않게 이름을 다르게 합니다.
      final unique = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
      final filename = 'aromemo_${prefix}_${stamp}_$unique.png';
      final ok = await shareOrDownloadCardPng(
        bytes: bytes,
        filename: filename,
        shareText: widget.log != null
            ? tr('오늘의 향기 카드 · AROMEMO', "Today's Scent Card · AROMEMO")
            : widget.verdict != null
            ? tr('살까 말까 · AROMEMO', 'Buy or skip? · AROMEMO', '買う？やめる？ · AROMEMO')
            : widget.character != null
            ? '${widget.character!.title} · ${widget.character!.character.name} · AROMEMO'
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
    final isVerdict = widget.verdict != null;
    final character = widget.character;
    final title = ref.watch(shareTitleProvider) ? ref.watch(stickerTitleProvider) : null;
    final (posterSize, posterRatio, Widget poster) = isLog
        ? (
            _LogPoster9x16.designSize,
            _LogPoster9x16.exportPixelRatio,
            _LogPoster9x16(
              log: widget.log!,
              phrase: dayPhraseOn(widget.log!.sprayedAt, ref.watch(logsProvider), (id) => byId[id]),
              avatar: avatar,
              title: title,
              byId: byId,
              palette: palette,
            ),
          )
        : isVerdict
        ? (
            _VerdictPoster9x16.designSize,
            _VerdictPoster9x16.exportPixelRatio,
            _VerdictPoster9x16(
              perfume: widget.verdictPerfume!,
              verdict: widget.verdict!,
              palette: palette,
            ),
          )
        : character != null
        ? (
            _CharacterPoster9x16.designSize,
            _CharacterPoster9x16.exportPixelRatio,
            _CharacterPoster9x16(
              result: character,
              avatar: avatar,
              photo: ref.watch(shareMyPhotoProvider) ? ref.watch(myPhotoProvider) : null,
              title: title,
              palette: palette,
              lowMood: ref.watch(shareLowMoodProvider),
              place: ref.watch(sharePlaceProvider),
              chemistry: ref.watch(isProProvider),
            ),
          )
        : (
            _StatsPoster9x16.designSize,
            _StatsPoster9x16.exportPixelRatio,
            _StatsPoster9x16(report: widget.report!, avatar: avatar, palette: palette),
          );

    final preview = Center(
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
              // 폰 크기·글자 크기 설정과 관계없이 늘 같은 그림(1080×1920)이 나오게
              // 정해진 크기로 그리고, 미리보기는 그 그림을 맞춰 보여 줍니다.
              child: FittedBox(
                child: SizedBox.fromSize(
                  size: posterSize,
                  child: MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.noScaling, devicePixelRatio: posterRatio),
                    child: RepaintBoundary(key: _cardKey, child: poster),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // 아주 큰 글씨에서는 미리보기와 스위치를 함께 스크롤하고(막대를 늘 보여 줌),
    // 짧은 화면에서는 스위치를 단추로 줄여 스크롤 없이 모두 보이게 합니다.
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.4;
    final switches = isLog || character != null
        ? _ShareSwitches(
            result: character,
            compact: !large && MediaQuery.sizeOf(context).height < 700,
          )
        : null;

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
                            : isVerdict
                            ? tr('살까 말까 카드 (9:16)', 'Buy or Skip Card (9:16)', '買う？やめる？カード (9:16)')
                            : character != null
                            ? tr(
                                '향기 캐릭터 카드 (9:16)',
                                'Scent Character Card (9:16)',
                                '香りキャラカード (9:16)',
                              )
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
                  tooltip: tr('닫기', 'Close', '閉じる'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 글자를 크게 써서 자리가 모자라면 미리보기가 줄어듭니다(내보내는 그림 크기는 그대로).
            if (switches != null && large)
              Flexible(
                child: Scrollbar(
                  controller: _scroll,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    child: Column(children: [preview, switches]),
                  ),
                ),
              )
            else ...[
              Flexible(child: preview),
              ?switches,
            ],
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
    required this.phrase,
    required this.avatar,
    required this.title,
    required this.byId,
    required this.palette,
  });

  /// 그리는 크기와 내보낼 배율: 270×480 × 4 = 1080×1920.
  static const designSize = Size(270, 480);
  static const exportPixelRatio = 4.0;

  final SprayLog log;

  /// 기록 탭의 날짜 밑에 보이는 그날의 한 줄. 카탈로그에 없는 향수면 null.
  final DayPhrase? phrase;
  final Avatar avatar;

  /// 액자 아래에 붙일 지금 타이틀.
  final StickerTitle? title;
  final Map<String, Perfume> byId;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = byId[log.perfumeId];
    final layered = [for (final id in log.layeredPerfumeIds) ?byId[id]];
    final spec = diarySceneSpecFor(log);
    final memo = log.memo?.trim() ?? '';
    final photo = sprayPhotoImage(log);
    // 장소 태그를 해시태그 줄 맨 앞에 둡니다. 고르지 않았으면 그려진 장면의 장소를 적되,
    // 사진이 있으면 짐작한 장소가 사진과 어긋날 수 있어 적지 않습니다.
    final placeTags = log.tags.where(
      (t) => categoryOfRecordTag(normalizeRecordTag(t)) == RecordTagCategory.place,
    );
    final tags = {
      if (placeTags.isEmpty && photo == null) spec.place.label,
      ...placeTags.map(trData),
      ...log.tags.map(trData),
    };
    final dateLine = '${formatDateLong(log.sprayedAt)} · ${formatTime(log.sprayedAt)}';
    final theme = Theme.of(context);
    // 글자 둘레를 종이색으로 옅게 감싸 읽기 쉽게 합니다. 어두운 화면의 밝은 글자에는 흰 번짐이 글자를 뭉개므로 뺍니다.
    final glassInkShadows = theme.brightness == Brightness.dark
        ? const <Shadow>[]
        : [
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
    Widget backdrop() => SceneBackdrop(spec: spec, radius: 0);
    Widget scene() => DiarySceneView(log: log, avatar: avatar);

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
          // 스토리에 올리면 맨 위에 프로필 줄이 겹치므로, 그날의 한 줄이 가려지지 않게 위를 더 비웁니다.
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 날짜와 그날의 한 줄(기록 탭과 같은 모양)
              Row(
                children: [
                  if (phrase != null) ...[
                    NoteBadge(phrase: phrase, size: 36),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dateLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: phrase == null ? 13 : 10.5,
                            fontWeight: phrase == null ? FontWeight.w800 : FontWeight.w700,
                            color: phrase == null ? palette.ink : palette.inkSoft,
                          ),
                        ),
                        if (phrase case final phrase?) ...[
                          const SizedBox(height: 2),
                          _PosterPhrase(phrase: phrase, color: palette.accent),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // 다이어리에서 보던 그림: 사진은 원본 비율 그대로, 사진이 없으면 아바타 장면.
              Expanded(
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _PosterFrame(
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
                      if (title case final title?)
                        Positioned(
                          left: 10,
                          right: 10,
                          bottom: -6,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: TitleRibbon(title, fontSize: 10.5),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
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
                                // 긴 이름은 먼저 글자를 조금 줄이고, 그래도 길면 끝을 줄입니다.
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 205),
                                    child: Text(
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
                            ],
                          ),
                        ),
                        if (p != null) ...[
                          const SizedBox(width: 8),
                          PerfumeImage(perfume: p, size: photo == null ? 52 : 46),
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
                    // 손글씨 아래에는 이미 여백이 있습니다.
                    SizedBox(height: memo.isEmpty ? 5 : 1),
                    Row(
                      children: [
                        // 한 줄에 다 안 들어가는 태그는 중간에 자르지 않고 통째로 뺍니다.
                        Expanded(
                          child: SizedBox(
                            height: 14,
                            child: Wrap(
                              spacing: 6,
                              clipBehavior: Clip.hardEdge,
                              children: [
                                for (final tag in tags)
                                  Text(
                                    '#$tag',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      height: 14 / 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.inkSoft,
                                      shadows: glassInkShadows,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: palette.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            tr('${log.total}회 분사', enCount(log.total, 'spray'), '${log.total}プッシュ'),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const _PosterBrand(),
            ],
          ),
        ),
      ],
    );
  }
}

/// 공유 카드 제목 자리에 손글씨로 적는 그날의 한 줄.
///
/// 한 줄로 두면 글자가 너무 작아지는 긴 문장만 두 줄로 나눕니다. 자르지 않고 끝까지 보입니다.
class _PosterPhrase extends StatelessWidget {
  const _PosterPhrase({required this.phrase, required this.color});

  final DayPhrase phrase;
  final Color color;

  /// 나눠도 되는 자리: 띄어쓰기. 띄어쓰기가 없는 일본어는 '疲れていても' 뒤, 노트 이름 앞, 노트 이름과 조사('で' 등) 뒤.
  Iterable<int> get _breaks sync* {
    final text = phrase.text;
    if (text.contains(' ')) {
      yield* ' '.allMatches(text).map((m) => m.end);
      return;
    }
    const tired = '疲れていても';
    if (text.startsWith(tired)) yield tired.length;
    final note = trData(phrase.note);
    final start = text.indexOf(note);
    if (start < 0) return;
    if (start > 0) yield start;
    // 'の日'처럼 한두 글자만 남는 자리는 뺍니다.
    final end = start + note.length + 1;
    if (end + 2 < text.length) yield end;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // 손글씨 글꼴에 없는 일본어는 더 넓은 기기 글꼴로 보이므로 조금 작게 씁니다.
      TextStyle hand(double size) =>
          TextStyle(fontFamily: 'NanumPen', fontSize: size, height: 1.05, color: color);
      final one = hand(L.isJa ? 16 : 23);
      final two = hand(L.isJa ? 14.5 : 20);
      double width(String text, TextStyle style) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
          locale: Localizations.maybeLocaleOf(context),
        )..layout();
        final width = painter.width;
        painter.dispose();
        return width;
      }

      var text = phrase.text;
      var style = one;
      if (width(text, one) * 0.8 > box.maxWidth) {
        // 쉼표 뒤에서 나눠 다 들어가면 그 자리, 아니면 두 줄 길이가 가장 비슷한 자리.
        var best = double.infinity;
        for (final at in _breaks) {
          final lines = [phrase.text.substring(0, at).trimRight(), phrase.text.substring(at)];
          final widest = math.max(width(lines[0], two), width(lines[1], two));
          final cost = lines[0].endsWith(',') && widest <= box.maxWidth ? 0.0 : widest;
          if (cost >= best) continue;
          best = cost;
          text = lines.join('\n');
          style = two;
        }
      }
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, softWrap: false, semanticsLabel: phrase.text, style: style),
      );
    },
  );
}

/// 공유 카드 맨 아래의 서명: 앱 아이콘과 앱 이름(화면 머리글과 같은 모양).
class _PosterBrand extends StatelessWidget {
  const _PosterBrand();

  static const double _height = 28;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.asset(
          'assets/app_icon.webp',
          width: _height,
          height: _height,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
      ),
      const SizedBox(width: 8),
      const Flexible(
        child: SizedBox(
          height: _height,
          child: FittedBox(child: BrandWordmark()),
        ),
      ),
    ],
  );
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
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                report.periodTitle,
                maxLines: 1,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: palette.ink),
              ),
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
                        palette: palette,
                      ),
                      const SizedBox(height: 6),
                      _PosterKpi(
                        label: tr('향기로운 날 · 기록', 'Active days · Logs'),
                        value: tr(
                          '${report.activeDays}일 · ${report.totalLogs}건',
                          '${report.activeDays}d · ${enCount(report.totalLogs, 'log')}',
                          '${report.activeDays}日 · ${report.totalLogs}件',
                        ),
                        palette: palette,
                      ),
                      const SizedBox(height: 6),
                      _PosterKpi(
                        label: tr('착향한 향수 · 레이어링', 'Perfumes · Layered'),
                        value: tr(
                          '${report.uniquePerfumes}종 · ${report.layeredLogs}회',
                          '${report.uniquePerfumes} · ${report.layeredLogs} layered',
                          '${report.uniquePerfumes}種 · レイヤリング${report.layeredLogs}回',
                        ),
                        palette: palette,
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
                      child: CustomPaint(
                        painter: DnaDonutPainter(report.familyDna, thickness: 0.20),
                      ),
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
            const SizedBox(height: 10),
            const _PosterBrand(),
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
  const _PosterKpi({required this.label, required this.value, required this.palette});

  final String label;
  final String value;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: palette.inkSoft),
        ),
        Text(
          value,
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: palette.ink),
        ),
      ],
    );
  }
}

/// 향조 DNA 도넛(통계 화면과 결산 카드).
class DnaDonutPainter extends CustomPainter {
  DnaDonutPainter(this.items, {required this.thickness, this.track});

  final List<FamilyDnaStat> items;

  /// 폭에 견준 고리 두께.
  final double thickness;

  /// 고리 뒤에 깔리는 옅은 색(없으면 null).
  final Color? track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * thickness;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    void arc(double start, double sweep, Color color) => canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color,
    );
    if (track case final track?) arc(0, math.pi * 2, track);
    var start = -math.pi / 2;
    for (final item in items) {
      final sweep = math.pi * 2 * item.share;
      if (sweep <= 0) continue;
      arc(start, sweep, item.color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(DnaDonutPainter old) => old.items != items || old.track != track;
}

/// 9:16 살까 말까 결과 일기장 포스터. 산 값은 절대 넣지 않습니다.
class _VerdictPoster9x16 extends StatelessWidget {
  const _VerdictPoster9x16({required this.perfume, required this.verdict, required this.palette});

  static const designSize = Size(306, 544);
  static const exportPixelRatio = 1080 / 306;

  final Perfume perfume;
  final SampleVerdict verdict;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final wears = verdict.wears.length <= 5
        ? verdict.wears
        : verdict.wears.sublist(verdict.wears.length - 5);
    return DecoratedBox(
      key: const Key('verdict_share_poster'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.bgTop,
            Color.lerp(palette.bgBottom, palette.blobs[0], 0.30)!,
            Color.lerp(palette.paper, palette.blobs[1], 0.22)!,
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  tr('살까 말까', 'BUY OR SKIP?', '買う？やめる？'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: palette.ink,
                  ),
                ),
                BottleMiniBadge(
                  label: tr(
                    '샘플 ${verdict.total}번',
                    'Sample ×${verdict.total}',
                    'サンプル${verdict.total}回',
                  ),
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 266,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight * 0.92),
                        child: DiaryPaperSheet(
                          key: const Key('verdict_share_paper'),
                          padding: const EdgeInsets.fromLTRB(22, 16, 14, 16),
                          child: VerdictPaperBody(
                            perfume: perfume,
                            verdict: verdict,
                            wears: wears,
                            poster: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr('내 기록으로만 정리했어요.', 'Based only on my own logs.', '自分の記録だけでまとめました。'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: palette.inkSoft),
            ),
            const SizedBox(height: 8),
            const _PosterBrand(),
          ],
        ),
      ),
    );
  }
}

/// 9:16 이달의 향기 캐릭터 포스터: 결과 화면의 종이 카드 + 자주 적은 기분·장소.
class _CharacterPoster9x16 extends StatelessWidget {
  const _CharacterPoster9x16({
    required this.result,
    required this.avatar,
    required this.photo,
    required this.title,
    required this.palette,
    required this.lowMood,
    required this.place,
    required this.chemistry,
  });

  static const designSize = Size(306, 544);
  static const exportPixelRatio = 1080 / 306;

  final CharacterResult result;
  final Avatar avatar;
  final ({Uint8List bytes, MyPhotoFrame? frame})? photo;
  final StickerTitle? title;
  final AppPalette palette;

  /// 가라앉은 기분·장소를 넣을지.
  final bool lowMood;
  final bool place;

  /// 잘 맞는 캐릭터·상극을 함께 적을지(PRO).
  final bool chemistry;

  @override
  Widget build(BuildContext context) {
    final character = result.character;
    final moods = result.moods.where((m) => lowMood || !kLowMoods.contains(m)).take(3);
    final places = place ? result.places.take(2) : const <DiaryPlace>[];
    Widget pair(String label, ScentCharacter other) => Expanded(
      child: Row(
        children: [
          CharacterBadge(other, size: 30),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9, color: palette.inkSoft),
                ),
                Text(
                  other.name,
                  maxLines: 2,
                  style: TextStyle(
                    // 일본어 이름이 '…のレモ/ン'처럼 한 글자만 넘어가지 않는 크기.
                    fontSize: L.isJa ? 9.2 : 10,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return DecoratedBox(
      key: const Key('character_share_poster'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.bgTop,
            Color.lerp(palette.bgBottom, palette.blobs[0], 0.30)!,
            Color.lerp(palette.paper, palette.blobs[1], 0.22)!,
          ],
        ),
      ),
      child: Padding(
        // 스토리에 올리면 맨 위에 프로필 줄이 겹치므로 위를 조금 더 비웁니다.
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              result.title,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: palette.ink),
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: 266,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),
                        CharacterPaperCard(
                          result: result,
                          avatar: avatar,
                          photo: photo,
                          title: title,
                          poster: true,
                        ),
                        if (moods.isNotEmpty || places.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 5,
                            runSpacing: 5,
                            children: [
                              for (final mood in moods)
                                CharacterChip(
                                  '#${trData(mood)}',
                                  compact: true,
                                  color: RecordTagCategory.mood.color,
                                ),
                              for (final p in places)
                                CharacterChip(
                                  '#${characterPlaceLabel(p)}',
                                  compact: true,
                                  color: RecordTagCategory.place.color,
                                ),
                            ],
                          ),
                        ],
                        if (chemistry) ...[
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              pair(tr('잘 맞는 캐릭터', 'Best match', '相性ぴったり'), character.match),
                              const SizedBox(width: 8),
                              pair(tr('상극 캐릭터', 'Total opposite', '正反対のキャラ'), character.opposite),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const _PosterBrand(),
          ],
        ),
      ),
    );
  }
}

/// 공유 카드에 넣고 뺄 것. 해당하는 것이 있을 때만 보이고, 고른 값은 다음에도 그대로입니다.
class _ShareSwitches extends ConsumerWidget {
  const _ShareSwitches({required this.result, required this.compact});

  /// 캐릭터 카드면 그 결과. 기록 카드에는 타이틀만 넣고 뺍니다.
  final CharacterResult? result;

  /// 짧은 화면: 스위치 줄 대신 작은 단추로 한꺼번에 보여 줍니다.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final result = this.result;
    // 카드에는 기분을 세 개까지만 적으므로, 그 안에 든 가라앉은 기분만 끄고 켤 수 있게 합니다.
    final low = [...?result?.moods.take(3).where(kLowMoods.contains).map(trData)];
    final places = [...?result?.places.take(2).map(characterPlaceLabel)];
    final title = ref.watch(stickerTitleProvider);
    final hasPhoto = result != null && ref.watch(myPhotoProvider) != null;
    final items = <_ShareItem>[
      if (hasPhoto)
        (
          key: 'character_share_photo',
          label: tr('아바타 대신 내 사진', 'My photo instead of the avatar', 'アバターの代わりに自分の写真'),
          short: tr('내 사진', 'My photo', '自分の写真'),
          detail: null,
          provider: shareMyPhotoProvider,
        ),
      if (title != null)
        (
          key: 'share_title',
          label: tr('타이틀 넣기', 'Show my title', '称号も入れる'),
          short: tr('타이틀', 'Title', '称号'),
          detail: title.label,
          provider: shareTitleProvider,
        ),
      if (low.isNotEmpty)
        (
          key: 'character_share_low_mood',
          label: tr('가라앉은 기분 넣기', 'Show low moods', '沈んだ気分も入れる'),
          short: tr('가라앉은 기분', 'Low moods', '沈んだ気分'),
          detail: low.join(' · '),
          provider: shareLowMoodProvider,
        ),
      if (places.isNotEmpty)
        (
          key: 'character_share_place',
          label: tr('장소 넣기', 'Show places', '場所も入れる'),
          short: tr('장소', 'Places', '場所'),
          detail: places.join(' · '),
          provider: sharePlaceProvider,
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    void set(_ShareItem item, bool on) {
      HapticFeedback.selectionClick();
      ref.read(item.provider.notifier).set(on);
    }

    if (compact) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Wrap(
          spacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (final item in items)
              FilterChip(
                key: Key(item.key),
                label: Text(item.short, semanticsLabel: item.label),
                labelStyle: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                visualDensity: VisualDensity.compact,
                // 켜고 꺼도 단추 폭이 바뀌지 않게, 체크 표시 자리를 늘 둡니다.
                showCheckmark: false,
                avatar: Icon(
                  ref.watch(item.provider)
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                selected: ref.watch(item.provider),
                onSelected: (on) => set(item, on),
              ),
          ],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        for (final item in items)
          SwitchListTile.adaptive(
            key: Key(item.key),
            value: ref.watch(item.provider),
            onChanged: (on) => set(item, on),
            contentPadding: EdgeInsets.zero,
            dense: true,
            visualDensity: VisualDensity.compact,
            title: Text(
              item.label,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            subtitle: item.detail == null
                ? null
                : Text(
                    item.detail!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
          ),
      ],
    );
  }
}

typedef _ShareItem = ({
  String key,
  String label,
  String short,
  String? detail,
  NotifierProvider<RememberedSwitch, bool> provider,
});
