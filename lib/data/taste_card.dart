import 'dart:convert';

import 'avatar_looks.dart';
import 'models.dart';
import 'sample_catalog.dart';
import 'scent_groups.dart';

const kTasteWishes = ['자신감', '차분함', '행복함', '상쾌함', '설레임', '힐링'];

/// 고를 때와 백업을 읽을 때 같은 카탈로그 열쇠를 씁니다.
final tasteNotes = Set<String>.unmodifiable({
  for (final p in sampleCatalog) ...[...p.top, ...p.middle, ...p.base, ...p.signature],
});

/// 브랜드 열쇠마다 그 브랜드의 향수 하나(지금 언어의 이름은 `brandLocal`).
final kTasteBrandNames = Map<String, Perfume>.unmodifiable({
  for (final p in sampleCatalog) p.brand: p,
});
final tasteBrands = Set<String>.unmodifiable(kTasteBrandNames.keys);

/// 캐릭터를 만난 뒤 기록과 견주기 위한 답입니다. 캐릭터를 정하는 데에는 쓰지 않습니다.
class TasteCard {
  const TasteCard({
    this.wish = const [],
    this.when = const [],
    this.looks = const [],
    this.groups = const [],
    this.notes = const [],
    this.brands = const [],
  });

  final List<String> wish;
  final List<Occasion> when;
  final List<LookCategory> looks;

  /// 좋아하는 향의 계열([kScentGroups]의 열쇠).
  final List<String> groups;
  final List<String> notes;
  final List<String> brands;

  bool get isEmpty =>
      wish.isEmpty &&
      when.isEmpty &&
      looks.isEmpty &&
      groups.isEmpty &&
      notes.isEmpty &&
      brands.isEmpty;

  TasteCard copyWith({
    List<String>? wish,
    List<Occasion>? when,
    List<LookCategory>? looks,
    List<String>? groups,
    List<String>? notes,
    List<String>? brands,
  }) => TasteCard(
    wish: wish ?? this.wish,
    when: when ?? this.when,
    looks: looks ?? this.looks,
    groups: groups ?? this.groups,
    notes: notes ?? this.notes,
    brands: brands ?? this.brands,
  );

  Map<String, dynamic> toJson() => {
    'wish': wish,
    'when': [for (final o in when) o.code],
    'looks': [for (final l in looks) l.name],
    'groups': groups,
    'notes': notes,
    'brands': brands,
  };

  factory TasteCard.fromJson(Map<String, dynamic> json) {
    List<T> read<T>(String key, int limit, T? Function(String) known) {
      final raw = json[key];
      if (raw is! List) return const [];
      final values = <T>{};
      for (final item in raw.whereType<String>()) {
        if (known(item) case final value?) values.add(value);
        if (values.length == limit) break;
      }
      return List.unmodifiable(values);
    }

    final categories = LookCategory.values.asNameMap();
    return TasteCard(
      wish: read('wish', 2, (s) => kTasteWishes.contains(s) ? s : null),
      when: read('when', 3, (s) {
        final value = Occasion.fromCode(s);
        return value == Occasion.custom ? null : value;
      }),
      looks: read('looks', 3, (s) => categories[s]),
      groups: read('groups', 3, (s) => kScentGroups.containsKey(s) ? s : null),
      notes: read('notes', 5, (s) => tasteNotes.contains(s) ? s : null),
      brands: read('brands', 5, (s) => tasteBrands.contains(s) ? s : null),
    );
  }

  /// 비어 있거나 망가진 설정은 복원할 때 기기에 남은 답을 덮어쓰지 않습니다.
  static TasteCard? tryDecode(Object? raw) {
    if (raw is! String || raw.length > 8000) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      for (final key in const ['wish', 'when', 'looks', 'groups', 'notes', 'brands']) {
        if (json.containsKey(key) && json[key] is! List) return null;
      }
      final card = TasteCard.fromJson(json);
      return card.isEmpty ? null : card;
    } on FormatException {
      return null;
    }
  }
}
