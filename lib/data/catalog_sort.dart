import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import 'models.dart';

/// 향수 목록·내 컬렉션 정렬 기준.
enum CatalogSort {
  defaultOrder('기본순', 'Default', Icons.grid_view_rounded),
  concentration('부향률', 'Concentration', Icons.opacity_rounded),
  brand('브랜드', 'Brand', Icons.storefront_outlined),
  family('향조', 'Scent family', Icons.spa_outlined),
  name('이름순', 'Name', Icons.sort_by_alpha_rounded);

  const CatalogSort(this.labelKo, this.labelEn, this.icon);

  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final IconData icon;

  /// 순서 고르는 창에서 이름 옆에 붙는 짧은 설명.
  String get hint => switch (this) {
    CatalogSort.defaultOrder => tr('여러 브랜드를 섞어서', 'Brands mixed', 'いろいろなブランドを混ぜて'),
    CatalogSort.concentration => tr('진한 향부터', 'Strongest first', '濃い香りから'),
    CatalogSort.brand => tr('브랜드별로 묶어서', 'Grouped by brand', 'ブランドごとに'),
    CatalogSort.family => tr('플로럴·우디·머스크처럼 향으로', 'Floral, woody, musk…', 'フローラル・ウッディなど香りごとに'),
    CatalogSort.name => tr('가나다순', 'A–Z', 'アルファベット順'),
  };

  /// 이 순서로 묶었을 때 '묶음 모두 보기' 칩. 바로 위 브랜드 구분 칩의 '전체'와 헷갈리지 않게 따로 부릅니다.
  String get allGroupsLabel => switch (this) {
    CatalogSort.brand => tr('모든 브랜드', 'All brands', 'すべてのブランド'),
    CatalogSort.family => tr('모든 향조', 'All families', 'すべての香調'),
    CatalogSort.concentration => tr('모든 부향률', 'All strengths', 'すべての濃度'),
    CatalogSort.defaultOrder || CatalogSort.name => tr('전체', 'All'),
  };

  bool get isGrouped =>
      this == CatalogSort.concentration || this == CatalogSort.brand || this == CatalogSort.family;

  String directionLabel(bool ascending) => switch (this) {
    CatalogSort.concentration =>
      ascending ? tr('진한 순', 'Strongest first') : tr('가벼운 순', 'Lightest first'),
    CatalogSort.brand ||
    CatalogSort.family ||
    CatalogSort.name => ascending ? tr('가나다순', 'A–Z') : tr('역순', 'Z–A'),
    CatalogSort.defaultOrder => tr('기본', 'Default'),
  };
}

/// 정렬·카테고리별 묶음 한 섹션.
class PerfumeGroup {
  const PerfumeGroup({required this.key, required this.title, this.subtitle, required this.items});

  final String key;
  final String title;
  final String? subtitle;
  final List<Perfume> items;
}

/// 2차 빠른 필터 칩 정보(예: Extrait 1, EDP 4).
class CategoryFilterOption {
  const CategoryFilterOption({required this.key, required this.label, required this.count});

  final String key;
  final String label;
  final int count;
}

/// 브랜드 묶음 이름(지금 언어). 브랜드가 없는 직접 등록 향수는 한데 모읍니다.
String get _customBrand => tr('직접 등록', 'Added by me');
String _brandKey(Perfume p) => p.brandLocal.trim().isEmpty ? _customBrand : p.brandLocal.trim();

/// 현재 목록에서 선택한 정렬 기준에 맞는 빠른 필터 칩 목록을 뽑습니다.
List<CategoryFilterOption> categoryFiltersFor(
  List<Perfume> items,
  CatalogSort sort, {
  bool ascending = true,
}) {
  switch (sort) {
    case CatalogSort.concentration:
      final counts = <Concentration, int>{};
      for (final p in items) {
        counts[p.concentration] = (counts[p.concentration] ?? 0) + 1;
      }
      final order = ascending ? Concentration.values : Concentration.values.reversed.toList();
      return [
        for (final c in order)
          if ((counts[c] ?? 0) > 0)
            CategoryFilterOption(key: c.name, label: c.short, count: counts[c]!),
      ];
    case CatalogSort.brand:
      final counts = <String, int>{};
      for (final p in items) {
        final k = _brandKey(p);
        counts[k] = (counts[k] ?? 0) + 1;
      }
      final keys = _sortedGroupKeys(counts.keys, _customBrand, ascending, translate: false);
      return [for (final k in keys) CategoryFilterOption(key: k, label: k, count: counts[k]!)];
    case CatalogSort.family:
      final counts = <String, int>{};
      for (final p in items) {
        final k = p.primaryFamily;
        counts[k] = (counts[k] ?? 0) + 1;
      }
      final keys = _sortedGroupKeys(counts.keys, '기타', ascending, translate: true);
      return [
        for (final k in keys) CategoryFilterOption(key: k, label: trFamily(k), count: counts[k]!),
      ];
    case CatalogSort.defaultOrder || CatalogSort.name:
      return const [];
  }
}

/// 한 브랜드가 첫 화면을 채우지 않게, 브랜드마다 하나씩 돌아가며 늘어놓습니다.
/// 브랜드 순서와 브랜드 안의 순서는 [items] 그대로이고, 직접 등록한 향수는 맨 뒤에 둡니다.
List<Perfume> mixBrands(List<Perfume> items) {
  final byBrand = <String, List<Perfume>>{};
  final custom = <Perfume>[];
  for (final p in items) {
    p.isCustom ? custom.add(p) : (byBrand[p.brand] ??= []).add(p);
  }
  final mixed = <Perfume>[];
  for (var round = 0; mixed.length + custom.length < items.length; round++) {
    for (final brand in byBrand.values) {
      if (round < brand.length) mixed.add(brand[round]);
    }
  }
  return mixed..addAll(custom);
}

/// 향수 목록을 정렬·카테고리 필터·그룹핑합니다.
List<PerfumeGroup> organizeCatalog(
  List<Perfume> items, {
  required CatalogSort sort,
  bool ascending = true,
  String? categoryFilter,
}) {
  if (items.isEmpty) return const [];

  int byName(Perfume a, Perfume b) {
    final cmp = a.nameLocal.compareTo(b.nameLocal);
    return cmp != 0 ? cmp : a.brandLocal.compareTo(b.brandLocal);
  }

  switch (sort) {
    case CatalogSort.defaultOrder:
      return [PerfumeGroup(key: 'all', title: '', items: mixBrands(items))];

    case CatalogSort.name:
      final sorted = List.of(items)..sort((a, b) => ascending ? byName(a, b) : byName(b, a));
      return [PerfumeGroup(key: 'name', title: '', items: sorted)];

    case CatalogSort.concentration:
      final order = ascending ? Concentration.values : Concentration.values.reversed.toList();
      final groups = <PerfumeGroup>[];
      for (final c in order) {
        if (categoryFilter != null && categoryFilter != c.name) continue;
        final matched = [
          for (final p in items)
            if (p.concentration == c) p,
        ]..sort(byName);
        if (matched.isNotEmpty) {
          groups.add(PerfumeGroup(key: c.name, title: c.short, subtitle: c.label, items: matched));
        }
      }
      return groups;

    case CatalogSort.brand:
      final map = <String, List<Perfume>>{};
      for (final p in items) {
        final k = _brandKey(p);
        if (categoryFilter != null && categoryFilter != k) continue;
        (map[k] ??= []).add(p);
      }
      final keys = _sortedGroupKeys(map.keys, _customBrand, ascending, translate: false);
      return [for (final k in keys) PerfumeGroup(key: k, title: k, items: map[k]!..sort(byName))];

    case CatalogSort.family:
      final map = <String, List<Perfume>>{};
      for (final p in items) {
        final k = p.primaryFamily;
        if (categoryFilter != null && categoryFilter != k) continue;
        (map[k] ??= []).add(p);
      }
      final keys = _sortedGroupKeys(map.keys, '기타', ascending, translate: true);
      return [
        for (final k in keys)
          PerfumeGroup(key: k, title: trFamily(k), items: map[k]!..sort(byName)),
      ];
  }
}

List<String> _sortedGroupKeys(
  Iterable<String> keys,
  String lastLabel,
  bool ascending, {
  required bool translate,
}) {
  final list = keys.toList();
  final sortBy = translate ? {for (final k in list) k: trFamily(k)} : null;
  list.sort((a, b) {
    if (a == lastLabel && b != lastLabel) return 1;
    if (b == lastLabel && a != lastLabel) return -1;
    final x = sortBy != null ? sortBy[a]! : a;
    final y = sortBy != null ? sortBy[b]! : b;
    return ascending ? x.compareTo(y) : y.compareTo(x);
  });
  return list;
}
