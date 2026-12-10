import 'dart:typed_data';

import 'avatar_checks.dart';

/// 기준 마네킹 규격과 신체 구역 지도.
///
/// 마네킹은 여/남 × 앞/뒤 4장뿐이고(`tool/avatar/mannequin/source_*.png`), 모든 피부톤 베이스·의상·헤어가
/// 이 4장의 윤곽을 기준으로 만들어집니다. 관절 높이(y)는 마네킹의 줄별 폭을 재서 정했습니다.
/// 구역 경계는 관절 근처에서 몇 px 오차가 있어도 되도록, 덮임 검사에서는 구역을 안쪽으로 줄여 씁니다.

enum Zone {
  head(1, 0xFFE57373),
  neck(2, 0xFFFFB74D),
  torso(3, 0xFFFFF176),
  pelvis(4, 0xFFAED581),
  upperArm(5, 0xFF4DB6AC),
  forearm(6, 0xFF4FC3F7),
  hand(7, 0xFF7986CB),
  thigh(8, 0xFFBA68C8),
  shin(9, 0xFFF06292),
  foot(10, 0xFF8D6E63);

  const Zone(this.code, this.color);

  /// 구역 지도 PNG에서 쓰는 번호(빨강 채널에 기록).
  final int code;

  /// 미리보기 색.
  final int color;
}

/// 한 마네킹의 관절 높이(y, 512×1024 캔버스 기준).
/// 2026-12-10에 민머리 마네킹에서 다시 쟀습니다: 겨드랑이 = 팔이 몸통과 처음 떨어지는 줄, 사타구니 = 가운데(x 256)가
/// 처음 비는 줄, 손목·발목 = 팔·다리 폭이 가장 좁은 곳, 팔꿈치 = 위팔이 가늘어진 곳과 아래팔이 굵어지는 곳의
/// 가운데, 허리 = 몸통 폭이 가장 좁은 곳(남자는 거의 일자라 배꼽 쪽으로 조금 내림).
class Mannequin {
  const Mannequin({
    required this.id,
    required this.chin,
    required this.shoulder,
    required this.armpit,
    required this.elbow,
    required this.wrist,
    required this.waist,
    required this.crotch,
    required this.knee,
    required this.ankle,
  });

  /// `female_front` 같은 이름. 원본은 `tool/avatar/mannequin/source_<id>.png`.
  final String id;
  final int chin;
  final int shoulder;

  /// 팔과 몸통이 처음 떨어지는 높이.
  final int armpit;
  final int elbow;
  final int wrist;
  final int waist;

  /// 두 다리가 처음 떨어지는 높이.
  final int crotch;
  final int knee;
  final int ankle;

  static const femaleFront = Mannequin(
    id: 'female_front',
    chin: 162,
    shoulder: 222,
    armpit: 324,
    elbow: 385,
    wrist: 497,
    waist: 378,
    crotch: 523,
    knee: 713,
    ankle: 885,
  );

  static const femaleBack = Mannequin(
    id: 'female_back',
    chin: 165,
    shoulder: 225,
    armpit: 321,
    elbow: 390,
    wrist: 503,
    waist: 380,
    crotch: 530,
    knee: 728,
    ankle: 908,
  );

  static const maleFront = Mannequin(
    id: 'male_front',
    chin: 170,
    shoulder: 205,
    armpit: 336,
    elbow: 390,
    wrist: 500,
    waist: 395,
    crotch: 535,
    knee: 720,
    ankle: 878,
  );

  static const maleBack = Mannequin(
    id: 'male_back',
    chin: 170,
    shoulder: 205,
    armpit: 341,
    elbow: 392,
    wrist: 505,
    waist: 400,
    crotch: 546,
    knee: 730,
    ankle: 905,
  );

  static const all = [femaleFront, femaleBack, maleFront, maleBack];

  static Mannequin of({required bool male, required bool back}) =>
      male ? (back ? maleBack : maleFront) : (back ? femaleBack : femaleFront);
}

/// 손목에서 손끝까지의 길이(px). 이보다 아래는 팔로 보지 않습니다.
const handLength = 85;

/// 마네킹 윤곽과 관절 높이로 픽셀마다 구역을 정합니다(0 = 몸 밖).
///
/// - 팔: 겨드랑이 아래에서는 몸통과 떨어진 덩어리, 위에서는 겨드랑이 높이의 몸통 가장자리 바깥.
/// - 다리: 사타구니 아래의 두 덩어리. 손이 허벅지 옆에 붙어 있어도 팔 덩어리로 따라갑니다.
Uint8List zoneMap(Rgba body, Mannequin m) {
  final w = body.width, h = body.height;
  final zones = Uint8List(w * h);

  // 겨드랑이 높이에서 몸통(가운데 덩어리)의 좌우 끝.
  final mid = w ~/ 2;
  final torsoRun = _runAt(body, m.armpit + 2, mid);
  final torsoL = torsoRun?.$1 ?? mid - 60;
  final torsoR = torsoRun?.$2 ?? mid + 60;

  // 겨드랑이 아래: 줄마다 덩어리를 이어 가며 팔/몸통을 구분합니다.
  // 앞 줄의 팔 범위와 겹치는 덩어리는 팔(손 포함), 나머지는 몸통·다리.
  var leftArm = (0, torsoL - 1);
  var rightArm = (torsoR + 1, w - 1);
  for (var y = 0; y < h; y++) {
    final runs = _runs(body, y);
    if (y < m.armpit) {
      for (final (a, b) in runs) {
        for (var x = a; x <= b; x++) {
          zones[y * w + x] = _upperZone(m, y, x, torsoL, torsoR).code;
        }
      }
      continue;
    }
    (int, int)? nextLeft, nextRight;
    // 손끝 아래로는 팔이 없습니다(손이 허벅지에 붙어도 다리를 팔로 따라가지 않게).
    final armsHere = y < m.wrist + handLength;
    for (final (a, b) in runs) {
      var bodyFrom = a, bodyTo = b;
      final armZone = y < m.elbow ? Zone.upperArm : (y < m.wrist ? Zone.forearm : Zone.hand);
      // 왼팔: 앞 줄 팔 범위와 겹치는 덩어리. 허벅지와 붙어 한 덩어리면 앞 줄 팔 끝에서 자릅니다.
      if (armsHere && a < torsoL && a <= leftArm.$2 + 2 && b >= leftArm.$1 - 2) {
        final end = b < leftArm.$2 + 2 ? b : leftArm.$2 + 2;
        for (var x = a; x <= end; x++) {
          zones[y * w + x] = armZone.code;
        }
        nextLeft = nextLeft == null ? (a, end) : (nextLeft.$1, end);
        bodyFrom = end + 1;
      }
      if (armsHere && b > torsoR && b >= rightArm.$1 - 2 && a <= rightArm.$2 + 2) {
        final start = a > rightArm.$1 - 2 ? a : rightArm.$1 - 2;
        final from = start > bodyFrom ? start : bodyFrom;
        for (var x = from; x <= b; x++) {
          zones[y * w + x] = armZone.code;
        }
        nextRight = nextRight == null ? (from, b) : (nextRight.$1 < from ? nextRight.$1 : from, b);
        bodyTo = from - 1;
      }
      for (var x = bodyFrom; x <= bodyTo; x++) {
        final Zone zone;
        if (y < m.waist) {
          zone = Zone.torso;
        } else if (y < m.crotch) {
          zone = Zone.pelvis;
        } else if (y < m.knee) {
          zone = Zone.thigh;
        } else if (y < m.ankle) {
          zone = Zone.shin;
        } else {
          zone = Zone.foot;
        }
        zones[y * w + x] = zone.code;
      }
    }
    if (nextLeft != null) leftArm = nextLeft;
    if (nextRight != null) rightArm = nextRight;
  }
  return zones;
}

Zone _upperZone(Mannequin m, int y, int x, int torsoL, int torsoR) {
  if (y < m.chin) return Zone.head;
  if (y < m.shoulder) return Zone.neck;
  if (x < torsoL || x > torsoR) return Zone.upperArm;
  return Zone.torso;
}

List<(int, int)> _runs(Rgba img, int y) {
  final out = <(int, int)>[];
  int? s;
  for (var x = 0; x < img.width; x++) {
    final on = img.on(x, y);
    if (on && s == null) s = x;
    if (!on && s != null) {
      out.add((s, x - 1));
      s = null;
    }
  }
  if (s != null) out.add((s, img.width - 1));
  return out;
}

(int, int)? _runAt(Rgba img, int y, int x) {
  for (final r in _runs(img, y)) {
    if (r.$1 <= x && x <= r.$2) return r;
  }
  return null;
}

/// 구역을 [inset]px 안쪽으로 줄인 픽셀 목록(가장자리 흐림·관절 경계 오차를 빼고 재기 위함).
List<int> zonePixels(Uint8List zones, int width, Zone zone, {int inset = 3}) {
  final h = zones.length ~/ width;
  final out = <int>[];
  for (var y = inset; y < h - inset; y++) {
    for (var x = inset; x < width - inset; x++) {
      final i = y * width + x;
      if (zones[i] != zone.code) continue;
      var inside = true;
      for (final (dx, dy) in [(inset, 0), (-inset, 0), (0, inset), (0, -inset)]) {
        if (zones[(y + dy) * width + x + dx] != zone.code) {
          inside = false;
          break;
        }
      }
      if (inside) out.add(i);
    }
  }
  return out;
}

/// 의상이 선언한 구역을 얼마나 덮는지(0~1). 덮지 못한 픽셀은 [misses]에 담습니다.
double zoneCoverage(Uint8List zones, Rgba garment, Zone zone, {List<(int, int)>? misses}) {
  final px = zonePixels(zones, garment.width, zone);
  if (px.isEmpty) return 1;
  var covered = 0;
  for (final i in px) {
    if (garment.bytes[i * 4 + 3] > 128) {
      covered++;
    } else {
      misses?.add((i % garment.width, i ~/ garment.width));
    }
  }
  return covered / px.length;
}

/// 의상 규칙: 옷마다 어느 구역을 얼마 이상 덮어야 하는지(앞·뒤 같은 규칙).
/// `tool/avatar/garment_covers.json`에 있습니다. 의상 맞춤 도구(`GARMENT_STEP=covers`)가 고친 옷이 앞·뒤
/// 모두에서 95% 이상 덮는 구역을 '지금 비율 − 0.2%'로 적어 둡니다. 새 의상은 이 파일에 먼저 적습니다.
/// 맨살이 보이는 신발(샌들)은 발을 덮는 구역에 넣지 않고 신발 그림 안에 발을 함께 그립니다.
const garmentCoversPath = 'tool/avatar/garment_covers.json';

/// 헤어가 덮어야 하는 두피의 아래 끝(y). 앞모습은 이마선, 뒷모습은 귀 높이쯤.
/// 이 위의 민머리(`tool/avatar/mannequin/bald_*.png`) 머리 픽셀은 어떤 헤어든 덮어야 합니다.
int scalpBottom(Mannequin m) => switch (m.id) {
  'female_front' => 80,
  'male_front' => 88,
  _ => m.chin - 25,
};

/// 두피 픽셀(민머리 마네킹 기준, 가장자리 2px 안쪽).
List<int> scalpPixels(Rgba bald, Mannequin m) {
  final zones = zoneMap(bald, m);
  final bottom = scalpBottom(m);
  return [
    for (final i in zonePixels(zones, bald.width, Zone.head, inset: 2))
      if (i ~/ bald.width < bottom) i,
  ];
}

/// 헤어가 두피를 덮어야 하는 비율.
const scalpCoverageMin = 0.97;

/// 반드시 가려야 하는 자리: 원래 마네킹(`source_*.png`)에 흰 속옷이 그려져 있던 곳.
/// 민머리 베이스에는 속옷이 없으므로, 어떤 의상이든 이 자리를 빈틈없이 덮어야 합니다.
/// 흰색(가장 어두운 채널 ≥ 215, r−b ≤ 14)이면서 목 아래인 픽셀을 모으고, 400px보다 작은 조각
/// (눈 흰자·하이라이트)은 버린 뒤, 가장자리 2px을 깎아 윤곽 번짐은 봐줍니다.
List<int> modestyPixels(Rgba source, Mannequin m) {
  final w = source.width, h = source.height;
  final white = Uint8List(w * h);
  for (var y = m.chin + 30; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (source.a(x, y) <= 128) continue;
      final r = source.r(x, y), g = source.g(x, y), b = source.b(x, y);
      final lo = r < g ? (r < b ? r : b) : (g < b ? g : b);
      if (lo >= 215 && r - b <= 14) white[y * w + x] = 1;
    }
  }
  // 작은 조각 버리기
  final seen = Uint8List(w * h);
  for (var s = 0; s < w * h; s++) {
    if (white[s] == 0 || seen[s] == 1) continue;
    final comp = [s];
    seen[s] = 1;
    for (var k = 0; k < comp.length; k++) {
      final x = comp[k] % w, y = comp[k] ~/ w;
      for (final (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]) {
        if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
        final j = ny * w + nx;
        if (white[j] == 0 || seen[j] == 1) continue;
        seen[j] = 1;
        comp.add(j);
      }
    }
    if (comp.length < 400) {
      for (final i in comp) {
        white[i] = 0;
      }
    }
  }
  // 가장자리 2px 깎기
  var cur = white;
  for (var step = 0; step < 2; step++) {
    final next = Uint8List.fromList(cur);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        if (cur[i] == 1 &&
            (cur[i - 1] == 0 || cur[i + 1] == 0 || cur[i - w] == 0 || cur[i + w] == 0)) {
          next[i] = 0;
        }
      }
    }
    cur = next;
  }
  return [
    for (var i = 0; i < w * h; i++)
      if (cur[i] == 1) i,
  ];
}

/// 반드시 가려야 하는 자리 중 의상이 덮지 않은 픽셀 수가 이보다 많으면 탈락.
const modestyExposedMax = 20;

/// 손 구역을 [grow]px 넓힌 픽셀(소매 끝에서 손·손목이 나오는 자리). 맨살 띠 검사에서 뺍니다.
Set<int> handPixels(Uint8List zones, int width, {int grow = 6}) {
  final h = zones.length ~/ width;
  var m = Uint8List(zones.length);
  for (var i = 0; i < zones.length; i++) {
    if (zones[i] == Zone.hand.code) m[i] = 1;
  }
  for (var step = 0; step < grow; step++) {
    final next = Uint8List.fromList(m);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < width - 1; x++) {
        final i = y * width + x;
        if (m[i] == 0 &&
            (m[i - 1] == 1 || m[i + 1] == 1 || m[i - width] == 1 || m[i + width] == 1)) {
          next[i] = 1;
        }
      }
    }
    m = next;
  }
  return {
    for (var i = 0; i < m.length; i++)
      if (m[i] == 1) i,
  };
}

/// 어깨 자리: 겨드랑이 + 8 위의 위팔 구역. 민소매 옷이면 맨살이 드러나는 게 디자인이라
/// "맨살 삐져나옴"에서 세지 않습니다.
Set<int> shoulderCapPixels(Uint8List zones, int width, Mannequin m) {
  final bottom = m.armpit + 8;
  return {
    for (var i = 0; i < zones.length && i ~/ width <= bottom; i++)
      if (zones[i] == Zone.upperArm.code) i,
  };
}

/// 검사기가 잡았지만 눈으로 확인해 디자인으로 판정한 항목. views: "<의상>_<front|back>" → {문제 앞부분: 이유},
/// pairs: "<의상>" → 앞뒤 윤곽 차이가 괜찮은 이유. 새 의상을 넣을 때 탈락 항목을 직접 보고 판정해 적습니다.
const garmentCheckExceptionsPath = 'tool/avatar/garment_check_exceptions.json';

/// 색 바꾸기 레이어를 자동 판정 대신 정해서 나눌 의상. "<의상>" → {onePiece, split(앞 줄), backSplit,
/// maxRow, backMaxRow(이 줄부터 아래는 바꾸지 않음: 바지와 색이 같은 신발)}. 앱 화면에서 확인해 정합니다.
const garmentTintOverridesPath = 'tool/avatar/garment_tint_overrides.json';
