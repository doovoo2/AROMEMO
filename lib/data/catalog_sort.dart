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
  const PerfumeGroup({required this.title, this.subtitle, required this.items});

  final String title;
  final String? subtitle;
  final List<Perfume> items;
}

/// 2차 빠른 필터 칩 정보(예: Extrait, EDP).
class CategoryFilterOption {
  const CategoryFilterOption({required this.key, required this.label});

  final String key;
  final String label;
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
      final present = {for (final p in items) p.concentration};
      final order = ascending ? Concentration.values : Concentration.values.reversed;
      return [
        for (final c in order)
          if (present.contains(c)) CategoryFilterOption(key: c.name, label: c.short),
      ];
    case CatalogSort.brand || CatalogSort.family:
      final by = _grouping(sort);
      final keys = _sortedKeys({for (final p in items) by.key(p)}, by, ascending);
      return [for (final k in keys) CategoryFilterOption(key: k, label: by.label(k))];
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

/// 향수 목록을 정렬·카테고리 필터·그룹핑합니다. 검색 중([query])이면 기본순은 이름이 잘 맞는 향수부터이고,
/// 사용자가 다른 순서를 골랐으면 그 순서를 지킵니다.
List<PerfumeGroup> organizeCatalog(
  List<Perfume> items, {
  required CatalogSort sort,
  bool ascending = true,
  String? categoryFilter,
  String query = '',
}) {
  if (items.isEmpty) return const [];

  int byName(Perfume a, Perfume b) {
    final cmp = a.nameLocal.compareTo(b.nameLocal);
    return cmp != 0 ? cmp : a.brandLocal.compareTo(b.brandLocal);
  }

  switch (sort) {
    case CatalogSort.defaultOrder:
      return [PerfumeGroup(title: '', items: Perfume.rankByQuery(mixBrands(items), query))];

    case CatalogSort.name:
      final sorted = List.of(items)..sort((a, b) => ascending ? byName(a, b) : byName(b, a));
      return [PerfumeGroup(title: '', items: sorted)];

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
          groups.add(PerfumeGroup(title: c.short, subtitle: c.label, items: matched));
        }
      }
      return groups;

    case CatalogSort.brand || CatalogSort.family:
      final by = _grouping(sort);
      final map = <String, List<Perfume>>{};
      for (final p in items) {
        final k = by.key(p);
        if (categoryFilter != null && categoryFilter != k) continue;
        (map[k] ??= []).add(p);
      }
      return [
        for (final k in _sortedKeys(map.keys, by, ascending))
          PerfumeGroup(title: by.label(k), items: map[k]!..sort(byName)),
      ];
  }
}

/// 묶는 기준: 향수의 묶음 키, 늘 맨 뒤에 두는 묶음, 화면에 보일 이름.
typedef _Grouping = ({
  String Function(Perfume p) key,
  String last,
  String Function(String key) label,
});

_Grouping _grouping(CatalogSort sort) => sort == CatalogSort.brand
    ? (key: _brandKey, last: _customBrand, label: (k) => k)
    : (key: (p) => p.primaryFamily, last: '기타', label: trFamily);

/// 묶음 키를 화면에 보일 이름 순서로 늘어놓습니다.
List<String> _sortedKeys(Iterable<String> keys, _Grouping by, bool ascending) {
  final labels = {for (final k in keys) k: by.label(k)};
  return labels.keys.toList()..sort((a, b) {
    if (a == by.last && b != by.last) return 1;
    if (b == by.last && a != by.last) return -1;
    final order = labels[a]!.compareTo(labels[b]!);
    return ascending ? order : -order;
  });
}
