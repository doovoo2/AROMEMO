import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// 향수 목록·내 컬렉션 정렬 기준.
enum CatalogSort {
  defaultOrder('기본순', Icons.grid_view_rounded),
  concentration('부향률', Icons.opacity_rounded),
  brand('브랜드', Icons.storefront_outlined),
  family('향조', Icons.spa_outlined),
  name('이름순', Icons.sort_by_alpha_rounded);

  const CatalogSort(this.label, this.icon);

  final String label;
  final IconData icon;

  bool get isGrouped =>
      this == CatalogSort.concentration || this == CatalogSort.brand || this == CatalogSort.family;

  String directionLabel(bool ascending) => switch (this) {
    CatalogSort.concentration => ascending ? '진한 순' : '가벼운 순',
    CatalogSort.brand || CatalogSort.family || CatalogSort.name => ascending ? '가나다순' : '역순',
    CatalogSort.defaultOrder => '기본',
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

String _brandKey(Perfume p) => p.brandKo.trim().isEmpty ? '직접 등록' : p.brandKo.trim();

/// 현재 목록에서 선택한 정렬 기준에 맞는 빠른 필터 칩 목록을 뽑습니다.
List<CategoryFilterOption> categoryFiltersFor(
  List<Perfume> items,
  CatalogSort sort, {
  bool ascending = true,
}) {
  switch (sort) {
    case CatalogSort.concentration:
      final order = ascending ? Concentration.values : Concentration.values.reversed.toList();
      return [
        for (final c in order)
          if (items.any((p) => p.concentration == c))
            CategoryFilterOption(
              key: c.name,
              label: c.short,
              count: items.where((p) => p.concentration == c).length,
            ),
      ];
    case CatalogSort.brand:
      final counts = <String, int>{};
      for (final p in items) {
        final k = _brandKey(p);
        counts[k] = (counts[k] ?? 0) + 1;
      }
      final keys = counts.keys.toList()..sort((a, b) => _compareGroupKey(a, b, '직접 등록', ascending));
      return [for (final k in keys) CategoryFilterOption(key: k, label: k, count: counts[k]!)];
    case CatalogSort.family:
      final counts = <String, int>{};
      for (final p in items) {
        final k = p.primaryFamily;
        counts[k] = (counts[k] ?? 0) + 1;
      }
      final keys = counts.keys.toList()..sort((a, b) => _compareGroupKey(a, b, '기타', ascending));
      return [for (final k in keys) CategoryFilterOption(key: k, label: k, count: counts[k]!)];
    case CatalogSort.defaultOrder || CatalogSort.name:
      return const [];
  }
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
    final cmp = a.nameKo.compareTo(b.nameKo);
    return cmp != 0 ? cmp : a.brandKo.compareTo(b.brandKo);
  }

  switch (sort) {
    case CatalogSort.defaultOrder:
      return [PerfumeGroup(key: 'all', title: '', items: List.of(items))];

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
      final keys = map.keys.toList()..sort((a, b) => _compareGroupKey(a, b, '직접 등록', ascending));
      return [for (final k in keys) PerfumeGroup(key: k, title: k, items: map[k]!..sort(byName))];

    case CatalogSort.family:
      final map = <String, List<Perfume>>{};
      for (final p in items) {
        final k = p.primaryFamily;
        if (categoryFilter != null && categoryFilter != k) continue;
        (map[k] ??= []).add(p);
      }
      final keys = map.keys.toList()..sort((a, b) => _compareGroupKey(a, b, '기타', ascending));
      return [for (final k in keys) PerfumeGroup(key: k, title: k, items: map[k]!..sort(byName))];
  }
}

int _compareGroupKey(String a, String b, String lastLabel, bool ascending) {
  if (a == lastLabel && b != lastLabel) return 1;
  if (b == lastLabel && a != lastLabel) return -1;
  return ascending ? a.compareTo(b) : b.compareTo(a);
}
