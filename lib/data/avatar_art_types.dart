/// 계절(날씨 추천에 씁니다).
enum LookSeason { spring, summer, fall, winter }

/// 피부 한 단계의 색 표. [ramp]는 어두운 곳에서 밝은 곳까지 일곱 점의 Lab(L, a, b 차례)입니다.
class ToneArt {
  const ToneArt({required this.ramp, required this.hand});
  final List<double> ramp;
  final List<double> hand;
}

/// 머리 그림 한 장(얼굴 + 머리 모양)에 딸린 숫자. 앱이 피부·머리 색을 바꿀 때 씁니다.
class HeadArt {
  const HeadArt({
    required this.skin,
    required this.hair,
    required this.ramp,
    required this.hand,
    required this.neck,
    required this.hairLab,
    required this.eyes,
  });

  /// 그린 그대로의 피부 단계와 머리 색 번호. 같은 번호를 고르면 그림을 그대로 씁니다.
  /// 뒷모습은 얼굴이 없어 피부가 -1이고, 언제나 고른 피부 단계의 색 표로 맞춥니다.
  final int skin;
  final int hair;

  final List<double> ramp;

  /// 손·목 한가운데 살색(Lab). 옷 그림의 손과 목을 얼굴에 맞춥니다.
  final List<double>? hand;
  final List<double>? neck;

  /// 머리카락(히잡이면 천)의 가운데 색.
  final List<double> hairLab;

  /// 두 눈의 가운데(왼쪽 x, y, 오른쪽 x, y). 안경 자리입니다. 뒷모습은 비어 있습니다.
  final List<double> eyes;
}

/// 옷 그림 한 장에 딸린 숫자.
class OutfitArt {
  const OutfitArt({
    required this.seasons,
    required this.top,
    required this.bottom,
    required this.ramp,
    required this.hand,
    required this.neck,
    required this.topLab,
    required this.bottomLab,
    required this.over,
  });

  final Set<LookSeason> seasons;

  /// 그린 그대로의 상의·하의에 가장 가까운 색 번호(스티커·향 어울림에 씁니다).
  final int top;
  final int bottom;

  final List<double> ramp;
  final List<double>? hand;
  final List<double>? neck;

  /// 색을 바꿀 수 있는 상의(원피스면 옷 전체)·하의의 가운데 색. 없으면 null.
  final List<double>? topLab;
  final List<double>? bottomLab;

  /// 턱 앞으로 올라오는 목도리 같은 천이 따로 있는지.
  final bool over;
}

/// 뒷모습 한 벌. 머리와 몸을 한 그림에서 떼었으므로 언제나 둘을 함께 씁니다.
typedef BackArt = ({OutfitArt outfit, HeadArt head});
