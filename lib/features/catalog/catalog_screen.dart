import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../data/catalog_sort.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../widgets/ad_banner.dart';
import '../../widgets/app_text.dart';
import '../../widgets/brand_disclaimer.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/large_title_header.dart';
import '../../widgets/stagger_in.dart';
import '../../widgets/surface_card.dart';
import 'add_perfume_screen.dart';
import 'custom_perfume_screen.dart';
import 'perfume_detail_screen.dart';

const _cardMaxWidth = 220.0;

/// 카드 화면의 열 수. [SliverGridDelegateWithMaxCrossAxisExtent]와 같은 계산입니다.
int catalogColumns(double screenWidth) {
  final width = screenWidth - AppSpace.screen * 2;
  return width <= 0 ? 1 : (width / (_cardMaxWidth + AppSpace.md)).ceil();
}

/// 향수 [rows]줄 뒤의 광고 자리(그룹 번호와 그 그룹에서 광고 앞에 보일 향수 수).
/// 줄 중간에 빈칸이 생기지 않게 꽉 찬 줄 뒤나 그룹이 끝난 뒤에만 둡니다.
/// 광고 뒤에 이어질 향수가 없을 만큼 목록이 짧으면 null이며, 이때는 화면 맨 끝에 둡니다.
({int group, int items})? catalogAdSlot(
  List<int> groupSizes, {
  required int columns,
  required int rows,
}) {
  var left = rows;
  for (var g = 0; g < groupSizes.length; g++) {
    final groupRows = (groupSizes[g] / columns).ceil();
    if (groupRows > left) return (group: g, items: left * columns);
    left -= groupRows;
    if (left == 0) {
      return g + 1 < groupSizes.length ? (group: g, items: groupSizes[g]) : null;
    }
  }
  return null;
}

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

  static const viewModeKey = 'catalog_list_view_v1';
  late bool _listView = ref.read(sharedPreferencesProvider).getBool(viewModeKey) ?? false;

  final _scroll = ScrollController();
  final _showToTop = ValueNotifier(false);

  // 1,253종 필터·정렬·그룹핑 결과를 입력 키 기준으로 메모이제이션해 카드↔목록 전환·스크롤 리빌드 비용 제거
  Object? _cachedKey;
  late _CatalogComputed _cached;

  // 검색·정렬로 광고 자리가 옮겨져도 이미 받은 광고를 그대로 씁니다(글자마다 새로 요청하지 않음).
  final _adKey = GlobalKey();

  _CatalogComputed _computeCatalog(List<Perfume> catalog, Set<String> collection) {
    final key = (
      catalog,
      collection,
      _query,
      _filter,
      _tierFilter,
      _sort,
      _ascending,
      _categoryFilter,
      L.current,
    );
    if (_cachedKey == key) return _cached;
    var customCount = 0;
    final catalogBrands = <String>{};
    final scopedItems = <Perfume>[];
    var nicheCount = 0;
    var designerCount = 0;
    var meAsiaCount = 0;
    final matchesQuery = Perfume.matcher(_query);
    for (final p in catalog) {
      if (p.isCustom) {
        customCount++;
      } else {
        catalogBrands.add(p.brand);
      }
      if ((_filter == 0 || collection.contains(p.id)) && matchesQuery(p)) {
        scopedItems.add(p);
        switch (p.brandTier) {
          case BrandTier.niche:
            nicheCount++;
          case BrandTier.designer:
            designerCount++;
          case BrandTier.middleEastAsia:
            meAsiaCount++;
        }
      }
    }
    final baseItems = _tierFilter == null
        ? scopedItems
        : [
            for (final p in scopedItems)
              if (p.brandTier == _tierFilter) p,
          ];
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
    // 아무것도 안 보일 때만, 왜 안 보이는지 말하려고 한 번 더 셉니다.
    final empty = groups.isEmpty;
    final searching = _query.trim().isNotEmpty;
    _cachedKey = key;
    return _cached = _CatalogComputed(
      customCount: customCount,
      brandCount: catalogBrands.length,
      scopedItems: scopedItems,
      nicheCount: nicheCount,
      designerCount: designerCount,
      meAsiaCount: meAsiaCount,
      baseItems: baseItems,
      subFilters: subFilters,
      activeCategory: activeCategory,
      groups: groups,
      shownCount: shownCount,
      hasOwned: empty && catalog.any((p) => collection.contains(p.id)),
      matchesInAll: empty && searching ? catalog.where(matchesQuery).length : 0,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    _showToTop.dispose();
    super.dispose();
  }

  bool _onMetrics(ScrollMetrics metrics) {
    if (metrics.axis == Axis.vertical) {
      _showToTop.value = metrics.pixels > metrics.viewportDimension;
    }
    return false;
  }

  /// 맨 위로. 멀리 있으면 가까운 곳까지 건너뛴 뒤 올라가, 지나가는 수백 개 카드를 그리지 않습니다.
  void _scrollToTop() {
    HapticFeedback.selectionClick();
    final position = _scroll.position;
    if (position.pixels > position.viewportDimension) _scroll.jumpTo(position.viewportDimension);
    _scroll.animateTo(0, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  void _toggleView() {
    HapticFeedback.selectionClick();
    setState(() => _listView = !_listView);
    ref.read(sharedPreferencesProvider).setBool(viewModeKey, _listView);
  }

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

  /// 보이는 향수가 없을 때의 안내. 컬렉션·분류에 가려졌을 뿐이면 그렇게 말하고 푸는 단추를 먼저 둡니다.
  Widget _emptyResult(BuildContext context, _CatalogComputed computed) {
    final theme = Theme.of(context);
    final query = _query.trim();
    final hidden = computed.matchesInAll;
    final onlyTier = query.isEmpty && _filter == 1 && computed.hasOwned;
    final registerLabel = Text(
      tr('‘$query’ 직접 등록하기', "Add '$query' myself", '「$query」を自分で登録'),
      textAlign: TextAlign.center,
    );
    void register() => Navigator.of(context).push(CustomPerfumeScreen.route(initialName: query));

    return Column(
      children: [
        Text(
          hidden > 0
              ? tr(
                  '여기에는 없지만 전체에서 $hidden종을 찾았어요',
                  'Nothing here, but ${enCount(hidden, 'match', 'matches')} in all perfumes',
                  'ここにはありませんが、全体で$hidden種見つかりました',
                )
              : onlyTier
              ? tr(
                  '이 분류에는 담은 향수가 없어요',
                  'Nothing from your collection in this category',
                  'この分類にはコレクションの香水がありません',
                )
              : _filter == 1 && query.isEmpty
              ? tr('컬렉션이 비어 있어요', 'Your collection is empty')
              : tr('찾는 향수가 없어요', 'No perfumes found'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        if (hidden > 0) ...[
          FilledButton.tonal(
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() {
                _filter = 0;
                _tierFilter = null;
                _categoryFilter = null;
              });
            },
            child: Text(tr('전체에서 보기', 'Search all perfumes', '全体で見る')),
          ),
          const SizedBox(height: AppSpace.xs),
          TextButton(onPressed: register, child: registerLabel),
        ] else if (onlyTier)
          FilledButton.tonal(
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() {
                _tierFilter = null;
                _categoryFilter = null;
              });
            },
            child: Text(
              tr('내 컬렉션 모두 보기', 'Show my whole collection', 'マイコレクションをすべて見る'),
              textAlign: TextAlign.center,
            ),
          )
        else
          FilledButton.tonalIcon(
            onPressed: query.isEmpty
                ? () => Navigator.of(context).push(AddPerfumeScreen.route())
                : register,
            icon: const Icon(Icons.add_rounded),
            label: query.isEmpty ? Text(tr('향수 추가하기', 'Add a perfume')) : registerLabel,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final segmentFont = theme.textTheme.labelLarge?.fontFamily;
    final collection = ref.watch(collectionProvider);
    final quality = ref.watch(glassQualityProvider);
    final catalog = ref.watch(catalogProvider);
    final computed = _computeCatalog(catalog, collection);
    final customCount = computed.customCount;
    final brandCount = computed.brandCount;
    final scopedItems = computed.scopedItems;
    final nicheCount = computed.nicheCount;
    final designerCount = computed.designerCount;
    final meAsiaCount = computed.meAsiaCount;
    final baseItems = computed.baseItems;
    final subFilters = computed.subFilters;
    final activeCategory = computed.activeCategory;
    final groups = computed.groups;
    final shownCount = computed.shownCount;
    final adSlot = catalogAdSlot(
      [for (final g in groups) g.items.length],
      columns: _listView ? 1 : catalogColumns(MediaQuery.sizeOf(context).width),
      rows: _listView ? 6 : 3,
    );
    final ad = SliverAdBanner(key: _adKey);

    final list = CustomScrollView(
      controller: _scroll,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: LargeTitleHeaderDelegate(
            title: tr('향수', 'Perfumes'),
            showBrandHeader: true,
            subtitle: _filter == 1
                ? tr(
                    '내 컬렉션 ${scopedItems.length}종',
                    '${scopedItems.length} in my collection',
                    'マイコレクション ${scopedItems.length}種',
                  )
                : (customCount == 0
                      ? tr(
                          '국내 인기 $brandCount개 브랜드 · ${catalog.length}종',
                          '$brandCount popular brands · ${catalog.length} perfumes',
                          '人気$brandCountブランド · ${catalog.length}種',
                        )
                      : tr(
                          '카탈로그 ${catalog.length - customCount}종 · 직접 등록 $customCount종',
                          '${catalog.length - customCount} in catalog · $customCount added by me',
                          'カタログ ${catalog.length - customCount}種 · 自分で登録 $customCount種',
                        )),
            topPadding: MediaQuery.paddingOf(context).top,
            trailingWidth: 96,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GlassButton(
                  icon: Icon(_listView ? Icons.grid_view_rounded : Icons.view_list_rounded),
                  onTap: _toggleView,
                  width: 44,
                  height: 44,
                  iconSize: 22,
                  label: _listView ? tr('카드로 보기', 'Card view') : tr('목록으로 보기', 'List view'),
                  useOwnLayer: true,
                  quality: quality,
                ),
                const SizedBox(width: 8),
                GlassButton(
                  icon: const Icon(Icons.add_rounded),
                  onTap: () => Navigator.of(context).push(AddPerfumeScreen.route()),
                  width: 44,
                  height: 44,
                  iconSize: 24,
                  label: tr('향수 추가', 'Add perfume'),
                  useOwnLayer: true,
                  quality: quality,
                ),
              ],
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
                        // 글자를 크게 쓰면 아래쪽이 잘리지 않게 높이도 키웁니다(1.4배까지는 기본 높이 그대로).
                        height: math.max(32, MediaQuery.textScalerOf(context).scale(13) * 1.5 + 4),
                        // 이 위젯은 글꼴을 물려받지 않으므로 앱 글꼴을 직접 넘깁니다.
                        selectedTextStyle: TextStyle(fontFamily: segmentFont),
                        unselectedTextStyle: TextStyle(fontFamily: segmentFont),
                        quality: quality,
                      ),
                    ),
                    const SizedBox(width: 8),
                    // 좁은 폰·영어 화면('Strongest first')에서도 넘치지 않게, 모자라면 살짝 줄입니다.
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _sort != CatalogSort.defaultOrder
                              ? _DirectionToggle(
                                  label: _sort.directionLabel(_ascending),
                                  ascending: _ascending,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _ascending = !_ascending);
                                  },
                                )
                              : Text(
                                  tr(
                                    '$shownCount종',
                                    enCount(shownCount, 'perfume'),
                                    '$shownCount種',
                                  ),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // 브랜드 구분 필터(전체 · 니치 20 · 디자이너 10 · 중동·아시아 5).
                // 칩이 몇 개 안 되므로 가로 스크롤 대신 폭이 모자라면 다음 줄로 내립니다(영어 화면 등).
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (tier, label, count) in [
                      (null, tr('전체', 'All'), scopedItems.length),
                      (BrandTier.niche, tr('니치', 'Niche'), nicheCount),
                      (BrandTier.designer, tr('디자이너', 'Designer'), designerCount),
                      (BrandTier.middleEastAsia, tr('중동·아시아', 'Middle East · Asia'), meAsiaCount),
                    ])
                      SizedBox(
                        height: _SubFilterPill.heightOf(context),
                        child: _SubFilterPill(
                          label: label,
                          count: count,
                          selected: _tierFilter == tier,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _tierFilter = tier == null || _tierFilter == tier ? null : tier;
                              _categoryFilter = null;
                            });
                          },
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                // 정렬 카테고리 선택 바(기본순 · 부향률 · 브랜드 · 향조 · 이름순)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final option in CatalogSort.values)
                      SizedBox(
                        height: 36,
                        child: _SortChip(
                          sort: option,
                          selected: _sort == option,
                          onTap: () => _setSort(option),
                        ),
                      ),
                  ],
                ),
                // 부향률/브랜드/향조 선택 시 2차 세부 카테고리 빠른 필터 칩.
                // 가로로 길게 끌지 않도록 화면 폭 안에 두 줄씩 채우고, 넘치면 페이지 버튼으로 넘깁니다.
                if (subFilters.length > 1) ...[
                  const SizedBox(height: 8),
                  _PagedChipRows(
                    resetKey: (_filter, _tierFilter, _sort, _ascending, _query),
                    chips: [
                      _FilterChipSpec(
                        label: tr('전체', 'All'),
                        count: baseItems.length,
                        selected: activeCategory == null,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _categoryFilter = null);
                        },
                      ),
                      for (final f in subFilters)
                        _FilterChipSpec(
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
              child: _emptyResult(context, computed),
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
            if (adSlot?.group != gIdx)
              _perfumes(groups[gIdx].items, collection, firstGroup: gIdx == 0)
            else ...[
              _perfumes(groups[gIdx].items, collection, firstGroup: gIdx == 0, end: adSlot!.items),
              ad,
              if (adSlot.items < groups[gIdx].items.length)
                _perfumes(
                  groups[gIdx].items,
                  collection,
                  firstGroup: gIdx == 0,
                  start: adSlot.items,
                ),
            ],
          ],
        const SliverToBoxAdapter(child: SizedBox(height: AppSpace.xl)),
        const SliverToBoxAdapter(child: BrandDisclaimer()),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpace.lg)),
        if (adSlot == null) ad,
        const SliverToBoxAdapter(child: SizedBox(height: 150)),
      ],
    );
    return Stack(
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => _onMetrics(n.metrics),
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (n) => _onMetrics(n.metrics),
            child: list,
          ),
        ),
        Positioned(
          right: AppSpace.screen,
          bottom: MediaQuery.paddingOf(context).bottom + 96,
          child: ValueListenableBuilder(
            valueListenable: _showToTop,
            builder: (_, show, _) => _ToTopButton(show: show, onTap: _scrollToTop),
          ),
        ),
      ],
    );
  }

  /// 한 그룹의 향수 중 [start]번째부터 [end]번째 앞까지. 광고 자리에서 둘로 나눠 그립니다.
  Widget _perfumes(
    List<Perfume> items,
    Set<String> collection, {
    required bool firstGroup,
    int start = 0,
    int? end,
  }) {
    final gap = _listView ? AppSpace.sm : AppSpace.md;
    final count = (end ?? items.length) - start;
    return SliverPadding(
      // 광고가 없거나 아직 안 왔을 때도 나뉜 줄 사이가 다른 줄과 같은 간격으로 보입니다.
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        start == 0 ? AppSpace.xs : gap,
        AppSpace.screen,
        0,
      ),
      sliver: _listView
          ? SliverList.separated(
              itemCount: count,
              separatorBuilder: (_, _) => SizedBox(height: gap),
              itemBuilder: (context, i) {
                final perfume = items[start + i];
                return _PerfumeRow(perfume: perfume, owned: collection.contains(perfume.id));
              },
            )
          : SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: _cardMaxWidth,
                mainAxisSpacing: gap,
                crossAxisSpacing: AppSpace.md,
                childAspectRatio: 0.66,
              ),
              itemCount: count,
              itemBuilder: (context, i) {
                final index = start + i;
                final perfume = items[index];
                final card = _PerfumeCard(perfume: perfume, owned: collection.contains(perfume.id));
                // 첫 그룹의 첫 화면 8개만 부드러운 순차 등장, 나머지 750종 스크롤 구간은 즉시 렌더링해 60fps 유지
                return firstGroup && index < 8 ? StaggerIn(index: index, child: card) : card;
              },
            ),
    );
  }
}

/// 한 화면 넘게 내렸을 때 나타나는 '맨 위로' 버튼. 목록 위에 늘 떠 있어 흐림 효과는 쓰지 않습니다.
class _ToTopButton extends StatelessWidget {
  const _ToTopButton({required this.show, required this.onTap});

  final bool show;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IgnorePointer(
      ignoring: !show,
      child: ExcludeSemantics(
        excluding: !show,
        child: AnimatedOpacity(
          opacity: show ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: Material(
            key: const ValueKey('catalog_to_top'),
            color: colors.surface,
            elevation: 3,
            shape: CircleBorder(side: BorderSide(color: colors.primary.withValues(alpha: 0.28))),
            clipBehavior: Clip.antiAlias,
            child: IconButton(
              onPressed: onTap,
              tooltip: tr('맨 위로', 'Back to top', '一番上へ'),
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              icon: Icon(Icons.keyboard_arrow_up_rounded, size: 28, color: colors.primary),
            ),
          ),
        ),
      ),
    );
  }
}

class _CatalogComputed {
  const _CatalogComputed({
    required this.customCount,
    required this.brandCount,
    required this.scopedItems,
    required this.nicheCount,
    required this.designerCount,
    required this.meAsiaCount,
    required this.baseItems,
    required this.subFilters,
    required this.activeCategory,
    required this.groups,
    required this.shownCount,
    required this.hasOwned,
    required this.matchesInAll,
  });

  final int customCount;
  final int brandCount;
  final List<Perfume> scopedItems;
  final int nicheCount;
  final int designerCount;
  final int meAsiaCount;
  final List<Perfume> baseItems;
  final List<CategoryFilterOption> subFilters;
  final String? activeCategory;
  final List<PerfumeGroup> groups;
  final int shownCount;

  /// 아래 둘은 보이는 향수가 없을 때만 셉니다.
  /// [hasOwned]: 컬렉션에 담은 향수가 실제로 있는지, [matchesInAll]: 검색어로 전체에서 찾은 수.
  final bool hasOwned;
  final int matchesInAll;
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
    return PressableButton(
      selected: selected,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12),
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

  static const double _padX = 10;
  static const double _border = 1;
  static const double _labelGap = 4;

  /// 칩의 높이. 글자를 크게 쓰면 글자 위아래가 잘리지 않게 같이 커집니다.
  static double heightOf(BuildContext context) =>
      math.max(32, MediaQuery.textScalerOf(context).scale(11) * 1.5 + 6);

  /// 칩을 그리기 전에 폭을 잽니다. 선택되면 굵어지므로 굵은 글씨(w700) 기준으로 재서,
  /// 선택이 바뀌어도 줄바꿈 위치가 흔들리지 않게 합니다.
  static double measureWidth(BuildContext context, String label, int count) {
    final theme = Theme.of(context);
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    double textWidth(String text, TextStyle? style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w.ceilToDouble();
    }

    final labelStyle = theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700);
    final countStyle = theme.textTheme.labelSmall?.copyWith(
      fontSize: 10,
      fontWeight: FontWeight.w700,
    );
    return (_padX + _border) * 2 +
        textWidth(label, labelStyle) +
        _labelGap +
        textWidth('$count', countStyle) +
        1; // 반올림 여유
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return PressableButton(
      selected: selected,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: _padX),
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
            // 글자를 아주 크게 쓰는 좁은 화면에서는 칩이 화면보다 넓어질 수 있어 줄임표로 받습니다.
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: selected ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.72),
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: _labelGap),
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

/// 2차 필터 칩 한 개의 내용.
class _FilterChipSpec {
  const _FilterChipSpec({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
}

/// 칩이 많을 때(브랜드 48개 등) 가로로 길게 끄는 대신 화면 폭 안에 두 줄씩 채워 보여 주고,
/// 넘치면 아래 페이지 버튼(▲ 1 2 3 … ▼)으로 다음 두 줄을 띄웁니다.
class _PagedChipRows extends StatefulWidget {
  const _PagedChipRows({required this.chips, required this.resetKey});

  final List<_FilterChipSpec> chips;

  /// 범위·정렬·검색어가 바뀌면 첫 페이지로 돌아갑니다.
  final Object resetKey;

  @override
  State<_PagedChipRows> createState() => _PagedChipRowsState();
}

class _PagedChipRowsState extends State<_PagedChipRows> {
  static const _rowsPerPage = 2;
  static const _gap = 6.0;

  double get _rowHeight => _SubFilterPill.heightOf(context);

  int _page = 0;
  int _direction = 1; // 1: 다음 두 줄(위로 밀려 올라감), -1: 이전 두 줄

  @override
  void didUpdateWidget(covariant _PagedChipRows oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetKey != widget.resetKey) {
      _page = 0;
      _direction = -1;
    }
  }

  void _goTo(int from, int to) {
    if (from == to) return;
    HapticFeedback.selectionClick();
    setState(() {
      _direction = to > from ? 1 : -1;
      _page = to;
    });
  }

  /// 왼쪽부터 한 줄에 들어가는 만큼 칩을 채웁니다.
  static List<List<int>> _packRows(List<double> widths, double maxWidth) {
    final rows = <List<int>>[];
    var row = <int>[];
    var used = 0.0;
    for (var i = 0; i < widths.length; i++) {
      final next = row.isEmpty ? widths[i] : used + _gap + widths[i];
      if (row.isNotEmpty && next > maxWidth) {
        rows.add(row);
        row = [i];
        used = widths[i];
      } else {
        row.add(i);
        used = next;
      }
    }
    if (row.isNotEmpty) rows.add(row);
    return rows;
  }

  Widget _buildRow(List<int> indexes) {
    return SizedBox(
      height: _rowHeight,
      // 글꼴 반올림 차이로 1~2px 넘칠 때만 살짝 줄여서 한 줄을 지킵니다.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (n, i) in indexes.indexed) ...[
              if (n > 0) const SizedBox(width: _gap),
              SizedBox(
                height: _rowHeight,
                child: _SubFilterPill(
                  label: widget.chips[i].label,
                  count: widget.chips[i].count,
                  selected: widget.chips[i].selected,
                  onTap: widget.chips[i].onTap,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRows(List<List<int>> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (n, r) in rows.indexed) ...[
          if (n > 0) const SizedBox(height: _gap),
          _buildRow(r),
        ],
      ],
    );
  }

  String? _rowsCacheKey;
  List<List<int>> _cachedRows = const [];

  List<List<int>> _resolveRows(BuildContext context, double maxWidth) {
    final scaler = MediaQuery.textScalerOf(context);
    final labelStyle = Theme.of(context).textTheme.labelSmall;
    final sig = Object.hash(
      maxWidth.round(),
      scaler,
      labelStyle?.fontSize,
      labelStyle?.fontFamily,
      widget.chips.length,
    );
    final labelsKey = '$sig|${widget.chips.map((c) => '${c.label}:${c.count}').join(',')}';
    if (_rowsCacheKey == labelsKey) return _cachedRows;
    final widths = [
      for (final c in widget.chips) _SubFilterPill.measureWidth(context, c.label, c.count),
    ];
    final rows = _packRows(widths, maxWidth);
    _rowsCacheKey = labelsKey;
    _cachedRows = rows;
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rows = _resolveRows(context, constraints.maxWidth);
        if (rows.length <= _rowsPerPage) return _buildRows(rows);

        final pageCount = (rows.length / _rowsPerPage).ceil();
        final page = _page.clamp(0, pageCount - 1);
        final pageRows = rows.skip(page * _rowsPerPage).take(_rowsPerPage).toList();
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 마지막 페이지가 한 줄뿐이어도 두 줄 높이를 지켜 아래 목록이 들썩이지 않게 합니다.
            SizedBox(
              height: _rowHeight * _rowsPerPage + _gap * (_rowsPerPage - 1),
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (current, previous) =>
                      Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
                  transitionBuilder: (child, animation) {
                    final incoming = child.key == ValueKey(page);
                    final from = Offset(0, (incoming ? 0.5 : -0.5) * _direction);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween(begin: from, end: Offset.zero).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(key: ValueKey(page), child: _buildRows(pageRows)),
                ),
              ),
            ),
            const SizedBox(height: 6),
            _ChipPager(
              page: page,
              pageCount: pageCount,
              maxWidth: constraints.maxWidth,
              onSelect: (to) => _goTo(page, to),
            ),
          ],
        );
      },
    );
  }
}

/// 두 줄씩 넘기는 페이지 버튼(▲ 1 2 3 … ▼). 번호를 누르면 그 페이지의 두 줄이 바로 뜹니다.
class _ChipPager extends StatelessWidget {
  const _ChipPager({
    required this.page,
    required this.pageCount,
    required this.maxWidth,
    required this.onSelect,
  });

  final int page;
  final int pageCount;
  final double maxWidth;
  final ValueChanged<int> onSelect;

  static const double buttonSize = 32;
  static const double _spacing = 4;

  @override
  Widget build(BuildContext context) {
    // 화살표 두 개 옆에 들어가는 만큼만 번호를 보이고, 페이지가 더 많으면 지금 페이지 둘레로 창을 옮깁니다.
    final slots = ((maxWidth + _spacing) / (buttonSize + _spacing)).floor() - 2;
    final shown = slots.clamp(1, pageCount);
    final start = (page - shown ~/ 2).clamp(0, pageCount - shown);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _PagerButton(
          icon: Icons.keyboard_arrow_up_rounded,
          semanticLabel: tr('이전 두 줄', 'Previous rows'),
          onTap: page > 0 ? () => onSelect(page - 1) : null,
        ),
        const SizedBox(width: _spacing),
        for (var n = start; n < start + shown; n++) ...[
          _PagerButton(
            text: '${n + 1}',
            semanticLabel: tr('${n + 1}쪽', 'Page ${n + 1}', '${n + 1}ページ'),
            selected: n == page,
            onTap: () => onSelect(n),
          ),
          const SizedBox(width: _spacing),
        ],
        _PagerButton(
          icon: Icons.keyboard_arrow_down_rounded,
          semanticLabel: tr('다음 두 줄', 'Next rows'),
          onTap: page < pageCount - 1 ? () => onSelect(page + 1) : null,
        ),
      ],
    );
  }
}

class _PagerButton extends StatelessWidget {
  const _PagerButton({
    this.icon,
    this.text,
    required this.semanticLabel,
    this.selected = false,
    this.onTap,
  });

  final IconData? icon;
  final String? text;
  final String semanticLabel;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final enabled = onTap != null;
    final fg = selected
        ? accent
        : theme.colorScheme.onSurface.withValues(alpha: enabled ? 0.7 : 0.22);
    final face = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: _ChipPager.buttonSize,
      height: _ChipPager.buttonSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected
            ? accent.withValues(alpha: 0.18)
            : theme.colorScheme.onSurface.withValues(alpha: enabled ? 0.05 : 0.025),
        border: Border.all(color: selected ? accent.withValues(alpha: 0.65) : Colors.transparent),
      ),
      child: icon != null
          ? Icon(icon, size: 20, color: fg)
          : Padding(
              padding: const EdgeInsets.all(4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text!,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: fg,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: enabled
          ? MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Pressable(onTap: onTap, child: face),
            )
          : face,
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
    final titleStyle = theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800);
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
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            Text(title, style: titleStyle),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
            const Spacer(),
          ] else
            // 글자를 크게 쓰면 긴 브랜드 이름이 줄보다 길어질 수 있어 줄임표로 받습니다.
            Expanded(
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadii.chip),
            ),
            child: Text(
              tr('$count종', '$count', '$count種'),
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

/// 목록 보기 한 줄: 병 · 브랜드 · 이름 · 농도·계열 · 보유 표시.
class _PerfumeRow extends StatelessWidget {
  const _PerfumeRow({required this.perfume, required this.owned});

  final Perfume perfume;
  final bool owned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    final tag = 'bottle-${perfume.id}-catalog';
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      onTap: () => Navigator.of(context).push(perfumeDetailRoute(perfume, heroTag: tag)),
      child: Row(
        children: [
          Hero(
            tag: tag,
            child: PerfumeImage(perfume: perfume, size: 56),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '${perfume.concentration.short} · ${perfume.familyLocal}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
          if (owned) ...[const SizedBox(width: 8), _Badge(tr('보유', 'Owned'))],
          if (perfume.isCustom) ...[
            const SizedBox(width: 6),
            _Badge(tr('직접', 'Mine'), subtle: true),
          ],
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, color: muted),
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
