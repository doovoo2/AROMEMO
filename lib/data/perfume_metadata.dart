import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import 'models.dart';

/// 공식 추천 성별(향수 하우스 공식 포지셔닝 기준).
enum PerfumeGender {
  women('WOMEN', '여성 추천', 'For Women', Color(0xFFD2648B)),
  man('MAN', '남성 추천', 'For Men', Color(0xFF456D9E)),
  unisex('UNISEX', '남녀공용', 'Unisex', Color(0xFF6B7B6E));

  const PerfumeGender(this.badge, this.labelKo, this.labelEn, this.color);

  /// 상단 배지에 표기되는 영문 공식 라벨(`WOMEN` / `MAN` / `UNISEX`).
  final String badge;
  final String labelKo;
  final String labelEn;
  final Color color;

  String get label => tr(labelKo, labelEn);
}

/// 프래그런티카 스타일 Main Accord 한 줄 데이터.
class MainAccord {
  const MainAccord({
    required this.key,
    required this.labelEn,
    required this.labelKo,
    required this.strength,
    required this.baseColor,
  });

  /// `assets/accords/<key>.jpg` 배너 이미지 키.
  final String key;
  final String labelEn;
  final String labelKo;

  /// 막대 가로 길이 비율 (`0.42` ~ `1.0`).
  final double strength;

  /// 이미지 로딩 전/폴백 및 보강 틴트에 쓰이는 대표 컬러.
  final Color baseColor;

  String get assetPath => 'assets/accords/$key.jpg';
  String get displayLabel => L.isEn ? labelEn : '$labelEn · $labelKo';
}

final _genderCache = Expando<PerfumeGender>('Perfume.gender');
final _accordsCache = Expando<List<MainAccord>>('Perfume.mainAccords');

/// 향수의 공식 추천 성별(`WOMEN` / `MAN` / `UNISEX`)을 반환합니다.
PerfumeGender genderOfPerfume(Perfume p) => _genderCache[p] ??= _computeGenderOfPerfume(p);

PerfumeGender _computeGenderOfPerfume(Perfume p) {
  final id = p.id.toLowerCase();
  final en = '${p.brand} ${p.name}'.toLowerCase();
  final ko = '${p.brandKo} ${p.nameKo}';

  // 1) 이름·라인에 명확한 남성/여성 표기가 있는 경우 최우선
  const explicitMan = [
    'pour homme',
    'for men',
    'for him',
    ' homme',
    'uomo',
    'sauvage',
    'bleu de chanel',
    'allure homme',
    'egoiste',
    'antaeus',
    'terre d',
    'acqua di gio',
    'acqua di giò',
    'armani code',
    'stronger with you',
    'aventus',
    'green irish tweed',
    'viking',
    'git',
    'layton',
    'herod',
    'pegasus',
    'carlisle',
    'percival',
    'haltane',
    'sedley',
    'alair',
    'althair',
    'y eau de',
    'la nuit de l',
    'myself',
    'myslf',
    'guilty pour homme',
    'luna rossa',
    'prada l\'homme',
    'l\'homme',
    'aqva',
    'man in black',
    'man wood',
    'man glacial',
    'tygar',
    'hero ',
    'mr. burberry',
    'habit rouge',
    'vetiver',
    'l\'instant de guerlain pour homme',
    'l\'homme ideal',
    'l\'homme idéal',
    '9pm',
    'turathi blue',
    'supremacy',
    'asad',
    'khamrah',
    'esencia',
    '7 loewe',
    'solo loewe',
    '001 man',
    'for him bleu',
    'for him',
    'fahrenheit',
    'dior homme',
    'eau sauvage',
    'higher',
    'noir extreme',
    'grey vetiver',
    'beau de jour',
    'ombre leather',
    'ombré leather',
    'tuscan leather',
    'interlude man',
    'reflection man',
    'jubilation xxv',
    'epic man',
    'lyric man',
    'memoir man',
    'beach hut man',
    'enclave',
    'search',
    'gentle fluidity silver',
    'amyris homme',
    'masculin pluriel',
    'sartorial',
    'blenheim bouquet',
    'endymion',
    'lord george',
    'halfeti',
    'colonia intensa',
    'colonia essenza',
    'monsieur',
    'french lover',
    'geranium pour monsieur',
    'vetiver extraordinaire',
    'hacivat',
    'naxos',
    'alexandria ii',
    // +250 확장 신규 남성 라인
    'versace eros',
    'dylan blue',
    'eau fraiche',
    'eau fraîche',
    'le male',
    'ultra male',
    'le beau',
    'scandal pour homme',
    'bad boy',
    '212 men',
    '212 vip men',
    'ch men',
    '1 million',
    'million gold',
    'invictus',
    'phantom',
    'a*men',
    'givenchy gentleman',
    'givenchy pi',
    'light blue pour homme',
    'the one for men',
    'k by dolce',
    'spicebomb',
    'montblanc explorer',
    'montblanc legend',
    'montblanc individuel',
    'eternity for men',
    'obsessed for men',
    'club de nuit intense man',
    'club de nuit urban man',
    'hawas',
    'la yuqawam pour homme',
    'shuhrah pour homme',
    'elysium',
    'roja enigma',
    'roja apex',
    'greenley',
    'l\'eau d\'issey pour homme',
    'kenzo homme',
  ];
  for (final k in explicitMan) {
    if (en.contains(k) || id.contains(k.replaceAll(' ', '_'))) {
      // 단, Aventus for Her, Donna 등 여성 플랭커 제외
      if (!en.contains('for her') && !en.contains('donna') && !en.contains('femme')) {
        return PerfumeGender.man;
      }
    }
  }

  const explicitWomen = [
    'pour femme',
    'for her',
    'for women',
    'femme',
    'donna',
    'no.5',
    'no. 5',
    'n°5',
    'coco mademoiselle',
    'coco noir',
    'chance ',
    'gabrielle',
    'cristalle',
    'miss dior',
    'j\'adore',
    'jadore',
    'hypnotic poison',
    'pure poison',
    'poison girl',
    'joy by dior',
    'dior addict',
    'delina',
    'oriāna',
    'oriana',
    'valaya',
    'meliora',
    'cassili',
    'palatine',
    'athalia',
    'darcy',
    'safanad',
    'libre',
    'black opium',
    'mon paris',
    'opium',
    'bloom',
    'flora ',
    'gorgeous gardenia',
    'gorgeous jasmine',
    'gorgeous magnolia',
    'guilty pour femme',
    'paradoxe',
    'candy',
    'la femme',
    'infusion d\'iris',
    'my way',
    'sì',
    'si passione',
    'si eau',
    'acqua di gioia',
    'voce viva',
    'omnia',
    'rose goldea',
    'goldea',
    'splendida',
    'allegra',
    'narciso ',
    'pure musc',
    'musc noir',
    'fleur musc',
    'all of me',
    'chloé',
    'chloe',
    'nomade',
    'love story',
    'atelier des fleurs',
    'her eau',
    'goddess',
    'my burberry',
    'brit for her',
    'twilly',
    'jour d\'herm',
    'kelly caleche',
    '24 faubourg',
    'barénia',
    'barenia',
    'mon guerlain',
    'shalimar',
    'la petite robe',
    'insolence',
    'mitsouko',
    'l\'heure bleue',
    'champs-elysees',
    'aqua allegoria',
    'petite cherie',
    'eau d\'hadrien',
    'rose pompon',
    '001 woman',
    'aura loewe',
    'aire ',
    'agua ',
    'yara',
    'angham',
    'eclaire',
    'love, don\'t be shy',
    'good girl gone bad',
    'rolling in love',
    'princess',
    'a la rose',
    'à la rose',
    'feminin pluriel',
    'amyris femme',
    'gentle fluidity gold',
    'portrait of a lady',
    'carnal flower',
    'en passant',
    'iris poudre',
    'lipstick rose',
    'lys mediterranee',
    'fleur narcotique',
    'lust in paradise',
    'delight',
    'peony & blush',
    'english pear',
    'wild bluebell',
    'red roses',
    'nectarine blossom',
    'orange blossom',
    'scarlet poppy',
    'sakura',
    'white lily',
    'savon',
    'earl grey',
    'white tea',
    'rose of no man',
    'young rose',
    'la tulipe',
    'blanche',
    'flowerhead',
    'do son',
    'eau rose',
    'olene',
    'il io',
    'l\'ombre dans l\'eau',
    'not a perfume',
    'pear inc',
    'lust for sun',
    'magnolia bliss',
    'musc invisible',
    'mmm...',
    'lipstick fever',
    'spring flower',
    'love in white',
    'carmina',
    'wind flowers',
    'aventus for her',
    'elizabethan rose',
    'luna',
    'empressa',
    'duchess rose',
    'artemisia',
    'honour woman',
    'dia woman',
    'reflection woman',
    'guidance',
    'love tuberose',
    'blossom love',
    'lilac love',
    'rose prick',
    'lost cherry',
    'bitter peach',
    'soleil blanc',
    'velvet orchid',
    'white suede',
    'cafe rose',
    'flower market',
    'springtime in a park',
    'bubble bath',
    'lazy sunday morning',
    'rosa novella',
    'fresia',
    'angeli di firenze',
    'melograno',
    'acquadiparma rosa',
    'peonia nobile',
    'magnolia nobile',
    'rosa nobile',
    // +250 확장 신규 여성 라인
    'bright crystal',
    'crystal noir',
    'dylan turquoise',
    'dylan purple',
    'yellow diamond',
    'la belle',
    'gaultier divine',
    'scandal',
    'good girl',
    'very good girl',
    '212 vip ros',
    '212 sexy',
    'olympea',
    'olympéa',
    'rabanne fame',
    'lady million',
    'mugler alien',
    'mugler angel',
    'aura mugler',
    'womanity',
    'l\'interdit',
    'givenchy irresistible',
    'ange ou d',
    'amarige',
    'light blue',
    'the one eau',
    'the only one',
    'devotion',
    'q by dolce',
    'l\'imperatrice',
    'l\'impératrice',
    'la vie est belle',
    'idole',
    'idôle',
    'lancome miracle',
    'lancôme miracle',
    'tresor',
    'trésor',
    'hypnose',
    'hypnôse',
    'poeme',
    'poême',
    'marc jacobs daisy',
    'marc jacobs perfect',
    'marc jacobs decadence',
    'marc jacobs dot',
    'flowerbomb',
    'good fortune',
    'bonbon',
    'montblanc signature',
    'calvin klein euphoria',
    'calvin klein eternity',
    'flower by kenzo',
    'l\'eau d\'issey',
    'a drop d\'issey',
    'elixir pour femme',
    'club de nuit woman',
    'club de nuit imperiale',
    'kayali vanilla',
    'kayali eden',
    'kayali yum',
    'kayali lovefest',
    'kayali sparkling',
    'kayali silk',
    'kayali deja vu',
    'kayali musk',
  ];
  for (final k in explicitWomen) {
    if (en.contains(k) || id.contains(k.replaceAll(' ', '_'))) {
      return PerfumeGender.women;
    }
  }

  // 2) 한국어 이름 단서
  if (ko.contains('뿌르 옴므') || ko.contains('옴므') || ko.contains('우오모') || ko.contains('포 맨')) {
    return PerfumeGender.man;
  }
  if (ko.contains('뿌르 팜므') || ko.contains('도나') || ko.contains('포 허') || ko.contains('미스 디올')) {
    return PerfumeGender.women;
  }

  // 3) 니치/하우스 기본값은 UNISEX (딥티크, 르라보, 바이레도, 조말론, 이솝, 논픽션, 탬버린즈 등)
  return PerfumeGender.unisex;
}

class _AccordMeta {
  const _AccordMeta(this.key, this.labelEn, this.labelKo, this.color, this.keywords);
  final String key;
  final String labelEn;
  final String labelKo;
  final Color color;
  final List<String> keywords;
}

const _accordTable = <_AccordMeta>[
  _AccordMeta('woody', 'WOODY', '우디', Color(0xFF7B5338), [
    '우디', '우드', '시더', '샌달우드', '백단', '베티버', '파출리', '패출리', '사이프러스', '파인',
    '히노끼', '편백', '가이악', '드리프트우드', '오크모스', '자작나무', '캐시미어 우드', '우드세이지',
    'wood', 'cedar', 'sandal', 'vetiver', 'patchouli', 'cypress', 'hinoki', 'guaiac', 'birch',
  ]),
  _AccordMeta('floral', 'FLORAL', '플로럴', Color(0xFFC96889), [
    '플로럴', '화이트 플로럴', '재스민', '자스민', '튜베로즈', '피오니', '작약', '오렌지 블라썸',
    '네롤리', '프리지아', '매그놀리아', '목련', '릴리', '백합', '은방울', '가드니아', '치자',
    '일랑일랑', '오스만투스', '금목서', '미모사', '튤립', '체리블라썸', '벚꽃', '블루벨', '라일락',
    'floral', 'jasmine', 'tuberose', 'peony', 'neroli', 'freesia', 'magnolia', 'lily', 'gardenia',
  ]),
  _AccordMeta('rose', 'ROSE', '로즈', Color(0xFFB74662), [
    '로즈', '장미', '다마스크', '터키시 로즈', '메이 로즈', '센티폴리아', 'rose', 'damask',
  ]),
  _AccordMeta('citrus', 'CITRUS', '시트러스', Color(0xFFD08C26), [
    '시트러스', '베르가못', '베르가모트', '레몬', '만다린', '오렌지', '자몽', '그레이프프루트',
    '유자', '라임', '시트론', '블러드 오렌지', '탱저린', '페티그레인', 'citrus', 'bergamot', 'lemon', 'yuzu',
  ]),
  _AccordMeta('musky', 'MUSKY', '머스크', Color(0xFF81759E), [
    '머스크', '화이트 머스크', '암브레트', '암브록산', '아이소 이 슈퍼', '캐시메란', '코튼', '비누', '알데하이드',
    '클린', '스킨', 'musk', 'ambrette', 'ambroxan', 'cotton', 'aldehyde', 'soap', 'clean',
  ]),
  _AccordMeta('amber', 'AMBER', '앰버', Color(0xFFB56934), [
    '앰버', '엠버', '앰버그리스', '라브다넘', '벤조인', '안식향', '몰약', '미르', '프랑킨센스',
    '유향', '레진', '인센스', '오리엔탈', 'amber', 'labdanum', 'benzoin', 'resin', 'incense', 'oriental',
  ]),
  _AccordMeta('vanilla', 'VANILLA', '바닐라', Color(0xFFB88846), [
    '바닐라', '통카빈', '통카', '마다가스카르 바닐라', '부르봉 바닐라', 'vanilla', 'tonka',
  ]),
  _AccordMeta('sweet', 'SWEET', '스위트·구르망', Color(0xFFC27252), [
    '구르망', '스위트', '카라멜', '캐러멜', '프랄린', '꿀', '허니', '아몬드', '코코아', '초콜릿',
    '커피', '에스프레소', '밀크', '크림', '슈가', '솜사탕', '마시멜로', '럼', '꼬냑', '코냑', '체리 리큐어',
    'gourmand', 'sweet', 'caramel', 'praline', 'honey', 'almond', 'cocoa', 'coffee', 'cognac', 'rum',
  ]),
  _AccordMeta('green', 'GREEN', '그린·티', Color(0xFF4F875E), [
    '그린', '그린티', '녹차', '홍차', '블랙티', '화이트티', '마차', '말차', '얼그레이', '우롱',
    '무화과 잎', '피그 리프', '갈바넘', '풀잎', '민트', '바질', '바이올렛 리프', '아이비', '대나무', '밤부',
    'green', 'tea', 'matcha', 'fig leaf', 'galbanum', 'mint', 'basil', 'bamboo',
  ]),
  _AccordMeta('aromatic', 'AROMATIC', '아로마틱', Color(0xFF6B659E), [
    '아로마틱', '라벤더', '세이지', '클라리 세이지', '로즈마리', '타임', '주니퍼', '허브', '허벌',
    '푸제르', '제라늄', '유칼립투스', 'aromatic', 'lavender', 'sage', 'rosemary', 'juniper', 'fougere',
  ]),
  _AccordMeta('fruity', 'FRUITY', '프루티', Color(0xFFC4526E), [
    '프루티', '배', '페어', '복숭아', '피치', '체리', '블랙커런트', '카시스', '무화과', '피그',
    '사과', '애플', '라즈베리', '베리', '자두', '플럼', '리치', '망고', '파인애플', '석류', '코코넛', '살구',
    'fruity', 'pear', 'peach', 'cherry', 'blackcurrant', 'fig', 'apple', 'berry', 'plum', 'lychee', 'pineapple',
  ]),
  _AccordMeta('aquatic', 'AQUATIC', '아쿠아틱', Color(0xFF3E7FA6), [
    '아쿠아', '마린', '씨솔트', '바다 소금', '바다', '오존', '워터', '연꽃', '로터스', '프레시', '시원',
    'aqua', 'marine', 'sea salt', 'ocean', 'ozonic', 'water', 'lotus',
  ]),
  _AccordMeta('spicy', 'SPICY', '스파이시', Color(0xFFA84638), [
    '스파이시', '핑크 페퍼', '블랙 페퍼', '페퍼', '후추', '시나몬', '계피', '카다멈', '카르다몸',
    '넛맥', '육두구', '클로브', '정향', '사프란', '샤프란', '진저', '생강', '코리앤더', '스타아니스',
    'spicy', 'pepper', 'cinnamon', 'cardamom', 'nutmeg', 'clove', 'saffron', 'ginger',
  ]),
  _AccordMeta('powdery', 'POWDERY', '파우더리', Color(0xFF8C739C), [
    '파우더', '파우더리', '아이리스', '오리스', '바이올렛', '제비꽃', '헬리오트로프', '파우더리', '분향',
    'powdery', 'powder', 'iris', 'orris', 'violet', 'heliotrope',
  ]),
  _AccordMeta('leather', 'LEATHER', '레더', Color(0xFF6B4635), [
    '레더', '가죽', '스웨이드', '타바코', '토바코', '담배', '스모키', '스모크',
    'leather', 'suede', 'tobacco', 'smoky', 'smoke',
  ]),
  _AccordMeta('oud', 'OUD', '우드·오드', Color(0xFF5A3B2E), [
    '오드', '아갈우드', '침향', 'oud', 'agarwood',
  ]),
];

/// 향수의 `family`와 `top`/`middle`/`base` 노트를 가중 집계해 프래그런티카 스타일 Main Accords(5~6개)를 산출합니다.
List<MainAccord> mainAccordsFor(Perfume p) => _accordsCache[p] ??= _computeMainAccordsFor(p);

List<MainAccord> _computeMainAccordsFor(Perfume p) {
  final scores = <String, double>{};

  void addFromText(String text, double weight) {
    final low = text.toLowerCase();
    for (final meta in _accordTable) {
      for (final kw in meta.keywords) {
        if (low.contains(kw)) {
          scores[meta.key] = (scores[meta.key] ?? 0) + weight;
          break;
        }
      }
    }
  }

  // family는 향수 정체성 대표 가중치, 베이스/미들/탑 순으로 잔향·중심 비중 부여
  if (p.family.isNotEmpty) addFromText(p.family, 3.2);
  for (final n in p.base) {
    addFromText(n, 2.0);
  }
  for (final n in p.middle) {
    addFromText(n, 1.8);
  }
  for (final n in p.top) {
    addFromText(n, 1.4);
  }
  for (final n in p.signature) {
    addFromText(n, 1.2);
  }

  // 매칭이 너무 적으면 기본 향조 보강
  if (scores.length < 3) {
    scores.putIfAbsent('floral', () => 1.5);
    scores.putIfAbsent('musky', () => 1.2);
    scores.putIfAbsent('woody', () => 1.0);
  }

  final sorted = scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  final picked = sorted.take(6).toList();
  final maxScore = picked.first.value;
  final metaByKey = {for (final m in _accordTable) m.key: m};

  return [
    for (var i = 0; i < picked.length; i++)
      () {
        final e = picked[i];
        final meta = metaByKey[e.key]!;
        final rawRatio = maxScore > 0 ? e.value / maxScore : 1.0;
        // 프래그런티카 특유의 계단식 오른쪽 펼침 실루엣이 예쁘게 나오도록 보정
        final stepped = (rawRatio * 0.72 + (1.0 - i * 0.11) * 0.28).clamp(0.44, 1.0);
        final strength = i == 0 ? 1.0 : stepped;
        return MainAccord(
          key: meta.key,
          labelEn: meta.labelEn,
          labelKo: meta.labelKo,
          strength: strength,
          baseColor: meta.color,
        );
      }(),
  ];
}
