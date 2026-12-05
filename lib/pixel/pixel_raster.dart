import 'dart:math' as math;
import 'dart:typed_data';

/// 투명(0) 또는 ARGB 색을 담는 작은 픽셀 버퍼. Flutter 없이 도는 순수 Dart라 테스트에서도 그대로 씁니다.
class PixelImage {
  PixelImage(this.width, this.height) : pixels = Uint32List(width * height);

  final int width;
  final int height;
  final Uint32List pixels;

  bool contains(int x, int y) => x >= 0 && y >= 0 && x < width && y < height;

  int get(int x, int y) => contains(x, y) ? pixels[y * width + x] : 0;

  void set(int x, int y, int argb) {
    if (contains(x, y)) pixels[y * width + x] = argb;
  }

  /// [alpha]만큼 색을 덧칠합니다. 빈 칸이면 반투명 픽셀이 됩니다.
  void blend(int x, int y, int argb, double alpha) {
    if (!contains(x, y) || alpha <= 0) return;
    final i = y * width + x;
    final dst = pixels[i];
    if (dst >>> 24 == 0) {
      final a = (alpha.clamp(0.0, 1.0) * 255).round();
      pixels[i] = (a << 24) | (argb & 0xFFFFFF);
      return;
    }
    pixels[i] = mixArgb(dst, argb, alpha.clamp(0.0, 1.0));
  }

  int get opaqueCount {
    var n = 0;
    for (final p in pixels) {
      if (p >>> 24 != 0) n++;
    }
    return n;
  }
}

// ── 색 계산 ─────────────────────────────────────────────

/// RGB를 [t]만큼 섞습니다. 알파는 [a]를 따릅니다.
int mixArgb(int a, int b, double t) {
  int ch(int s) {
    final x = (a >> s) & 0xFF;
    final y = (b >> s) & 0xFF;
    return (x + (y - x) * t).round().clamp(0, 255);
  }

  return (a & 0xFF000000) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

/// 채널별 곱하기(색 필터). [amount]가 0이면 그대로입니다.
int multiplyArgb(int c, int mul, double amount) {
  int ch(int s) {
    final x = (c >> s) & 0xFF;
    final m = (mul >> s) & 0xFF;
    final y = x * m / 255;
    return (x + (y - x) * amount).round().clamp(0, 255);
  }

  return (c & 0xFF000000) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

({double h, double s, double l}) _hsl(int c) {
  final r = ((c >> 16) & 0xFF) / 255;
  final g = ((c >> 8) & 0xFF) / 255;
  final b = (c & 0xFF) / 255;
  final mx = math.max(r, math.max(g, b));
  final mn = math.min(r, math.min(g, b));
  final l = (mx + mn) / 2;
  if (mx == mn) return (h: 0, s: 0, l: l);
  final d = mx - mn;
  final s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
  double h;
  if (mx == r) {
    h = (g - b) / d + (g < b ? 6 : 0);
  } else if (mx == g) {
    h = (b - r) / d + 2;
  } else {
    h = (r - g) / d + 4;
  }
  return (h: h * 60, s: s, l: l);
}

int _fromHsl(double h, double s, double l, [int alpha = 0xFF]) {
  s = s.clamp(0.0, 1.0);
  l = l.clamp(0.0, 1.0);
  double r;
  double g;
  double b;
  if (s == 0) {
    r = g = b = l;
  } else {
    double hue(double p, double q, double t) {
      if (t < 0) t += 1;
      if (t > 1) t -= 1;
      if (t < 1 / 6) return p + (q - p) * 6 * t;
      if (t < 1 / 2) return q;
      if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
      return p;
    }

    final q = l < 0.5 ? l * (1 + s) : l + s - l * s;
    final p = 2 * l - q;
    final hk = (h % 360) / 360;
    r = hue(p, q, hk + 1 / 3);
    g = hue(p, q, hk);
    b = hue(p, q, hk - 1 / 3);
  }
  return (alpha << 24) | ((r * 255).round() << 16) | ((g * 255).round() << 8) | (b * 255).round();
}

/// 색상환에서 [h]를 [target] 쪽으로 [amount]도만큼 돌립니다(가까운 쪽으로).
double _towards(double h, double target, double amount) {
  var diff = (target - h) % 360;
  if (diff > 180) diff -= 360;
  if (diff.abs() <= amount) return target;
  return h + amount * diff.sign;
}

/// 채도를 덜고 따뜻한 세피아를 조금 섞습니다(택틱스 그림체·장면 필터).
int muteArgb(int c, {double desat = 0.3, double sepia = 0.12}) {
  final h = _hsl(c);
  final d = _fromHsl(h.h, h.s * (1 - desat), h.l, (c >>> 24) & 0xFF);
  return mixArgb(d, 0xFFA07E5E, sepia);
}

/// 재질 하나의 명암 단계(어두움 → 밝음)와 외곽선·내부선 색.
class PixelRamp {
  const PixelRamp(this.shades, this.outline, this.line);

  final List<int> shades;
  final int outline;
  final int line;
}

/// HD 도트: 짙은 그림자 · 그림자 · 기본 · 하이라이트 4단계.
/// 그림자는 보라 쪽으로, 하이라이트는 노랑 쪽으로 색상을 돌려 살아 있는 색을 냅니다.
PixelRamp hdRamp(int base) {
  final c = _hsl(base);
  final l = c.l;
  // 밝은 파스텔은 HSL 채도가 높게 나오므로, 어둡게 할 때는 '색의 진하기(크로마)'를 지켜야 쨍하지 않습니다.
  final chroma = (1 - (2 * l - 1).abs()) * c.s;
  final grey = chroma < 0.03;
  int tone(double tl, double target, double turn, double chromaMul) {
    final ch = grey ? 0.05 : chroma * chromaMul;
    final denom = 1 - (2 * tl - 1).abs();
    final s = denom < 0.01 ? 0.0 : (ch / denom).clamp(0.0, 1.0);
    return _fromHsl(grey ? 235.0 : _towards(c.h, target, turn), s, tl);
  }

  final hiL = math.min(0.97, l + 0.06 + 0.08 * (1 - l));
  final s1L = math.max(0.06, l - (0.07 + 0.08 * l));
  final s0L = math.max(0.045, l - (0.13 + 0.15 * l));
  final outL = math.max(0.03, math.min((math.min(l * 0.5, l - 0.3)).clamp(0.05, 0.42), s0L - 0.02));
  final hi = grey ? _fromHsl(c.h, c.s, hiL) : tone(hiL, 52, 8, 0.9);
  final s1 = tone(s1L, 250, 10, 1.12);
  final s0 = tone(s0L, 250, 16, 1.2);
  final out = tone(outL, 250, 22, 1.05);
  return PixelRamp([s0, s1, base | 0xFF000000, hi], out, mixArgb(s0, out, 0.5));
}

/// 택틱스 그림체의 진한 세피아 외곽선.
const tacticsOutline = 0xFF3B2A25;

/// 택틱스 도트: 채도를 낮춘 세피아 3단계(그림자 · 기본 · 밝음).
PixelRamp tacticsRamp(int base) {
  final muted = muteArgb(base | 0xFF000000);
  final c = _hsl(muted);
  final l = c.l;
  final light = _fromHsl(_towards(c.h, 45, 6), c.s, math.min(0.95, l + 0.07 + 0.06 * (1 - l)));
  final shadow = _fromHsl(
    _towards(c.h, 18, 10),
    math.min(1, c.s + 0.05),
    math.max(0.07, l - (0.11 + 0.1 * l)),
  );
  return PixelRamp([shadow, muted, light], tacticsOutline, mixArgb(shadow, tacticsOutline, 0.55));
}

// ── 빛과 도형 ───────────────────────────────────────────

/// 왼쪽 위 앞에서 오는 빛. 법선 (nx, ny, nz)에 대한 밝기 0.18~1.
double lightOf(double nx, double ny, double nz) {
  final d = nx * -0.45 + ny * -0.55 + nz * 0.70;
  return 0.18 + 0.82 * (d < 0 ? 0 : d);
}

const _bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

/// 4×4 베이어 디더 값(−0.47~0.47).
double bayer4(int x, int y) => (_bayer[(y & 3) * 4 + (x & 3)] + 0.5) / 16 - 0.5;

/// 래스터 도형. [sample]은 바깥이면 음수, 안쪽이면 빛 세기를 돌려줍니다.
abstract class PShape {
  PShape(
    this.mat, {
    this.gain = 1,
    this.bias = 0,
    this.flat,
    this.edge = true,
    this.edgeSame = false,
    this.minY = -1e9,
    this.maxY = 1e9,
  });

  final int mat;
  final double gain;
  final double bias;
  final double? flat;

  /// 이 도형 가장자리를 따라 뒤 물체에 내부선을 그릴지.
  final bool edge;

  /// 같은 재질 위에서도 내부선을 그릴지(소매와 몸통, 앞머리와 뒷머리처럼).
  final bool edgeSame;
  final double minY;
  final double maxY;

  double get left;
  double get top;
  double get right;
  double get bottom;

  void beginRow(double y) {}

  double sample(double x, double y);

  double shade(double nx, double ny, double nz) => flat ?? (bias + gain * lightOf(nx, ny, nz));
}

class PEllipse extends PShape {
  PEllipse(
    this.cx,
    this.cy,
    this.rx,
    this.ry,
    super.mat, {
    super.gain,
    super.bias,
    super.flat,
    super.edge,
    super.edgeSame,
    super.minY,
    super.maxY,
  });

  final double cx;
  final double cy;
  final double rx;
  final double ry;

  @override
  double get left => cx - rx;
  @override
  double get top => cy - ry;
  @override
  double get right => cx + rx;
  @override
  double get bottom => cy + ry;

  @override
  double sample(double x, double y) {
    final u = (x - cx) / rx;
    final v = (y - cy) / ry;
    final d = u * u + v * v;
    if (d > 1) return -1;
    return shade(u, v, math.sqrt(1 - d));
  }
}

/// 두께가 변하는 캡슐(팔다리). 원기둥처럼 빛을 받습니다.
class PCapsule extends PShape {
  PCapsule(
    this.ax,
    this.ay,
    this.bx,
    this.by,
    this.ra,
    this.rb,
    super.mat, {
    super.gain,
    super.bias,
    super.flat,
    super.edge,
    super.edgeSame,
    super.minY,
    super.maxY,
  });

  final double ax;
  final double ay;
  final double bx;
  final double by;
  final double ra;
  final double rb;

  @override
  double get left => math.min(ax - ra, bx - rb);
  @override
  double get top => math.min(ay - ra, by - rb);
  @override
  double get right => math.max(ax + ra, bx + rb);
  @override
  double get bottom => math.max(ay + ra, by + rb);

  @override
  double sample(double x, double y) {
    final dx = bx - ax;
    final dy = by - ay;
    final len2 = dx * dx + dy * dy;
    var t = len2 == 0 ? 0.0 : ((x - ax) * dx + (y - ay) * dy) / len2;
    t = t.clamp(0.0, 1.0);
    final ex = x - (ax + dx * t);
    final ey = y - (ay + dy * t);
    final r = ra + (rb - ra) * t;
    final d = math.sqrt(ex * ex + ey * ey);
    if (d > r) return -1;
    final s = r <= 0 ? 0.0 : d / r;
    final ux = d == 0 ? 0.0 : ex / d;
    final uy = d == 0 ? 0.0 : ey / d;
    return shade(ux * s, uy * s, math.sqrt(math.max(0, 1 - s * s)));
  }
}

/// 다각형(짝홀 규칙). 기본은 가로 단면마다 원기둥처럼, [sphere]를 주면 그 타원체처럼 빛을 받습니다.
class PPoly extends PShape {
  PPoly(
    List<double> xy,
    super.mat, {
    this.sphere,
    this.tilt = 0,
    super.gain,
    super.bias,
    super.flat,
    super.edge,
    super.edgeSame,
    super.minY,
    super.maxY,
  }) : xs = Float64List.fromList([for (var i = 0; i < xy.length; i += 2) xy[i]]),
       ys = Float64List.fromList([for (var i = 1; i < xy.length; i += 2) xy[i]]);

  final Float64List xs;
  final Float64List ys;

  /// (cx, cy, rx, ry)
  final List<double>? sphere;
  final double tilt;
  final _cross = <double>[];

  @override
  double get left => xs.reduce(math.min);
  @override
  double get top => ys.reduce(math.min);
  @override
  double get right => xs.reduce(math.max);
  @override
  double get bottom => ys.reduce(math.max);

  @override
  void beginRow(double y) {
    _cross.clear();
    final n = xs.length;
    for (var i = 0, j = n - 1; i < n; j = i++) {
      final yi = ys[i];
      final yj = ys[j];
      if ((yi > y) != (yj > y)) {
        _cross.add(xs[i] + (y - yi) * (xs[j] - xs[i]) / (yj - yi));
      }
    }
    _cross.sort();
  }

  @override
  double sample(double x, double y) {
    for (var k = 0; k + 1 < _cross.length; k += 2) {
      final a = _cross[k];
      final b = _cross[k + 1];
      if (x < a) return -1;
      if (x > b) continue;
      final s = sphere;
      if (s != null) {
        var u = (x - s[0]) / s[2];
        var v = (y - s[1]) / s[3];
        final d = u * u + v * v;
        if (d > 0.96) {
          final f = math.sqrt(0.96 / d);
          u *= f;
          v *= f;
        }
        return shade(u, v, math.sqrt(math.max(0, 1 - u * u - v * v)));
      }
      final half = (b - a) / 2;
      final nx = (half <= 0 ? 0.0 : (x - (a + b) / 2) / half * 0.92).clamp(-0.95, 0.95);
      return shade(nx, tilt, math.sqrt(math.max(0, 1 - nx * nx - tilt * tilt)));
    }
    return -1;
  }
}

/// 도형을 순서대로 칠해(뒤 → 앞) 재질·물체·빛 버퍼를 만든 뒤 도트 색으로 바꿉니다.
class PixelRaster {
  PixelRaster(this.width, this.height, this.unit)
    : mat = Int16List(width * height)..fillRange(0, width * height, -1),
      obj = Int16List(width * height)..fillRange(0, width * height, -1),
      val = Float32List(width * height);

  final int width;
  final int height;

  /// 가상 좌표 1칸당 픽셀 수.
  final double unit;
  final Int16List mat;
  final Int16List obj;
  final Float32List val;
  final shapes = <PShape>[];

  /// 칠하고 물체 번호를 돌려줍니다.
  int add(PShape s) {
    final id = shapes.length;
    shapes.add(s);
    final x0 = math.max(0, (s.left * unit).floor());
    final x1 = math.min(width - 1, (s.right * unit).ceil());
    final y0 = math.max(0, (math.max(s.top, s.minY) * unit).floor());
    final y1 = math.min(height - 1, (math.min(s.bottom, s.maxY) * unit).ceil());
    for (var py = y0; py <= y1; py++) {
      final y = (py + 0.5) / unit;
      if (y < s.minY || y > s.maxY) continue;
      s.beginRow(y);
      for (var px = x0; px <= x1; px++) {
        final v = s.sample((px + 0.5) / unit, y);
        if (v < 0) continue;
        final i = py * width + px;
        mat[i] = s.mat;
        obj[i] = id;
        val[i] = v;
      }
    }
    return id;
  }

  /// 빛을 [thresholds]로 나눠 명암 단계를 고르고, 내부선과 바깥 외곽선을 넣습니다.
  /// [selout]이면 빛 받는 쪽 외곽선을 조금 밝게 합니다(HD 도트의 선택적 외곽선).
  PixelImage resolve(
    List<PixelRamp> ramps, {
    required List<double> thresholds,
    double dither = 0,
    bool selout = false,
  }) {
    final img = PixelImage(width, height);
    final px = img.pixels;
    final n = width * height;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = y * width + x;
        final m = mat[i];
        if (m < 0) continue;
        var v = val[i];
        if (dither > 0) v += bayer4(x, y) * dither;
        var level = 0;
        for (final t in thresholds) {
          if (v >= t) level++;
        }
        px[i] = ramps[m].shades[level];
      }
    }

    final lines = Uint8List(n);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = y * width + x;
        final a = obj[i];
        if (a < 0) continue;
        bool front(int j) {
          final b = obj[j];
          if (b <= a) return false;
          final s = shapes[b];
          return s.edge && (s.edgeSame || mat[j] != mat[i]);
        }

        if ((x + 1 < width && front(i + 1)) ||
            (x > 0 && front(i - 1)) ||
            (y + 1 < height && front(i + width)) ||
            (y > 0 && front(i - width))) {
          lines[i] = 1;
        }
      }
    }
    for (var i = 0; i < n; i++) {
      if (lines[i] == 1) px[i] = ramps[mat[i]].line;
    }

    final out = Uint32List(n);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = y * width + x;
        if (mat[i] >= 0) continue;
        var m = -1;
        var dark = false;
        if (x > 0 && mat[i - 1] >= 0) {
          m = mat[i - 1];
          dark = true;
        } else if (y > 0 && mat[i - width] >= 0) {
          m = mat[i - width];
          dark = true;
        } else if (x + 1 < width && mat[i + 1] >= 0) {
          m = mat[i + 1];
        } else if (y + 1 < height && mat[i + width] >= 0) {
          m = mat[i + width];
        }
        if (m < 0) continue;
        final r = ramps[m];
        out[i] = (!selout || dark) ? r.outline : mixArgb(r.outline, r.shades[0], 0.45);
      }
    }
    for (var i = 0; i < n; i++) {
      if (out[i] != 0) px[i] = out[i];
    }
    return img;
  }
}

/// 픽셀 좌표 브레젠험 직선. [where]가 참인 칸만 칠합니다.
void stampLine(
  PixelImage img,
  int x0,
  int y0,
  int x1,
  int y1,
  int color, {
  bool Function(int x, int y)? where,
}) {
  final dx = (x1 - x0).abs();
  final dy = -(y1 - y0).abs();
  final sx = x0 < x1 ? 1 : -1;
  final sy = y0 < y1 ? 1 : -1;
  var err = dx + dy;
  var x = x0;
  var y = y0;
  while (true) {
    if (img.contains(x, y) && (where == null || where(x, y))) img.set(x, y, color);
    if (x == x1 && y == y1) break;
    final e2 = 2 * err;
    if (e2 >= dy) {
      err += dy;
      x += sx;
    }
    if (e2 <= dx) {
      err += dx;
      y += sy;
    }
  }
}

/// 3차 베지어를 [n]개의 점으로 펼쳐 [out]에 붙입니다(시작점 제외).
void cubicPoints(
  List<double> out,
  double x0,
  double y0,
  double x1,
  double y1,
  double x2,
  double y2,
  double x3,
  double y3,
  int n,
) {
  for (var k = 1; k <= n; k++) {
    final t = k / n;
    final u = 1 - t;
    final a = u * u * u;
    final b = 3 * u * u * t;
    final c = 3 * u * t * t;
    final d = t * t * t;
    out
      ..add(a * x0 + b * x1 + c * x2 + d * x3)
      ..add(a * y0 + b * y1 + c * y2 + d * y3);
  }
}
