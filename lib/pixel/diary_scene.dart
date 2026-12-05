import 'dart:math' as math;

import '../data/diary_place.dart';
import 'pixel_raster.dart';

/// 장면 가상 크기는 320×200, 아바타(가상 100×200)는 (160, 40)에 0.8배로 섭니다.
const sceneWidth = 320.0;
const sceneHeight = 200.0;
const sceneAvatarLeft = 160.0;
const sceneAvatarTop = 40.0;
const sceneAvatarScale = 0.8;

/// 장면 가상 좌표 1칸당 픽셀 수(320×200 → 192×120 도트).
const sceneDensity = 0.6;

class DiarySceneSpec {
  const DiarySceneSpec({
    required this.place,
    required this.phase,
    required this.season,
    required this.perfume,
    this.sparkles = const [],
  });

  final DiaryPlace place;
  final DayPhase phase;
  final Season season;

  /// 향수 색(ARGB): 화장대 향수병과 반짝임에 씁니다.
  final int perfume;

  /// 반짝임 자리(장면 좌표).
  final List<(double, double)> sparkles;

  String get key =>
      '${place.name}|${phase.name}|${season.name}|${perfume.toRadixString(16)}|'
      '${sparkles.map((s) => '${s.$1.round()},${s.$2.round()}').join(';')}';
}

/// 아바타 뒤(배경)·앞(전경) 두 장과 아바타에 곱할 빛 색.
class DiarySceneLayers {
  const DiarySceneLayers(this.back, this.front, this.avatarTint);

  final PixelImage back;
  final PixelImage front;
  final int avatarTint;
}

DiarySceneLayers buildDiaryScene(DiarySceneSpec spec) {
  // 택틱스 도트: 0.6배 밀도(192×120)에 차분한 세피아 필터.
  const d = sceneDensity;
  final w = (sceneWidth * d).round();
  final h = (sceneHeight * d).round();
  final c = _Ctx(spec, _Brush(PixelImage(w, h), d), _Brush(PixelImage(w, h), d));
  switch (spec.place) {
    case DiaryPlace.myRoom:
      _myRoom(c);
    case DiaryPlace.cafe:
      _cafe(c);
    case DiaryPlace.park || DiaryPlace.blossom || DiaryPlace.hanRiver:
      _park(c);
    case DiaryPlace.stadium:
      _stadium(c);
    case DiaryPlace.office || DiaryPlace.bookstore:
      _office(c);
    case DiaryPlace.gallery || DiaryPlace.hotel:
      _gallery(c);
    case DiaryPlace.restaurant || DiaryPlace.theater:
      _restaurant(c);
    case DiaryPlace.mall:
      _mall(c);
    case DiaryPlace.sea || DiaryPlace.travel:
      _sea(c);
    case DiaryPlace.bedroom:
      _bedroom(c);
    case DiaryPlace.bathroom:
      _bathroom(c);
    case DiaryPlace.gym:
      _gym(c);
    case DiaryPlace.entrance:
      _entrance(c);
    case DiaryPlace.dressRoom:
      _dressRoom(c);
    case DiaryPlace.vanity:
      _vanity(c);
  }
  // 아바타 발밑 그림자(아바타 상자 160..240 × 40..200의 발 높이).
  c.back.ellipse(200, 192.5, 23, 3.4, 0xFF2A2030, alpha: 0.2);
  c.back.ellipse(200, 192.5, 13, 2.2, 0xFF2A2030, alpha: 0.14);
  final indoor = spec.place.indoor;
  final (mul, amount) = _tint(spec.phase, indoor);
  _applyTint(c.back.img, mul, amount);
  for (final light in c.backLights) {
    light(c.back);
  }
  _applyTint(c.front.img, mul, amount);
  for (final light in c.frontLights) {
    light(c.front);
  }
  _sparkles(c);
  _mute(c.back.img);
  _mute(c.front.img);
  return DiarySceneLayers(c.back.img, c.front.img, _avatarTint(spec.phase, indoor));
}

(int, double) _tint(DayPhase p, bool indoor) => switch (p) {
  DayPhase.morning => (0xFFFFF0DC, indoor ? 0.45 : 0.75),
  DayPhase.day => (0xFFFFFFFF, 0.0),
  DayPhase.evening => (0xFFFFD0B4, indoor ? 0.4 : 0.7),
  DayPhase.night => indoor ? (0xFFC9C0DE, 0.6) : (0xFF7480B8, 0.85),
};

int _avatarTint(DayPhase p, bool indoor) => switch (p) {
  DayPhase.morning => 0xFFFFF7EE,
  DayPhase.day => 0xFFFFFFFF,
  DayPhase.evening => 0xFFFFE6D6,
  DayPhase.night => indoor ? 0xFFEDE6F2 : 0xFFB4BCE0,
};

void _applyTint(PixelImage img, int mul, double amount) {
  if (amount <= 0) return;
  final px = img.pixels;
  for (var i = 0; i < px.length; i++) {
    if (px[i] >>> 24 != 0) px[i] = multiplyArgb(px[i], mul, amount);
  }
}

void _mute(PixelImage img) {
  final px = img.pixels;
  for (var i = 0; i < px.length; i++) {
    if (px[i] >>> 24 != 0) px[i] = muteArgb(px[i], desat: 0.25, sepia: 0.08);
  }
}

class _Ctx {
  _Ctx(this.spec, this.back, this.front)
    : rnd = math.Random(spec.place.index * 7919 + spec.phase.index * 131 + spec.season.index * 17);

  final DiarySceneSpec spec;
  final _Brush back;
  final _Brush front;
  final math.Random rnd;
  final backLights = <void Function(_Brush)>[];
  final frontLights = <void Function(_Brush)>[];

  DayPhase get phase => spec.phase;
  bool get dark => phase == DayPhase.night || phase == DayPhase.evening;
  bool get night => phase == DayPhase.night;
  int get perfume => spec.perfume | 0xFF000000;
}

/// 장면 좌표(320×200)로 그리는 도트 붓.
class _Brush {
  _Brush(this.img, this.d) : _x1 = img.width, _y1 = img.height;

  final PixelImage img;
  final double d;
  int _x0 = 0;
  int _y0 = 0;
  int _x1;
  int _y1;

  void clip(double x, double y, double w, double h) {
    _x0 = math.max(0, (x * d).round());
    _y0 = math.max(0, (y * d).round());
    _x1 = math.min(img.width, ((x + w) * d).round());
    _y1 = math.min(img.height, ((y + h) * d).round());
  }

  void unclip() {
    _x0 = 0;
    _y0 = 0;
    _x1 = img.width;
    _y1 = img.height;
  }

  bool _in(int x, int y) => x >= _x0 && y >= _y0 && x < _x1 && y < _y1;

  void _put(int x, int y, int c, double alpha) {
    if (!_in(x, y)) return;
    if (alpha >= 1) {
      img.pixels[y * img.width + x] = c;
    } else {
      img.blend(x, y, c, alpha);
    }
  }

  void rect(double x, double y, double w, double h, int c, {double alpha = 1}) {
    final px0 = (x * d).round();
    final py0 = (y * d).round();
    var px1 = ((x + w) * d).round();
    var py1 = ((y + h) * d).round();
    if (px1 <= px0) px1 = px0 + 1;
    if (py1 <= py0) py1 = py0 + 1;
    for (var py = math.max(py0, _y0); py < math.min(py1, _y1); py++) {
      for (var px = math.max(px0, _x0); px < math.min(px1, _x1); px++) {
        _put(px, py, c, alpha);
      }
    }
  }

  void ellipse(double cx, double cy, double rx, double ry, int c, {double alpha = 1}) {
    if (rx * d < 0.75 && ry * d < 0.75) {
      _put((cx * d).floor(), (cy * d).floor(), c, alpha);
      return;
    }
    final x0 = ((cx - rx) * d).floor();
    final x1 = ((cx + rx) * d).ceil();
    final y0 = ((cy - ry) * d).floor();
    final y1 = ((cy + ry) * d).ceil();
    for (var py = y0; py <= y1; py++) {
      final v = ((py + 0.5) / d - cy) / ry;
      if (v * v > 1) continue;
      for (var px = x0; px <= x1; px++) {
        final u = ((px + 0.5) / d - cx) / rx;
        if (u * u + v * v <= 1) _put(px, py, c, alpha);
      }
    }
  }

  void poly(List<double> xy, int c, {double alpha = 1}) {
    var minY = double.infinity;
    var maxY = -double.infinity;
    for (var i = 1; i < xy.length; i += 2) {
      minY = math.min(minY, xy[i]);
      maxY = math.max(maxY, xy[i]);
    }
    final n = xy.length ~/ 2;
    final cross = <double>[];
    for (var py = (minY * d).floor(); py <= (maxY * d).ceil(); py++) {
      final y = (py + 0.5) / d;
      cross.clear();
      for (var i = 0, j = n - 1; i < n; j = i++) {
        final yi = xy[i * 2 + 1];
        final yj = xy[j * 2 + 1];
        if ((yi > y) != (yj > y)) {
          final xi = xy[i * 2];
          final xj = xy[j * 2];
          cross.add(xi + (y - yi) * (xj - xi) / (yj - yi));
        }
      }
      cross.sort();
      for (var k = 0; k + 1 < cross.length; k += 2) {
        for (var px = (cross[k] * d - 0.5).ceil(); px <= (cross[k + 1] * d - 0.5).floor(); px++) {
          _put(px, py, c, alpha);
        }
      }
    }
  }

  /// 세로 그라데이션(디더로 계단을 부드럽게).
  void vgrad(double x, double y, double w, double h, List<int> colors) {
    final py0 = (y * d).round();
    final py1 = ((y + h) * d).round();
    final px0 = (x * d).round();
    final px1 = ((x + w) * d).round();
    final span = math.max(1, py1 - py0);
    for (var py = math.max(py0, _y0); py < math.min(py1, _y1); py++) {
      final seg = ((py + 0.5 - py0) / span).clamp(0.0, 1.0) * (colors.length - 1);
      final i = math.min(seg.floor(), colors.length - 2);
      final f = seg - i;
      for (var px = math.max(px0, _x0); px < math.min(px1, _x1); px++) {
        final q = ((f + bayer4(px, py) * 0.22) * 4).round().clamp(0, 4) / 4;
        img.pixels[py * img.width + px] = mixArgb(colors[i], colors[i + 1], q);
      }
    }
  }

  void line(double x0, double y0, double x1, double y1, int c) => stampLine(
    img,
    (x0 * d).floor(),
    (y0 * d).floor(),
    (x1 * d).floor(),
    (y1 * d).floor(),
    c,
    where: _in,
  );

  void dot(double x, double y, int c) => _put((x * d).floor(), (y * d).floor(), c, 1);

  /// 둥근 빛 번짐(단계가 보이는 도트식).
  void glow(double cx, double cy, double r, int c, double strength) {
    final x0 = ((cx - r) * d).floor();
    final x1 = ((cx + r) * d).ceil();
    final y0 = ((cy - r) * d).floor();
    final y1 = ((cy + r) * d).ceil();
    for (var py = y0; py <= y1; py++) {
      for (var px = x0; px <= x1; px++) {
        final dx = (px + 0.5) / d - cx;
        final dy = (py + 0.5) / d - cy;
        final t = math.sqrt(dx * dx + dy * dy) / r;
        if (t >= 1) continue;
        final a = strength * (1 - t) * (1 - t);
        final q = ((a + bayer4(px, py) * 0.06) * 8).floor() / 8;
        if (q > 0) _put(px, py, c, q);
      }
    }
  }

  int sample(double x, double y) => img.get((x * d).floor(), (y * d).floor());
}

// ── 공통 소품 ─────────────────────────────────────────

List<int> _skyColors(DayPhase p) => switch (p) {
  DayPhase.morning => const [0xFF8EC3EE, 0xFFC4E0F4, 0xFFFFE2C6],
  DayPhase.day => const [0xFF5FA8EA, 0xFF94CBF3, 0xFFCFE9FA],
  DayPhase.evening => const [0xFF5B5A9C, 0xFFD9829A, 0xFFFFB878],
  DayPhase.night => const [0xFF2A3570, 0xFF3A4C8C, 0xFF4E64A4],
};

void _cloud(_Brush b, double x, double y, double s, int c) {
  b.ellipse(x, y + 1.5 * s, 13 * s, 3.5 * s, mixArgb(c, 0xFFB8C8E0, 0.35));
  b.ellipse(x - 6 * s, y, 7 * s, 4.5 * s, c);
  b.ellipse(x + 2 * s, y - 2.5 * s, 8 * s, 6 * s, c);
  b.ellipse(x + 9 * s, y + 0.5 * s, 6 * s, 4 * s, c);
}

/// 하늘(창 안이나 바깥). 해·달·별은 빛이라 색 필터 뒤에 그립니다.
void _skyArt(_Ctx c, double x, double y, double w, double h) {
  final b = c.back;
  final r = math.Random(c.rnd.nextInt(1 << 30));
  b.clip(x, y, w, h);
  b.vgrad(x, y, w, h, _skyColors(c.phase));
  switch (c.phase) {
    case DayPhase.morning || DayPhase.day:
      final count = w > 150 ? 4 : 2;
      for (var k = 0; k < count; k++) {
        _cloud(
          b,
          x + w * (0.12 + 0.76 * (k + r.nextDouble() * 0.6) / count),
          y + h * (0.18 + 0.3 * r.nextDouble()),
          0.6 + r.nextDouble() * 0.5,
          c.phase == DayPhase.morning ? 0xFFFFF3EA : 0xFFFFFFFF,
        );
      }
    case DayPhase.evening:
      for (var k = 0; k < 3; k++) {
        b.rect(
          x + w * (0.05 + 0.3 * r.nextDouble()),
          y + h * (0.2 + 0.16 * k),
          w * (0.25 + 0.25 * r.nextDouble()),
          2,
          0xFFF4A0A2,
        );
      }
    case DayPhase.night:
      break;
  }
  b.unclip();
  final seed = r.nextInt(1 << 30);
  c.backLights.add((b) {
    final rr = math.Random(seed);
    b.clip(x, y, w, h);
    switch (c.phase) {
      case DayPhase.morning:
        b.glow(x + w * 0.22, y + h * 0.74, h * 0.55, 0xFFFFF1C2, 0.45);
        b.ellipse(x + w * 0.22, y + h * 0.74, h * 0.08 + 2, h * 0.08 + 2, 0xFFFFF6D8);
      case DayPhase.day:
        b.glow(x + w * 0.8, y + h * 0.24, h * 0.5, 0xFFFFFBE6, 0.35);
        b.ellipse(x + w * 0.8, y + h * 0.24, h * 0.07 + 2, h * 0.07 + 2, 0xFFFFFDF0);
      case DayPhase.evening:
        b.glow(x + w * 0.3, y + h * 0.95, h * 0.75, 0xFFFFC27A, 0.55);
        b.ellipse(x + w * 0.3, y + h * 0.95, h * 0.11 + 3, h * 0.11 + 3, 0xFFFFD98A);
      case DayPhase.night:
        for (var k = 0; k < (w * h / 240).round(); k++) {
          b.dot(
            x + rr.nextDouble() * w,
            y + rr.nextDouble() * h * 0.8,
            rr.nextBool() ? 0xFFFFF4D2 : 0xFFC8D6FF,
          );
        }
        final mx = x + w * 0.74;
        final my = y + h * 0.28;
        final mr = h * 0.07 + 2.5;
        b.glow(mx, my, mr * 4, 0xFFDDE6FF, 0.22);
        final sky = b.sample(mx + mr * 1.8, my);
        b.ellipse(mx, my, mr, mr, 0xFFFFF6D6);
        b.ellipse(mx + mr * 0.45, my - mr * 0.25, mr * 0.82, mr * 0.82, sky);
    }
    b.unclip();
  });
}

void _plant(_Brush b, double x, double y, double s, {int pot = 0xFFC9714E}) {
  for (final (dx, dy, rx, ry, col) in const [
    (-8.0, -30.0, 6.0, 10.0, 0xFF4F7F48),
    (7.0, -32.0, 6.0, 11.0, 0xFF4F7F48),
    (-3.0, -38.0, 6.0, 12.0, 0xFF6FA35E),
    (4.0, -26.0, 7.0, 8.0, 0xFF6FA35E),
    (-6.0, -22.0, 6.0, 6.0, 0xFF92C27A),
    (1.0, -44.0, 4.0, 6.0, 0xFF92C27A),
  ]) {
    b.ellipse(x + dx * s, y + dy * s, rx * s, ry * s, col);
  }
  b.poly([x - 9 * s, y - 16 * s, x + 9 * s, y - 16 * s, x + 7 * s, y, x - 7 * s, y], pot);
  b.rect(x - 10 * s, y - 18 * s, 20 * s, 3 * s, mixArgb(pot, 0xFFFFFFFF, 0.18));
  b.rect(x + 3 * s, y - 15 * s, 3 * s, 14 * s, mixArgb(pot, 0xFF000000, 0.15));
}

void _bottle(_Brush b, double x, double y, int color, {double s = 1}) {
  b.rect(x - 4 * s, y - 10 * s, 8 * s, 10 * s, mixArgb(color, 0xFFFFFFFF, 0.2));
  b.rect(x - 4 * s, y - 10 * s, 8 * s, 1.2 * s, mixArgb(color, 0xFFFFFFFF, 0.55));
  b.rect(x + 2 * s, y - 9 * s, 1.6 * s, 8 * s, mixArgb(color, 0xFF000000, 0.22));
  b.rect(x - 2.6 * s, y - 8.5 * s, 1.2 * s, 5 * s, 0xFFFFFFFF);
  b.rect(x - 1.6 * s, y - 13 * s, 3.2 * s, 3 * s, 0xFFD8B25A);
}

void _planks(_Brush b, double y0, double y1, int base, int line) {
  b.rect(0, y0, 320, y1 - y0, base);
  var row = 0;
  var y = y0;
  while (y < y1) {
    final hgt = 8.0 + row * 1.6;
    for (var x = (row.isOdd ? 20.0 : 0.0) + 6; x < 320; x += 52) {
      b.rect(x, y, 1, hgt, line);
    }
    y += hgt;
    b.rect(0, y, 320, 1, line);
    row++;
  }
}

void _stringLights(_Brush b, bool on) {
  const colors = [0xFFFFE08A, 0xFFFFB3C7, 0xFFBDE3FF, 0xFFCFF0B0];
  double wire(double x) => 9 + 6 * math.sin(x / 320 * math.pi * 2).abs();
  for (var x = 0.0; x < 320; x += 2) {
    b.line(x, wire(x), x + 2, wire(x + 2), 0xFF6B5A50);
  }
  var k = 0;
  for (var x = 8.0; x < 320; x += 17) {
    final y = wire(x) + 1.5;
    final col = colors[k++ % colors.length];
    if (on) b.glow(x, y + 2, 10, col, 0.5);
    b.rect(x - 1, y - 1, 2, 1, 0xFF6B5A50);
    b.ellipse(x, y + 2, 1.8, 2.6, on ? col : mixArgb(col, 0xFFFFFFFF, 0.35));
  }
}

/// 창 너머 건물들(밤에는 창에 불이 켜집니다).
void _skyline(_Ctx c, double x, double y, double w, double h, List<int> tones) {
  final b = c.back;
  final r = math.Random(c.spec.place.index + 3);
  b.clip(x, y, w, h);
  final lit = <(double, double)>[];
  var bx = x;
  var i = 0;
  while (bx < x + w) {
    final bw = 14 + r.nextDouble() * 14;
    final bh = h * (0.3 + r.nextDouble() * 0.35);
    final top = y + h - bh;
    b.rect(bx, top, bw, bh, tones[i++ % tones.length]);
    for (var wy = top + 3; wy < y + h - 3; wy += 6) {
      for (var wx = bx + 3; wx < bx + bw - 3; wx += 5) {
        b.rect(wx, wy, 2, 3, mixArgb(tones[0], 0xFF5A6A80, 0.35));
        if (r.nextDouble() < 0.45) lit.add((wx, wy));
      }
    }
    bx += bw + 2;
  }
  b.unclip();
  if (c.dark) {
    c.backLights.add((b) {
      b.clip(x, y, w, h);
      for (final (wx, wy) in lit) {
        b.rect(wx, wy, 2, 3, 0xFFFFE3A0);
      }
      b.unclip();
    });
  }
}

void _frame(_Brush b, double x, double y, double w, double h, int frame, int canvas) {
  b.rect(x, y, w, h, frame);
  b.rect(x, y, w, 1, mixArgb(frame, 0xFFFFFFFF, 0.35));
  b.rect(x + 3, y + 3, w - 6, h - 6, canvas);
}

// ── 장면 ─────────────────────────────────────────────

void _myRoom(_Ctx c) {
  final b = c.back;
  b.rect(0, 0, 320, 150, 0xFFF3DCC8);
  for (var row = 0; row * 14.0 + 8 < 134; row++) {
    for (var x = row.isOdd ? 4.0 : 11.0; x < 320; x += 14) {
      b.rect(x, row * 14.0 + 8, 2, 2, 0xFFEACAB2);
    }
  }
  b.rect(0, 136, 320, 14, 0xFFEBD0B9);
  b.rect(0, 136, 320, 1.5, 0xFFFFF3E8);
  b.rect(0, 148, 320, 2, 0xFFC9A486);
  _planks(b, 150, 200, 0xFFC4936A, 0xFFAA7B55);
  // 창문과 커튼
  b.rect(20, 20, 88, 76, 0xFFFFF7EE);
  _skyArt(c, 25, 25, 78, 66);
  _skyline(c, 25, 25, 78, 66, const [0xFFC9B6C6, 0xFFB9A6BA, 0xFFD3C3CF]);
  b.rect(62, 25, 3, 66, 0xFFFFF7EE);
  b.rect(25, 56, 78, 3, 0xFFFFF7EE);
  b.rect(16, 95, 96, 5, 0xFFFFFFFF);
  b.rect(16, 100, 96, 1.5, 0xFFE2C8B2);
  b.rect(8, 14, 112, 3, 0xFFB98A64);
  b.poly([10, 16, 30, 16, 27, 104, 8, 108], 0xFFF5BCC6);
  b.poly([98, 16, 118, 16, 120, 108, 101, 104], 0xFFF5BCC6);
  for (final x in const [15.0, 22.0, 104.0, 111.0]) {
    b.rect(x, 18, 1.5, 86, 0xFFE89EAD);
  }
  b.rect(8, 62, 21, 3, 0xFFE07D93);
  b.rect(99, 62, 21, 3, 0xFFE07D93);
  // 벽 액자들
  _frame(b, 148, 32, 30, 24, 0xFFD9B98A, 0xFFBFE0E8);
  b.poly([151, 53, 159, 44, 165, 50, 170, 45, 175, 53], 0xFF8DBE8A);
  b.ellipse(169, 40, 2.5, 2.5, 0xFFFFE08A);
  _frame(b, 256, 30, 22, 28, 0xFFFFFFFF, 0xFFF7D9E0);
  b.ellipse(265, 42, 3, 3, 0xFFE8A0B4);
  b.ellipse(269, 42, 3, 3, 0xFFE8A0B4);
  b.poly([262, 43, 272, 43, 267, 49], 0xFFE8A0B4);
  _frame(b, 284, 40, 28, 20, 0xFFD9B98A, 0xFFEFE3C8);
  b.rect(289, 45, 8, 10, 0xFFB9D7C9);
  b.rect(299, 45, 8, 10, 0xFFF2C4D4);
  // 침대
  b.rect(246, 92, 74, 46, 0xFFB98A64);
  b.ellipse(283, 94, 37, 8, 0xFFB98A64);
  b.rect(250, 96, 66, 3, 0xFFCFA27A);
  b.rect(240, 122, 80, 36, 0xFFFFFBF6);
  b.ellipse(270, 123, 14, 6, 0xFFFFFFFF);
  b.ellipse(300, 123, 13, 6, 0xFFFDF0EA);
  b.poly([240, 132, 320, 128, 320, 160, 240, 162], 0xFFF6C4D0);
  for (var x = 246.0; x < 320; x += 10) {
    b.rect(x, 133, 2, 27, 0xFFF0AFC1);
  }
  b.rect(240, 160, 80, 4, 0xFFD9A08C);
  b.rect(244, 164, 4, 10, 0xFF9C7050);
  // 화장대와 향수
  b.ellipse(136, 84, 14, 18, 0xFFD9B98A);
  b.ellipse(136, 84, 11, 15, 0xFFD6E8EE);
  b.line(130, 80, 137, 72, 0xFFFFFFFF);
  b.line(131, 86, 140, 76, 0xFFF4FAFC);
  b.rect(110, 110, 52, 5, 0xFFF2E3D2);
  b.rect(110, 115, 52, 2, 0xFFD9C2AA);
  b.rect(116, 117, 40, 12, 0xFFE8D2BC);
  b.rect(134, 121, 4, 2, 0xFFC9A486);
  b.rect(114, 117, 3, 33, 0xFFD9C2AA);
  b.rect(155, 117, 3, 33, 0xFFD9C2AA);
  _bottle(b, 124, 110, c.perfume);
  _bottle(b, 137, 110, 0xFFF3C6D3, s: 0.75);
  b.ellipse(149, 106, 4, 4, mixArgb(c.perfume, 0xFFFFFFFF, 0.4));
  b.rect(148, 100, 2, 3, 0xFFD8B25A);
  // 스탠드
  b.rect(95, 96, 2, 54, 0xFF8C6A50);
  b.ellipse(96, 150, 7, 2, 0xFF8C6A50);
  b.poly([86, 82, 106, 82, 102, 96, 90, 96], 0xFFFFE6BC);
  // 둥근 러그와 화분
  b.ellipse(200, 182, 78, 14, 0xFFEFC9B4);
  b.ellipse(200, 182, 66, 11, 0xFFE3AE98);
  b.ellipse(200, 182, 56, 9, 0xFFEFC9B4);
  _plant(b, 22, 178, 1);
  c.backLights.add((b) => _stringLights(b, c.dark));
  c.backLights.add((b) {
    b.glow(96, 90, c.dark ? 50 : 26, 0xFFFFE2A8, c.dark ? 0.55 : 0.22);
    b.poly([86, 82, 106, 82, 102, 96, 90, 96], 0xFFFFEFC8);
  });
}

void _cafe(_Ctx c) {
  final b = c.back;
  b.rect(0, 0, 320, 150, 0xFFEADBC6);
  b.rect(232, 0, 88, 112, 0xFFC4876A);
  for (var row = 0; row * 7.0 < 112; row++) {
    b.rect(232, row * 7.0, 88, 1, 0xFFE2B9A2);
    for (var x = 232.0 + (row.isOdd ? 7 : 0); x < 320; x += 14) {
      b.rect(x, row * 7.0, 1, 7, 0xFFE2B9A2);
    }
  }
  b.rect(0, 112, 320, 38, 0xFF9A6A47);
  for (var x = 4.0; x < 320; x += 11) {
    b.rect(x, 113, 1.5, 37, 0xFF86593A);
  }
  b.rect(0, 110, 320, 3, 0xFFB98A64);
  // 큰 창과 줄무늬 차양
  b.rect(12, 16, 112, 86, 0xFF6E4A33);
  _skyArt(c, 16, 20, 104, 78);
  _skyline(c, 16, 20, 104, 78, const [0xFFD9C3B0, 0xFFC7B2C6, 0xFFB9CBD6]);
  b.rect(67, 20, 3, 78, 0xFF6E4A33);
  for (var k = 0; k < 8; k++) {
    b.poly([
      12 + k * 14.0,
      8,
      26 + k * 14.0,
      8,
      26 + k * 14.0,
      16,
      19 + k * 14.0,
      19,
      12 + k * 14.0,
      16,
    ], k.isEven ? 0xFF4F8A6E : 0xFFF4EDE2);
  }
  // 칠판 메뉴
  b.rect(246, 18, 62, 58, 0xFF9C6B48);
  b.rect(249, 21, 56, 52, 0xFF3E4A45);
  for (final (y, w) in const [
    (28.0, 30.0),
    (35.0, 22.0),
    (44.0, 34.0),
    (51.0, 26.0),
    (58.0, 18.0),
  ]) {
    b.rect(254, y, w, 1.5, 0xFFE3EAE2);
    b.rect(296, y, 5, 1.5, 0xFFF2C14E);
  }
  b.rect(285, 61, 9, 7, 0xFFE3EAE2);
  b.rect(294, 63, 2, 3, 0xFFE3EAE2);
  // 선반
  b.rect(240, 90, 74, 3, 0xFF7A5238);
  for (final x in const [246.0, 258.0, 270.0]) {
    b.rect(x, 82, 8, 8, 0xFFF7F3EC);
    b.rect(x + 8, 84, 2, 3, 0xFFF7F3EC);
  }
  b.rect(286, 78, 9, 12, 0xFFD9E8E0);
  b.rect(286, 78, 9, 2, 0xFF8C6448);
  b.rect(299, 80, 9, 10, 0xFFF2D9B8);
  // 카운터와 에스프레소 머신
  b.rect(124, 106, 64, 5, 0xFFDCC6AC);
  b.rect(128, 111, 56, 39, 0xFF7A5238);
  b.rect(132, 116, 22, 29, 0xFF86593A);
  b.rect(158, 116, 22, 29, 0xFF86593A);
  b.rect(132, 86, 28, 20, 0xFFB8C2C8);
  b.rect(132, 86, 28, 3, 0xFFDCE3E7);
  b.rect(139, 96, 3, 6, 0xFF4A4A4A);
  b.rect(150, 96, 3, 6, 0xFF4A4A4A);
  b.ellipse(137, 91, 1.5, 1.5, 0xFFE05A4E);
  b.rect(164, 90, 10, 16, 0xFF4A4A50);
  b.poly([163, 90, 175, 90, 172, 81, 166, 81], 0xFF8A6A5A);
  // 바닥 타일
  for (var row = 0; row < 5; row++) {
    for (var col = 0; col < 20; col++) {
      b.rect(col * 16.0, 150 + row * 10.0, 16, 10, (row + col).isEven ? 0xFFEDE3D3 : 0xFFC9B79F);
    }
  }
  // 펜던트 조명
  for (final x in const [96.0, 290.0]) {
    b.rect(x - 0.5, 0, 1, 26, 0xFF3E3A36);
    b.poly([x - 9, 34, x + 9, 34, x + 4, 26, x - 4, 26], 0xFF2F5A4A);
  }
  c.backLights.add((b) {
    for (final x in const [96.0, 290.0]) {
      b.glow(x, 38, c.dark ? 44 : 24, 0xFFFFE2A8, c.dark ? 0.55 : 0.28);
      b.ellipse(x, 35, 3, 2, 0xFFFFF3C8);
    }
  });
  // 앞: 작은 원형 테이블 위 라떼, 의자 등받이
  final f = c.front;
  f.rect(76, 164, 4, 30, 0xFF5A4030);
  f.ellipse(78, 194, 14, 3, 0xFF5A4030);
  f.ellipse(78, 164, 40, 7, 0xFF8C6448);
  f.ellipse(78, 162, 40, 7, 0xFFF4ECE2);
  f.ellipse(70, 160, 11, 2.6, 0xFFFFFFFF);
  f.rect(63, 150, 14, 10, 0xFFFFFFFF);
  f.rect(74, 150, 3, 10, 0xFFE6E0D8);
  f.rect(77, 152, 3, 5, 0xFFFFFFFF);
  f.ellipse(70, 150, 7, 1.8, 0xFFC99A6E);
  f.ellipse(69, 150, 1.4, 1, 0xFFFFF3E0);
  f.ellipse(71, 150, 1.4, 1, 0xFFFFF3E0);
  f.rect(92, 148, 5, 12, 0xFFBFE0E0);
  f.line(94.5, 140, 94.5, 148, 0xFF6FA35E);
  f.ellipse(94.5, 140, 3.5, 3.5, 0xFFF29BB5);
  f.rect(14, 140, 4, 60, 0xFF6E4A33);
  f.rect(36, 140, 4, 60, 0xFF6E4A33);
  f.rect(14, 140, 26, 4, 0xFF6E4A33);
  f.rect(14, 152, 26, 3, 0xFF6E4A33);
}

void _park(_Ctx c) {
  final b = c.back;
  final season = c.spec.season;
  _skyArt(c, 0, 0, 320, 112);
  final (grassTop, grass, grassLow) = switch (season) {
    Season.spring => (0xFFB6DB94, 0xFF9CCB7A, 0xFF86B866),
    Season.summer => (0xFF8CC46E, 0xFF74B05A, 0xFF5F9A4A),
    Season.autumn => (0xFFCDBB72, 0xFFB8A55A, 0xFFA08C4A),
    Season.winter => (0xFFF4F7FA, 0xFFE6ECF2, 0xFFD6DEE8),
  };
  final sky = _skyColors(c.phase).last;
  b.poly([
    0,
    104,
    60,
    92,
    130,
    100,
    200,
    90,
    260,
    98,
    320,
    92,
    320,
    120,
    0,
    120,
  ], mixArgb(grassLow, sky, 0.45));
  final far = switch (season) {
    Season.spring => 0xFF8DB880,
    Season.summer => 0xFF5E8F58,
    Season.autumn => 0xFFB87A4A,
    Season.winter => 0xFFB7C2CF,
  };
  for (var x = 0.0; x < 320; x += 13) {
    b.ellipse(x + 6, 106 + (x % 3), 8, 7, mixArgb(far, sky, 0.2));
  }
  b.vgrad(0, 110, 320, 90, [grassTop, grass, grassLow]);
  final path = season == Season.winter ? 0xFFD9DEE6 : 0xFFDCC7A4;
  b.poly([150, 110, 170, 110, 262, 200, 104, 200], path);
  b.poly([150, 110, 153, 110, 110, 200, 104, 200], mixArgb(path, 0xFF000000, 0.12));
  // 벤치
  const wood = 0xFFB07A4E;
  const iron = 0xFF4A4A50;
  b.rect(54, 122, 62, 3, wood);
  b.rect(54, 127, 62, 3, wood);
  b.rect(52, 136, 66, 4, wood);
  b.rect(52, 140, 66, 1.5, 0xFF8C5E3A);
  for (final x in const [56.0, 110.0]) {
    b.rect(x, 140, 3, 12, iron);
    b.rect(x, 120, 2, 16, iron);
  }
  // 큰 나무
  b.poly([30, 154, 46, 154, 42, 70, 34, 70], 0xFF7A5238);
  b.rect(41, 76, 2, 70, 0xFF8E6444);
  b.line(38, 90, 18, 64, 0xFF7A5238);
  b.line(40, 82, 64, 58, 0xFF7A5238);
  b.line(39, 84, 63, 57, 0xFF7A5238);
  final canopy = switch (season) {
    Season.spring => const [0xFFEFA0BE, 0xFFF6BCD0, 0xFFFFDCE8],
    Season.summer => const [0xFF4F8E46, 0xFF5E9E4E, 0xFF7BB562],
    Season.autumn => const [0xFFC8572F, 0xFFE08A3C, 0xFFF0B24A],
    Season.winter => const <int>[],
  };
  if (canopy.isEmpty) {
    for (final (x0, y0, x1, y1) in const [
      (36.0, 80.0, 12.0, 52.0),
      (40.0, 74.0, 52.0, 40.0),
      (42.0, 80.0, 74.0, 50.0),
      (24.0, 64.0, 16.0, 44.0),
      (58.0, 60.0, 70.0, 44.0),
    ]) {
      b.line(x0, y0, x1, y1, 0xFF7A5238);
      b.rect(x1 - 3, y1 - 1, 6, 1.5, 0xFFFFFFFF);
    }
  } else {
    for (final (x, y, r, k) in const [
      (38.0, 52.0, 30.0, 0),
      (16.0, 62.0, 18.0, 0),
      (62.0, 60.0, 20.0, 0),
      (30.0, 40.0, 20.0, 1),
      (52.0, 44.0, 18.0, 1),
      (22.0, 56.0, 12.0, 1),
      (40.0, 30.0, 12.0, 2),
      (26.0, 44.0, 7.0, 2),
      (56.0, 36.0, 7.0, 2),
    ]) {
      b.ellipse(x, y, r, r * 0.78, canopy[k]);
    }
  }
  // 오른쪽 작은 나무와 가로등
  b.rect(296, 80, 5, 66, 0xFF7A5238);
  if (canopy.isNotEmpty) {
    b.ellipse(298, 70, 18, 16, canopy[0]);
    b.ellipse(294, 64, 11, 9, canopy[1]);
  }
  b.rect(268, 70, 3, 82, 0xFF3E4A50);
  b.rect(262, 62, 15, 8, 0xFF3E4A50);
  b.rect(264, 70, 11, 4, 0xFFE6E2D4);
  // 바닥의 꽃·낙엽·눈
  final r = math.Random(41);
  final dots = switch (season) {
    Season.spring => const [0xFFFFFFFF, 0xFFF6BCD0, 0xFFFFE08A],
    Season.summer => const [0xFFFFFFFF, 0xFFFFE08A, 0xFFF29BB5],
    Season.autumn => const [0xFFE08A3C, 0xFFC8572F, 0xFFF0B24A],
    Season.winter => const [0xFFFFFFFF, 0xFFDCE6F2, 0xFFFFFFFF],
  };
  for (var k = 0; k < 46; k++) {
    final x = r.nextDouble() * 320;
    final y = 116 + r.nextDouble() * 82;
    if (x > 104 + (y - 110) * -0.5 && x < 170 + (y - 110) * 1.0) continue;
    b.rect(x, y, 2, 1.5, dots[k % dots.length]);
  }
  c.backLights.add((b) {
    if (!c.dark) return;
    b.glow(269.5, 74, 34, 0xFFFFE6A8, 0.55);
    b.rect(264, 70, 11, 4, 0xFFFFF3C8);
  });
  // 앞: 풀 포기와 떨어지는 꽃잎·낙엽·눈
  final f = c.front;
  for (final x in const [6.0, 40.0, 92.0, 134.0, 252.0, 288.0, 314.0]) {
    f.poly([
      x - 5,
      200,
      x - 2,
      189,
      x,
      196,
      x + 2,
      186,
      x + 4,
      196,
      x + 6,
      191,
      x + 7,
      200,
    ], grassLow);
  }
  if (season != Season.summer) {
    final fr = math.Random(97);
    for (var k = 0; k < 22; k++) {
      final x = fr.nextDouble() * 320;
      final y = fr.nextDouble() * 180;
      final col = dots[k % dots.length];
      f.rect(x, y, 2, 1.5, col);
      if (season == Season.autumn) f.rect(x + 1, y + 1.5, 1, 1, mixArgb(col, 0xFF000000, 0.2));
    }
  }
}

void _stadium(_Ctx c) {
  final b = c.back;
  _skyArt(c, 0, 0, 320, 60);
  b.rect(0, 40, 320, 8, 0xFF3E4A60);
  b.rect(0, 48, 320, 48, 0xFF56657E);
  final r = math.Random(7);
  const fans = [0xFFE05A5A, 0xFFF4F1EA, 0xFF4F7FD0, 0xFFF2C14E, 0xFFF29BB5, 0xFF8FD3C1];
  for (var y = 50.0; y < 94; y += 4) {
    for (var x = (y % 8 == 2) ? 3.0 : 1.0; x < 320; x += 4) {
      if (r.nextDouble() < 0.8) b.rect(x, y, 2, 2, fans[r.nextInt(fans.length)]);
    }
  }
  for (final x in const [0.0, 80.0, 160.0, 240.0, 318.0]) {
    b.rect(x, 40, 2, 56, 0xFF2E3848);
  }
  // 전광판과 조명탑
  b.rect(118, 6, 84, 30, 0xFF2A2F3A);
  b.rect(121, 9, 78, 24, 0xFF151A22);
  for (final x in const [28.0, 292.0]) {
    b.rect(x - 1, 0, 2, 44, 0xFF5A6070);
    b.rect(x - 12, 2, 24, 12, 0xFF3E4450);
    for (var ly = 4.0; ly < 13; ly += 4) {
      for (var lx = x - 10; lx < x + 10; lx += 4) {
        b.rect(lx, ly, 3, 2, 0xFFC4CCD6);
      }
    }
  }
  // 외야 펜스와 잔디 줄무늬
  b.rect(0, 96, 320, 8, 0xFF2F6B4E);
  b.rect(0, 96, 320, 1.5, 0xFFF2C14E);
  for (var k = 0; k < 16; k++) {
    b.rect(k * 20.0, 104, 20, 96, k.isEven ? 0xFF5FA55A : 0xFF55994F);
  }
  b.poly([160, 116, 262, 150, 160, 186, 58, 150], 0xFFC98E5E);
  b.poly([160, 128, 226, 150, 160, 172, 94, 150], 0xFF5FA55A);
  b.ellipse(160, 151, 6, 2.5, 0xFFC98E5E);
  for (final (x, y) in const [(160.0, 117.0), (254.0, 150.0), (66.0, 150.0)]) {
    b.rect(x - 2, y - 1, 4, 3, 0xFFF4F1EA);
  }
  b.line(160, 186, 0, 132, 0xFFF4F1EA);
  b.line(160, 186, 320, 132, 0xFFF4F1EA);
  c.backLights.add((b) {
    for (final (x, w, col) in const [
      (126.0, 18.0, 0xFFF2C14E),
      (150.0, 18.0, 0xFFF2C14E),
      (176.0, 18.0, 0xFF8FD3C1),
    ]) {
      b.rect(x, 14, w, 8, col);
    }
    b.rect(126, 25, 68, 3, 0xFFE05A5A);
    if (!c.dark) return;
    for (final x in const [28.0, 292.0]) {
      b.glow(x, 8, 60, 0xFFF4F8FF, 0.5);
      for (var ly = 4.0; ly < 13; ly += 4) {
        for (var lx = x - 10; lx < x + 10; lx += 4) {
          b.rect(lx, ly, 3, 2, 0xFFFFFFFF);
        }
      }
    }
  });
  // 앞: 관중석 의자 줄
  final f = c.front;
  for (final (x0, x1) in const [(0.0, 134.0), (256.0, 320.0)]) {
    for (var x = x0; x < x1; x += 15) {
      f.rect(x + 1, 184, 12, 16, 0xFF3E6FB0);
      f.rect(x + 1, 184, 12, 2, 0xFF6F98D0);
      f.rect(x + 11, 186, 2, 14, 0xFF2E5590);
    }
  }
}

void _office(_Ctx c) {
  final b = c.back;
  b.rect(0, 0, 320, 150, 0xFFE4E8EE);
  b.rect(0, 0, 320, 6, 0xFFF4F6F9);
  b.rect(40, 0, 50, 3, 0xFFFFFFFF);
  b.rect(200, 0, 50, 3, 0xFFFFFFFF);
  b.rect(0, 144, 320, 6, 0xFFC9D0DA);
  // 창과 블라인드
  b.rect(18, 18, 124, 86, 0xFFB8C2CE);
  _skyArt(c, 22, 22, 116, 78);
  _skyline(c, 22, 22, 116, 78, const [0xFFAEB9C8, 0xFF9DAABD, 0xFFC1CAD6]);
  for (var y = 22.0; y < 48; y += 3) {
    b.rect(22, y, 116, 2, 0xFFF4F6F8);
  }
  b.rect(22, 48, 116, 2, 0xFFD5DCE4);
  b.rect(78, 22, 2, 78, 0xFFB8C2CE);
  // 화이트보드
  b.rect(236, 26, 76, 56, 0xFFB8C0CA);
  b.rect(239, 29, 70, 50, 0xFFFBFCFD);
  b.line(244, 40, 262, 36, 0xFF4F7FD0);
  b.line(244, 46, 270, 44, 0xFF4F7FD0);
  b.line(244, 52, 258, 51, 0xFFE05A5A);
  for (final (x, h, col) in const [
    (276.0, 14.0, 0xFF4F7FD0),
    (284.0, 20.0, 0xFF5FA55A),
    (292.0, 26.0, 0xFFE05A5A),
  ]) {
    b.rect(x, 72 - h, 6, h, col);
  }
  b.rect(272, 72, 30, 1, 0xFF6A7480);
  b.rect(240, 82, 68, 2, 0xFF9AA4B0);
  // 벽시계
  b.ellipse(176, 26, 9, 9, 0xFF4A5260);
  b.ellipse(176, 26, 7.5, 7.5, 0xFFFFFFFF);
  b.line(176, 26, 176, 21, 0xFF2E3440);
  b.line(176, 26, 180, 27, 0xFF2E3440);
  // 책장
  b.rect(262, 94, 52, 50, 0xFFB08A68);
  for (final y in const [108.0, 124.0, 140.0]) {
    b.rect(264, y, 48, 2, 0xFF8C6A4E);
  }
  final r = math.Random(11);
  const books = [0xFFE05A5A, 0xFF4F7FD0, 0xFFF2C14E, 0xFF5FA55A, 0xFFB9A7E0, 0xFFF29BB5];
  for (final y in const [96.0, 112.0, 128.0]) {
    for (var x = 266.0; x < 308; x += 4) {
      final h = 8 + r.nextDouble() * 4;
      b.rect(x, y + 12 - h, 3, h, books[r.nextInt(books.length)]);
    }
  }
  // 책상과 모니터
  b.rect(22, 124, 132, 5, 0xFFCDB496);
  b.rect(26, 129, 4, 21, 0xFF9C8466);
  b.rect(146, 129, 4, 21, 0xFF9C8466);
  b.rect(44, 90, 46, 32, 0xFF2E3440);
  b.rect(47, 93, 40, 25, 0xFF9CC3E6);
  for (final (y, w) in const [(97.0, 22.0), (101.0, 30.0), (105.0, 16.0), (109.0, 26.0)]) {
    b.rect(50, y, w, 1.5, 0xFF5A7EA8);
  }
  b.rect(64, 122, 6, 3, 0xFF2E3440);
  b.rect(100, 112, 9, 12, 0xFFF2C4D4);
  b.rect(109, 115, 2, 5, 0xFFF2C4D4);
  for (final (y, col) in const [(121.0, 0xFFE05A5A), (118.0, 0xFF4F7FD0), (115.0, 0xFFF2C14E)]) {
    b.rect(118, y, 26, 3, col);
  }
  // 카펫 타일
  b.rect(0, 150, 320, 50, 0xFF9AA5B4);
  for (var x = 0.0; x < 320; x += 24) {
    b.rect(x, 150, 1, 50, 0xFF8C97A6);
  }
  for (var y = 162.0; y < 200; y += 14) {
    b.rect(0, y, 320, 1, 0xFF8C97A6);
  }
  c.backLights.add((b) {
    b.rect(47, 93, 40, 25, 0xFFB4D6F4);
    for (final (y, w) in const [(97.0, 22.0), (101.0, 30.0), (105.0, 16.0), (109.0, 26.0)]) {
      b.rect(50, y, w, 1.5, 0xFF5A7EA8);
    }
    if (c.dark) {
      b.glow(67, 105, 36, 0xFFB4D6F4, 0.3);
      for (final x in const [65.0, 225.0]) {
        b.glow(x, 2, 50, 0xFFF8FAFF, 0.4);
      }
    }
  });
  // 앞: 사무용 의자
  final f = c.front;
  f.rect(76, 150, 40, 30, 0xFF3A3F4A);
  f.rect(76, 150, 40, 3, 0xFF555C6A);
  f.rect(70, 178, 52, 6, 0xFF2E333C);
  f.rect(94, 184, 4, 10, 0xFF2E333C);
  f.rect(80, 194, 32, 3, 0xFF2E333C);
}

void _gallery(_Ctx c) {
  final b = c.back;
  b.vgrad(0, 0, 320, 150, const [0xFFE6E2DC, 0xFFF5F3EF, 0xFFF2EFEA]);
  b.rect(0, 146, 320, 4, 0xFFE0DBD3);
  b.rect(0, 6, 320, 2, 0xFF4A4A4A);
  // 그림 1: 풍경
  _frame(b, 22, 34, 88, 64, 0xFFC9A55A, 0xFFBFE0EE);
  b.ellipse(88, 52, 6, 6, 0xFFFFE08A);
  b.poly([25, 95, 25, 74, 48, 64, 70, 76, 92, 66, 107, 72, 107, 95], 0xFF8DBE8A);
  b.poly([25, 95, 25, 84, 60, 78, 107, 86, 107, 95], 0xFF6FA35E);
  // 그림 2: 꽃병 정물
  _frame(b, 122, 42, 36, 48, 0xFF3A3A3A, 0xFF3E4A5A);
  b.rect(136, 70, 8, 14, 0xFFBFE0E0);
  for (final (x, y, col) in const [
    (134.0, 62.0, 0xFFF29BB5),
    (142.0, 60.0, 0xFFFFE08A),
    (138.0, 56.0, 0xFFF4F1EA),
    (146.0, 66.0, 0xFFE05A5A),
  ]) {
    b.ellipse(x, y, 4, 4, col);
  }
  // 그림 3: 추상
  _frame(b, 244, 34, 64, 62, 0xFFFFFFFF, 0xFFF4E8DC);
  b.ellipse(262, 58, 12, 12, 0xFFF2B5A0);
  b.rect(272, 66, 30, 26, 0xFF9EC0DB);
  b.ellipse(287, 66, 15, 15, 0xFF9EC0DB);
  b.rect(250, 82, 22, 10, 0xFFE8C26A);
  for (final x in const [60.0, 134.0, 270.0]) {
    b.rect(x, 104, 14, 5, 0xFFFFFFFF);
    b.rect(x + 2, 106, 8, 1, 0xFFB8B4AE);
  }
  // 받침대 위 조각, 벤치
  b.rect(284, 112, 26, 38, 0xFFFFFFFF);
  b.rect(306, 112, 4, 38, 0xFFE6E2DC);
  b.ellipse(297, 100, 6, 10, 0xFFC8C4BE);
  b.ellipse(297, 88, 4, 4, 0xFFC8C4BE);
  b.ellipse(295, 98, 2, 6, 0xFFE0DCD6);
  b.rect(58, 128, 84, 6, 0xFF5A4636);
  b.rect(62, 134, 4, 14, 0xFF4A3828);
  b.rect(134, 134, 4, 14, 0xFF4A3828);
  // 바닥
  b.vgrad(0, 150, 320, 50, const [0xFFDCD5CB, 0xFFCFC6BA]);
  for (final (x, w) in const [(22.0, 88.0), (122.0, 36.0), (244.0, 64.0)]) {
    b.rect(x, 152, w, 20, 0xFFFFFFFF, alpha: 0.18);
  }
  for (var y = 160.0; y < 200; y += 12) {
    b.rect(0, y, 320, 1, 0xFFC4BAAC);
  }
  c.backLights.add((b) {
    for (final x in const [66.0, 140.0, 276.0]) {
      b.poly(
        [x - 3, 10, x + 3, 10, x + 30, 112, x - 30, 112],
        0xFFFFF6DC,
        alpha: c.dark ? 0.2 : 0.12,
      );
      b.rect(x - 3, 7, 6, 4, 0xFF2E2E2E);
      b.ellipse(x, 11, 2, 1, 0xFFFFF6DC);
    }
  });
  // 앞: 차단봉과 벨벳 줄
  final f = c.front;
  for (final x in const [14.0, 118.0]) {
    f.rect(x - 1.5, 158, 3, 38, 0xFFC9A55A);
    f.ellipse(x, 157, 3, 3, 0xFFE0C27A);
    f.ellipse(x, 197, 6, 2, 0xFFC9A55A);
  }
  for (var x = 14.0; x < 118; x += 1) {
    final t = (x - 14) / 104;
    final y = 162 + 10 * math.sin(t * math.pi);
    f.rect(x, y, 1.5, 2.5, 0xFFB0283A);
  }
}

void _restaurant(_Ctx c) {
  final b = c.back;
  b.rect(0, 0, 320, 110, 0xFF8A3A46);
  for (var y = 6.0; y < 104; y += 12) {
    for (var x = (y ~/ 12).isOdd ? 6.0 : 0.0; x < 320; x += 12) {
      b.poly([x + 6, y - 3, x + 9, y, x + 6, y + 3, x + 3, y], 0xFF7C323D);
    }
  }
  b.rect(0, 106, 320, 4, 0xFFC9A55A);
  b.rect(0, 110, 320, 40, 0xFF5A3A2C);
  for (var x = 6.0; x < 320; x += 40) {
    b.rect(x, 116, 32, 28, 0xFF4E3226);
    b.rect(x, 116, 32, 1, 0xFF6E4A3A);
  }
  // 창과 그림
  b.rect(18, 18, 80, 80, 0xFF3E2A22);
  _skyArt(c, 22, 22, 72, 72);
  _skyline(c, 22, 22, 72, 72, const [0xFF6E5A78, 0xFF5A4A68, 0xFF7E6A86]);
  b.rect(57, 22, 2, 72, 0xFF3E2A22);
  _frame(b, 244, 28, 56, 40, 0xFFC9A55A, 0xFF2E2A2A);
  for (final (x, y, r, col) in const [
    (262.0, 56.0, 6.0, 0xFFE05A5A),
    (272.0, 54.0, 5.0, 0xFFF2C14E),
    (280.0, 57.0, 5.0, 0xFF8DBE8A),
  ]) {
    b.ellipse(x, y, r, r, col);
  }
  b.rect(254, 60, 36, 4, 0xFF8C6448);
  for (final x in const [132.0, 224.0, 312.0]) {
    b.rect(x - 1, 40, 2, 10, 0xFFC9A55A);
    b.poly([x - 6, 32, x + 6, 32, x + 4, 40, x - 4, 40], 0xFFF4E3C8);
  }
  _planks(b, 150, 200, 0xFF6E4A36, 0xFF5A3A2A);
  c.backLights.add((b) {
    for (final x in const [132.0, 224.0, 312.0]) {
      b.glow(x, 36, c.dark ? 40 : 26, 0xFFFFD9A0, c.dark ? 0.55 : 0.3);
      b.poly([x - 6, 32, x + 6, 32, x + 4, 40, x - 4, 40], 0xFFFFEED0);
    }
  });
  // 앞: 하얀 식탁보 테이블, 파스타, 와인, 촛불
  final f = c.front;
  f.poly([12, 150, 150, 150, 158, 198, 4, 198], 0xFFF8F4EE);
  for (final x in const [30.0, 62.0, 96.0, 128.0]) {
    f.rect(x, 156, 1.5, 42, 0xFFE2DAD0);
  }
  f.rect(10, 148, 142, 4, 0xFFFFFFFF);
  f.ellipse(58, 148, 17, 4, 0xFFE2DAD0);
  f.ellipse(58, 147, 16, 3.6, 0xFFFFFFFF);
  f.ellipse(58, 146, 8, 2, 0xFFF2C46A);
  f.ellipse(60, 145, 2, 1, 0xFFE05A5A);
  for (final x in const [98.0, 108.0]) {
    f.rect(x, 140, 1, 8, 0xFFE8EEF2);
    f.ellipse(x + 0.5, 147, 3, 1, 0xFFE8EEF2);
    f.ellipse(x + 0.5, 135, 3.5, 4.5, 0xFFE8EEF2);
    f.ellipse(x + 0.5, 137, 3, 2.2, 0xFF8A2232);
  }
  f.rect(126, 134, 4, 14, 0xFFFFF6E6);
  c.frontLights.add((b) {
    b.glow(128, 130, c.dark ? 22 : 12, 0xFFFFD98A, 0.55);
    b.ellipse(128, 130.5, 1.5, 3, 0xFFFFE9A8);
  });
}

void _mall(_Ctx c) {
  final b = c.back;
  b.rect(0, 0, 320, 150, 0xFFEFECE8);
  b.rect(0, 0, 320, 12, 0xFFF7F5F2);
  b.rect(0, 12, 320, 26, 0xFFE6E2DC);
  b.rect(0, 29, 320, 1.5, 0xFFB8C2CA);
  b.rect(0, 30, 320, 8, 0xFFD5E6EE);
  for (var x = 0.0; x < 320; x += 20) {
    b.rect(x, 30, 1, 8, 0xFFB8C2CA);
  }
  // 상점 셋: 옷 · 가방 · 향수
  const signs = [0xFFF29BB5, 0xFF8FD3C1, 0xFFB9A7E0];
  const shops = [(4.0, 92.0), (112.0, 98.0), (226.0, 90.0)];
  for (var i = 0; i < 3; i++) {
    final (x, w) = shops[i];
    b.rect(x, 42, w, 11, signs[i]);
    for (var k = 0; k < 4; k++) {
      b.rect(x + w / 2 - 14 + k * 8, 46, 5, 3, 0xFFFFFFFF);
    }
    b.rect(x, 56, w, 90, 0xFFD5E6EE);
    b.rect(x, 56, w, 2, 0xFFB8C2CA);
    b.rect(x + w / 2 - 0.5, 58, 1, 88, 0xFFB8C2CA);
  }
  for (final x in const [96.0, 210.0, 316.0]) {
    b.rect(x, 38, 12, 112, 0xFFDCD7D0);
  }
  // 옷: 마네킹
  for (final (x, col) in const [(26.0, 0xFFF6C4D4), (68.0, 0xFFC9B4E4)]) {
    b.ellipse(x, 74, 4, 4, 0xFFE8E2DA);
    b.poly([x - 6, 80, x + 6, 80, x + 10, 112, x - 10, 112], col);
    b.rect(x - 0.5, 112, 1, 26, 0xFF9AA4B0);
    b.rect(x - 6, 138, 12, 2, 0xFF9AA4B0);
  }
  // 가방 진열대
  for (final y in const [84.0, 112.0]) {
    b.rect(118, y, 86, 2, 0xFFC9C2BA);
  }
  for (final (x, y, col) in const [
    (124.0, 72.0, 0xFFE05A5A),
    (146.0, 74.0, 0xFFF2C14E),
    (170.0, 70.0, 0xFF3E475D),
    (188.0, 100.0, 0xFFC69473),
    (130.0, 100.0, 0xFF8FD3C1),
  ]) {
    b.rect(x, y, 14, 12, col);
    b.rect(x + 4, y - 4, 6, 1.5, mixArgb(col, 0xFF000000, 0.2));
  }
  // 향수 진열대
  for (final y in const [86.0, 112.0]) {
    b.rect(232, y, 78, 2, 0xFFC9C2BA);
  }
  final r = math.Random(5);
  const tones = [0xFFF6C4D4, 0xFFFFE08A, 0xFFBFE0E0, 0xFFE8C26A];
  for (var x = 240.0; x < 306; x += 13) {
    _bottle(b, x, 86, r.nextBool() ? c.perfume : tones[r.nextInt(tones.length)], s: 0.8);
    _bottle(b, x + 6, 112, tones[r.nextInt(tones.length)], s: 0.8);
  }
  // 반짝이는 바닥
  b.rect(0, 150, 320, 50, 0xFFEDEBE8);
  for (var x = 0.0; x < 320; x += 32) {
    b.rect(x, 150, 1, 50, 0xFFDCD8D2);
  }
  for (var y = 164.0; y < 200; y += 16) {
    b.rect(0, y, 320, 1, 0xFFDCD8D2);
  }
  for (final (x, w) in const [(4.0, 92.0), (112.0, 98.0), (226.0, 90.0)]) {
    b.rect(x, 151, w, 14, 0xFFFFFFFF, alpha: 0.35);
  }
  c.backLights.add((b) {
    for (var x = 20.0; x < 320; x += 60) {
      b.rect(x, 2, 30, 3, 0xFFFFFFFF);
      if (c.dark) b.glow(x + 15, 4, 34, 0xFFFFF8EC, 0.35);
    }
    if (c.dark) {
      for (var i = 0; i < 3; i++) {
        final (x, w) = shops[i];
        b.glow(x + w / 2, 47, w * 0.6, signs[i], 0.3);
      }
    }
  });
  // 앞: 쇼핑백과 화분
  final f = c.front;
  for (final (x, col) in const [(140.0, 0xFFF29BB5), (156.0, 0xFF8FD3C1)]) {
    f.rect(x, 172, 14, 20, col);
    f.rect(x, 172, 14, 2, mixArgb(col, 0xFFFFFFFF, 0.4));
    f.rect(x + 10, 174, 2, 18, mixArgb(col, 0xFF000000, 0.12));
    f.rect(x + 3, 166, 1.5, 6, 0xFF6A6A70);
    f.rect(x + 9, 166, 1.5, 6, 0xFF6A6A70);
    f.rect(x + 3, 166, 7, 1.5, 0xFF6A6A70);
  }
  _plant(f, 300, 198, 0.9, pot: 0xFFE8E2DA);
}

void _sea(_Ctx c) {
  final b = c.back;
  _skyArt(c, 0, 0, 320, 96);
  final seaColors = switch (c.phase) {
    DayPhase.morning => const [0xFF9CC4E0, 0xFF6FA6D0, 0xFF4F88BF],
    DayPhase.day => const [0xFF6FB4E6, 0xFF3F8FCF, 0xFF2E74B5],
    DayPhase.evening => const [0xFFB48AB0, 0xFF7A6AA6, 0xFF4E4F8E],
    DayPhase.night => const [0xFF4A5C98, 0xFF3A4A80, 0xFF2A3A6A],
  };
  b.vgrad(0, 94, 320, 56, seaColors);
  b.ellipse(40, 95, 26, 4, mixArgb(seaColors[0], 0xFF4A6A5A, 0.55));
  b.ellipse(34, 93.5, 12, 3, mixArgb(seaColors[0], 0xFF5E7E62, 0.6));
  b.rect(246, 96, 14, 3, 0xFFF4F1EA);
  b.poly([250, 96, 252, 86, 258, 96], 0xFFF4F1EA);
  final r = math.Random(23);
  for (var k = 0; k < 26; k++) {
    final y = 98 + r.nextDouble() * 48;
    b.rect(
      r.nextDouble() * 320,
      y,
      4 + (y - 94) * 0.12,
      1,
      mixArgb(seaColors[0], 0xFFFFFFFF, 0.35),
    );
  }
  if (c.phase == DayPhase.morning || c.phase == DayPhase.day) {
    for (final (x, y) in const [(200.0, 30.0), (216.0, 38.0), (120.0, 24.0)]) {
      b.line(x - 4, y - 2, x, y, 0xFF5A6070);
      b.line(x, y, x + 4, y - 2, 0xFF5A6070);
    }
  }
  // 모래사장
  b.vgrad(0, 148, 320, 52, const [0xFFE9D3A8, 0xFFF0DDB6, 0xFFE6CC9C]);
  b.rect(0, 148, 320, 5, 0xFFD6BC8C);
  for (var x = 0.0; x < 320; x += 2) {
    b.rect(x, 149 + math.sin(x / 9) * 1.5, 2, 1.5, 0xFFFFFFFF);
  }
  for (var k = 0; k < 40; k++) {
    b.dot(r.nextDouble() * 320, 156 + r.nextDouble() * 44, 0xFFD8BE8E);
  }
  // 파라솔과 돗자리
  b.rect(70, 94, 2, 72, 0xFFEDE6DA);
  double rim(double x) => 110 + 5 * ((x - 71) / 41) * ((x - 71) / 41);
  for (var k = 0; k < 6; k++) {
    final x0 = 30 + k * 13.7;
    final x1 = x0 + 13.7;
    final col = k.isEven ? 0xFFF29BB5 : 0xFFFFFFFF;
    b.poly([x0, rim(x0), x1, rim(x1), 71, 91], col);
    b.ellipse((x0 + x1) / 2, (rim(x0) + rim(x1)) / 2, 6.9, 2.2, col);
  }
  b.rect(68, 89, 6, 3, 0xFFEDE6DA);
  b.poly([40, 172, 104, 168, 110, 186, 46, 190], 0xFF8FD3C1);
  for (var k = 0; k < 4; k++) {
    final x = 52 + k * 14.0;
    b.poly([x, 171, x + 5, 171, x + 7, 188, x + 2, 188], 0xFFF4F1EA);
  }
  c.backLights.add((b) {
    if (c.phase == DayPhase.evening) {
      for (var y = 98.0; y < 146; y += 5) {
        final w = 10 + (y - 98) * 0.4;
        b.rect(96 - w / 2 + math.sin(y) * 3, y, w, 1.5, 0xFFFFC27A);
      }
    } else if (c.night) {
      for (var y = 98.0; y < 146; y += 6) {
        final w = 6 + (y - 98) * 0.25;
        b.rect(237 - w / 2 + math.sin(y) * 2, y, w, 1, 0xFFDDE6FF);
      }
    }
  });
  // 앞: 불가사리와 조개
  final f = c.front;
  f.poly([
    292,
    182,
    294,
    187,
    299,
    187,
    295,
    190,
    297,
    195,
    292,
    192,
    287,
    195,
    289,
    190,
    285,
    187,
    290,
    187,
  ], 0xFFF29A6A);
  f.ellipse(268, 192, 4, 3, 0xFFF6D2C6);
  f.rect(266, 191, 4, 1, 0xFFE8B4A6);
}

// ── 뿌린 시점(언제?) 장면 ───────────────────────────────

/// 격자 타일.
void _tiles(_Brush b, double x, double y, double w, double h, double s, int base, int line) {
  b.rect(x, y, w, h, base);
  for (var tx = x + s; tx < x + w; tx += s) {
    b.rect(tx, y, 1, h, line);
  }
  for (var ty = y + s; ty < y + h; ty += s) {
    b.rect(x, ty, w, 1, line);
  }
}

/// 잠들기 전: 창문 너머 하늘, 커튼, 머리맡 스탠드, 포근한 침대.
void _bedroom(_Ctx c) {
  final b = c.back;
  b.rect(0, 0, 320, 150, 0xFFE2D9EC);
  for (var row = 0; row * 16.0 + 10 < 134; row++) {
    for (var x = row.isOdd ? 6.0 : 14.0; x < 320; x += 16) {
      b.rect(x, row * 16.0 + 10, 2, 2, 0xFFD2C6E0);
    }
  }
  b.rect(0, 136, 320, 14, 0xFFD8CCE4);
  b.rect(0, 136, 320, 1.5, 0xFFF4EEF8);
  b.rect(0, 148, 320, 2, 0xFFB7A6C6);
  _planks(b, 150, 200, 0xFFB98C6A, 0xFF9C7354);
  // 창문과 커튼
  b.rect(22, 18, 92, 80, 0xFFF7F2FA);
  _skyArt(c, 27, 23, 82, 70);
  b.rect(66.5, 23, 3, 70, 0xFFF7F2FA);
  b.rect(27, 56, 82, 3, 0xFFF7F2FA);
  b.rect(18, 97, 100, 5, 0xFFFFFFFF);
  b.rect(10, 12, 116, 3, 0xFF8A7A9C);
  b.poly([12, 14, 34, 14, 30, 120, 10, 124], 0xFF6F7FAE);
  b.poly([102, 14, 124, 14, 126, 124, 106, 120], 0xFF6F7FAE);
  for (final x in const [17.0, 25.0, 109.0, 117.0]) {
    b.rect(x, 16, 1.5, 100, 0xFF5D6C9A);
  }
  // 침대
  b.rect(214, 84, 106, 60, 0xFF9C7A64);
  b.ellipse(267, 86, 53, 10, 0xFF9C7A64);
  b.rect(220, 90, 94, 3, 0xFFB8957C);
  b.rect(206, 116, 114, 42, 0xFFFFFBF6);
  b.ellipse(248, 117, 18, 7, 0xFFFFFFFF);
  b.ellipse(288, 117, 18, 7, 0xFFF2ECF8);
  b.poly([206, 128, 320, 124, 320, 160, 206, 162], 0xFF9BA9D8);
  for (var x = 214.0; x < 320; x += 12) {
    b.rect(x, 129, 2, 31, 0xFF8796C8);
  }
  b.rect(206, 160, 114, 4, 0xFF7F8CC0);
  b.rect(210, 164, 4, 10, 0xFF7C5E48);
  // 곰 인형
  b.ellipse(302, 111, 7, 7, 0xFFD9A878);
  b.ellipse(302, 102, 5, 5, 0xFFD9A878);
  b.ellipse(298, 98, 2, 2, 0xFFD9A878);
  b.ellipse(306, 98, 2, 2, 0xFFD9A878);
  // 협탁·스탠드·향수
  b.rect(132, 116, 36, 4, 0xFFC9A486);
  b.rect(134, 120, 32, 28, 0xFFB98A64);
  b.rect(134, 132, 32, 1.5, 0xFF9C7050);
  b.rect(148, 125, 4, 2, 0xFFE8D2BC);
  b.rect(148, 138, 4, 2, 0xFFE8D2BC);
  b.rect(144, 98, 2, 18, 0xFF8C6A50);
  b.poly([136, 86, 154, 86, 151, 99, 139, 99], 0xFFFFE6BC);
  _bottle(b, 160, 116, c.perfume, s: 0.7);
  // 러그
  b.ellipse(200, 184, 80, 13, 0xFFD6CCE6);
  b.ellipse(200, 184, 68, 10, 0xFFC6B8DC);
  c.backLights.add((b) {
    b.glow(145, 92, c.dark ? 64 : 26, 0xFFFFDCA0, c.dark ? 0.6 : 0.2);
    b.poly([136, 86, 154, 86, 151, 99, 139, 99], 0xFFFFEFC8);
  });
}

/// 샤워 후: 김 서린 유리 샤워 부스, 타일 벽, 수건과 욕실 선반.
void _bathroom(_Ctx c) {
  final b = c.back;
  _tiles(b, 0, 0, 320, 150, 14, 0xFFEAF3F1, 0xFFD3E2DF);
  b.rect(0, 92, 320, 3, 0xFF9CC8C0);
  _tiles(b, 0, 150, 320, 50, 16, 0xFFC9D3DA, 0xFFB2BEC8);
  b.rect(0, 148, 320, 2, 0xFFA9B6BF);
  // 작은 불투명 창
  b.rect(150, 16, 48, 30, 0xFFFFFFFF);
  b.rect(153, 19, 42, 24, 0xFFDCEBF2);
  b.rect(173, 19, 2, 24, 0xFFFFFFFF);
  // 샤워 부스
  _tiles(b, 18, 14, 102, 156, 12, 0xFFDDE8EE, 0xFFC7D6DE);
  b.rect(52, 14, 3, 18, 0xFF9AA6B2);
  b.ellipse(53.5, 34, 12, 3, 0xFFB9C3CE);
  for (var k = 0; k < 7; k++) {
    b.line(45 + k * 3, 39, 42 + k * 3.6, 64, 0xFFBFE0F0);
  }
  b.rect(96, 92, 10, 3, 0xFFB9C3CE);
  b.ellipse(101, 100, 3, 3, 0xFFB9C3CE);
  b.rect(18, 166, 102, 8, 0xFFE6EEF2);
  b.rect(18, 14, 102, 152, 0xFFCFE8F4, alpha: 0.35);
  b.line(28, 150, 68, 40, 0xFFFFFFFF);
  b.line(36, 152, 76, 42, 0xFFF2FAFF);
  b.line(90, 124, 112, 72, 0xFFFFFFFF);
  b.rect(14, 10, 4, 164, 0xFFB9C3CE);
  b.rect(120, 10, 4, 164, 0xFFB9C3CE);
  b.rect(14, 10, 110, 4, 0xFFB9C3CE);
  // 수건걸이와 수건
  b.rect(250, 68, 54, 3, 0xFFB9C3CE);
  b.rect(256, 71, 18, 42, 0xFFF5BCC6);
  b.rect(256, 104, 18, 2, 0xFFE89EAD);
  b.rect(278, 71, 18, 34, 0xFFFFFFFF);
  b.rect(278, 98, 18, 2, 0xFFE0E6EA);
  // 선반과 병들
  b.rect(238, 128, 74, 4, 0xFFF2F6F8);
  b.rect(238, 132, 74, 1.5, 0xFFC7D2DA);
  _bottle(b, 252, 128, c.perfume, s: 0.8);
  b.rect(264, 116, 8, 12, 0xFFFFFFFF);
  b.rect(266, 112, 4, 4, 0xFF9CC8C0);
  b.rect(278, 118, 9, 10, 0xFFB9D7C9);
  b.ellipse(298, 124, 5, 4, 0xFFFFD6E0);
  // 발매트
  b.rect(150, 178, 100, 14, 0xFFF7D2DC);
  for (var x = 152.0; x < 250; x += 6) {
    b.rect(x, 178, 2, 14, 0xFFF0C0CE);
  }
  _plant(b, 304, 176, 0.6, pot: 0xFFE3E8EC);
  // 수증기
  for (final (x, y, r) in const [
    (60.0, 72.0, 22.0),
    (92.0, 54.0, 18.0),
    (40.0, 104.0, 20.0),
    (140.0, 64.0, 16.0),
  ]) {
    b.ellipse(x, y, r, r * 0.6, 0xFFFFFFFF, alpha: 0.35);
  }
}

/// 운동 후: 높은 창, 거울 벽, 덤벨 랙, 러닝머신, 고무 바닥.
void _gym(_Ctx c) {
  final b = c.back;
  b.rect(0, 0, 320, 150, 0xFFD9D8DC);
  b.rect(0, 0, 320, 28, 0xFFCBCACF);
  b.rect(24, 4, 272, 20, 0xFFF4F4F6);
  _skyArt(c, 26, 6, 268, 16);
  for (final x in const [92.0, 160.0, 228.0]) {
    b.rect(x, 6, 3, 16, 0xFFF4F4F6);
  }
  b.rect(0, 28, 320, 2, 0xFFB5B4BA);
  // 거울 벽
  b.rect(118, 36, 164, 76, 0xFF9BA3AE);
  b.rect(121, 39, 158, 70, 0xFFC9DCE6);
  b.line(140, 102, 170, 42, 0xFFE8F3F8);
  b.line(150, 106, 182, 42, 0xFFDCEBF2);
  b.line(240, 102, 262, 54, 0xFFE8F3F8);
  // 포인트 띠와 아래 벽
  b.rect(0, 112, 320, 8, 0xFFE0745A);
  b.rect(0, 120, 320, 3, 0xFF3F4A5A);
  b.rect(0, 123, 320, 27, 0xFFC9C8CD);
  b.rect(0, 148, 320, 2, 0xFF3F4A5A);
  _tiles(b, 0, 150, 320, 50, 20, 0xFF5B5E66, 0xFF4D5058);
  // 덤벨 랙
  b.rect(10, 124, 96, 4, 0xFF3F4A5A);
  b.rect(10, 142, 96, 4, 0xFF3F4A5A);
  b.rect(12, 128, 3, 40, 0xFF3F4A5A);
  b.rect(101, 128, 3, 40, 0xFF3F4A5A);
  const colors = [0xFFE0745A, 0xFF6FA0D8, 0xFFF0C04A, 0xFF7CC08C];
  for (var k = 0; k < 4; k++) {
    final x = 22.0 + k * 21;
    for (final y in const [117.0, 135.0]) {
      b.rect(x - 1, y + 2, 14, 2, 0xFF9AA6B2);
      b.rect(x - 4, y - 1, 5, 8, colors[k]);
      b.rect(x + 11, y - 1, 5, 8, colors[k]);
    }
  }
  // 러닝머신
  b.poly([238, 176, 318, 170, 318, 182, 240, 186], 0xFF3A3D45);
  b.rect(240, 182, 78, 4, 0xFF2E3138);
  b.rect(296, 118, 4, 56, 0xFF5B5E66);
  b.rect(284, 110, 32, 12, 0xFF3A3D45);
  b.rect(287, 113, 14, 6, 0xFF7FE0C8);
  b.rect(268, 122, 32, 3, 0xFF5B5E66);
  // 케틀벨·요가 매트·물병·수건
  b.ellipse(128, 180, 7, 6, 0xFF3A3D45);
  b.ellipse(128, 172, 4, 3, 0xFF3A3D45);
  b.ellipse(128, 172, 2, 1.5, 0xFF5B5E66);
  b.rect(138, 160, 32, 8, 0xFF9C8FD8);
  b.ellipse(138, 164, 4, 4, 0xFF8577C8);
  b.rect(108, 166, 5, 14, 0xFF6FA0D8);
  b.rect(108, 163, 5, 3, 0xFFF4F4F6);
  b.rect(150, 184, 26, 6, 0xFFFFFFFF);
}

/// 출근 전: 현관문, 신발장 위 열쇠·향수, 둥근 거울, 코트와 가방, 벽시계.
void _entrance(_Ctx c) {
  final b = c.back;
  b.rect(0, 0, 320, 150, 0xFFEFE4D4);
  b.rect(0, 120, 320, 30, 0xFFE4D5C0);
  b.rect(0, 120, 320, 2, 0xFFFFF6EA);
  for (var x = 8.0; x < 320; x += 24) {
    b.rect(x, 124, 1, 24, 0xFFD6C4AC);
  }
  _planks(b, 150, 200, 0xFFC9A27E, 0xFFAD875F);
  // 현관문과 타일 단차
  b.rect(250, 30, 62, 124, 0xFF8A6A54);
  b.rect(255, 35, 52, 119, 0xFF6E8DA8);
  b.rect(260, 42, 42, 46, 0xFF7E9DB8);
  b.rect(260, 96, 42, 50, 0xFF7E9DB8);
  b.rect(296, 92, 6, 3, 0xFFD8B25A);
  b.ellipse(281, 52, 1.6, 1.6, 0xFF3F4A5A);
  _tiles(b, 236, 154, 84, 46, 14, 0xFFD9D4CC, 0xFFC4BEB4);
  b.rect(236, 152, 84, 3, 0xFFB09A80);
  // 신발장과 그 위
  b.rect(16, 96, 86, 54, 0xFFF4EDE2);
  b.rect(16, 94, 86, 4, 0xFFD9C2AA);
  b.rect(58, 98, 2, 52, 0xFFE0D2BE);
  b.rect(52, 120, 3, 6, 0xFFC9A486);
  b.rect(63, 120, 3, 6, 0xFFC9A486);
  b.ellipse(34, 92, 9, 2.4, 0xFFE8D2BC);
  b.rect(30, 88, 6, 3, 0xFFD8B25A);
  _bottle(b, 54, 94, c.perfume, s: 0.75);
  _plant(b, 88, 94, 0.55);
  b.ellipse(58, 56, 22, 26, 0xFFD9B98A);
  b.ellipse(58, 56, 19, 23, 0xFFD6E8EE);
  b.line(48, 62, 60, 44, 0xFFFFFFFF);
  // 옷걸이: 트렌치코트와 가방
  b.rect(128, 50, 74, 3, 0xFF8C6A50);
  for (final x in const [140.0, 166.0, 192.0]) {
    b.rect(x, 53, 2, 5, 0xFF8C6A50);
  }
  b.poly([132, 58, 150, 58, 154, 114, 128, 114], 0xFFC59A6A);
  b.rect(140, 58, 2, 56, 0xFFAD8556);
  b.rect(165, 58, 3, 10, 0xFF7B5638);
  b.rect(156, 66, 22, 18, 0xFF7B5638);
  b.rect(156, 66, 22, 5, 0xFF8E6748);
  // 벽시계와 우산꽂이
  b.ellipse(222, 40, 10, 10, 0xFFFFFFFF);
  b.ellipse(222, 40, 8.5, 8.5, 0xFFF6F0E6);
  b.line(222, 40, 222, 33, 0xFF3F4A5A);
  b.line(222, 40, 227, 42, 0xFF3F4A5A);
  b.rect(226, 128, 14, 22, 0xFF8FA8B8);
  b.line(230, 128, 228, 104, 0xFFE0745A);
  b.ellipse(228, 104, 3, 2, 0xFFE0745A);
  // 현관 매트
  b.rect(160, 180, 80, 12, 0xFFB7C9B2);
  b.rect(163, 182, 74, 8, 0xFFA5B9A0);
}

/// 외출 전: 옷이 걸린 행거, 신발, 전신 거울, 모자·가방 선반.
void _dressRoom(_Ctx c) {
  final b = c.back;
  b.rect(0, 0, 320, 150, 0xFFF6E7EA);
  for (var x = 0.0; x < 320; x += 20) {
    b.rect(x, 0, 10, 136, 0xFFF2DEE3);
  }
  b.rect(0, 136, 320, 14, 0xFFEBD3D9);
  b.rect(0, 136, 320, 1.5, 0xFFFFF4F6);
  _planks(b, 150, 200, 0xFFD4B095, 0xFFBC9677);
  // 행거와 옷
  b.rect(10, 40, 122, 3, 0xFFB9C3CE);
  b.rect(12, 43, 3, 112, 0xFFB9C3CE);
  b.rect(127, 43, 3, 112, 0xFFB9C3CE);
  const clothes = [
    0xFFF2C4D4,
    0xFF9EC0DB,
    0xFFF5EADB,
    0xFFA4C4AC,
    0xFFC9B4E4,
    0xFF3E475D,
    0xFFF3DB98,
  ];
  for (var k = 0; k < clothes.length; k++) {
    final x = 21.0 + k * 15;
    final long = k.isEven;
    b.line(x + 5, 43, x + 5, 47, 0xFF9AA6B2);
    b.poly([x, 48, x + 10, 48, x + 12, long ? 112 : 92, x - 2, long ? 112 : 92], clothes[k]);
    b.rect(x - 1, 48, 12, 3, mixArgb(clothes[k], 0xFFFFFFFF, 0.3));
  }
  const shoes = [0xFF3E475D, 0xFFF2C4D4, 0xFFFFFFFF, 0xFF7B5638];
  for (var k = 0; k < shoes.length; k++) {
    b.ellipse(24.0 + k * 26, 146, 7, 3, shoes[k]);
  }
  // 전신 거울
  b.rect(256, 30, 44, 124, 0xFFD9B98A);
  b.rect(260, 34, 36, 116, 0xFFD6E8EE);
  b.line(266, 140, 288, 60, 0xFFFFFFFF);
  b.line(272, 146, 294, 66, 0xFFF4FAFC);
  // 선반: 모자·가방·향수
  b.rect(148, 60, 74, 4, 0xFFE8D2BC);
  b.ellipse(166, 55, 14, 4, 0xFFE6C88C);
  b.ellipse(166, 50, 8, 5, 0xFFE6C88C);
  b.rect(188, 44, 18, 16, 0xFFE07D93);
  b.line(191, 44, 197, 36, 0xFFE07D93);
  b.line(197, 36, 203, 44, 0xFFE07D93);
  _bottle(b, 214, 60, c.perfume, s: 0.7);
  // 스툴과 러그
  b.ellipse(200, 184, 76, 12, 0xFFF0D4DC);
  b.ellipse(200, 184, 64, 9, 0xFFE8C2CE);
  b.rect(136, 160, 26, 12, 0xFFB9A0D8);
  b.ellipse(149, 160, 14, 5, 0xFFC9B4E4);
}

/// 약속 전: 전구 두른 화장대 거울, 향수와 립스틱, 꽃, 창밖 하늘.
void _vanity(_Ctx c) {
  final b = c.back;
  b.rect(0, 0, 320, 150, 0xFFF1DCD8);
  b.rect(0, 112, 320, 38, 0xFFE8CEC9);
  b.rect(0, 112, 320, 2, 0xFFFAEDEA);
  for (var x = 10.0; x < 320; x += 30) {
    b.rect(x, 118, 22, 26, 0xFFEDD5D0);
  }
  _planks(b, 150, 200, 0xFFB98C6A, 0xFF9C7354);
  // 창문
  b.rect(240, 20, 64, 70, 0xFFFFF7EE);
  _skyArt(c, 244, 24, 56, 62);
  b.rect(270.5, 24, 3, 62, 0xFFFFF7EE);
  b.rect(236, 88, 72, 4, 0xFFFFFFFF);
  // 화장대 거울과 전구
  b.rect(30, 30, 100, 76, 0xFFFFFFFF);
  b.rect(36, 36, 88, 64, 0xFFD6E8EE);
  b.line(48, 90, 74, 44, 0xFFFFFFFF);
  b.line(56, 94, 82, 48, 0xFFF4FAFC);
  final bulbs = <(double, double)>[
    for (var k = 0; k < 6; k++) (38.0 + k * 16.8, 33.0),
    for (var k = 1; k < 4; k++) (33.0, 33.0 + k * 17),
    for (var k = 1; k < 4; k++) (127.0, 33.0 + k * 17),
  ];
  for (final (x, y) in bulbs) {
    b.ellipse(x, y, 3, 3, 0xFFFFF0C8);
  }
  b.rect(20, 106, 120, 6, 0xFFF6EEE8);
  b.rect(20, 112, 120, 3, 0xFFD9C2AA);
  b.rect(26, 115, 108, 14, 0xFFEFE3D8);
  b.rect(80, 115, 1.5, 14, 0xFFD9C2AA);
  b.rect(50, 120, 6, 2, 0xFFD8B25A);
  b.rect(104, 120, 6, 2, 0xFFD8B25A);
  b.rect(24, 129, 4, 21, 0xFFD9C2AA);
  b.rect(132, 129, 4, 21, 0xFFD9C2AA);
  // 향수, 립스틱, 꽃병
  _bottle(b, 60, 106, c.perfume);
  _bottle(b, 74, 106, 0xFFF3C6D3, s: 0.7);
  b.rect(88, 98, 3, 8, 0xFFE0405A);
  b.rect(88, 102, 3, 4, 0xFFD8B25A);
  b.rect(112, 94, 8, 12, 0xFFDDEFF4);
  b.ellipse(113, 88, 4, 4, 0xFFF5A0B4);
  b.ellipse(119, 90, 3.5, 3.5, 0xFFFFC8D4);
  b.ellipse(116, 84, 3.5, 3.5, 0xFFF08CA4);
  // 스툴과 러그
  b.ellipse(80, 146, 18, 6, 0xFFF5BCC6);
  b.rect(70, 146, 3, 16, 0xFFC9A486);
  b.rect(87, 146, 3, 16, 0xFFC9A486);
  b.ellipse(200, 184, 78, 13, 0xFFF3D6DC);
  b.ellipse(200, 184, 64, 9, 0xFFEAC2CC);
  c.backLights.add((b) {
    for (final (x, y) in bulbs) {
      b.glow(x, y, c.dark ? 12 : 7, 0xFFFFE8B0, c.dark ? 0.6 : 0.35);
      b.ellipse(x, y, 3, 3, 0xFFFFF6DC);
    }
  });
}

/// 뿌린 자리마다 향수 색으로 반짝이고, 향 알갱이가 위로 떠오릅니다.
void _sparkles(_Ctx c) {
  if (c.spec.sparkles.isEmpty) return;
  final f = c.front;
  final glow = mixArgb(c.perfume, 0xFFFFFFFF, 0.45);
  const arm = 2.4;
  final r = math.Random(c.spec.sparkles.length * 31 + c.perfume);
  for (final (x, y) in c.spec.sparkles) {
    final sx = x + (r.nextDouble() - 0.5) * 4;
    final sy = y + (r.nextDouble() - 0.5) * 4;
    f.glow(sx, sy, 8, glow, 0.4);
    f.rect(sx - arm, sy, arm * 2 + 1, 1, glow);
    f.rect(sx, sy - arm, 1, arm * 2 + 1, glow);
    f.dot(sx, sy, 0xFFFFFFFF);
    for (var k = 1; k <= 3; k++) {
      f.dot(
        sx + k * 3.0 + r.nextDouble() * 2,
        sy - k * 4.5 - r.nextDouble() * 2,
        k == 3 ? glow : 0xFFFFFFFF,
      );
    }
  }
}
