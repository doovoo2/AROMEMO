import 'catalog_2027_01.dart';
import 'catalog_designer.dart';
import 'catalog_expand_1000_a.dart';
import 'catalog_expand_1000_b.dart';
import 'catalog_expand_1100.dart';
import 'catalog_expand_1120.dart';
import 'catalog_expand_1206.dart';
import 'catalog_expand_1266.dart';
import 'catalog_expand_1500.dart';
import 'catalog_expand_2000_a.dart';
import 'catalog_expand_2000_b.dart';
import 'catalog_expand_750_a.dart';
import 'catalog_expand_750_b.dart';
import 'catalog_expand_new.dart';
import 'catalog_expand_top.dart';
import 'catalog_me_asia.dart';
import 'catalog_niche_a.dart';
import 'catalog_niche_b.dart';
import 'catalog_rayhaan.dart';
import 'models.dart';

export 'catalog_2027_01.dart';
export 'catalog_designer.dart';
export 'catalog_expand_1000_a.dart';
export 'catalog_expand_1000_b.dart';
export 'catalog_expand_1100.dart';
export 'catalog_expand_1120.dart';
export 'catalog_expand_1206.dart';
export 'catalog_expand_1266.dart';
export 'catalog_expand_1500.dart';
export 'catalog_expand_2000_a.dart';
export 'catalog_expand_2000_b.dart';
export 'catalog_expand_750_a.dart';
export 'catalog_expand_750_b.dart';
export 'catalog_expand_new.dart';
export 'catalog_expand_top.dart';
export 'catalog_me_asia.dart';
export 'catalog_niche_a.dart';
export 'catalog_niche_b.dart';
export 'catalog_rayhaan.dart';

/// 국내외 인기 브랜드 향수 카탈로그(개수는 `test/widget_test.dart`가 확인).
/// 모든 향수병 이미지는 저작권 안전을 위해 자체 제작 일러스트로 탑재했습니다.
const sampleCatalog = <Perfume>[
  ...catalogNicheA,
  ...catalogNicheB,
  ...catalogDesigner,
  ...catalogMeAsia,
  ...catalogExpandTop,
  ...catalogExpandNew,
  ...catalogExpand750A,
  ...catalogExpand750B,
  ...catalogExpand1000A,
  ...catalogExpand1000B,
  ...catalogExpand1100,
  ...catalogExpand1120,
  ...catalogExpand1206,
  ...catalogExpand1266,
  ...catalogExpand1500,
  ...catalogExpand2000A,
  ...catalogExpand2000B,
  ...catalogRayhaan,
  ...catalog202701,
  ...catalog20270102,
  ...catalog20270102b,
];

final Map<String, Perfume> _sampleById = {for (final p in sampleCatalog) p.id: p};

Perfume? perfumeById(String id) => _sampleById[currentPerfumeId(id)];
