import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/i18n_data_en.dart';
import 'catalog_en.dart';

/// 향수 농도(부향률). 높은 순(Extrait → EDC)이며, 분사 가이드의 기본 횟수를 정합니다.
enum Concentration {
  extrait('엑스트레 드 퍼퓸', 'Extrait de Parfum', 'Extrait'),
  parfum('퍼퓸', 'Parfum', 'Parfum'),
  edp('오 드 퍼퓸', 'Eau de Parfum', 'EDP'),
  edt('오 드 뚜왈렛', 'Eau de Toilette', 'EDT'),
  edc('오 드 코롱', 'Eau de Cologne', 'EDC');

  const Concentration(this.labelKo, this.labelEn, this.short);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final String short;
}

/// 제품 사진 대신 그리는 병 실루엣의 모양.
enum BottleShape { classic, tall, round, square }

/// 브랜드 구분 (국내 인기 35개 브랜드: 니치 20 · 디자이너 10 · 중동·아시아 5).
enum BrandTier {
  niche('니치', 'Niche'),
  designer('디자이너', 'Designer'),
  middleEastAsia('중동·아시아', 'Middle East · Asia');

  const BrandTier(this.labelKo, this.labelEn);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
}

class Perfume {
  const Perfume({
    required this.id,
    required this.brand,
    required this.brandKo,
    required this.name,
    required this.nameKo,
    required this.concentration,
    required this.year,
    required this.family,
    required this.top,
    required this.middle,
    required this.base,
    required this.description,
    required this.color,
    this.shape = BottleShape.classic,
    this.signature = const [],
    this.isCustom = false,
    this.brandTier = BrandTier.niche,
    this.bottleKey,
  });

  final String id;
  final String brand;
  final String brandKo;
  final String name;
  final String nameKo;
  final Concentration concentration;

  /// 출시 연도. 모르면 0.
  final int year;
  final String family;
  final List<String> top;
  final List<String> middle;
  final List<String> base;
  final String description;
  final Color color;
  final BottleShape shape;

  /// 이 향수를 대표하는 노트(분사 이펙트에 쓰임). 비어 있으면 층별 첫 노트를 씁니다.
  final List<String> signature;

  /// 사용자가 직접 등록한 향수인지.
  final bool isCustom;

  /// 브랜드 구분(니치 · 디자이너 · 중동·아시아).
  final BrandTier brandTier;

  /// 보틀 에셋 키(null이면 id 자체를 사용). 동일 하우스·라인 보틀을 일관되게 매핑합니다.
  final String? bottleKey;

  String get displayName => L.isEn
      ? (brand.isEmpty ? name : '$brand $name')
      : (brandKo.isEmpty ? nameKo : '$brandKo $nameKo');

  /// 지금 언어의 향수 이름·브랜드(영어 화면은 원어 표기). 직접 등록한 향수는 영어 칸이 비어
  /// 있을 수 있어 그때는 입력한 이름을 씁니다.
  String get nameLocal => L.isEn && name.isNotEmpty ? name : nameKo;
  String get brandLocal => L.isEn && brand.isNotEmpty ? brand : brandKo;

  /// 지금 언어의 향 계열 이름(저장값은 한국어 그대로).
  String get familyLocal => trFamily(family);

  /// 지금 언어의 소개 글. 영어 번역이 없으면 계열·대표 노트로 짧게 소개합니다.
  String get descriptionLocal {
    if (!L.isEn) return description;
    final en = kDescriptionEn[id];
    if (en != null) return en;
    final notes = signatureNotes.map(trData).join(', ');
    final fam = familyLocal.trim();
    if (fam.isEmpty) return notes.isEmpty ? description : 'Key notes: $notes.';
    return notes.isEmpty ? 'A $fam fragrance.' : 'A $fam fragrance with $notes.';
  }

  /// 국내 쇼핑몰 검색어(한글)와 해외 사이트 검색어(영문).
  String get koQuery => '$brandKo $nameKo'.trim();
  String get enQuery => '$brand $name'.trim();

  /// 분사 이펙트·요약에 쓰는 대표 노트(최대 3개).
  List<String> get signatureNotes {
    if (signature.isNotEmpty) return signature.take(3).toList();
    return [?top.firstOrNull, ?middle.firstOrNull, ?base.firstOrNull];
  }

  /// 컬렉션 향조별 정렬·분류에 쓰는 대표 향조(예: '플로럴 머스크' → '플로럴').
  String get primaryFamily {
    final trimmed = family.trim();
    if (trimmed.isEmpty) return '기타';
    const known = [
      '플로럴',
      '프루티',
      '시트러스',
      '우디',
      '앰버',
      '머스크',
      '그린',
      '아로마틱',
      '스파이시',
      '구르망',
      '아쿠아',
      '레더',
    ];
    final firstWord = trimmed.split(RegExp(r'\s+')).first;
    if (known.contains(firstWord)) return firstWord;
    for (final k in known) {
      if (trimmed.contains(k)) return k;
    }
    return firstWord;
  }

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final hay = [
      brand,
      brandKo,
      name,
      nameKo,
      family,
      ...top,
      ...middle,
      ...base,
      // 영어 이름으로도 찾을 수 있게(장미 → rose).
      for (final n in [...top, ...middle, ...base]) ?kDataEn[n],
      ?kDataEn[family],
      ...family.split(' ').map((w) => kDataEn[w] ?? ''),
    ].join(' ').toLowerCase();
    return q.split(RegExp(r'\s+')).every(hay.contains);
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'brand': brand,
    'brand_ko': brandKo,
    'name': name,
    'name_ko': nameKo,
    'concentration': concentration.name,
    'year': year,
    'family': family,
    'top': top,
    'middle': middle,
    'base': base,
    'description': description,
    'color': color.toARGB32(),
    'shape': shape.name,
    'signature': signature,
    'is_custom': isCustom,
    'brand_tier': brandTier.name,
    if (bottleKey != null) 'bottle_key': bottleKey,
  };

  factory Perfume.fromJson(Map<String, dynamic> json) {
    List<String> strings(Object? v) => [for (final e in (v as List? ?? const [])) '$e'];
    final brand = json['brand'] as String? ?? '';
    final name = json['name'] as String? ?? '';
    return Perfume(
      id: json['id'] as String,
      brand: brand,
      brandKo: json['brand_ko'] as String? ?? brand,
      name: name,
      nameKo: json['name_ko'] as String? ?? name,
      concentration: Concentration.values.asNameMap()[json['concentration']] ?? Concentration.edp,
      year: (json['year'] as num?)?.toInt() ?? 0,
      family: json['family'] as String? ?? '',
      top: strings(json['top']),
      middle: strings(json['middle']),
      base: strings(json['base']),
      description: json['description'] as String? ?? '',
      color: Color((json['color'] as num?)?.toInt() ?? 0xFFC9A27E),
      shape: BottleShape.values.asNameMap()[json['shape']] ?? BottleShape.classic,
      signature: strings(json['signature']),
      isCustom: json['is_custom'] as bool? ?? false,
      brandTier: BrandTier.values.asNameMap()[json['brand_tier']] ?? BrandTier.niche,
      bottleKey: json['bottle_key'] as String?,
    );
  }
}

/// 분사 시점.
enum Occasion {
  beforeWork('before_work', '출근 전', 'Before work', Icons.work_outline_rounded),
  goingOut('going_out', '외출 전', 'Before going out', Icons.directions_walk_rounded),
  afterShower('after_shower', '샤워 후', 'After a shower', Icons.shower_outlined),
  afterWorkout('after_workout', '운동 후', 'After a workout', Icons.fitness_center_rounded),
  beforeDate('before_date', '약속 전', 'Before plans', Icons.favorite_border_rounded),
  bedtime('bedtime', '잠들기 전', 'Before bed', Icons.bedtime_outlined),
  custom('custom', '기타', 'Other', Icons.more_horiz_rounded);

  const Occasion(this.code, this.labelKo, this.labelEn, this.icon);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final String code;
  final IconData icon;

  static Occasion fromCode(String? code) =>
      Occasion.values.firstWhere((o) => o.code == code, orElse: () => Occasion.custom);

  /// 지금 시각으로 가장 그럴듯한 시점을 기본값으로 고릅니다.
  static Occasion suggestFor(DateTime t) {
    final h = t.hour;
    final weekend = t.weekday >= DateTime.saturday;
    if (h >= 5 && h < 10) return weekend ? Occasion.goingOut : Occasion.beforeWork;
    if (h >= 10 && h < 18) return Occasion.goingOut;
    if (h >= 18 && h < 21) return Occasion.beforeDate;
    return Occasion.bedtime;
  }
}

enum BodyView { front, back, extra }

/// 분사 부위. 아바타 위 좌표는 AvatarGeometry.anchorOf가 계산합니다.
/// 앞모습은 '거울에 비친 나' 기준이라 내 왼쪽이 화면 왼쪽에 옵니다.
enum BodyPart {
  earL('ear_l', '왼쪽 귀 뒤', 'Behind left ear', BodyView.front),
  earR('ear_r', '오른쪽 귀 뒤', 'Behind right ear', BodyView.front),
  neckL('neck_l', '왼쪽 목', 'Left neck', BodyView.front),
  neckR('neck_r', '오른쪽 목', 'Right neck', BodyView.front),
  collarboneL('collarbone_l', '왼쪽 쇄골', 'Left collarbone', BodyView.front),
  collarboneR('collarbone_r', '오른쪽 쇄골', 'Right collarbone', BodyView.front),
  chest('chest', '가슴', 'Chest', BodyView.front),
  abdomen('abdomen', '복부', 'Stomach', BodyView.front),
  elbowL('elbow_l', '왼쪽 팔 안쪽', 'Left inner elbow', BodyView.front),
  elbowR('elbow_r', '오른쪽 팔 안쪽', 'Right inner elbow', BodyView.front),
  wristL('wrist_l', '왼쪽 손목', 'Left wrist', BodyView.front),
  wristR('wrist_r', '오른쪽 손목', 'Right wrist', BodyView.front),
  hair('hair', '머리카락', 'Hair', BodyView.back),
  nape('nape', '목 뒤', 'Back of neck', BodyView.back),
  lowerBack('lower_back', '허리 뒤', 'Lower back', BodyView.back),
  kneeBackL('knee_back_l', '왼쪽 무릎 뒤', 'Behind left knee', BodyView.back),
  kneeBackR('knee_back_r', '오른쪽 무릎 뒤', 'Behind right knee', BodyView.back),
  ankleL('ankle_l', '왼쪽 발목', 'Left ankle', BodyView.back),
  ankleR('ankle_r', '오른쪽 발목', 'Right ankle', BodyView.back),
  clothes('clothes', '옷', 'Clothes', BodyView.extra),
  mist('mist', '공중 분사', 'Mist in the air', BodyView.extra);

  const BodyPart(this.code, this.labelKo, this.labelEn, this.view);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final String code;
  final BodyView view;

  static BodyPart? fromCode(String code) {
    for (final p in BodyPart.values) {
      if (p.code == code) return p;
    }
    return null;
  }
}

/// 분사 기록 한 건: 어떤 향수를, 언제, 어디에, 몇 번 + 해시태그·한 줄 메모·사진.
class SprayLog {
  const SprayLog({
    required this.id,
    required this.perfumeId,
    required this.sprayedAt,
    required this.occasion,
    required this.points,
    this.tags = const [],
    this.memo,
    this.photoBase64,
    this.photoAsset,
  });

  static const int memoMaxLength = 30;

  final String id;
  final String perfumeId;
  final DateTime sprayedAt;
  final Occasion occasion;
  final Map<BodyPart, int> points;
  final List<String> tags;
  final String? memo;
  final String? photoBase64;

  /// 앱에 들어 있는 예시 사진 경로(assets/diary/...). 사용자가 첨부한 사진은 [photoBase64].
  final String? photoAsset;

  /// 따로 저장된 첨부 사진을 붙인 기록(사진이 없으면 그대로).
  SprayLog withPhoto(String? photo) => photo == null || photo.isEmpty
      ? this
      : SprayLog(
          id: id,
          perfumeId: perfumeId,
          sprayedAt: sprayedAt,
          occasion: occasion,
          points: points,
          tags: tags,
          memo: memo,
          photoBase64: photo,
          photoAsset: photoAsset,
        );

  int get total => points.values.fold(0, (sum, v) => sum + v);

  String get partsSummary => [
    for (final e in points.entries)
      if (e.value > 0) '${e.key.label} ${e.value}',
  ].join(' · ');

  Map<String, Object?> toJson() => {
    'id': id,
    'perfume_id': perfumeId,
    'sprayed_at': sprayedAt.toIso8601String(),
    'occasion': occasion.code,
    'points': {for (final e in points.entries) e.key.code: e.value},
    if (tags.isNotEmpty) 'tags': tags,
    'memo': ?memo,
    'photo_base64': ?photoBase64,
    'photo_asset': ?photoAsset,
  };

  factory SprayLog.fromJson(Map<String, dynamic> json) {
    final raw = (json['points'] as Map?) ?? const {};
    final points = <BodyPart, int>{};
    raw.forEach((key, value) {
      final part = BodyPart.fromCode(key as String);
      if (part != null && value is num && value > 0) points[part] = value.toInt();
    });
    final rawTags = (json['tags'] as List?) ?? const [];
    final tags = [
      for (final t in rawTags)
        if ('$t'.trim().isNotEmpty) '$t'.trim(),
    ];
    return SprayLog(
      id: json['id'] as String,
      perfumeId: json['perfume_id'] as String,
      sprayedAt: DateTime.parse(json['sprayed_at'] as String),
      occasion: Occasion.fromCode(json['occasion'] as String?),
      points: points,
      tags: tags,
      memo: json['memo'] as String?,
      photoBase64: json['photo_base64'] as String?,
      photoAsset: json['photo_asset'] as String?,
    );
  }
}
