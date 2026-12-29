import 'dart:math' as math;
import 'dart:typed_data';

/// 아바타 그림 합치기: 옷 그림 위에 머리 그림을 얹고, 고른 피부·머리·옷 색을 입힙니다.
///
/// 계산은 Lab 색 공간에서 합니다. 밝기 차이(주름·붓 자국·선)는 남기고 색만 옮기므로 새 그림이 필요 없습니다.
/// 아바타 작업 폴더의 `app/engine.py`와 같은 식이고, 거기서 고친 값은 여기에도 옮겨야 합니다.

/// 옷 그림의 크기(1:2). 줄인 그림도 이 비율을 지킵니다.
const avatarArtWidth = 608;

/// 옷 그림 안에서 머리 그림이 놓이는 왼쪽 자리와 머리 그림의 폭(위쪽은 같은 줄에서 시작).
const avatarHeadLeft = 136;
const avatarHeadWidth = 336;

/// 풀어 놓은 그림(straight RGBA).
class RawArt {
  const RawArt(this.rgba, this.width, this.height);
  final Uint8List rgba;
  final int width;
  final int height;
}

/// 피부색 옮기기: [from] 표의 색을 [to] 표의 색으로.
class ToneShift {
  const ToneShift(this.from, this.to);
  final List<double> from;
  final List<double> to;
}

/// 색 바꾸기: 가운데 색이 [from]인 곳을 [to]로(둘 다 Lab).
class DyeShift {
  const DyeShift(this.from, this.to, {this.hair = false});
  final List<double> from;
  final List<double> to;
  final bool hair;
}

/// 안경. [eyes]는 머리 그림 위 두 눈의 가운데(왼쪽 x, y, 오른쪽 x, y).
class Glasses {
  const Glasses(this.eyes, {required this.round, this.color = 0x3B2A24});
  final List<double> eyes;

  /// 얇은 금속 동그라미테면 true, 도톰한 뿔테면 false.
  final bool round;

  /// 테의 색(0xRRGGBB).
  final int color;
}

/// 한 장을 만드는 데 필요한 모든 것(다른 isolate로 보낼 수 있는 값만).
class ComposeJob {
  const ComposeJob({
    required this.body,
    required this.bodyMask,
    this.over,
    required this.head,
    required this.headMask,
    this.beard,
    this.beardMask,
    required this.bodyTone,
    this.handShift,
    this.neckShift,
    this.headTone,
    this.hair,
    this.top,
    this.bottom,
    this.glasses,
  });

  final RawArt body;

  /// R 살, G 상의, B 하의.
  final RawArt bodyMask;

  /// 턱 앞의 목도리.
  final RawArt? over;
  final RawArt head;

  /// R 옷 위에 보이는 곳, G 머리카락, B 얼굴 살.
  final RawArt headMask;

  /// 머리 그림과 같은 틀의 수염(alpha가 세기)과, 그 자리에서 R이 살인 정도.
  final RawArt? beard;
  final RawArt? beardMask;

  final ToneShift bodyTone;

  /// 피부 표로 옮긴 뒤 손·가슴에 더하는 작은 차이(Lab).
  final List<double>? handShift;
  final List<double>? neckShift;
  final ToneShift? headTone;
  final DyeShift? hair;
  final DyeShift? top;
  final DyeShift? bottom;
  final Glasses? glasses;
}

/// [job]을 그려 premultiplied RGBA로 돌려줍니다(옷 그림과 같은 크기).
Uint8List composeAvatar(ComposeJob job) {
  final body = job.body, w = body.width, h = body.height, scale = w / avatarArtWidth;
  final px = Uint8List.fromList(body.rgba), mask = job.bodyMask.rgba;
  final lab = _Lab();
  final skin = _ToneTable(job.bodyTone);
  final top = job.top == null ? null : _DyeTable(job.top!);
  final bottom = job.bottom == null ? null : _DyeTable(job.bottom!);
  final hand = job.handShift, neck = job.neckShift;

  for (var y = 0, i = 0; y < h; y++) {
    // 손은 팔꿈치부터 서서히, 목은 가슴까지 서서히 맞춥니다(원본 그림의 줄 번호).
    final row = y / scale + 20;
    final handK = hand == null || row >= 720 ? 0.0 : _smooth(row, 430, 600);
    final neckK = neck == null ? 0.0 : 1 - _smooth(row, 300, 430);
    final dl = (hand?[0] ?? 0) * handK + (neck?[0] ?? 0) * neckK;
    final da = (hand?[1] ?? 0) * handK + (neck?[1] ?? 0) * neckK;
    final db = (hand?[2] ?? 0) * handK + (neck?[2] ?? 0) * neckK;
    for (var x = 0; x < w; x++, i += 4) {
      if (px[i + 3] == 0) continue;
      final ms = mask[i], mt = mask[i + 1], mb = mask[i + 2];
      if (top != null && mt > 7) top.apply(lab, px, i, mt / 255);
      if (bottom != null && mb > 7) bottom.apply(lab, px, i, mb / 255);
      if (ms > 7) skin.apply(lab, px, i, ms / 255, dl, da, db);
    }
  }

  final head = Uint8List.fromList(job.head.rgba);
  var headMask = job.headMask.rgba;
  if (job.beard case final beard? when job.beardMask != null) {
    headMask = Uint8List.fromList(headMask);
    _putBeard(beard.rgba, job.beardMask!.rgba, head, headMask);
  }
  final tone = job.headTone == null ? null : _ToneTable(job.headTone!);
  final hair = job.hair == null ? null : _DyeTable(job.hair!);
  if (tone != null || hair != null) {
    for (var i = 0; i < head.length; i += 4) {
      if (head[i + 3] == 0) continue;
      final mh = headMask[i + 1], mk = headMask[i + 2];
      if (tone != null && mk > 7) tone.apply(lab, head, i, mk / 255, 0, 0, 0);
      if (hair != null && mh > 7) hair.apply(lab, head, i, mh / 255);
    }
  }

  if (job.glasses != null) _putGlasses(job.glasses!, head, headMask, job.head.width, scale);

  // 머리를 얹습니다. 옷이 있는 곳에서는 머리 그림의 앞쪽(얼굴·앞머리)만 옷 위로 올라옵니다.
  final out = Uint8List(px.length), over = job.over?.rgba;
  final hw = job.head.width, hh = job.head.height, left = (avatarHeadLeft * scale).round();
  for (var y = 0, i = 0; y < h; y++) {
    for (var x = 0; x < w; x++, i += 4) {
      final ab = px[i + 3] / 255;
      final hx = x - left;
      var ah = 0.0, j = 0;
      if (y < hh && hx >= 0 && hx < hw) {
        j = (y * hw + hx) * 4;
        ah = head[j + 3] / 255;
        if (ah > 0) {
          final cloth = ab * (1 - math.min(1.0, mask[i] / 255 * 1.3));
          var room = math.max(headMask[j] / 255, 1 - cloth);
          if (over != null) room *= 1 - over[i] / 255 * (1 - headMask[j + 1] / 255);
          ah *= room;
        }
      }
      final kb = ab * (1 - ah), a = ah + kb;
      if (a <= 0) continue;
      if (ah <= 0) {
        out[i] = (px[i] * kb + 0.5).toInt();
        out[i + 1] = (px[i + 1] * kb + 0.5).toInt();
        out[i + 2] = (px[i + 2] * kb + 0.5).toInt();
      } else {
        out[i] = (head[j] * ah + px[i] * kb + 0.5).toInt();
        out[i + 1] = (head[j + 1] * ah + px[i + 1] * kb + 0.5).toInt();
        out[i + 2] = (head[j + 2] * ah + px[i + 2] * kb + 0.5).toInt();
      }
      out[i + 3] = (a * 255 + 0.5).toInt();
    }
  }
  return out;
}

/// 턱에 수염을 얹습니다. 머리카락이 덮은 곳은 그대로 두고, 피부색이 수염까지 물들이지 않게 살 표시도 바꿉니다.
void _putBeard(Uint8List beard, Uint8List beardMask, Uint8List head, Uint8List mask) {
  for (var i = 0; i < head.length; i += 4) {
    if (beard[i + 3] == 0) continue;
    final k = beard[i + 3] / 255 * (1 - mask[i + 1] / 255);
    for (var c = 0; c < 3; c++) {
      head[i + c] = (head[i + c] + (beard[i + c] - head[i + c]) * k + 0.5).toInt();
    }
    mask[i + 2] = (mask[i + 2] + (beardMask[i] - mask[i + 2]) * k + 0.5).toInt();
  }
}

/// 두 눈에 맞춰 안경을 그립니다. 얼굴 위, 앞머리 아래에 놓입니다.
void _putGlasses(Glasses g, Uint8List head, Uint8List mask, int width, double scale) {
  final [lx, ly, rx, ry] = g.eyes;
  final cx = (lx + rx) / 2, cy = (ly + ry) / 2 + (g.round ? 1.5 : 2), gap = (rx - lx) / 2;
  final tilt = (ry - ly) / (rx - lx);
  final half = gap * (g.round ? 0.76 : 0.82), tall = gap * (g.round ? 0.74 : 0.62);
  final corner = g.round ? tall : tall * 0.5;
  final line = g.round ? 0.95 : 1.5; // 테 두께의 절반
  final red = (g.color >> 16) & 255, green = (g.color >> 8) & 255, blue = g.color & 255;
  final outer = gap + half;

  // 테까지의 거리(테 안쪽 유리는 음수). 가운데에서 좌우 대칭이라 한쪽만 셈합니다.
  double rim(double x, double y) {
    final qx = (x.abs() - gap).abs() - (half - corner), qy = y.abs() - (tall - corner);
    final ax = math.max(qx, 0.0), ay = math.max(qy, 0.0);
    return math.sqrt(ax * ax + ay * ay) + math.min(math.max(qx, qy), 0.0) - corner;
  }

  double frame(double x, double y) {
    var d = rim(x, y).abs();
    final side = x.abs(), inner = gap - half;
    // 콧등을 잇는 다리와 귀로 가는 다리.
    if (side < inner) {
      final u = side / inner;
      d = math.min(d, (y + tall * 0.34 + (1 - u * u) * 1.6).abs());
    } else if (side > outer && side < outer + 9) {
      d = math.min(d, (y + tall * 0.42).abs() + 0.2);
    }
    return line - d;
  }

  final x0 = cx - outer - 11, x1 = cx + outer + 11, y0 = cy - tall - 5, y1 = cy + tall + 6;
  for (var py = (y0 * scale).floor(); py <= (y1 * scale).ceil(); py++) {
    for (var px = (x0 * scale).floor(); px <= (x1 * scale).ceil(); px++) {
      if (px < 0 || px >= width) continue;
      final i = (py * width + px) * 4;
      if (i < 0 || i + 3 >= head.length || head[i + 3] == 0) continue;
      final x = (px + 0.5) / scale - cx, y = (py + 0.5) / scale - cy - x * tilt;
      final free = 1 - mask[i + 1] / 255;
      if (free <= 0) continue;
      // 테 아래 살짝 드리운 그늘 → 유리의 옅은 빛 → 테 순서로 칠합니다.
      final shade = (frame(x, y - 1.8) + 0.8).clamp(0.0, 1.0) * 0.16 * free;
      final glass = rim(x, y) < 0 ? 0.05 + (_near(x.abs() - gap + y * 0.7 + 5, 2.6) * 0.13) : 0.0;
      final k = ((frame(x, y) * scale) + 0.5).clamp(0.0, 1.0) * free;
      // 테의 위쪽은 빛을 받아 조금 밝습니다.
      final light = y < -tall * 0.55 ? (g.round ? 46 : 26) : 0;
      void mix(int c, int to) {
        var v = head[i + c] * (1 - shade);
        v += (255 - v) * glass * free;
        head[i + c] = (v + (to + light - v) * k + 0.5).toInt();
      }

      mix(0, red);
      mix(1, green);
      mix(2, blue);
    }
  }
}

/// 0에 가까울수록 1, [width]만큼 떨어지면 0.
double _near(double x, double width) => math.max(0, 1 - x.abs() / width);

/// 살색 한 점([lab])을 피부 표로 옮긴 색.
List<double> tonePoint(ToneShift shift, List<double> lab) {
  final t = _ToneTable(shift), i = (lab[0] * _steps).round().clamp(0, _tableSize - 1);
  return [t.l[i], lab[1] + t.a[i], lab[2] + t.b[i]];
}

/// 화면 색(0xRRGGBB)의 Lab.
List<double> labOf(int rgb) {
  final lab = _Lab()..read((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255);
  return [lab.l, lab.a, lab.b];
}

/// Lab 색을 화면 색(0xRRGGBB)으로.
int rgbOf(List<double> lab) {
  final c = _Lab()..write(lab[0], lab[1], lab[2]);
  return (c.red.round() << 16) | (c.green.round() << 8) | c.blue.round();
}

double _smooth(double x, double a, double b) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// 밝기 표의 촘촘함: 밝기 1을 넷으로 나눕니다.
const _steps = 4;
const _tableSize = 100 * _steps + 1;

double _interp(double x, double Function(int) xs, double Function(int) ys, int n) {
  if (x <= xs(0)) return ys(0);
  for (var i = 1; i < n; i++) {
    if (x <= xs(i)) {
      final span = xs(i) - xs(i - 1);
      return span <= 0 ? ys(i) : ys(i - 1) + (ys(i) - ys(i - 1)) * (x - xs(i - 1)) / span;
    }
  }
  return ys(n - 1);
}

/// 밝기마다 "어떤 밝기로, a·b를 얼마나 더할지"를 미리 구해 둔 피부 표.
class _ToneTable {
  _ToneTable(ToneShift shift) {
    final s = shift.from, d = shift.to, n = s.length ~/ 3;
    double sl(int i) => s[i * 3];
    for (var i = 0; i < _tableSize; i++) {
      final v = i / _steps;
      l[i] = v < sl(0)
          ? d[0] * v / sl(0)
          : v > sl(n - 1)
          ? math.min(d[(n - 1) * 3] + (v - sl(n - 1)) * 0.6, 98)
          : _interp(v, sl, (k) => d[k * 3], n);
      a[i] = _interp(v, sl, (k) => d[k * 3 + 1] - s[k * 3 + 1], n);
      b[i] = _interp(v, sl, (k) => d[k * 3 + 2] - s[k * 3 + 2], n);
    }
  }

  final l = Float64List(_tableSize), a = Float64List(_tableSize), b = Float64List(_tableSize);

  void apply(_Lab lab, Uint8List px, int i, double k, double dl, double da, double db) {
    lab.read(px[i], px[i + 1], px[i + 2]);
    final t = (lab.l * _steps + 0.5).toInt();
    lab.write(l[t] + dl, lab.a + a[t] + da, lab.b + b[t] + db);
    lab.blend(px, i, k);
  }
}

/// 밝기마다 "어떤 밝기로, 색을 얼마나 진하게"를 미리 구해 둔 염색 표.
class _DyeTable {
  _DyeTable(DyeShift shift)
    : fromA = shift.from[1],
      fromB = shift.from[2],
      toA = shift.to[1],
      toB = shift.to[2] {
    final from = math.max(shift.from[0], 1.0), to = shift.to[0], up = to - from;
    double at(double low, double mid, double high) => up <= 0
        ? mid + (low - mid) * math.min(1.0, -up / 60)
        : mid + (high - mid) * math.min(1.0, up / 60);
    final gamma = at(1.15, 1, 0.5);
    final room = math.min((100 - to) / math.max(100 - from, 1), 1.6) * (shift.hair ? 0.85 : 0.7);
    final lift = at(math.max(room * 0.35, 0.5), 1, room);
    // 짙은 머리를 밝게 물들일 때는 검은 결까지 함께 밝히고, 그늘은 풀색이 아니라 갈색으로 둡니다.
    final light = shift.hair ? (up / 60).clamp(0.0, 1.0) : 0.0;
    final brown = shift.hair ? _smooth(toB, 6, 26) : 0.0;
    for (var i = 0; i < _tableSize; i++) {
      final v = i / _steps;
      if (v < from) {
        // 옅은 그늘은 부드럽게, 짙은 선은 선으로 남깁니다.
        final r = v / from;
        l[i] =
            to * math.pow(r, 1 + (gamma - 1) * _smooth(r, 0.3 - 0.18 * light, 0.65 - 0.2 * light));
      } else {
        l[i] = math.min(to + (v - from) * lift, 97);
      }
      final f = l[i] / math.max(to, 1);
      strength[i] = to < 60 ? f.clamp(0.2, 1.2) : f.clamp(0.35, 1.1);
      warm[i] = (1 - f).clamp(0.0, 0.7) * brown;
    }
  }

  final double fromA, fromB, toA, toB;
  final l = Float64List(_tableSize), strength = Float64List(_tableSize);
  final warm = Float64List(_tableSize);

  void apply(_Lab lab, Uint8List px, int i, double k) {
    lab.read(px[i], px[i + 1], px[i + 2]);
    final t = (lab.l * _steps + 0.5).toInt(), f = strength[t], w = warm[t];
    lab.write(
      l[t],
      toA * f + (lab.a - fromA) * 0.35 + w * 20,
      toB * f + (lab.b - fromB) * 0.35 + w * 14,
    );
    lab.blend(px, i, k);
  }
}

/// sRGB ↔ Lab(D65). 거듭제곱은 표로 미리 구해 둡니다.
class _Lab {
  static final Float64List _linear = Float64List.fromList([
    for (var i = 0; i < 256; i++)
      i / 255 <= 0.04045 ? i / 255 / 12.92 : math.pow((i / 255 + 0.055) / 1.055, 2.4).toDouble(),
  ]);
  static const _cubeSize = 8192;
  static final Float64List _cube = Float64List.fromList([
    for (var i = 0; i <= _cubeSize + 1; i++)
      i / _cubeSize > 0.008856
          ? math.pow(i / _cubeSize, 1 / 3).toDouble()
          : 7.787 * i / _cubeSize + 16 / 116,
  ]);
  static const _gammaSize = 4096;
  static final Float64List _gamma = Float64List.fromList([
    for (var i = 0; i <= _gammaSize; i++)
      255 *
          (i / _gammaSize <= 0.0031308
              ? 12.92 * i / _gammaSize
              : 1.055 * math.pow(i / _gammaSize, 1 / 2.4) - 0.055),
  ]);

  double l = 0, a = 0, b = 0;
  double red = 0, green = 0, blue = 0;

  static double _f(double t) {
    final v = t * _cubeSize, i = v.toInt();
    if (i >= _cubeSize) return _cube[_cubeSize];
    return _cube[i] + (_cube[i + 1] - _cube[i]) * (v - i);
  }

  void read(int r8, int g8, int b8) {
    final r = _linear[r8], g = _linear[g8], bl = _linear[b8];
    final y = 0.212671 * r + 0.715160 * g + 0.072169 * bl;
    final fx = _f((0.412453 * r + 0.357580 * g + 0.180423 * bl) / 0.950456);
    final fy = _f(y);
    final fz = _f((0.019334 * r + 0.119193 * g + 0.950227 * bl) / 1.088754);
    l = (116 * fy - 16).clamp(0.0, 100.0);
    a = 500 * (fx - fy);
    b = 200 * (fy - fz);
  }

  static double _inverse(double t) => t > 0.206893 ? t * t * t : (t - 16 / 116) / 7.787;

  static double _screen(double v) =>
      _gamma[(v <= 0 ? 0.0 : (v >= 1 ? 1.0 : v) * _gammaSize + 0.5).toInt()];

  void write(double l, double a, double b) {
    final fy = (l + 16) / 116;
    final x = _inverse(fy + a / 500) * 0.950456, y = _inverse(fy);
    final z = _inverse(fy - b / 200) * 1.088754;
    red = _screen(3.240479 * x - 1.537150 * y - 0.498535 * z);
    green = _screen(-0.969256 * x + 1.875991 * y + 0.041556 * z);
    blue = _screen(0.055648 * x - 0.204043 * y + 1.057311 * z);
  }

  /// 방금 구한 색을 [k]만큼 섞어 씁니다.
  void blend(Uint8List px, int i, double k) {
    px[i] = (px[i] + (red - px[i]) * k + 0.5).toInt();
    px[i + 1] = (px[i + 1] + (green - px[i + 1]) * k + 0.5).toInt();
    px[i + 2] = (px[i + 2] + (blue - px[i + 2]) * k + 0.5).toInt();
  }
}
