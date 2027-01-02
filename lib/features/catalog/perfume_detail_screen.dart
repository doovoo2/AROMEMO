import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/open_link.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/avatar.dart';
import '../../data/links.dart';
import '../../data/models.dart';
import '../../data/perfume_metadata.dart';
import '../../data/sample_verdict.dart';
import '../../data/spray_guide.dart';
import '../../state/providers.dart';
import '../../widgets/app_background.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/brand_disclaimer.dart';
import '../../widgets/collection_toggle.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/side_safe.dart';
import '../../widgets/note_tile.dart';
import '../../widgets/spray_guide_diagram.dart';
import '../../widgets/visible_ticker.dart';
import '../../widgets/stagger_in.dart';
import '../../widgets/surface_card.dart';
import '../record/record_sheet.dart';
import 'my_bottle_card.dart';

/// 병 이미지가 커지며 이어지는 상세 화면 전환(Hero + 페이드·스케일).
Route<void> perfumeDetailRoute(Perfume perfume, {String? heroTag}) {
  return PageRouteBuilder<void>(
    // 두 화면과 유리 효과를 함께 그리는 시간이라 짧게 둡니다(발열).
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (_, _, _) => PerfumeDetailScreen(perfume: perfume, heroTag: heroTag),
    transitionsBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(curved), child: child),
      );
    },
  );
}

/// 화면이 열리고 닫히는 동안에는 떠 있는 버튼의 배경 흐림을 빼고(최소), 다 열리면 고른 품질로 그립니다.
class _SettledGlass extends StatelessWidget {
  const _SettledGlass({required this.quality, required this.builder});

  final GlassQuality quality;
  final Widget Function(GlassQuality quality) builder;

  @override
  Widget build(BuildContext context) {
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null) return builder(quality);
    return _StatusBuilder(
      animation: animation,
      builder: (status) =>
          builder(status == AnimationStatus.completed ? quality : GlassQuality.minimal),
    );
  }
}

/// 매 프레임이 아니라 애니메이션 상태가 바뀔 때만 다시 만듭니다.
class _StatusBuilder extends StatefulWidget {
  const _StatusBuilder({required this.animation, required this.builder});

  final Animation<double> animation;
  final Widget Function(AnimationStatus status) builder;

  @override
  State<_StatusBuilder> createState() => _StatusBuilderState();
}

class _StatusBuilderState extends State<_StatusBuilder> {
  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_changed);
  }

  @override
  void didUpdateWidget(_StatusBuilder old) {
    super.didUpdateWidget(old);
    if (identical(old.animation, widget.animation)) return;
    old.animation.removeStatusListener(_changed);
    widget.animation.addStatusListener(_changed);
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_changed);
    super.dispose();
  }

  void _changed(AnimationStatus _) => setState(() {});

  @override
  Widget build(BuildContext context) => widget.builder(widget.animation.status);
}

class PerfumeDetailScreen extends ConsumerWidget {
  const PerfumeDetailScreen({super.key, required this.perfume, this.heroTag});

  final Perfume perfume;
  final String? heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final logs = ref.watch(logsProvider);
    final collection = ref.watch(collectionProvider);
    final owned = collection.contains(perfume.id);
    final quality = ref.watch(glassQualityProvider);
    // 목록에서 지우고 기록용으로만 보관 중인 직접 등록 향수(되살리기 전엔 담기·뿌리기 숨김).
    final archived =
        perfume.isCustom && !ref.watch(customPerfumesProvider).any((p) => p.id == perfume.id);
    final guide = sprayGuideFor(perfume, DateTime.now());
    final stat = personalStatFor(perfume.id, logs);
    final pad = MediaQuery.paddingOf(context);

    Widget bottle = PerfumeImage(perfume: perfume, size: 220, browsing: true);
    final tag = heroTag;
    if (tag != null) bottle = Hero(tag: tag, child: bottle);

    Future<void> record() => showRecordSheet(context, initial: perfume);
    final mainLabel = owned
        ? tr('이 향수 뿌리기', 'Spray this perfume')
        : tr('컬렉션에 담기', 'Add to collection', 'コレクションに追加');

    final title = _TitleBlock(perfume: perfume);
    // 직접 등록하면서 계열도 노트도 적지 않았으면 지어내지 않고 카드를 두지 않습니다.
    final accords = mainAccordsFor(perfume).isEmpty ? null : _MainAccordsCard(perfume: perfume);
    final pyramid = _NotesPyramid(perfume: perfume);
    // 내 병(구분·산 날·산 값·남은 양 예상)은 컬렉션에 담은 향수에만 둡니다.
    // 컬렉션에서 뺐더라도 예전에 모아 둔 샘플 결과가 있으면 결과만 열어 볼 수 있게 둡니다.
    final verdict = sampleVerdictFor(perfume.id, logs);
    final supply = (owned && !archived)
        ? MyBottleCard(perfume: perfume)
        : (!archived && verdict.ready)
        ? PastVerdictCard(perfume: perfume, verdict: verdict)
        : null;
    final guideCard = _GuideCard(perfume: perfume, guide: guide, stat: stat);
    final rating = _RatingPanel(perfume: perfume);
    final customActions = perfume.isCustom ? _CustomActions(perfume: perfume) : null;

    // 순서: 메인 어코드 → 노트 피라미드 → 분사 가이드 → 남은 양 → 평점·리뷰 링크.
    Widget column(List<Widget> sections) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.lg,
      children: sections,
    );

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: AppBackground(tint: perfume.color)),
                SideSafe(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      // 태블릿·펼친 폴드 가로처럼 아주 넓으면(900+) 두 칸, 펼친 폴드 세로(약 700~800)는
                      // 한 칸을 가운데 640 폭으로 둬서 글이 너무 길게 퍼지지 않게 합니다.
                      final wide = constraints.maxWidth >= 900;
                      return CustomScrollView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        slivers: [
                          SliverToBoxAdapter(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minHeight: pad.top + 344),
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(0, pad.top + 40, 0, 12),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    bottle,
                                    const SizedBox(height: 10),
                                    _MyPhotoButton(perfume: perfume),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
                            sliver: SliverToBoxAdapter(
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
                                  child: wide
                                      ? Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: column([
                                                title,
                                                ?accords,
                                                pyramid,
                                                ?customActions,
                                              ]),
                                            ),
                                            const SizedBox(width: AppSpace.xl),
                                            Expanded(child: column([guideCard, ?supply, rating])),
                                          ],
                                        )
                                      : column([
                                          title,
                                          ?accords,
                                          pyramid,
                                          guideCard,
                                          ?supply,
                                          rating,
                                          ?customActions,
                                        ]),
                                ),
                              ),
                            ),
                          ),
                          const SliverToBoxAdapter(child: SizedBox(height: AppSpace.xl)),
                          const SliverToBoxAdapter(child: BrandDisclaimer()),
                          SliverToBoxAdapter(
                            child: SizedBox(height: archived ? pad.bottom + 24 : 24),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                // 떠 있는 버튼 뒤로 글자가 지나갈 때 읽기 쉽도록 위쪽을 살짝 덮습니다.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: pad.top + 72,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            theme.scaffoldBackgroundColor.withValues(alpha: 0.85),
                            theme.scaffoldBackgroundColor.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: pad.top + 8,
                  left: pad.left + 12,
                  child: _SettledGlass(
                    quality: quality,
                    builder: (quality) => GlassButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      iconSize: 18,
                      width: 44,
                      height: 44,
                      label: tr('뒤로', 'Back'),
                      useOwnLayer: true,
                      quality: quality,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
                if (!archived)
                  Positioned(
                    top: pad.top + 8,
                    right: pad.right + 12,
                    child: _SettledGlass(
                      quality: quality,
                      builder: (quality) => GlassButton(
                        icon: Icon(
                          owned ? Icons.bookmark_added_rounded : Icons.bookmark_add_outlined,
                        ),
                        iconSize: 20,
                        width: 44,
                        height: 44,
                        label: tr('컬렉션', 'Collection'),
                        useOwnLayer: true,
                        quality: quality,
                        onTap: () => toggleCollection(context, perfume, onRecord: record),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!archived)
            _DetailBottomBar(
              label: mainLabel,
              canRecord: owned,
              bottomInset: pad.bottom,
              onPressed: () =>
                  toggleCollection(context, perfume, onRecord: record, mainAction: true),
            ),
        ],
      ),
    );
  }
}

/// 화면 아래에 고정된 행동 칸. 스크롤 영역 밖에 바탕이 있는 칸으로 두어 향 막대나 노트를 가리지 않고,
/// 흐림 효과 없이 깔끔하게 그려 스크롤이 끊기지 않습니다.
class _DetailBottomBar extends StatelessWidget {
  const _DetailBottomBar({
    required this.label,
    required this.canRecord,
    required this.bottomInset,
    required this.onPressed,
  });

  final String label;
  final bool canRecord;
  final double bottomInset;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final palette = AppPalette.of(context);
    return DecoratedBox(
      key: const Key('perfume_detail_bottom_bar'),
      decoration: BoxDecoration(
        color: palette.paper,
        border: Border(top: BorderSide(color: palette.paperLine)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.28 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.screen, 10, AppSpace.screen, bottomInset + 12),
        child: SideSafe(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onPressed,
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        canRecord ? Icons.water_drop_rounded : Icons.bookmark_add_rounded,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: theme.colorScheme.onPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.perfume});

  final Perfume perfume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final gender = genderOfPerfume(perfume);
    final officialSite = officialWebsiteFor(perfume);
    return StaggerIn(
      index: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (perfume.brandLocal.isNotEmpty) ...[
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    perfume.brandLocal,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  if (officialSite != null)
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.chip),
                      onTap: () => openExternal(context, officialSite),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(AppRadii.chip),
                          border: Border.all(
                            color: theme.colorScheme.primary.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.language_rounded,
                              size: 13.5,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                tr('공식 홈페이지', 'Official site'),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.open_in_new_rounded,
                              size: 11.5,
                              color: theme.colorScheme.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(perfume.nameLocal, style: theme.textTheme.headlineMedium),
          if (!perfume.isCustom) ...[
            const SizedBox(height: 2),
            Text(
              '${perfume.brand} · ${perfume.name}',
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _GenderBadge(gender: gender),
              _Tag(perfume.concentration.label),
              if (perfume.year > 0)
                _Tag(tr('${perfume.year}년', '${perfume.year}', '${perfume.year}年')),
              if (perfume.family.isNotEmpty) _Tag(perfume.familyLocal),
              if (perfume.isCustom) _Tag(tr('직접 등록', 'Added by me'), subtle: true),
            ],
          ),
          const SizedBox(height: 14),
          Text(perfume.descriptionLocal, style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
        ],
      ),
    );
  }
}

class _GenderBadge extends StatelessWidget {
  const _GenderBadge({required this.gender});

  final PerfumeGender gender;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: gender.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.chip),
        border: Border.all(color: gender.color.withValues(alpha: 0.42)),
      ),
      child: Text(
        gender.badge,
        style: theme.textTheme.labelMedium?.copyWith(
          color: gender.color,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

/// 메인 어코드 카드: 앞서는 향의 갈래를 긴 막대부터 보여 줍니다(갈래마다 수채화 배경).
/// 노트를 읽고 정한 인상이라 그렇다고 밝히고, 숫자는 쓰지 않습니다.
class _MainAccordsCard extends StatelessWidget {
  const _MainAccordsCard({required this.perfume});

  final Perfume perfume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accords = mainAccordsFor(perfume);

    return StaggerIn(
      index: 1,
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.equalizer_rounded, size: 19, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    tr('메인 어코드 (Main Accords)', 'Main Accords'),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              perfume.isCustom
                  ? tr(
                      '적어 준 노트로 헤아려 본 향의 인상이에요.',
                      'An impression worked out from the notes you wrote.',
                      '書いてくれたノートから読み取った香りの印象です。',
                    )
                  : tr(
                      '노트를 읽고 정리한 향의 인상이에요. 내 살결에서는 조금 다를 수 있어요.',
                      'Our impression from reading the notes. It may feel a little different on your skin.',
                      'ノートを読んでまとめた香りの印象です。肌の上では少し違うこともあります。',
                    ),
              phrases: true,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, box) {
                final (:widths, :labels) = _fit(context, accords, box.maxWidth);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (idx, accord) in accords.indexed) ...[
                      if (idx > 0) const SizedBox(height: 6),
                      SizedBox(width: widths[idx], child: _bar(context, accord, labels[idx])),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static const _labelPad = 12.0;
  static const _labelStyle = TextStyle(
    fontSize: 11.5,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.65,
    color: Colors.white,
    shadows: [
      Shadow(color: Color(0xBB000000), blurRadius: 5, offset: Offset(0, 1)),
      Shadow(color: Color(0x66000000), blurRadius: 2),
    ],
  );

  /// 막대의 길이와 그 안에 적을 이름. 길이는 향조의 세기대로이되, 짧은 막대에서 이름이 '파우…'처럼 잘리면
  /// 가장 짧은 막대를 이름이 다 들어갈 만큼 늘이고 나머지도 같은 비율로 맞춥니다(센 향조가 늘 더 김).
  /// 그러느라 막대들이 거의 같은 길이가 되면 짧은 이름으로 바꿉니다.
  static ({List<double> widths, List<String> labels}) _fit(
    BuildContext context,
    List<MainAccord> accords,
    double full,
  ) {
    const floor = MainAccord.minStrength;
    final ruler = textRuler(context, _labelStyle);
    double shortest(List<String> labels) {
      var least = full * floor;
      for (final (i, accord) in accords.indexed) {
        // 0 = 가장 짧은 막대, 1 = 꽉 찬 막대.
        final t = (accord.strength - floor) / (1 - floor);
        if (t >= 1) continue;
        final need = (rulerWidth(ruler, labels[i]) + _labelPad * 2).ceilToDouble() + 1;
        least = math.max(least, (need - full * t) / (1 - t));
      }
      return math.min(least, full);
    }

    var labels = [for (final a in accords) a.displayLabel];
    var least = shortest(labels);
    if (least > full * 0.7) {
      labels = [for (final a in accords) a.shortLabel];
      least = shortest(labels);
    }
    ruler.dispose();
    return (
      widths: [
        for (final a in accords) least + (full - least) * (a.strength - floor) / (1 - floor),
      ],
      labels: labels,
    );
  }

  Widget _bar(BuildContext context, MainAccord accord, String label) {
    Color shade(Color base, double black, double alpha) =>
        Color.lerp(base, Colors.black, black)!.withValues(alpha: alpha);
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(6),
        bottomLeft: Radius.circular(6),
        topRight: Radius.circular(999),
        bottomRight: Radius.circular(999),
      ),
      child: SizedBox(
        height: math.max(
          30,
          MediaQuery.textScalerOf(context).scale(_labelStyle.fontSize!) * 1.5 + 4,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1) 나노바나나 수채화 향조 일러스트 텍스처 배경
            Image.asset(
              accord.assetPath,
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
              errorBuilder: (_, _, _) => ColoredBox(color: accord.baseColor),
            ),
            // 2) 글자 가독성을 지키면서 오른쪽 텍스처 일러스트를 자연스럽게 살리는 그라데이션 스크림
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    shade(accord.baseColor, 0.42, 0.78),
                    shade(accord.baseColor, 0.24, 0.56),
                    shade(accord.baseColor, 0.14, 0.28),
                  ],
                  stops: const [0.0, 0.52, 1.0],
                ),
              ),
            ),
            // 3) 고대비 볼드 라벨 텍스트
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _labelPad),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _labelStyle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.subtle = false});

  final String text;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = subtle ? theme.colorScheme.onSurface : theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: subtle ? 0.06 : 0.12),
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: subtle ? c.withValues(alpha: 0.6) : c,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// '한켠'의 평점 패널. 라이선스 전이라 외부 사이트는 링크만 겁니다.
class _RatingPanel extends StatelessWidget {
  const _RatingPanel({required this.perfume});

  final Perfume perfume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.58);
    return StaggerIn(
      index: 1,
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.star_rounded, color: theme.colorScheme.primary, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tr('평점·리뷰', 'Ratings · Reviews'),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              tr(
                '외부 향수 전문 사이트의 리뷰·평점 페이지로 바로 이동해요.',
                'Jump directly to ratings and reviews on fragrance sites.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 6),
            for (final link in ratingLinksFor(perfume)) _LinkRow(link: link),
          ],
        ),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.link});

  final ExternalLink link;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => openExternal(context, link.uri),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    link.name,
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    link.caption,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.open_in_new_rounded, size: 18, color: theme.colorScheme.primary),
          ],
        ),
      ),
    );
  }
}

class _NotesPyramid extends StatelessWidget {
  const _NotesPyramid({required this.perfume});

  final Perfume perfume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tiers = [
      ('TOP', tr('첫 향 · 처음 30분', 'First scent · first 30 min'), perfume.top, 0.84),
      ('MIDDLE', tr('중간 향 · 30분~3시간', 'Heart · 30 min to 3 hours'), perfume.middle, 0.92),
      ('BASE', tr('잔향 · 3시간 이후', 'Dry-down · after 3 hours'), perfume.base, 1.0),
    ];
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('노트 피라미드', 'Note pyramid'),
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            tr('그림은 노트의 느낌을 보여 주는 예시예요.', 'Pictures are examples of how each note feels.'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < tiers.length; i++)
            StaggerIn(
              index: i + 2,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Center(
                  child: FractionallySizedBox(
                    widthFactor: tiers[i].$4,
                    child: _Tier(
                      label: tiers[i].$1,
                      caption: tiers[i].$2,
                      notes: tiers[i].$3,
                      color: perfume.color,
                      depth: i,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tier extends StatelessWidget {
  const _Tier({
    required this.label,
    required this.caption,
    required this.notes,
    required this.color,
    required this.depth,
  });

  final String label;
  final String caption;
  final List<String> notes;
  final Color color;
  final int depth;

  static const double _noteSize = 36;
  static const double _spacing = 4;

  static int _rowCount(List<double> widths, double maxWidth) {
    var rows = 1;
    var used = 0.0;
    for (final w in widths) {
      final next = used == 0 ? w : used + _spacing + w;
      if (used > 0 && next > maxWidth) {
        rows++;
        used = w;
      } else {
        used = next;
      }
    }
    return rows;
  }

  /// 노트 이름이 한 줄에 들어가도록 타일을 넓히되, 그 때문에 줄 수가 늘어나면 넓히지 않습니다.
  List<double> _tileWidths(BuildContext context, double maxWidth) {
    final base = NoteTile.baseWidth(_noteSize);
    final widths = List<double>.filled(notes.length, base);
    final rows = _rowCount(widths, maxWidth);
    for (var i = 0; i < notes.length; i++) {
      final wanted = NoteTile.preferredWidth(context, notes[i], _noteSize);
      if (wanted <= base) continue;
      final before = widths[i];
      widths[i] = wanted;
      if (_rowCount(widths, maxWidth) > rows) widths[i] = before;
    }
    return widths;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tint = Color.lerp(color, dark ? Colors.black : Colors.white, 0.55 - depth * 0.12)!;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: dark ? 0.35 : 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            '$label · $caption',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 10),
          if (notes.isEmpty)
            Text(
              tr('적은 노트가 없어요', 'No notes listed'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final widths = _tileWidths(context, constraints.maxWidth);
                return Wrap(
                  alignment: WrapAlignment.center,
                  spacing: _spacing,
                  runSpacing: 10,
                  children: [
                    for (var i = 0; i < notes.length; i++)
                      NoteTile(note: notes[i], size: _noteSize, width: widths[i]),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

/// 직접 등록한 향수만: 목록에서 지우기(확인 후) · 보관된 향수 되살리기.
class _CustomActions extends ConsumerWidget {
  const _CustomActions({required this.perfume});

  final Perfume perfume;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final logCount = ref
        .read(logsProvider)
        .where((l) => l.allPerfumeIds.contains(perfume.id))
        .length;
    final ok = await confirmDialog(
      context,
      title: tr('직접 등록한 향수를 지울까요?', 'Delete this perfume you added?'),
      content: Text(
        logCount == 0
            ? tr(
                '‘${perfume.nameKo}’이(가) 향수 목록과 컬렉션에서 사라지고 되돌릴 수 없어요.',
                "'${perfume.nameLocal}' will be removed from the perfume list and your collection. This can't be undone.",
                '「${perfume.nameLocal}」が香水リストとコレクションから消え、元に戻せません。',
              )
            : tr(
                '‘${perfume.nameKo}’이(가) 향수 목록과 컬렉션에서 사라져요. '
                    '이 향수로 남긴 기록 $logCount건은 이름과 함께 그대로 남아요.',
                "'${perfume.nameLocal}' will be removed from the perfume list and your collection. "
                    'Your ${enCount(logCount, 'log')} with this perfume ${logCount == 1 ? 'stays' : 'stay'}, '
                    'along with its name.',
                '「${perfume.nameLocal}」が香水リストとコレクションから消えます。'
                    'この香水の記録$logCount件は、名前と一緒にそのまま残ります。',
              ),
      ),
      action: tr('지우기', 'Delete'),
    );
    if (!ok || !context.mounted) return;
    final archived = deleteCustomPerfume(ref.read, perfume);
    showAppToast(
      context,
      archived
          ? tr('목록에서 지웠어요 · 기록은 남겨 뒀어요', 'Removed from the list · logs kept')
          : tr('직접 등록한 향수를 지웠어요', 'Deleted the perfume you added'),
      icon: Icons.delete_outline_rounded,
    );
    Navigator.of(context).pop();
  }

  void _restore(BuildContext context, WidgetRef ref) {
    // 둘을 따로 저장하므로, 그사이 앱이 꺼져도 향수가 어디에도 없는 순간이 없게 넣기를 먼저 합니다.
    ref.read(customPerfumesProvider.notifier).add(perfume);
    ref.read(archivedPerfumesProvider.notifier).remove(perfume.id);
    final added = ref.read(collectionProvider.notifier).add(perfume.id);
    showAppToast(
      context,
      added
          ? tr('향수 목록에 다시 넣었어요', 'Put back in the perfume list')
          : tr(
              '향수 목록에 다시 넣었어요 · 컬렉션은 가득 차서 담지 못했어요',
              'Back in the perfume list · your collection is full',
              '香水リストに戻しました · コレクションがいっぱいで追加できませんでした',
            ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final listed = ref.watch(customPerfumesProvider).any((p) => p.id == perfume.id);
    return StaggerIn(
      index: 4,
      child: SurfaceCard(
        child: Row(
          children: [
            Icon(
              listed ? Icons.edit_note_rounded : Icons.inventory_2_outlined,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                listed
                    ? tr('내가 직접 등록한 향수예요', 'A perfume you added yourself')
                    : tr('목록에서 지운 향수예요 · 기록용으로 보관 중', 'Removed from the list · kept for your logs'),
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (listed)
              TextButton.icon(
                onPressed: () => _delete(context, ref),
                style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: Text(tr('삭제', 'Delete')),
              )
            else
              TextButton(
                onPressed: () => _restore(context, ref),
                child: Text(tr('되살리기', 'Restore')),
              ),
          ],
        ),
      ),
    );
  }
}

class _GuideCard extends ConsumerStatefulWidget {
  const _GuideCard({required this.perfume, required this.guide, required this.stat});

  final Perfume perfume;
  final SprayGuide guide;
  final PersonalStat stat;

  @override
  ConsumerState<_GuideCard> createState() => _GuideCardState();
}

class _GuideCardState extends ConsumerState<_GuideCard> {
  int? _focusedSpot;
  Offset? _outsideDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final avatar = ref.watch(avatarProvider) ?? const Avatar();
    final guide = widget.guide;
    final stat = widget.stat;
    final top = stat.topPart;

    return StaggerIn(
      index: 3,
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('분사 가이드', 'Spray guide'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 6),
                // 플립 커버처럼 아주 좁은 화면에선 태그를 살짝 줄입니다.
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _Tag(
                        tr(
                          '${widget.perfume.concentration.short} 권장',
                          '${widget.perfume.concentration.short} guide',
                          '${widget.perfume.concentration.short}の目安',
                        ),
                        subtle: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      guide.rangeLabel,
                      maxLines: 1,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 부위 칩 바깥(그림·카드·화면 어디든)을 '탭'하면 처음 상태로. 스크롤은 그대로 둡니다.
                      TapRegion(
                        onTapOutside: (event) => _outsideDown = event.position,
                        onTapUpOutside: (event) {
                          final down = _outsideDown;
                          _outsideDown = null;
                          if (_focusedSpot != null &&
                              down != null &&
                              (event.position - down).distance < kTouchSlop) {
                            setState(() => _focusedSpot = null);
                          }
                        },
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (var i = 0; i < guide.spots.length; i++)
                              _GuideSpotChip(
                                label: trData(guide.spots[i].label),
                                selected: _focusedSpot == i,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  // 같은 칩을 다시 누르면 선택을 풀고 처음 상태로.
                                  setState(() => _focusedSpot = _focusedSpot == i ? null : i);
                                },
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(guide.note, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            VisibleTicker(
              child: SprayGuideDiagram(
                avatar: avatar,
                guide: guide,
                accent: accent,
                focusedSpotIndex: _focusedSpot,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tr(
                '부위 태그를 누르면 신체 그림에서 해당 위치가 강조돼요. 다른 곳을 누르면 처음으로.',
                'Tap a spot tag to highlight it on the body. Tap elsewhere to reset.',
              ),
              style: theme.textTheme.labelSmall?.copyWith(color: muted),
            ),
            if (stat.count > 0) ...[
              const Divider(height: 24),
              Row(
                children: [
                  Icon(Icons.insights_rounded, size: 18, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr(
                        '내 기록 ${stat.count}번 · 평균 ${stat.avgTotal.toStringAsFixed(1)}회'
                            '${top == null ? '' : ' · 주로 ${top.label}'}',
                        'My logs: ${stat.count} · avg ${stat.avgTotal.toStringAsFixed(1)} sprays'
                            "${top == null ? '' : ' · mostly ${top.label}'}",
                        'マイ記録 ${stat.count}件 · 平均 ${stat.avgTotal.toStringAsFixed(1)}回'
                            '${top == null ? '' : ' · 主に${top.label}'}',
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GuideSpotChip extends StatelessWidget {
  const _GuideSpotChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? accent : accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? theme.colorScheme.onPrimary : accent,
              ),
            ),
            const SizedBox(width: 5),
            // 좁은 칸에 긴 부위 이름(영어 등)이 오면 칩 밖으로 넘치지 않게 줄임표로.
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: selected ? theme.colorScheme.onPrimary : accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// '내 병 사진' 넣기·바꾸기·지우기. 브랜드 제품 사진은 저작권이 있어, 내가 가진 병을 직접 찍어 붙입니다.
class _MyPhotoButton extends ConsumerWidget {
  const _MyPhotoButton({required this.perfume});

  final Perfume perfume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final has = ref.watch(perfumePhotosProvider.select((m) => m.containsKey(perfume.id)));
    return TextButton.icon(
      onPressed: () => _open(context, ref, has),
      icon: Icon(has ? Icons.photo_library_outlined : Icons.add_a_photo_outlined, size: 18),
      label: Text(
        has ? tr('내 병 사진 바꾸기', 'Change my bottle photo') : tr('내 병 사진 넣기', 'Add my bottle photo'),
      ),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, bool has) async {
    HapticFeedback.selectionClick();
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      // 가로로 눕힌 폰처럼 낮은 화면에서도 마지막 항목까지 보이고, 그래도 모자라면 스크롤됩니다.
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  tr(
                    '내가 가진 병을 찍어 두면 컬렉션·기록·다이어리에서 그 사진으로 보여요.',
                    'Take a photo of your own bottle and it shows in your collection, logs and diary.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(tr('사진 찍기', 'Take photo')),
                onTap: () => Navigator.pop(context, 'camera'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(tr('앨범에서 고르기', 'Choose from album')),
                onTap: () => Navigator.pop(context, 'gallery'),
              ),
              if (has)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded),
                  title: Text(tr('사진 지우고 병 일러스트로', 'Remove photo, use bottle illustration')),
                  onTap: () => Navigator.pop(context, 'remove'),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    final photos = ref.read(perfumePhotosProvider.notifier);
    if (choice == 'remove') {
      photos.set(perfume.id, null);
      showAppToast(
        context,
        tr('병 일러스트로 되돌렸어요', 'Back to the bottle illustration'),
        icon: Icons.local_drink_outlined,
      );
      return;
    }
    final source = choice == 'camera' ? ImageSource.camera : ImageSource.gallery;
    final result = await pickSprayPhotoBase64(source);
    if (!context.mounted) return;
    if (photoPickProblem(result.status) case final problem?) {
      showAppToast(context, problem, icon: Icons.error_outline_rounded);
      return;
    }
    final encoded = result.base64;
    if (encoded == null) return;
    photos.set(perfume.id, encoded);
    HapticFeedback.lightImpact();
    showAppToast(context, tr('내 병 사진을 넣었어요', 'Added my bottle photo'), icon: Icons.photo_outlined);
  }
}
