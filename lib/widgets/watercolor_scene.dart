import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/diary_place.dart';
import '../pixel/diary_scene.dart';

/// 파이널판타지 택틱스(요시다 아키히코) 감성의 풍성한 동화 수채화 다이어리 배경 렌더러.
/// 15개 장소 × 4개 시간대 × 4계절을 다층 수채화 워시·세피아 펜선·소품 디테일로 그립니다.
void paintWatercolorSceneBack(Canvas canvas, Size size, DiarySceneSpec spec) {
  final w = size.width;
  final h = size.height;
  final (skyTop, skyBot, sunColor, ambientTint) = _skyPalette(spec.phase);
  final ink = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(0.75, w * 0.0028)
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF563B32).withValues(alpha: 0.44);
  final softInk = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(0.55, w * 0.0018)
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF6B4C42).withValues(alpha: 0.28);

  if (spec.place.indoor) {
    _paintIndoorRoom(canvas, w, h, spec, skyTop, skyBot, sunColor, ambientTint, ink, softInk);
  } else {
    _paintOutdoorScene(canvas, w, h, spec, skyTop, skyBot, sunColor, ink, softInk);
  }

  // 수채화 종이 텍스처 & 양피지 가장자리 워시(전체 톤을 시그니처 수채화 아바타와 자연스럽게 결속)
  _paintWatercolorPaperWash(canvas, w, h, ambientTint, spec.key.hashCode);
}

/// 아바타 앞쪽에 얹는 은은한 수채화 햇살 빛줄기 레이어(흰 동그라미·별빛·보케 제거).
void paintWatercolorSceneFront(Canvas canvas, Size size, DiarySceneSpec spec) {
  final w = size.width;
  final h = size.height;

  // 시간대별 대각선 햇살 / 노을 빛줄기만 은은하게 유지
  if (spec.phase != DayPhase.night) {
    final rayColor = spec.phase == DayPhase.evening
        ? const Color(0xFFFFD4B0)
        : const Color(0xFFFFF8E6);
    for (final (x1, x2, alpha) in const [(0.56, 0.88, 0.16), (0.76, 1.04, 0.10)]) {
      final beam = Path()
        ..moveTo(w * x1, 0)
        ..lineTo(w * x2, 0)
        ..lineTo(w * (x2 - 0.34), h)
        ..lineTo(w * (x1 - 0.36), h)
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              rayColor.withValues(alpha: alpha),
              rayColor.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTWH(0, 0, w, h)),
      );
    }
  }
}

/// 시간대에 따른 캐릭터 수채화 조명 틴트.
Color watercolorAvatarTint(DayPhase phase) => switch (phase) {
  DayPhase.morning => const Color(0xFFFFF7EF),
  DayPhase.day => const Color(0xFFFFFFFF),
  DayPhase.evening => const Color(0xFFFFECE2),
  DayPhase.night => const Color(0xFFE7E8F8),
};

(Color, Color, Color, Color) _skyPalette(DayPhase phase) => switch (phase) {
  DayPhase.morning => (
    const Color(0xFFF6D5BE),
    const Color(0xFFFDF0E2),
    const Color(0xFFFFD898),
    const Color(0xFFD89B7C),
  ),
  DayPhase.day => (
    const Color(0xFFB7D9EE),
    const Color(0xFFF3F6F0),
    const Color(0xFFFFF2C2),
    const Color(0xFF9BB4C8),
  ),
  DayPhase.evening => (
    const Color(0xFF8F77AD),
    const Color(0xFFF7BC9E),
    const Color(0xFFFFBC76),
    const Color(0xFFB87886),
  ),
  DayPhase.night => (
    const Color(0xFF282F54),
    const Color(0xFF564D79),
    const Color(0xFFFFF2C6),
    const Color(0xFF282644),
  ),
};

void _paintWatercolorPaperWash(Canvas canvas, double w, double h, Color ambientTint, int seed) {
  final rnd = math.Random(seed);
  // 부드러운 수채화 물번짐 블룸 3~4개
  for (var i = 0; i < 4; i++) {
    final cx = w * (0.1 + rnd.nextDouble() * 0.8);
    final cy = h * (0.1 + rnd.nextDouble() * 0.8);
    final r = w * (0.18 + rnd.nextDouble() * 0.16);
    canvas.drawCircle(
      Offset(cx, cy),
      r,
      Paint()
        ..color = (i.isEven ? const Color(0xFFFFFBF4) : ambientTint).withValues(alpha: 0.05)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
  }
  // 가장자리 따뜻한 수채화 비네팅
  canvas.drawRect(
    Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.15),
        radius: 1.02,
        colors: [Colors.transparent, ambientTint.withValues(alpha: 0.16)],
      ).createShader(Rect.fromLTWH(0, 0, w, h)),
  );
}

// ── 야외 수채화 배경 (바다 · 공원 · 야외 테라스/스타디움) ──────────────────

void _paintOutdoorScene(
  Canvas canvas,
  double w,
  double h,
  DiarySceneSpec spec,
  Color skyTop,
  Color skyBot,
  Color sunColor,
  Paint ink,
  Paint softInk,
) {
  // 다층 수채화 하늘 워시
  canvas.drawRect(
    Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [skyTop, Color.lerp(skyTop, skyBot, 0.55)!, skyBot],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, w, h)),
  );

  // 몽글몽글한 수채화 구름층
  final cloudBase = spec.phase == DayPhase.evening
      ? const Color(0xFFFFE0CF)
      : (spec.phase == DayPhase.night ? const Color(0xFF7B73A1) : Colors.white);
  for (final (cx, cy, rx, ry, a) in const [
    (0.18, 0.18, 0.19, 0.055, 0.52),
    (0.32, 0.22, 0.14, 0.042, 0.38),
    (0.74, 0.15, 0.22, 0.062, 0.54),
    (0.86, 0.21, 0.15, 0.045, 0.40),
    (0.50, 0.27, 0.16, 0.040, 0.34),
  ]) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * cx, h * cy), width: w * rx * 2, height: h * ry * 2),
      Paint()
        ..color = cloudBase.withValues(alpha: spec.phase == DayPhase.night ? a * 0.35 : a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
  }

  // 해 또는 초승달 + 은하 별빛
  final celestial = Offset(w * 0.78, h * 0.21);
  canvas.drawCircle(
    celestial,
    w * 0.11,
    Paint()
      ..color = sunColor.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
  );
  canvas.drawCircle(celestial, w * 0.044, Paint()..color = sunColor.withValues(alpha: 0.94));
  if (spec.phase == DayPhase.night) {
    for (final (sx, sy, sz) in const [
      (0.12, 0.13, 0.012),
      (0.26, 0.09, 0.008),
      (0.41, 0.15, 0.010),
      (0.58, 0.10, 0.012),
      (0.90, 0.27, 0.009),
      (0.67, 0.18, 0.007),
    ]) {
      _drawFourPointStar(canvas, Offset(w * sx, h * sy), w * sz, const Color(0xFFFFF7D8));
    }
  }

  switch (spec.place) {
    case DiaryPlace.sea:
      _paintSeaScene(canvas, w, h, spec, sunColor, ink, softInk);
    case DiaryPlace.stadium:
      _paintTerraceStadiumScene(canvas, w, h, spec, ink, softInk);
    default:
      _paintParkScene(canvas, w, h, spec, ink, softInk);
  }
}

void _paintSeaScene(
  Canvas canvas,
  double w,
  double h,
  DiarySceneSpec spec,
  Color sunColor,
  Paint ink,
  Paint softInk,
) {
  final seaTop = h * 0.47;
  final beachTop = h * 0.72;

  // 먼 수평선 곶 + 등대 실루엣
  final cape = Path()
    ..moveTo(0, seaTop)
    ..quadraticBezierTo(w * 0.10, seaTop - h * 0.07, w * 0.24, seaTop)
    ..close();
  canvas.drawPath(
    cape,
    Paint()
      ..color = (spec.phase == DayPhase.night ? const Color(0xFF43486B) : const Color(0xFFA7B7C9))
          .withValues(alpha: 0.62),
  );
  // 작은 흰 등대
  final lhRect = Rect.fromLTWH(w * 0.11, seaTop - h * 0.115, w * 0.022, h * 0.072);
  canvas.drawRect(lhRect, Paint()..color = const Color(0xFFFFFBF4).withValues(alpha: 0.85));
  canvas.drawRect(
    Rect.fromLTWH(
      lhRect.left,
      lhRect.top + lhRect.height * 0.25,
      lhRect.width,
      lhRect.height * 0.2,
    ),
    Paint()..color = const Color(0xFFD88488).withValues(alpha: 0.75),
  );
  canvas.drawRect(lhRect, softInk);

  // 다층 에메랄드·파스텔 바다
  final seaDeep = spec.phase == DayPhase.night
      ? const Color(0xFF2D4368)
      : (spec.phase == DayPhase.evening ? const Color(0xFF6B85A8) : const Color(0xFF6DAEC9));
  final seaShallow = spec.phase == DayPhase.night
      ? const Color(0xFF4A6388)
      : (spec.phase == DayPhase.evening ? const Color(0xFFD9A6A2) : const Color(0xFFAAD7E2));
  canvas.drawRect(
    Rect.fromLTRB(0, seaTop, w, beachTop + h * 0.04),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [seaDeep, seaShallow, const Color(0xFFE7F3F4)],
        stops: const [0.0, 0.65, 1.0],
      ).createShader(Rect.fromLTRB(0, seaTop, w, beachTop)),
  );

  // 햇빛·달빛 반사 물결
  for (var i = 0; i < 6; i++) {
    final y = seaTop + (beachTop - seaTop) * (0.12 + i * 0.15);
    final spread = 0.06 + i * 0.018;
    canvas.drawLine(
      Offset(w * (0.78 - spread), y),
      Offset(w * (0.78 + spread * 0.9), y),
      Paint()
        ..strokeWidth = 1.6 - i * 0.12
        ..strokeCap = StrokeCap.round
        ..color = sunColor.withValues(alpha: 0.62 - i * 0.07),
    );
  }
  // 먼 돛단배 1척
  final sail = Path()
    ..moveTo(w * 0.34, seaTop + h * 0.05)
    ..lineTo(w * 0.365, seaTop - h * 0.02)
    ..lineTo(w * 0.38, seaTop + h * 0.05)
    ..close();
  canvas.drawPath(sail, Paint()..color = Colors.white.withValues(alpha: 0.85));
  canvas.drawPath(sail, softInk);

  // 부드러운 백사장 + 물결 포말 2겹
  final sand = Path()
    ..moveTo(0, beachTop + h * 0.04)
    ..quadraticBezierTo(w * 0.32, beachTop - h * 0.05, w * 0.68, beachTop + h * 0.015)
    ..quadraticBezierTo(w * 0.86, beachTop + h * 0.045, w, beachTop - h * 0.01)
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  canvas.drawPath(
    sand,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF6E6D0), Color(0xFFE7CCAC)],
      ).createShader(Rect.fromLTRB(0, beachTop, w, h)),
  );
  for (final (dy, alpha) in const [(0.0, 0.84), (0.022, 0.44)]) {
    canvas.drawPath(
      Path()
        ..moveTo(0, beachTop + h * (0.04 + dy))
        ..quadraticBezierTo(
          w * 0.32,
          beachTop - h * (0.05 - dy),
          w * 0.68,
          beachTop + h * (0.015 + dy),
        )
        ..quadraticBezierTo(w * 0.86, beachTop + h * (0.045 + dy), w, beachTop - h * (0.01 - dy)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = Colors.white.withValues(alpha: alpha),
    );
  }

  // 왼쪽 나무 산책 데크 난간 + 갈대풀
  for (var i = 0; i < 4; i++) {
    final px = w * (0.04 + i * 0.068);
    canvas.drawLine(
      Offset(px, h * 0.66),
      Offset(px, h * 0.88),
      Paint()
        ..strokeWidth = w * 0.012
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFB59276),
    );
  }
  canvas.drawLine(
    Offset(0, h * 0.70),
    Offset(w * 0.27, h * 0.74),
    Paint()
      ..strokeWidth = w * 0.010
      ..color = const Color(0xFFC9A88C),
  );

  // 오른쪽 파스텔 줄무늬 파라솔
  canvas.drawLine(
    Offset(w * 0.89, h * 0.56),
    Offset(w * 0.86, h * 0.82),
    Paint()
      ..strokeWidth = w * 0.011
      ..color = const Color(0xFF9E7B60),
  );
  final paraRect = Rect.fromCenter(
    center: Offset(w * 0.89, h * 0.59),
    width: w * 0.24,
    height: h * 0.16,
  );
  canvas.drawArc(paraRect, math.pi, math.pi, true, Paint()..color = const Color(0xFFF6E7DC));
  canvas.drawArc(paraRect, math.pi + 0.6, 0.9, true, Paint()..color = const Color(0xFFE7A2AE));
  canvas.drawArc(paraRect, math.pi + 2.1, 0.8, true, Paint()..color = const Color(0xFFE7A2AE));
  canvas.drawArc(paraRect, math.pi, math.pi, true, ink);
}

void _paintParkScene(
  Canvas canvas,
  double w,
  double h,
  DiarySceneSpec spec,
  Paint ink,
  Paint softInk,
) {
  final (hillNear, hillFar, foliageMain, foliageAlt) = switch (spec.season) {
    Season.spring => (
      const Color(0xFFB5D49B),
      const Color(0xFFCDE2BA),
      const Color(0xFFF4B6C9),
      const Color(0xFFFCE0E8),
    ),
    Season.summer => (
      const Color(0xFF8DBA7E),
      const Color(0xFFB0D1A2),
      const Color(0xFF72A66A),
      const Color(0xFFA4CB8F),
    ),
    Season.autumn => (
      const Color(0xFFCBB178),
      const Color(0xFFDDC89C),
      const Color(0xFFDF854D),
      const Color(0xFFF0B76A),
    ),
    Season.winter => (
      const Color(0xFFDCE6EE),
      const Color(0xFFE9F0F5),
      const Color(0xFFC6D6E4),
      const Color(0xFFFFFFFF),
    ),
  };

  // 먼 수채화 언덕 2겹
  final farHill = Path()
    ..moveTo(0, h * 0.58)
    ..quadraticBezierTo(w * 0.26, h * 0.44, w * 0.56, h * 0.55)
    ..quadraticBezierTo(w * 0.80, h * 0.47, w, h * 0.54)
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  canvas.drawPath(farHill, Paint()..color = hillFar);

  final midHill = Path()
    ..moveTo(0, h * 0.66)
    ..quadraticBezierTo(w * 0.34, h * 0.57, w * 0.72, h * 0.65)
    ..quadraticBezierTo(w * 0.88, h * 0.62, w, h * 0.65)
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  canvas.drawPath(
    midHill,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [hillNear, Color.lerp(hillNear, const Color(0xFF566B4C), 0.22)!],
      ).createShader(Rect.fromLTRB(0, h * 0.60, w, h)),
  );

  // 아바타가 서 있는 돌길 산책로(원근감 있는 석판 디테일)
  final path = Path()
    ..moveTo(w * 0.28, h)
    ..quadraticBezierTo(w * 0.43, h * 0.78, w * 0.47, h * 0.63)
    ..lineTo(w * 0.55, h * 0.63)
    ..quadraticBezierTo(w * 0.60, h * 0.78, w * 0.74, h)
    ..close();
  canvas.drawPath(
    path,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF3EAE0), Color(0xFFE3D3C0)],
      ).createShader(Rect.fromLTRB(w * 0.28, h * 0.63, w * 0.74, h)),
  );
  for (var i = 0; i < 4; i++) {
    final t = 0.70 + i * 0.08;
    final half = w * (0.06 + i * 0.032);
    canvas.drawLine(Offset(w * 0.51 - half, h * t), Offset(w * 0.51 + half, h * t), softInk);
  }

  // 왼쪽 클래식 공원 벤치 + 빈티지 가로등
  final lampX = w * 0.27;
  canvas.drawLine(Offset(lampX, h * 0.66), Offset(lampX, h * 0.34), ink);
  canvas.drawCircle(
    Offset(lampX, h * 0.32),
    w * 0.055,
    Paint()
      ..color = const Color(0xFFFFF1BD)
          .withValues(alpha: spec.phase == DayPhase.night ? 0.52 : 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
  );
  canvas.drawOval(
    Rect.fromCenter(center: Offset(lampX, h * 0.32), width: w * 0.036, height: h * 0.06),
    Paint()..color = const Color(0xFFFFF8DC),
  );
  canvas.drawOval(
    Rect.fromCenter(center: Offset(lampX, h * 0.32), width: w * 0.036, height: h * 0.06),
    ink,
  );
  // 나무 벤치
  final benchRect = RRect.fromRectAndRadius(
    Rect.fromLTWH(w * 0.08, h * 0.64, w * 0.20, h * 0.065),
    const Radius.circular(3),
  );
  canvas.drawRRect(benchRect, Paint()..color = const Color(0xFFC59976));
  canvas.drawRRect(benchRect, ink);
  canvas.drawLine(Offset(w * 0.08, h * 0.675), Offset(w * 0.28, h * 0.675), softInk);
  canvas.drawLine(Offset(w * 0.11, h * 0.705), Offset(w * 0.11, h * 0.76), ink);
  canvas.drawLine(Offset(w * 0.25, h * 0.705), Offset(w * 0.25, h * 0.76), ink);

  // 좌우 풍성한 계절 나무 + 아치형 꽃가지 수관
  for (final (tx, ty, flip) in const [(0.11, 0.36, 1.0), (0.89, 0.34, -1.0)]) {
    final trunk = Path()
      ..moveTo(w * tx, h * 0.74)
      ..quadraticBezierTo(w * (tx + flip * 0.02), h * 0.54, w * (tx + flip * 0.04), h * ty)
      ..quadraticBezierTo(
        w * (tx + flip * 0.12),
        h * (ty - 0.10),
        w * (tx + flip * 0.22),
        h * (ty - 0.16),
      );
    canvas.drawPath(
      trunk,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.026
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF7D5C4C),
    );
    for (final (ox, oy, rad, alt) in const [
      (-0.06, 0.05, 0.13, false),
      (0.05, 0.02, 0.14, true),
      (0.14, -0.09, 0.13, false),
      (0.01, -0.11, 0.15, true),
      (0.22, -0.15, 0.10, true),
    ]) {
      final col = alt ? foliageAlt : foliageMain;
      canvas.drawCircle(
        Offset(w * (tx + flip * ox), h * (ty + oy)),
        w * rad,
        Paint()
          ..color = col.withValues(alpha: 0.80)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
  }

  // 길가 파스텔 꽃덤불
  for (final (fx, fy) in const [(0.16, 0.82), (0.24, 0.86), (0.78, 0.80), (0.86, 0.85)]) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * fx, h * fy), width: w * 0.13, height: h * 0.09),
      Paint()..color = hillNear.withValues(alpha: 0.92),
    );
    for (final (dx, dy) in const [(-0.025, -0.01), (0.01, -0.02), (0.03, 0.005)]) {
      canvas.drawCircle(
        Offset(w * (fx + dx), h * (fy + dy)),
        w * 0.013,
        Paint()..color = foliageMain.withValues(alpha: 0.92),
      );
    }
  }
}

void _paintTerraceStadiumScene(
  Canvas canvas,
  double w,
  double h,
  DiarySceneSpec spec,
  Paint ink,
  Paint softInk,
) {
  final railY = h * 0.62;
  // 먼 파스텔 도시 스카이라인 / 야구장 아치
  final horizon = Path()
    ..moveTo(0, railY)
    ..lineTo(0, h * 0.44)
    ..quadraticBezierTo(w * 0.25, h * 0.38, w * 0.5, h * 0.43)
    ..quadraticBezierTo(w * 0.78, h * 0.37, w, h * 0.44)
    ..lineTo(w, railY)
    ..close();
  canvas.drawPath(horizon, Paint()..color = const Color(0xFFCBBFD1).withValues(alpha: 0.55));

  // 테라스 석재 바닥
  canvas.drawRect(
    Rect.fromLTRB(0, railY, w, h),
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFEDE2D6), Color(0xFFD9C7B4)],
      ).createShader(Rect.fromLTRB(0, railY, w, h)),
  );
  // 연철 난간
  canvas.drawLine(Offset(0, railY), Offset(w, railY), ink);
  canvas.drawLine(Offset(0, railY - h * 0.12), Offset(w, railY - h * 0.12), ink);
  for (var i = 1; i < 12; i++) {
    final x = w * (i / 12);
    canvas.drawLine(Offset(x, railY - h * 0.12), Offset(x, railY), softInk);
  }
  // 머리 위 반짝이는 페어리 스트링 라이트
  final wire = Path()
    ..moveTo(0, h * 0.10)
    ..quadraticBezierTo(w * 0.5, h * 0.24, w, h * 0.10);
  canvas.drawPath(wire, softInk);
  for (var i = 1; i <= 7; i++) {
    final t = i / 8;
    final lx = w * t;
    final ly = h * (0.10 + 4 * t * (1 - t) * 0.14);
    canvas.drawCircle(
      Offset(lx, ly),
      w * 0.032,
      Paint()
        ..color = const Color(0xFFFFEAB5).withValues(alpha: 0.36)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(Offset(lx, ly), w * 0.009, Paint()..color = const Color(0xFFFFFAEA));
  }
}

// ── 실내 동화 수채화 배경 (침실 · 카페 · 레스토랑 · 화장대 · 갤러리) ────────

void _paintIndoorRoom(
  Canvas canvas,
  double w,
  double h,
  DiarySceneSpec spec,
  Color skyTop,
  Color skyBot,
  Color sunColor,
  Color ambientTint,
  Paint ink,
  Paint softInk,
) {
  final (wallTop, wallBot, wainscot, floorColor, rugColor) = switch (spec.place) {
    DiaryPlace.cafe => (
      const Color(0xFFF8F0E5),
      const Color(0xFFECDEC9),
      const Color(0xFFE0CCB4),
      const Color(0xFFD2AD8C),
      const Color(0xFFE8C8BA),
    ),
    DiaryPlace.gallery || DiaryPlace.office || DiaryPlace.mall => (
      const Color(0xFFF7F5F2),
      const Color(0xFFEBE7E2),
      const Color(0xFFE0DAD3),
      const Color(0xFFD5CCC4),
      const Color(0xFFDFD7DF),
    ),
    DiaryPlace.restaurant => (
      const Color(0xFFF4E4DA),
      const Color(0xFFE4C9BC),
      const Color(0xFFD6B5A6),
      const Color(0xFFBC937E),
      const Color(0xFFDDA5AE),
    ),
    DiaryPlace.bathroom => (
      const Color(0xFFEDF5F8),
      const Color(0xFFDCEBF0),
      const Color(0xFFCDE1E8),
      const Color(0xFFC5DBE2),
      const Color(0xFFF7F1EA),
    ),
    _ => (
      const Color(0xFFFAEEE8),
      const Color(0xFFF0E1D9),
      const Color(0xFFE6D4CA),
      const Color(0xFFD8BA9F),
      const Color(0xFFEDCBD7),
    ),
  };

  final wallBottom = h * 0.67;

  // 1) 부드러운 수채화 벽면 + 세로 은은한 스트라이프 벽지 + 웨인스코팅 몰딩
  canvas.drawRect(
    Rect.fromLTRB(0, 0, w, wallBottom),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [wallTop, wallBot],
      ).createShader(Rect.fromLTRB(0, 0, w, wallBottom)),
  );
  for (var i = 1; i < 12; i++) {
    final sx = w * (i / 12);
    canvas.drawLine(
      Offset(sx, 0),
      Offset(sx, wallBottom - h * 0.18),
      Paint()
        ..strokeWidth = w * 0.015
        ..color = Colors.white.withValues(alpha: 0.14),
    );
  }
  // 하단 웨인스코팅 패널
  final dadoTop = wallBottom - h * 0.18;
  canvas.drawRect(
    Rect.fromLTRB(0, dadoTop, w, wallBottom),
    Paint()..color = wainscot.withValues(alpha: 0.55),
  );
  canvas.drawLine(Offset(0, dadoTop), Offset(w, dadoTop), softInk);
  canvas.drawLine(Offset(0, wallBottom), Offset(w, wallBottom), ink);
  for (var i = 0; i < 5; i++) {
    final pr = Rect.fromLTWH(w * (0.03 + i * 0.20), dadoTop + h * 0.03, w * 0.14, h * 0.12);
    canvas.drawRect(pr, softInk);
  }

  // 2) 원목 마루 / 비스트로 타일 바닥(원근감 있는 마루선!)
  canvas.drawRect(
    Rect.fromLTRB(0, wallBottom, w, h),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [floorColor, Color.lerp(floorColor, const Color(0xFF6B4C3B), 0.20)!],
      ).createShader(Rect.fromLTRB(0, wallBottom, w, h)),
  );
  for (var i = 1; i <= 4; i++) {
    final fy = wallBottom + (h - wallBottom) * (i / 5);
    canvas.drawLine(Offset(0, fy), Offset(w, fy), softInk);
  }
  for (var i = -3; i <= 3; i++) {
    canvas.drawLine(
      Offset(w * (0.5 + i * 0.14), wallBottom),
      Offset(w * (0.5 + i * 0.24), h),
      Paint()
        ..strokeWidth = 0.6
        ..color = const Color(0xFF735342).withValues(alpha: 0.16),
    );
  }

  // 3) 중앙 레이스 테두리 수채화 러그(아바타 발밑 무대)
  final rugRect = Rect.fromCenter(
    center: Offset(w * 0.5, h * 0.86),
    width: w * 0.62,
    height: h * 0.20,
  );
  canvas.drawOval(
    rugRect,
    Paint()
      ..shader = RadialGradient(colors: [Color.lerp(rugColor, Colors.white, 0.24)!, rugColor])
          .createShader(rugRect),
  );
  canvas.drawOval(
    rugRect.deflate(w * 0.018),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = Colors.white.withValues(alpha: 0.68),
  );
  canvas.drawOval(rugRect, softInk);

  // 4) 오른쪽 아치형 프렌치 창문 + 쉬어 커튼 드레이프(모든 실내 공통 시그니처 디테일!)
  _paintArchedWindowWithCurtains(canvas, w, h, spec, skyTop, skyBot, sunColor, ink, softInk);

  // 5) 장소별 왼쪽/상단 풍성한 스토리북 소품
  switch (spec.place) {
    case DiaryPlace.cafe:
      _paintCafeProps(canvas, w, h, ink, softInk);
    case DiaryPlace.restaurant:
      _paintRestaurantProps(canvas, w, h, ink, softInk);
    case DiaryPlace.gallery || DiaryPlace.office || DiaryPlace.mall:
      _paintGalleryProps(canvas, w, h, ink, softInk);
    case DiaryPlace.bedroom || DiaryPlace.myRoom:
      _paintBedroomProps(canvas, w, h, ink, softInk);
    default:
      _paintVanityProps(canvas, w, h, ink, softInk);
  }
}

void _paintArchedWindowWithCurtains(
  Canvas canvas,
  double w,
  double h,
  DiarySceneSpec spec,
  Color skyTop,
  Color skyBot,
  Color sunColor,
  Paint ink,
  Paint softInk,
) {
  final winRect = Rect.fromLTWH(w * 0.67, h * 0.10, w * 0.25, h * 0.42);
  final winPath = Path()
    ..moveTo(winRect.left, winRect.bottom)
    ..lineTo(winRect.left, winRect.top + winRect.width * 0.48)
    ..arcToPoint(
      Offset(winRect.right, winRect.top + winRect.width * 0.48),
      radius: Radius.circular(winRect.width * 0.5),
    )
    ..lineTo(winRect.right, winRect.bottom)
    ..close();

  // 창밖 하늘 + 은은한 나무 실루엣
  canvas.save();
  canvas.clipPath(winPath);
  canvas.drawRect(
    winRect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [skyTop, skyBot],
      ).createShader(winRect),
  );
  canvas.drawCircle(
    Offset(winRect.center.dx + winRect.width * 0.15, winRect.top + winRect.height * 0.36),
    winRect.width * 0.15,
    Paint()..color = sunColor.withValues(alpha: 0.88),
  );
  // 창밖 나뭇잎 실루엣
  final leafCol = spec.phase == DayPhase.night ? const Color(0xFF424B6E) : const Color(0xFF9EC294);
  canvas.drawCircle(
    Offset(winRect.left + winRect.width * 0.18, winRect.bottom - winRect.height * 0.12),
    winRect.width * 0.28,
    Paint()..color = leafCol.withValues(alpha: 0.62),
  );
  canvas.drawCircle(
    Offset(winRect.right - winRect.width * 0.12, winRect.bottom - winRect.height * 0.08),
    winRect.width * 0.24,
    Paint()..color = leafCol.withValues(alpha: 0.55),
  );
  // 창살
  canvas.drawLine(
    Offset(winRect.center.dx, winRect.top),
    Offset(winRect.center.dx, winRect.bottom),
    ink,
  );
  canvas.drawLine(
    Offset(winRect.left, winRect.top + winRect.height * 0.52),
    Offset(winRect.right, winRect.top + winRect.height * 0.52),
    ink,
  );
  canvas.restore();

  // 창틀 외곽선 + 창턱 선반
  canvas.drawPath(winPath, ink);
  final sill = RRect.fromRectAndRadius(
    Rect.fromLTWH(
      winRect.left - w * 0.015,
      winRect.bottom - h * 0.01,
      winRect.width + w * 0.03,
      h * 0.03,
    ),
    const Radius.circular(3),
  );
  canvas.drawRRect(sill, Paint()..color = const Color(0xFFFFFBF6));
  canvas.drawRRect(sill, ink);

  // 창 양옆 흐르는 쉬어 레이스 커튼
  final curtainColor = const Color(0xFFFFFBF7).withValues(alpha: 0.78);
  final leftCurtain = Path()
    ..moveTo(winRect.left - w * 0.02, winRect.top + h * 0.04)
    ..quadraticBezierTo(
      winRect.left + w * 0.05,
      winRect.center.dy,
      winRect.left - w * 0.01,
      winRect.bottom + h * 0.12,
    )
    ..lineTo(winRect.left - w * 0.04, winRect.bottom + h * 0.12)
    ..close();
  final rightCurtain = Path()
    ..moveTo(winRect.right + w * 0.02, winRect.top + h * 0.04)
    ..quadraticBezierTo(
      winRect.right - w * 0.05,
      winRect.center.dy,
      winRect.right + w * 0.01,
      winRect.bottom + h * 0.12,
    )
    ..lineTo(winRect.right + w * 0.04, winRect.bottom + h * 0.12)
    ..close();
  canvas.drawPath(leftCurtain, Paint()..color = curtainColor);
  canvas.drawPath(rightCurtain, Paint()..color = curtainColor);
  canvas.drawPath(leftCurtain, softInk);
  canvas.drawPath(rightCurtain, softInk);

  // 창가 아래 작은 화분
  final pot = Path()
    ..moveTo(w * 0.85, h * 0.64)
    ..lineTo(w * 0.91, h * 0.64)
    ..lineTo(w * 0.90, h * 0.73)
    ..lineTo(w * 0.86, h * 0.73)
    ..close();
  canvas.drawPath(pot, Paint()..color = const Color(0xFFD69F84));
  canvas.drawPath(pot, ink);
  for (final (dx, dy) in const [(-0.018, -0.04), (0.0, -0.065), (0.02, -0.045)]) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * (0.88 + dx), h * (0.64 + dy)),
        width: w * 0.036,
        height: h * 0.06,
      ),
      Paint()..color = const Color(0xFF8AB584).withValues(alpha: 0.88),
    );
  }
}

void _paintBedroomProps(Canvas canvas, double w, double h, Paint ink, Paint softInk) {
  // 왼쪽 액자 2점 + 아늑한 침대 헤드/이불 + 협탁 + 스탠드 조명 + 향수병
  final frame1 = Rect.fromLTWH(w * 0.08, h * 0.12, w * 0.13, h * 0.18);
  canvas.drawRect(frame1, Paint()..color = const Color(0xFFFFFCF7));
  canvas.drawRect(frame1.deflate(w * 0.014), Paint()..color = const Color(0xFFF2D4DE));
  canvas.drawCircle(
    frame1.center,
    w * 0.025,
    Paint()..color = const Color(0xFFE296AE).withValues(alpha: 0.7),
  );
  canvas.drawRect(frame1, ink);

  final frame2 = Rect.fromLTWH(w * 0.24, h * 0.17, w * 0.10, h * 0.13);
  canvas.drawRect(frame2, Paint()..color = const Color(0xFFFFFCF7));
  canvas.drawRect(frame2.deflate(w * 0.012), Paint()..color = const Color(0xFFD8E7D8));
  canvas.drawRect(frame2, softInk);

  // 아늑한 린넨 침대 끝자락(왼쪽 하단)
  final bed = RRect.fromRectAndRadius(
    Rect.fromLTWH(-w * 0.02, h * 0.56, w * 0.26, h * 0.24),
    const Radius.circular(10),
  );
  canvas.drawRRect(bed, Paint()..color = const Color(0xFFFFFAF6));
  canvas.drawRRect(bed, ink);
  // 로즈 블랭킷 드레이프
  final blanket = RRect.fromRectAndRadius(
    Rect.fromLTWH(-w * 0.02, h * 0.65, w * 0.25, h * 0.15),
    const Radius.circular(8),
  );
  canvas.drawRRect(blanket, Paint()..color = const Color(0xFFEBBCC8).withValues(alpha: 0.88));
  canvas.drawRRect(blanket, softInk);

  // 협탁 + 따뜻한 램프 + 미니 향수병
  final table = RRect.fromRectAndRadius(
    Rect.fromLTWH(w * 0.22, h * 0.53, w * 0.13, h * 0.18),
    const Radius.circular(4),
  );
  canvas.drawRRect(table, Paint()..color = const Color(0xFFE7CEB8));
  canvas.drawRRect(table, ink);
  // 램프 불빛
  canvas.drawCircle(
    Offset(w * 0.28, h * 0.44),
    w * 0.075,
    Paint()
      ..color = const Color(0xFFFFEAB8).withValues(alpha: 0.36)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
  );
  final shade = Path()
    ..moveTo(w * 0.255, h * 0.41)
    ..lineTo(w * 0.305, h * 0.41)
    ..lineTo(w * 0.315, h * 0.475)
    ..lineTo(w * 0.245, h * 0.475)
    ..close();
  canvas.drawPath(shade, Paint()..color = const Color(0xFFFFF4DC));
  canvas.drawPath(shade, ink);
  canvas.drawLine(Offset(w * 0.28, h * 0.475), Offset(w * 0.28, h * 0.53), ink);
}

void _paintCafeProps(Canvas canvas, double w, double h, Paint ink, Paint softInk) {
  // 펜던트 조명 2개(따뜻한 황동 빛)
  for (final (lx, ly) in const [(0.16, 0.20), (0.34, 0.15)]) {
    canvas.drawLine(Offset(w * lx, 0), Offset(w * lx, h * ly), ink);
    canvas.drawCircle(
      Offset(w * lx, h * (ly + 0.04)),
      w * 0.075,
      Paint()
        ..color = const Color(0xFFFFE8B0).withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(w * lx, h * (ly + 0.03)), width: w * 0.095, height: h * 0.08),
      math.pi,
      math.pi,
      true,
      Paint()..color = const Color(0xFFE5C192),
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(w * lx, h * (ly + 0.03)), width: w * 0.095, height: h * 0.08),
      math.pi,
      math.pi,
      true,
      ink,
    );
  }

  // 원목 벽 선반 + 커피병·도자기 머그
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.05, h * 0.34, w * 0.26, h * 0.025),
      const Radius.circular(2),
    ),
    Paint()..color = const Color(0xFFC89B78),
  );
  for (final (bx, col) in const [
    (0.08, Color(0xFFE8B4BC)),
    (0.14, Color(0xFFA7C4A2)),
    (0.21, Color(0xFFE7CE9B)),
  ]) {
    final jar = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * bx, h * 0.27, w * 0.042, h * 0.07),
      const Radius.circular(3),
    );
    canvas.drawRRect(jar, Paint()..color = col);
    canvas.drawRRect(jar, softInk);
  }

  // 라운드 비스트로 대리석 테이블 + 라떼 잔 + 크루아상 + 장미 꽃병
  final tableTop = RRect.fromRectAndRadius(
    Rect.fromLTWH(w * 0.05, h * 0.56, w * 0.27, h * 0.042),
    const Radius.circular(6),
  );
  canvas.drawRRect(tableTop, Paint()..color = const Color(0xFFFFFCF8));
  canvas.drawRRect(tableTop, ink);
  canvas.drawLine(Offset(w * 0.185, h * 0.602), Offset(w * 0.185, h * 0.79), ink);
  canvas.drawLine(Offset(w * 0.13, h * 0.79), Offset(w * 0.24, h * 0.79), ink);

  // 라떼 컵 + 김
  final cup = RRect.fromRectAndRadius(
    Rect.fromLTWH(w * 0.10, h * 0.50, w * 0.06, h * 0.06),
    const Radius.circular(4),
  );
  canvas.drawRRect(cup, Paint()..color = const Color(0xFFFFFEFC));
  canvas.drawRRect(cup, ink);
  // 미니 꽃병 + 장미
  final vase = RRect.fromRectAndRadius(
    Rect.fromLTWH(w * 0.21, h * 0.49, w * 0.04, h * 0.07),
    const Radius.circular(5),
  );
  canvas.drawRRect(vase, Paint()..color = const Color(0xFFD6E6EA).withValues(alpha: 0.85));
  canvas.drawRRect(vase, softInk);
  canvas.drawCircle(
    Offset(w * 0.23, h * 0.475),
    w * 0.018,
    Paint()..color = const Color(0xFFE792A4),
  );
}

void _paintRestaurantProps(Canvas canvas, double w, double h, Paint ink, Paint softInk) {
  // 따뜻한 샹들리에 보케
  for (final (bx, by) in const [(0.18, 0.16), (0.28, 0.14), (0.38, 0.17)]) {
    canvas.drawCircle(
      Offset(w * bx, h * by),
      w * 0.045,
      Paint()
        ..color = const Color(0xFFFFE5A8).withValues(alpha: 0.36)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawCircle(Offset(w * bx, h * by), w * 0.010, Paint()..color = const Color(0xFFFFFAE6));
  }
  // 린넨 덮은 레스토랑 테이블 + 촛불 + 와인잔
  final cloth = Path()
    ..moveTo(w * 0.04, h * 0.54)
    ..lineTo(w * 0.31, h * 0.54)
    ..lineTo(w * 0.33, h * 0.76)
    ..quadraticBezierTo(w * 0.18, h * 0.79, w * 0.02, h * 0.76)
    ..close();
  canvas.drawPath(cloth, Paint()..color = const Color(0xFFFFFBF6));
  canvas.drawPath(cloth, ink);
  // 촛불 + 따뜻한 불빛
  canvas.drawRect(
    Rect.fromLTWH(w * 0.165, h * 0.44, w * 0.018, h * 0.10),
    Paint()..color = const Color(0xFFFFF3DD),
  );
  canvas.drawCircle(
    Offset(w * 0.174, h * 0.42),
    w * 0.055,
    Paint()
      ..color = const Color(0xFFFFD88A).withValues(alpha: 0.42)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
  );
  canvas.drawOval(
    Rect.fromCenter(center: Offset(w * 0.174, h * 0.425), width: w * 0.016, height: h * 0.032),
    Paint()..color = const Color(0xFFFFB956),
  );
}

void _paintGalleryProps(Canvas canvas, double w, double h, Paint ink, Paint softInk) {
  // 갤러리 수채화 액자 2점 + 스포트라이트
  final frames = [
    (
      Rect.fromLTWH(w * 0.06, h * 0.15, w * 0.17, h * 0.28),
      const Color(0xFFECC6D4),
      const Color(0xFFC5D6EA),
    ),
    (
      Rect.fromLTWH(w * 0.26, h * 0.21, w * 0.12, h * 0.19),
      const Color(0xFFD5E4CE),
      const Color(0xFFF3DFB9),
    ),
  ];
  for (final (rect, c1, c2) in frames) {
    canvas.drawRect(rect, Paint()..color = const Color(0xFFFFFCF8));
    canvas.drawRect(
      rect.deflate(w * 0.018),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c1, c2],
        ).createShader(rect),
    );
    canvas.drawRect(rect, ink);
  }
  // 화이트 대리석 받침대 + 세라믹 화병
  final ped = Rect.fromLTWH(w * 0.12, h * 0.56, w * 0.12, h * 0.20);
  canvas.drawRect(ped, Paint()..color = const Color(0xFFF6F2EE));
  canvas.drawRect(ped, softInk);
  canvas.drawOval(
    Rect.fromCenter(center: Offset(w * 0.18, h * 0.51), width: w * 0.055, height: h * 0.10),
    Paint()..color = const Color(0xFFD9C3B4),
  );
}

void _paintVanityProps(Canvas canvas, double w, double h, Paint ink, Paint softInk) {
  // 로맨틱 골드 아치 거울 + 향수병 컬렉션 화장대
  final mirror = Rect.fromLTWH(w * 0.07, h * 0.13, w * 0.22, h * 0.32);
  final mirrorR = RRect.fromRectAndRadius(mirror, Radius.circular(w * 0.11));
  canvas.drawRRect(
    mirrorR,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFFEFC), Color(0xFFE7EEF4)],
      ).createShader(mirror),
  );
  // 거울 빛반사 대각선
  canvas.drawLine(
    Offset(mirror.left + mirror.width * 0.24, mirror.top + mirror.height * 0.25),
    Offset(mirror.left + mirror.width * 0.52, mirror.top + mirror.height * 0.12),
    Paint()
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.78),
  );
  canvas.drawRRect(
    mirrorR,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = const Color(0xFFD7B284),
  );

  // 화장대 선반 + 향수병 3개 + 꽃병
  final desk = RRect.fromRectAndRadius(
    Rect.fromLTWH(w * 0.04, h * 0.52, w * 0.28, h * 0.048),
    const Radius.circular(5),
  );
  canvas.drawRRect(desk, Paint()..color = const Color(0xFFFFFAF4));
  canvas.drawRRect(desk, ink);
  canvas.drawLine(Offset(w * 0.08, h * 0.568), Offset(w * 0.08, h * 0.78), ink);
  canvas.drawLine(Offset(w * 0.28, h * 0.568), Offset(w * 0.28, h * 0.78), ink);

  for (final (bx, bw, bh, col) in const [
    (0.08, 0.040, 0.070, Color(0xFFE6A2B8)),
    (0.14, 0.036, 0.056, Color(0xFFE2C384)),
    (0.195, 0.042, 0.064, Color(0xFFC5B4DE)),
  ]) {
    final bottle = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * bx, h * (0.52 - bh), w * bw, h * bh),
      const Radius.circular(3),
    );
    canvas.drawRRect(bottle, Paint()..color = col.withValues(alpha: 0.86));
    canvas.drawRRect(bottle, softInk);
    // 향수병 캡
    canvas.drawRect(
      Rect.fromLTWH(w * (bx + bw * 0.28), h * (0.52 - bh - 0.022), w * bw * 0.44, h * 0.022),
      Paint()..color = const Color(0xFFD5B17E),
    );
  }
}

void _drawFourPointStar(Canvas canvas, Offset c, double s, Color color) {
  final star = Path()
    ..moveTo(c.dx, c.dy - s)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + s * 0.85, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - s * 0.85, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s)
    ..close();
  canvas.drawPath(star, Paint()..color = color);
}
