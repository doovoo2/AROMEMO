import 'catalog_designer.dart';
import 'catalog_expand_new.dart';
import 'catalog_expand_top.dart';
import 'catalog_me_asia.dart';
import 'catalog_niche_a.dart';
import 'catalog_niche_b.dart';
import 'models.dart';

export 'catalog_designer.dart';
export 'catalog_expand_new.dart';
export 'catalog_expand_top.dart';
export 'catalog_me_asia.dart';
export 'catalog_niche_a.dart';
export 'catalog_niche_b.dart';

/// 국내 인기 48개 브랜드 총 500종 향수 카탈로그.
/// - 니치 향수 27개 브랜드 (290종): 기존 20개(상위 9개 브랜드 15종 확장) + 신규 7개(니샤네·제르조프·BDK·이니시오·D.S.&더가·줄리엣 해즈 어 건·트루동)
/// - 디자이너 향수 14개 브랜드 (145종): 기존 10개(상위 4개 브랜드 15종 확장) + 신규 4개(조르지오 아르마니·발렌티노·불가리·나르시소 로드리게즈)
/// - 중동 & 아시아 향수 7개 브랜드 (65종): 기존 5개(탬버린즈 15종 확장) + 신규 2개(보른투스탠드아웃·아프난)
///
/// 모든 향수병 이미지는 저작권 안전을 위해 자체 나노바나나 스튜디오 일러스트로 탑재했습니다.
const sampleCatalog = <Perfume>[
  ...catalogNicheA,
  ...catalogNicheB,
  ...catalogDesigner,
  ...catalogMeAsia,
  ...catalogExpandTop,
  ...catalogExpandNew,
];

final Map<String, Perfume> _sampleById = {for (final p in sampleCatalog) p.id: p};

Perfume? perfumeById(String id) => _sampleById[id];
