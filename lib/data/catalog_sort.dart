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
      final keys = counts.keys.toList()
        ..sort((a, b) => _compareGroupKey(a, b, _customBrand, ascending));
      return [
        for (final k in keys) CategoryFilterOption(key: k, label: trFamily(k), count: counts[k]!),
      ];
    case CatalogSort.family:
      final counts = <String, int>{};
      for (final p in items) {
        final k = p.primaryFamily;
        counts[k] = (counts[k] ?? 0) + 1;
      }
      final keys = counts.keys.toList()..sort((a, b) => _compareGroupKey(a, b, '기타', ascending));
      return [
        for (final k in keys) CategoryFilterOption(key: k, label: trFamily(k), count: counts[k]!),
      ];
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
    final cmp = a.nameLocal.compareTo(b.nameLocal);
    return cmp != 0 ? cmp : a.brandLocal.compareTo(b.brandLocal);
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
      final keys = map.keys.toList()
        ..sort((a, b) => _compareGroupKey(a, b, _customBrand, ascending));
      return [
        for (final k in keys)
          PerfumeGroup(key: k, title: trFamily(k), items: map[k]!..sort(byName)),
      ];

    case CatalogSort.family:
      final map = <String, List<Perfume>>{};
      for (final p in items) {
        final k = p.primaryFamily;
        if (categoryFilter != null && categoryFilter != k) continue;
        (map[k] ??= []).add(p);
      }
      final keys = map.keys.toList()..sort((a, b) => _compareGroupKey(a, b, '기타', ascending));
      return [
        for (final k in keys)
          PerfumeGroup(key: k, title: trFamily(k), items: map[k]!..sort(byName)),
      ];
  }
}

int _compareGroupKey(String a, String b, String lastLabel, bool ascending) {
  if (a == lastLabel && b != lastLabel) return 1;
  if (b == lastLabel && a != lastLabel) return -1;
  // 향조 키는 한국어로 저장되므로 화면 언어 이름으로 견줍니다(브랜드 키는 이미 화면 언어).
  final x = trFamily(a);
  final y = trFamily(b);
  return ascending ? x.compareTo(y) : y.compareTo(x);
}
