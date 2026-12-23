import 'dart:math' as math;

import '../core/i18n.dart';
import 'models.dart';

/// 분사 가이드의 추천 부위 묶음(신체 모형 위 동그라미 좌표와 라벨을 함께 담습니다).
class SprayGuideSpot {
  const SprayGuideSpot({required this.label, required this.bodyParts, this.isExtra = false});

  final String label;
  final List<BodyPart> bodyParts;

  /// 옷·공중 분사처럼 몸 바깥에 별도 배지로 표시할 부위인지.
  final bool isExtra;
}

class SprayGuide {
  const SprayGuide({required this.min, required this.max, required this.spots, required this.note});

  final int min;
  final int max;
  final List<SprayGuideSpot> spots;
  final String note;

  List<String> get parts => [for (final s in spots) s.label];

  /// 신체 모형 위에 동그라미로 표시할 모든 부위.
  List<BodyPart> get highlightedParts => [for (final s in spots) ...s.bodyParts];

  bool get hasFrontParts => highlightedParts.any((p) => p.view == BodyView.front);
  bool get hasBackParts => highlightedParts.any((p) => p.view == BodyView.back);
  bool get hasExtraParts => spots.any((s) => s.isExtra);

  String get rangeLabel => min == max
      ? tr('$min회', '$min ${min == 1 ? 'spray' : 'sprays'}', '$min回')
      : tr('$min~$max회', '$min–$max sprays', '$min〜$max回');

  /// 날씨 Top 3 카드 등 좁은 공간용 짧은 추천 부위(최대 2부위, 예: '손목·귀뒤', '목옆·쇄골').
  String get compactParts {
    // 좁은 칸이라 언어마다 짧은 이름을 따로 둡니다(영어·일본어 화면에 한국어가 남지 않게).
    String shorten(String s) => switch (s) {
      '손목 안쪽' => tr('손목', 'wrists', '手首'),
      '목 옆' => tr('목옆', 'neck', '首筋'),
      '귀 뒤' => tr('귀뒤', 'ears', '耳裏'),
      '목 뒤' => tr('목뒤', 'nape', 'うなじ'),
      '쇄골' => tr('쇄골', 'collarbone', '鎖骨'),
      '가슴' => tr('가슴', 'chest', '胸元'),
      '옷' => tr('옷', 'clothes', '服'),
      _ => trData(s),
    };
    return [for (final s in spots.take(2)) shorten(s.label)].join('·');
  }

  /// 예: '손목·귀뒤 · 1~2회'
  String get compactSummary => '$compactParts · $rangeLabel';
}

/// 기획서 '분사 가이드 초기 규칙(안)': 농도로 기본 횟수·부위를 정하고 계절로 보정합니다.
SprayGuide sprayGuideFor(Perfume p, DateTime now) {
  var (min, max, spots) = switch (p.concentration) {
    Concentration.extrait => (
      1,
      1,
      const [
        SprayGuideSpot(label: '손목 안쪽', bodyParts: [BodyPart.wristL, BodyPart.wristR]),
        SprayGuideSpot(label: '귀 뒤', bodyParts: [BodyPart.earL, BodyPart.earR]),
      ],
    ),
    Concentration.parfum => (
      1,
      2,
      const [
        SprayGuideSpot(label: '손목 안쪽', bodyParts: [BodyPart.wristL, BodyPart.wristR]),
        SprayGuideSpot(label: '목 뒤', bodyParts: [BodyPart.nape]),
      ],
    ),
    Concentration.edp => (
      2,
      3,
      const [
        SprayGuideSpot(label: '목 옆', bodyParts: [BodyPart.neckL, BodyPart.neckR]),
        SprayGuideSpot(label: '쇄골', bodyParts: [BodyPart.collarboneL, BodyPart.collarboneR]),
      ],
    ),
    Concentration.edt => (
      3,
      4,
      const [
        SprayGuideSpot(label: '목 옆', bodyParts: [BodyPart.neckL, BodyPart.neckR]),
        SprayGuideSpot(label: '쇄골', bodyParts: [BodyPart.collarboneL, BodyPart.collarboneR]),
        SprayGuideSpot(label: '손목 안쪽', bodyParts: [BodyPart.wristL, BodyPart.wristR]),
      ],
    ),
    Concentration.edc => (
      4,
      5,
      const [
        SprayGuideSpot(label: '쇄골', bodyParts: [BodyPart.collarboneL, BodyPart.collarboneR]),
        SprayGuideSpot(label: '가슴', bodyParts: [BodyPart.chest]),
        SprayGuideSpot(label: '옷', bodyParts: [BodyPart.clothes], isExtra: true),
      ],
    ),
  };

  final month = now.month;
  final String note;
  if (month >= 6 && month <= 8) {
    min = math.max(1, min - 1);
    max = math.max(1, max - 1);
    note = tr('여름엔 향이 크게 퍼져 1회 줄였어요.', 'Scent spreads more in summer, so one spray less.');
  } else if (month == 12 || month <= 2) {
    if (p.concentration == Concentration.extrait) {
      max += 1;
      note = tr(
        '겨울엔 향이 덜 퍼져 최대 1회 늘렸어요.',
        'Scent spreads less in winter, so up to one spray more.',
      );
    } else {
      min += 1;
      max += 1;
      note = tr('겨울엔 향이 덜 퍼져 1회 늘렸어요.', 'Scent spreads less in winter, so one spray more.');
    }
  } else {
    note = tr('봄·가을 기준 권장량이에요.', 'The usual amount for spring and autumn.');
  }

  final citrus = p.family.contains('시트러스');
  final finalSpots = [
    ...spots,
    if (citrus && !spots.any((s) => s.bodyParts.contains(BodyPart.clothes)))
      const SprayGuideSpot(label: '옷', bodyParts: [BodyPart.clothes], isExtra: true),
  ];

  return SprayGuide(
    min: min,
    max: max,
    spots: finalSpots,
    note: citrus
        ? tr(
            '$note 시트러스 계열은 옷에 1회 더하면 오래가요.',
            '$note Citrus scents last longer with one extra spray on clothes.',
            '$note シトラス系は服に1回足すと長持ちします。',
          )
        : note,
  );
}

/// 내 기록으로 본 이 향수 사용 습관.
class PersonalStat {
  const PersonalStat({required this.count, required this.avgTotal, this.topPart});

  final int count;
  final double avgTotal;
  final BodyPart? topPart;
}

PersonalStat personalStatFor(String perfumeId, List<SprayLog> logs) {
  final mine = [
    for (final l in logs)
      if (l.totalFor(perfumeId) > 0) l,
  ];
  if (mine.isEmpty) return const PersonalStat(count: 0, avgTotal: 0);

  // 레이어링 기록이면 이 향수가 뿌려진 부위·횟수만 셉니다.
  final sum = mine.fold<int>(0, (s, l) => s + l.totalFor(perfumeId));
  final byPart = <BodyPart, int>{};
  for (final l in mine) {
    l.pointsFor(perfumeId).forEach((part, n) => byPart[part] = (byPart[part] ?? 0) + n);
  }
  BodyPart? top;
  var best = 0;
  for (final e in byPart.entries) {
    if (e.value > best) {
      best = e.value;
      top = e.key;
    }
  }
  return PersonalStat(count: mine.length, avgTotal: sum / mine.length, topPart: top);
}
