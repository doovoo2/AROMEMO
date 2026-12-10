import 'dart:typed_data';

/// 아바타 에셋 검사기: 그림 한 장(RGBA)을 규격에 대고 재는 함수 모음.
///
/// 모든 조합을 사람이 보는 대신, 에셋 하나하나가 규격을 지키는지 잽니다.
/// 기준판(마네킹)이 하나로 고정돼 있으면 에셋 하나만 통과하면 모든 조합이 보장됩니다.
/// 판정 기준은 [AvatarCheckLimits]에 모아 두었습니다.

/// 가로·세로와 RGBA 바이트.
class Rgba {
  Rgba(this.width, this.height, this.bytes);

  final int width;
  final int height;
  final Uint8List bytes;

  int a(int x, int y) => bytes[(y * width + x) * 4 + 3];
  int r(int x, int y) => bytes[(y * width + x) * 4];
  int g(int x, int y) => bytes[(y * width + x) * 4 + 1];
  int b(int x, int y) => bytes[(y * width + x) * 4 + 2];

  bool on(int x, int y, [int t = 128]) => a(x, y) > t;
}

/// 판정 기준. 값을 바꾸면 결과도 바뀌니, 바꿀 때는 이유를 적어 두세요.
class AvatarCheckLimits {
  static const width = 512;
  static const height = 1024;

  /// 초록·마젠타 크로마키 잔여 픽셀 허용 수.
  static const chroma = 0;

  /// 피부·머리카락에 섞인 초록 기운 픽셀 허용 수(크로마키 번짐).
  static const greenSpill = 30;

  /// 완전히 평평한 흰 덩어리 픽셀 허용 수(크로마키 제거 뒤 메운 흰 구멍).
  static const flatWhite = 300;

  /// 테두리 가운데 흰 테두리(잘라낸 흔적) 비율 허용치.
  static const whiteRim = 0.10;

  /// 앞면 윤곽과 뒷면 윤곽(좌우 반전)의 겹침 최소치.
  static const mirrorIoU = 0.88;

  /// 같은 성별·방향 베이스끼리 윤곽 차이 허용 픽셀 수(가장자리 흐림 정도만 허용).
  static const baseMismatch = 200;

  /// 옷 구멍으로 비치는 흰 속옷 픽셀 허용 수.
  static const underwear = 50;

  /// 옷 가장자리 옆으로 삐져나온 맨살 픽셀 허용 수.
  static const sliver = 40;

  /// 삐져나옴으로 보는 맨살 조각의 최대 폭(px). 이보다 넓으면 원래 드러나는 팔·다리입니다.
  static const sliverMaxRun = 12;

  /// 색 바꾸기 레이어가 옷 밖으로 나간 비율 허용치.
  static const tintOutside = 0.05;

  /// 헤어 그림에서 허리 아래([hairMaxY]보다 아래)에 있어도 되는 픽셀 수. 넘으면 몸이 같이 들어 있다는 뜻입니다.
  static const hairBelowWaist = 300;
  static const hairMaxY = 640;

  /// 헤어와 헤어 색 바꾸기 마스크의 겹침 최소치.
  static const hairMaskIoU = 0.97;
}

bool sizeOk(Rgba img) =>
    img.width == AvatarCheckLimits.width && img.height == AvatarCheckLimits.height;

/// 캔버스 가장자리에 닿은 불투명 픽셀 수(그림이 잘렸다는 뜻).
int edgeTouch(Rgba img) {
  var n = 0;
  for (var x = 0; x < img.width; x++) {
    if (img.on(x, 0)) n++;
    if (img.on(x, img.height - 1)) n++;
  }
  for (var y = 1; y < img.height - 1; y++) {
    if (img.on(0, y)) n++;
    if (img.on(img.width - 1, y)) n++;
  }
  return n;
}

/// 순수한 크로마키 색(네온 초록 #00FF00, 네온 마젠타 #FF00FF 계열) 픽셀 수.
int chromaPixels(Rgba img) {
  var n = 0;
  for (var y = 0; y < img.height; y++) {
    for (var x = 0; x < img.width; x++) {
      if (img.a(x, y) <= 64) continue;
      final r = img.r(x, y), g = img.g(x, y), b = img.b(x, y);
      final green = g >= 150 && g - r >= 90 && g - b >= 90;
      final magenta = r >= 150 && b >= 150 && g <= 90 && r - g >= 90 && b - g >= 90;
      if (green || magenta) n++;
    }
  }
  return n;
}

/// 초록 기운이 도는 픽셀 수. 피부·머리카락(갈색·금발·검정)은 빨강이 초록보다 뚜렷하게 강해서,
/// 초록이 빨강만큼 올라오고 파랑보다 확연히 강하면(올리브·연두) 크로마키가 번진 자국입니다.
/// 옷에는 쓰지 않습니다(초록 옷이 있음). 색은 미리 곱하지 않은 값(straight RGBA)으로 줘야 합니다.
int greenSpill(Rgba img, {List<(int, int)>? hits}) {
  var n = 0;
  for (var y = 0; y < img.height; y++) {
    for (var x = 0; x < img.width; x++) {
      if (img.a(x, y) <= 64) continue;
      final r = img.r(x, y), g = img.g(x, y), b = img.b(x, y);
      if (g >= r - 3 && g - b > 20) {
        n++;
        hits?.add((x, y));
      }
    }
  }
  return n;
}

bool _flatWhiteAt(Rgba img, int x, int y) {
  if (img.a(x, y) != 255) return false;
  return img.r(x, y) >= 250 && img.g(x, y) >= 250 && img.b(x, y) >= 250;
}

/// 5×5 주변까지 모두 완전 불투명 순백인 픽셀 수. 수채화 천에는 결이 있어 이런 곳이 거의 없습니다.
int flatWhite(Rgba img, {List<(int, int)>? hits}) {
  var n = 0;
  for (var y = 2; y < img.height - 2; y++) {
    for (var x = 2; x < img.width - 2; x++) {
      if (!_flatWhiteAt(img, x, y)) continue;
      var all = true;
      for (var dy = -2; dy <= 2 && all; dy++) {
        for (var dx = -2; dx <= 2; dx++) {
          if (!_flatWhiteAt(img, x + dx, y + dy)) {
            all = false;
            break;
          }
        }
      }
      if (all) {
        n++;
        hits?.add((x, y));
      }
    }
  }
  return n;
}

/// 테두리 픽셀 가운데 흰색에 가까운 비율. 손그림 외곽은 잉크 선이라 어두워야 합니다.
/// 흰 테두리는 배경과 함께 잘라낸 흔적(헤어 귀 옆 흰 틈 등)입니다.
double whiteRim(Rgba img, {List<(int, int)>? hits}) {
  var rim = 0, white = 0;
  for (var y = 1; y < img.height - 1; y++) {
    for (var x = 1; x < img.width - 1; x++) {
      if (!img.on(x, y)) continue;
      final edge = !img.on(x - 1, y) || !img.on(x + 1, y) || !img.on(x, y - 1) || !img.on(x, y + 1);
      if (!edge) continue;
      rim++;
      final r = img.r(x, y), g = img.g(x, y), b = img.b(x, y);
      final lo = [r, g, b].reduce((p, q) => p < q ? p : q);
      final hi = [r, g, b].reduce((p, q) => p > q ? p : q);
      if (lo >= 225 && hi - lo <= 20) {
        white++;
        hits?.add((x, y));
      }
    }
  }
  return rim == 0 ? 0 : white / rim;
}

/// 줄마다 첫 불투명 픽셀부터 마지막까지 채운 윤곽(구멍·다리 사이를 메운 겉모양).
List<(int, int)?> silhouette(Rgba img, {bool mirror = false}) => [
  for (var y = 0; y < img.height; y++) _span(img, y, mirror),
];

(int, int)? _span(Rgba img, int y, bool mirror) {
  int? first, last;
  for (var x = 0; x < img.width; x++) {
    if (img.on(x, y)) {
      first ??= x;
      last = x;
    }
  }
  if (first == null) return null;
  if (!mirror) return (first, last!);
  return (img.width - 1 - last!, img.width - 1 - first);
}

/// 두 윤곽의 겹침(IoU). 뒷면은 좌우 반전해서 앞면과 비교합니다.
double silhouetteIoU(List<(int, int)?> a, List<(int, int)?> b) {
  var inter = 0, union = 0;
  for (var y = 0; y < a.length; y++) {
    final p = a[y], q = b[y];
    if (p == null && q == null) continue;
    if (p == null || q == null) {
      final s = (p ?? q)!;
      union += s.$2 - s.$1 + 1;
      continue;
    }
    final lo = p.$1 > q.$1 ? p.$1 : q.$1;
    final hi = p.$2 < q.$2 ? p.$2 : q.$2;
    if (hi >= lo) inter += hi - lo + 1;
    final ulo = p.$1 < q.$1 ? p.$1 : q.$1;
    final uhi = p.$2 > q.$2 ? p.$2 : q.$2;
    union += uhi - ulo + 1;
  }
  return union == 0 ? 1 : inter / union;
}

/// 두 그림의 불투명 영역이 다른 픽셀 수(베이스끼리 같은 마네킹인지).
int alphaMismatch(Rgba a, Rgba b) {
  var n = 0;
  for (var i = 3; i < a.bytes.length; i += 4) {
    if ((a.bytes[i] > 128) != (b.bytes[i] > 128)) n++;
  }
  return n;
}

/// 두 그림의 불투명 영역 겹침(IoU).
double alphaIoU(Rgba a, Rgba b) {
  var inter = 0, union = 0;
  for (var i = 3; i < a.bytes.length; i += 4) {
    final p = a.bytes[i] > 128, q = b.bytes[i] > 128;
    if (p || q) union++;
    if (p && q) inter++;
  }
  return union == 0 ? 1 : inter / union;
}

/// 옷 가장자리 옆으로 삐져나온 맨살 조각.
///
/// 옷이 덮지 못한 베이스 몸 픽셀이 가로(또는 세로)로 [AvatarCheckLimits.sliverMaxRun] 이하의 얇은 조각이고,
/// 한쪽은 옷, 반대쪽은 빈 배경에 닿아 있으면 "옷 옆으로 비친 팔·발가락"으로 봅니다.
/// 원래 드러나는 팔·다리는 폭이 넓어서, 샌들 끈 사이 맨살은 양쪽이 옷이라서 제외됩니다.
int slivers(Rgba base, Rgba garment, {List<(int, int)>? hits}) {
  final maxRun = AvatarCheckLimits.sliverMaxRun;
  final w = base.width, h = base.height;
  bool skin(int x, int y) => base.on(x, y) && !garment.on(x, y);
  final marked = <int>{};

  // 가로 조각
  for (var y = 0; y < h; y++) {
    var x = 0;
    while (x < w) {
      if (!skin(x, y)) {
        x++;
        continue;
      }
      final start = x;
      while (x < w && skin(x, y)) {
        x++;
      }
      final end = x - 1;
      if (end - start + 1 > maxRun) continue;
      final left = start > 0
          ? (garment.on(start - 1, y) ? 'g' : (base.on(start - 1, y) ? 's' : 'bg'))
          : 'bg';
      final right = end < w - 1
          ? (garment.on(end + 1, y) ? 'g' : (base.on(end + 1, y) ? 's' : 'bg'))
          : 'bg';
      if ((left == 'g' && right == 'bg') || (left == 'bg' && right == 'g')) {
        for (var i = start; i <= end; i++) {
          marked.add(y * w + i);
        }
      }
    }
  }
  // 세로 조각(구두 앞코 아래로 나온 발가락 등)
  for (var x = 0; x < w; x++) {
    var y = 0;
    while (y < h) {
      if (!skin(x, y)) {
        y++;
        continue;
      }
      final start = y;
      while (y < h && skin(x, y)) {
        y++;
      }
      final end = y - 1;
      if (end - start + 1 > maxRun) continue;
      final top = start > 0
          ? (garment.on(x, start - 1) ? 'g' : (base.on(x, start - 1) ? 's' : 'bg'))
          : 'bg';
      final bottom = end < h - 1
          ? (garment.on(x, end + 1) ? 'g' : (base.on(x, end + 1) ? 's' : 'bg'))
          : 'bg';
      if (top == 'g' && bottom == 'bg') {
        for (var i = start; i <= end; i++) {
          marked.add(i * w + x);
        }
      }
    }
  }
  if (hits != null) {
    for (final i in marked) {
      hits.add((i % w, i ~/ w));
    }
  }
  return marked.length;
}

/// 색 바꾸기 레이어(상의·하의 마스크)가 옷 밖으로 나간 비율.
double tintOutside(Rgba tint, Rgba garment) {
  var total = 0, outside = 0;
  for (var i = 3; i < tint.bytes.length; i += 4) {
    if (tint.bytes[i] <= 128) continue;
    total++;
    if (garment.bytes[i] <= 128) outside++;
  }
  return total == 0 ? 0 : outside / total;
}

/// [fromY] 줄부터 아래에 있는 불투명 픽셀 수(헤어 파일에 몸이 함께 들어 있는지).
int opaqueBelow(Rgba img, int fromY) {
  var n = 0;
  for (var y = fromY; y < img.height; y++) {
    for (var x = 0; x < img.width; x++) {
      if (img.on(x, y)) n++;
    }
  }
  return n;
}

/// 옷에 뚫린 구멍으로 베이스의 흰 속옷이 비치는 픽셀 수.
///
/// 지금 베이스 몸에는 흰 속옷이 그려져 있어서, 옷 안쪽이 투명하게 뚫려 있으면 흰 띠로 보입니다.
/// 머리(눈 흰자 등)는 빼고 [fromY] 줄 아래만 셉니다.
int underwearShowing(Rgba base, Rgba garment, {int fromY = 250, List<(int, int)>? hits}) {
  var n = 0;
  for (var y = fromY; y < base.height; y++) {
    for (var x = 0; x < base.width; x++) {
      if (!base.on(x, y) || garment.on(x, y)) continue;
      final r = base.r(x, y), g = base.g(x, y), b = base.b(x, y);
      if (r >= 235 && g >= 235 && b >= 235) {
        n++;
        hits?.add((x, y));
      }
    }
  }
  return n;
}

/// 곧은(straight) RGBA를 미리 곱한(premultiplied) RGBA로 바꿉니다.
/// `ui.ImageDescriptor.raw`는 픽셀을 미리 곱한 값으로 받아들이므로, 곧은 값을 그대로 넘기면
/// 반투명 픽셀이 1/알파 배만큼 밝아집니다(예: (100,50,20,a128) → (199,100,40)). 쓰기 전에 꼭 거칩니다.
Uint8List premultiplied(Uint8List straight) {
  final out = Uint8List.fromList(straight);
  for (var i = 0; i < out.length; i += 4) {
    final a = out[i + 3];
    if (a == 255) continue;
    out
      ..[i] = (out[i] * a / 255).round()
      ..[i + 1] = (out[i + 1] * a / 255).round()
      ..[i + 2] = (out[i + 2] * a / 255).round();
  }
  return out;
}
