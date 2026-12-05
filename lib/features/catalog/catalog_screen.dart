import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../data/catalog_sort.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../widgets/ad_placeholder.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/large_title_header.dart';
import '../../widgets/stagger_in.dart';
import '../../widgets/surface_card.dart';
import 'add_perfume_screen.dart';
import 'custom_perfume_screen.dart';
import 'perfume_detail_screen.dart';

/// 향수: 검색 + 전체/내 컬렉션 + 부향률·브랜드·향조·이름 정렬 및 카테고리 필터.
class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  String _query = '';
  int _filter = 0; // 0: 전체, 1: 내 컬렉션
  BrandTier? _tierFilter; // null: 전체, niche / designer / middleEastAsia
  CatalogSort _sort = CatalogSort.defaultOrder;
  bool _ascending = true;
  String? _categoryFilter;

  void _setSort(CatalogSort next) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_sort == next && next != CatalogSort.defaultOrder) {
        _ascending = !_ascending;
      } else {
        _sort = next;
        _ascending = true;
        _categoryFilter = null;
      }
    });
  }

  void _setFilterTab(int index) {
    if (_filter == index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _filter = index;
      _categoryFilter = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final collection = ref.watch(collectionProvider);
    final quality = ref.watch(glassQualityProvider);
    final catalog = ref.watch(catalogProvider);
    final customCount = catalog.where((p) => p.isCustom).length;
    final brandCount = catalog.where((p) => !p.isCustom).map((p) => p.brand).toSet().length;

    final scopedItems = [
      for (final p in catalog)
        if ((_filter == 0 || collection.contains(p.id)) && p.matches(_query)) p,
    ];
    final baseItems = _tierFilter == null
        ? scopedItems
        : [
            for (final p in scopedItems)
              if (p.brandTier == _tierFilter) p,
          ];
    final nicheCount = scopedItems.where((p) => p.brandTier == BrandTier.niche).length;
    final designerCount = scopedItems.where((p) => p.brandTier == BrandTier.designer).length;
    final meAsiaCount = scopedItems.where((p) => p.brandTier == BrandTier.middleEastAsia).length;
    final subFilters = categoryFiltersFor(baseItems, _sort, ascending: _ascending);
    final activeCategory =
        _categoryFilter != null && subFilters.any((f) => f.key == _categoryFilter)
        ? _categoryFilter
        : null;
    final groups = organizeCatalog(
      baseItems,
      sort: _sort,
      ascending: _ascending,
      categoryFilter: activeCategory,
    );
    final shownCount = groups.fold<int>(0, (s, g) => s + g.items.length);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: LargeTitleHeaderDelegate(
            title: tr('향수', 'Perfumes'),
            subtitle: _filter == 1
                ? tr('내 컬렉션 ${scopedItems.length}종', '${scopedItems.length} in my collection')
                : (customCount == 0
                      ? tr(
                          '국내 인기 $brandCount개 브랜드 · ${catalog.length}종',
                          '$brandCount popular brands · ${catalog.length} perfumes',
                        )
                      : tr(
                          '카탈로그 ${catalog.length - customCount}종 · 직접 등록 $customCount종',
                          '${catalog.length - customCount} in catalog · $customCount added by me',
                        )),
            topPadding: MediaQuery.paddingOf(context).top,
            trailing: GlassButton(
              icon: const Icon(Icons.add_rounded),
              onTap: () => Navigator.of(context).push(AddPerfumeScreen.route()),
              width: 44,
              height: 44,
              iconSize: 24,
              label: tr('향수 추가', 'Add perfume'),
              useOwnLayer: true,
              quality: quality,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.screen, 0, AppSpace.screen, AppSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SearchField(onChanged: (v) => setState(() => _query = v)),
                const SizedBox(height: AppSpace.md),
                Row(
                  children: [
                    SizedBox(
                      width: 216,
                      child: GlassSegmentedControl(
                        segments: [
                          GlassSegment(label: tr('전체', 'All')),
                          GlassSegment(label: tr('내 컬렉션', 'My collection')),
                        ],
                        selectedIndex: _filter,
                        onSegmentSelected: _setFilterTab,
                        quality: quality,
                      ),
                    ),
                    const Spacer(),
                    if (_sort != CatalogSort.defaultOrder)
                      _DirectionToggle(
                        label: _sort.directionLabel(_ascending),
                        ascending: _ascending,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _ascending = !_ascending);
                        },
                      )
                    else
                      Text(
                        tr('$shownCount종', '$shownCount perfumes'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                // 브랜드 구분 필터(전체 · 니치 20 · 디자이너 10 · 중동·아시아 5)
                SizedBox(
                  height: 32,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _SubFilterPill(
                        label: tr('전체', 'All'),
                        count: scopedItems.length,
                        selected: _tierFilter == null,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _tierFilter = null;
                            _categoryFilter = null;
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _SubFilterPill(
                        label: tr('니치', 'Niche'),
                        count: nicheCount,
                        selected: _tierFilter == BrandTier.niche,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _tierFilter = _tierFilter == BrandTier.niche ? null : BrandTier.niche;
                            _categoryFilter = null;
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _SubFilterPill(
                        label: tr('디자이너', 'Designer'),
                        count: designerCount,
                        selected: _tierFilter == BrandTier.designer,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _tierFilter = _tierFilter == BrandTier.designer
                                ? null
                                : BrandTier.designer;
                            _categoryFilter = null;
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _SubFilterPill(
                        label: tr('중동·아시아', 'Middle East · Asia'),
                        count: meAsiaCount,
                        selected: _tierFilter == BrandTier.middleEastAsia,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _tierFilter = _tierFilter == BrandTier.middleEastAsia
                                ? null
                                : BrandTier.middleEastAsia;
                            _categoryFilter = null;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // 정렬 카테고리 선택 바(기본순 · 부향률 · 브랜드 · 향조 · 이름순)
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: CatalogSort.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, i) {
                      final option = CatalogSort.values[i];
                      return _SortChip(
                        sort: option,
                        selected: _sort == option,
                        onTap: () => _setSort(option),
                      );
                    },
                  ),
                ),
                // 부향률/브랜드/향조 선택 시 2차 세부 카테고리 빠른 필터 칩
                if (subFilters.length > 1) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 32,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      children: [
                        _SubFilterPill(
                          label: tr('전체', 'All'),
                          count: baseItems.length,
                          selected: activeCategory == null,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _categoryFilter = null);
                          },
                        ),
                        for (final f in subFilters) ...[
                          const SizedBox(width: 6),
                          _SubFilterPill(
                            label: f.label,
                            count: f.count,
                            selected: activeCategory == f.key,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(
                                () => _categoryFilter = activeCategory == f.key ? null : f.key,
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (groups.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.screen,
                vertical: AppSpace.xxl,
              ),
              child: Column(
                children: [
                  Text(
                    _filter == 1 && _query.trim().isEmpty
                        ? tr('컬렉션이 비어 있어요', 'Your collection is empty')
                        : tr('찾는 향수가 없어요', 'No perfumes found'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  FilledButton.tonalIcon(
                    onPressed: () => Navigator.of(context).push(
                      _query.trim().isEmpty
                          ? AddPerfumeScreen.route()
                          : CustomPerfumeScreen.route(initialName: _query.trim()),
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                      _query.trim().isEmpty
                          ? tr('향수 추가하기', 'Add a perfume')
                          : tr('‘${_query.trim()}’ 직접 등록하기', "Add '${_query.trim()}' myself"),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          for (var gIdx = 0; gIdx < groups.length; gIdx++) ...[
            if (_sort.isGrouped && groups[gIdx].title.isNotEmpty)
              SliverToBoxAdapter(
                child: _GroupHeader(
                  title: groups[gIdx].title,
                  subtitle: groups[gIdx].subtitle,
                  count: groups[gIdx].items.length,
                  topPadding: gIdx == 0 ? 8 : 20,
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.xs, AppSpace.screen, 0),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisSpacing: AppSpace.md,
                  crossAxisSpacing: AppSpace.md,
                  childAspectRatio: 0.66,
                ),
                itemCount: groups[gIdx].items.length,
                itemBuilder: (context, i) {
                  final perfume = groups[gIdx].items[i];
                  final card = _PerfumeCard(
                    perfume: perfume,
                    owned: collection.contains(perfume.id),
                  );
                  // 첫 화면 8개만 부드러운 순차 등장, 스크롤 구간(350종)은 즉시 렌더링해 60fps 유지
                  return i < 8 ? StaggerIn(index: i, child: card) : card;
                },
              ),
            ),
          ],
        const SliverToBoxAdapter(child: SizedBox(height: AppSpace.xxl)),
        const SliverToBoxAdapter(child: AdPlaceholder()),
        const SliverToBoxAdapter(child: SizedBox(height: 150)),
      ],
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({required this.sort, required this.selected, required this.onTap});

  final CatalogSort sort;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final dark = theme.brightness == Brightness.dark;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? accent
              : (dark
                    ? Colors.white.withValues(alpha: 0.07)
                    : Colors.white.withValues(alpha: 0.72)),
          borderRadius: BorderRadius.circular(AppRadii.chip),
          border: Border.all(
            color: selected
                ? accent
                : theme.colorScheme.onSurface.withValues(alpha: dark ? 0.12 : 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              sort.icon,
              size: 15,
              color: selected
                  ? theme.colorScheme.onPrimary
                  : theme.colorScheme.onSurface.withValues(alpha: 0.65),
            ),
            const SizedBox(width: 5),
            Text(
              sort.label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: selected
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.82),
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DirectionToggle extends StatelessWidget {
  const _DirectionToggle({required this.label, required this.ascending, required this.onTap});

  final String label;
  final bool ascending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 3),
            Icon(
              ascending ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              size: 14,
              color: accent,
            ),
          ],
        ),
      ),
    );
  }
}

class _SubFilterPill extends StatelessWidget {
  const _SubFilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.18)
              : theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(AppRadii.chip),
          border: Border.all(color: selected ? accent.withValues(alpha: 0.65) : Colors.transparent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: selected ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.72),
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '$count',
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10,
                color: selected
                    ? accent.withValues(alpha: 0.85)
                    : theme.colorScheme.onSurface.withValues(alpha: 0.45),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.title,
    this.subtitle,
    required this.count,
    required this.topPadding,
  });

  final String title;
  final String? subtitle;
  final int count;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.screen, topPadding, AppSpace.screen, 8),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 8),
          Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
          ],
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadii.chip),
            ),
            child: Text(
              tr('$count종', '$count'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TextField(
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: tr('브랜드, 향수, 노트로 찾기', 'Search brands, perfumes, notes'),
        prefixIcon: const Icon(Icons.search_rounded),
        filled: true,
        fillColor: dark
            ? Colors.white.withValues(alpha: 0.07)
            : Colors.white.withValues(alpha: 0.72),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.chip),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _PerfumeCard extends StatelessWidget {
  const _PerfumeCard({required this.perfume, required this.owned});

  final Perfume perfume;
  final bool owned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    final tag = 'bottle-${perfume.id}-catalog';
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      onTap: () => Navigator.of(context).push(perfumeDetailRoute(perfume, heroTag: tag)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              children: [
                Center(
                  child: Hero(
                    tag: tag,
                    child: PerfumeImage(perfume: perfume, size: 112),
                  ),
                ),
                if (owned) Positioned(top: 0, right: 0, child: _Badge(tr('보유', 'Owned'))),
                if (perfume.isCustom)
                  Positioned(top: 0, left: 0, child: _Badge(tr('직접', 'Mine'), subtle: true)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            perfume.brandLocal.isEmpty ? tr('직접 등록', 'Added by me') : perfume.brandLocal,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            perfume.nameLocal,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.2),
          ),
          const SizedBox(height: 4),
          Text(
            '${perfume.concentration.short} · ${perfume.familyLocal}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {this.subtle = false});

  final String text;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: subtle ? c.withValues(alpha: 0.14) : c,
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          color: subtle ? c : theme.colorScheme.onPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
