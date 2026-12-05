import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/avatar.dart';
import '../data/models.dart';

/// 파이널판타지 택틱스(요시다 아키히코) 감성의 따뜻한 수채화 + 세피아 잉크 커스텀 아바타 렌더러.
/// 100×200 가상 좌표에 실루엣(여·중·남)·피부·헤어 10종·의상 45종·메인/포인트 색을 실시간으로 그립니다.
void paintFftWatercolorAvatar(Canvas canvas, Avatar a, BodyView view, {bool ground = false}) {
  final g = AvatarGeometry.watercolorOf(a);
  final front = view != BodyView.back;
  final fem = a.silhouette == AvatarSilhouette.feminine;
  final masc = a.silhouette == AvatarSilhouette.masculine;

  final skin = a.skin;
  // 요시다 아키히코식 수채화 광원: 왼쪽 위는 따뜻한 크림빛, 오른쪽 아래는 은은한 로즈·라벤더 세피아 음영
  final skinLight = Color.lerp(skin, const Color(0xFFFFFBF4), 0.36)!;
  final skinShade = Color.lerp(skin, const Color(0xFF9C5E58), 0.24)!;
  final ink = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.68
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF472E28).withValues(alpha: 0.72);
  final fineInk = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.42
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF563830).withValues(alpha: 0.46);

  // 부드러운 수채화 발밑 그림자
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(50, 188.5), width: g.hipHalf * 2.2, height: 6.5),
    Paint()
      ..color = (ground ? a.top : const Color(0xFF6B5260)).withValues(alpha: ground ? 0.22 : 0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8),
  );

  // 앞모습에서 몸 뒤로 흐르는 머리카락
  if (front) _paintHairBehind(canvas, a, g, ink);

  final garment = _garmentOf(a);

  // 1) 다리와 신발
  _paintLegsAndShoes(canvas, a, g, garment, skin, skinLight, skinShade, ink, fineInk, front);

  // 2) 팔과 손(손목-손 매끄러운 연결, 실루엣별 굵기 차이)
  _paintArmsAndHands(canvas, a, g, garment, skin, skinLight, skinShade, ink, fineInk);

  // 3) 몸통 + 의상(수채화 그라데이션 + 세피아 주름선)
  _paintTorsoAndOutfit(canvas, a, g, garment, skin, skinLight, skinShade, ink, fineInk, front);

  // 4) 목 + 턱 그림자(남성형은 굵고 곧게, 여성형은 가늘고 우아하게)
  final neckRect = Rect.fromLTRB(50 - g.neckHalf, g.neckTop, 50 + g.neckHalf, g.neckBottom + 1.8);
  canvas.drawRRect(
    RRect.fromRectAndRadius(neckRect, const Radius.circular(3.0)),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [skinShade, skin, skinLight],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(neckRect),
  );
  // 턱 아래 수채화 음영
  canvas.drawOval(
    Rect.fromCenter(center: Offset(50, g.neckTop + 2.2), width: g.neckHalf * 1.95, height: 4.0),
    Paint()..color = skinShade.withValues(alpha: 0.42),
  );
  // 목 양옆 세피아 윤곽선
  for (final side in const [-1.0, 1.0]) {
    canvas.drawLine(
      Offset(50 + side * g.neckHalf, g.neckTop + 1.2),
      Offset(50 + side * (g.neckHalf + 0.3), g.neckBottom),
      ink,
    );
  }

  // 5) 귀 + 진주 귀걸이(여성형)
  if (front) {
    for (final side in const [-1.0, 1.0]) {
      final ec = Offset(50 + side * (g.headRx - 0.1), g.headCenter.dy + 2.4);
      final ear = Rect.fromCenter(center: ec, width: masc ? 3.8 : 3.4, height: masc ? 5.8 : 5.2);
      canvas.drawOval(ear, Paint()..color = skin);
      canvas.drawOval(ear.deflate(0.95), Paint()..color = skinShade.withValues(alpha: 0.42));
      canvas.drawOval(ear, ink);
      if (fem) {
        final pc = Offset(ec.dx + side * 0.35, ec.dy + 2.2);
        canvas.drawCircle(pc, 1.15, Paint()..color = const Color(0xFFFFFCF7));
        canvas.drawCircle(pc, 1.15, fineInk);
      }
    }
  }

  // 6) 얼굴형(여성형: 갸름한 하트오벌, 중성: 부드러운 계란형, 남성형: 각진 턱선)
  final headPath = _headPath(g, a.silhouette);
  final headRect = Rect.fromCenter(
    center: g.headCenter,
    width: g.headRx * 2.1,
    height: g.headRy * 2.1,
  );
  canvas.drawPath(
    headPath,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.28, -0.35),
        radius: 1.0,
        colors: [skinLight, skin, Color.lerp(skin, skinShade, 0.58)!],
        stops: const [0.0, 0.62, 1.0],
      ).createShader(headRect),
  );
  canvas.drawPath(headPath, ink);

  // 7) FFT 수채화 얼굴(실루엣별 눈·눈썹·볼터치·입술 차이 뚜렷!)
  if (front) _paintFace(canvas, a, g, fem: fem, masc: masc);

  // 8) 머리카락(수채화 명암 + 세피아 결 선 + 엔젤링)
  _paintHair(canvas, a, g, ink, fineInk, front);
}

enum _WcBottom { dressMidi, skirtMini, skirtPleats, skirtLong, pantsSlim, pantsWide, shorts }

enum _WcOuter { none, blazer, trench, coat, jacket, cardigan, hoodie, vest }

class _WcGarment {
  const _WcGarment({
    required this.bottom,
    this.outer = _WcOuter.none,
    this.puffSleeve = false,
    this.longSleeve = false,
    this.collar = false,
    this.waistBow = false,
    this.belt = false,
    this.socks = false,
    this.tie = false,
    this.scarf = false,
    this.boots = false,
    this.heels = false,
  });

  final _WcBottom bottom;
  final _WcOuter outer;
  final bool puffSleeve;
  final bool longSleeve;
  final bool collar;
  final bool waistBow;
  final bool belt;
  final bool socks;
  final bool tie;
  final bool scarf;
  final bool boots;
  final bool heels;

  bool get isSkirtLike =>
      bottom == _WcBottom.dressMidi ||
      bottom == _WcBottom.skirtMini ||
      bottom == _WcBottom.skirtPleats ||
      bottom == _WcBottom.skirtLong;
}

_WcGarment _garmentOf(Avatar a) => switch (a.outfit) {
  AvatarOutfit.puffDress => const _WcGarment(
    bottom: _WcBottom.dressMidi,
    puffSleeve: true,
    waistBow: true,
    socks: true,
  ),
  AvatarOutfit.knitDress => const _WcGarment(
    bottom: _WcBottom.dressMidi,
    longSleeve: true,
    boots: true,
  ),
  AvatarOutfit.officeBlouse => const _WcGarment(
    bottom: _WcBottom.skirtPleats,
    puffSleeve: true,
    collar: true,
    belt: true,
    heels: true,
  ),
  AvatarOutfit.balletCore => const _WcGarment(
    bottom: _WcBottom.skirtLong,
    outer: _WcOuter.cardigan,
    waistBow: true,
    socks: true,
  ),
  AvatarOutfit.preppyVest => const _WcGarment(
    bottom: _WcBottom.skirtPleats,
    outer: _WcOuter.vest,
    collar: true,
    socks: true,
  ),
  AvatarOutfit.denimMini => const _WcGarment(
    bottom: _WcBottom.skirtMini,
    outer: _WcOuter.jacket,
    boots: true,
  ),
  AvatarOutfit.slipCardigan => const _WcGarment(
    bottom: _WcBottom.dressMidi,
    outer: _WcOuter.cardigan,
    heels: true,
  ),
  AvatarOutfit.tweedSet => const _WcGarment(
    bottom: _WcBottom.skirtMini,
    outer: _WcOuter.blazer,
    heels: true,
  ),
  AvatarOutfit.sweatPleats => const _WcGarment(
    bottom: _WcBottom.skirtPleats,
    longSleeve: true,
    socks: true,
  ),
  AvatarOutfit.trenchJeans || AvatarOutfit.trenchCoat => const _WcGarment(
    bottom: _WcBottom.pantsSlim,
    outer: _WcOuter.trench,
    belt: true,
  ),
  AvatarOutfit.longCoat || AvatarOutfit.longCoatKnit => const _WcGarment(
    bottom: _WcBottom.pantsSlim,
    outer: _WcOuter.coat,
    boots: true,
  ),
  AvatarOutfit.shortCoatMuffler => const _WcGarment(
    bottom: _WcBottom.pantsWide,
    outer: _WcOuter.coat,
    scarf: true,
  ),
  AvatarOutfit.suit => const _WcGarment(
    bottom: _WcBottom.pantsSlim,
    outer: _WcOuter.blazer,
    collar: true,
    tie: true,
    belt: true,
  ),
  AvatarOutfit.oversizedBlazer => const _WcGarment(
    bottom: _WcBottom.pantsWide,
    outer: _WcOuter.blazer,
    collar: true,
  ),
  AvatarOutfit.shirtSlacks || AvatarOutfit.oversizedShirt => const _WcGarment(
    bottom: _WcBottom.pantsSlim,
    longSleeve: true,
    collar: true,
    belt: true,
  ),
  AvatarOutfit.campShirt => const _WcGarment(bottom: _WcBottom.pantsWide, collar: true, belt: true),
  AvatarOutfit.hoodieJogger || AvatarOutfit.hoodieWide => const _WcGarment(
    bottom: _WcBottom.pantsWide,
    outer: _WcOuter.hoodie,
    longSleeve: true,
  ),
  AvatarOutfit.denimJacket ||
  AvatarOutfit.leatherJacket ||
  AvatarOutfit.varsity ||
  AvatarOutfit.coachJacket ||
  AvatarOutfit.workJacket ||
  AvatarOutfit.fleeceCargo ||
  AvatarOutfit.gorpcore ||
  AvatarOutfit.paddingWide ||
  AvatarOutfit.longPadding ||
  AvatarOutfit.denimSet => const _WcGarment(
    bottom: _WcBottom.pantsWide,
    outer: _WcOuter.jacket,
    longSleeve: true,
    belt: true,
  ),
  AvatarOutfit.knitVest => const _WcGarment(
    bottom: _WcBottom.pantsWide,
    outer: _WcOuter.vest,
    longSleeve: true,
    collar: true,
  ),
  AvatarOutfit.teeShorts => const _WcGarment(bottom: _WcBottom.shorts, socks: true),
  AvatarOutfit.athleisure || AvatarOutfit.runningCrew => const _WcGarment(
    bottom: _WcBottom.pantsSlim,
    longSleeve: true,
    socks: true,
  ),
  _ => const _WcGarment(bottom: _WcBottom.pantsWide, longSleeve: true, belt: true),
};

Path _headPath(AvatarGeometry g, AvatarSilhouette s) {
  final cx = g.headCenter.dx;
  final cy = g.headCenter.dy;
  final rx = g.headRx;
  final ry = g.headRy;
  final (jawY, jawX) = switch (s) {
    AvatarSilhouette.feminine => (0.68, 0.36),
    AvatarSilhouette.neutral => (0.76, 0.48),
    AvatarSilhouette.masculine => (0.88, 0.68),
  };
  return Path()
    ..moveTo(cx, cy - ry)
    ..cubicTo(
      cx + rx * 0.92,
      cy - ry,
      cx + rx * 1.03,
      cy - ry * 0.2,
      cx + rx * 0.96,
      cy + ry * 0.25,
    )
    ..cubicTo(cx + rx * 0.92, cy + ry * jawY, cx + rx * jawX, cy + ry * 1.01, cx, cy + ry * 1.01)
    ..cubicTo(
      cx - rx * jawX,
      cy + ry * 1.01,
      cx - rx * 0.92,
      cy + ry * jawY,
      cx - rx * 0.96,
      cy + ry * 0.25,
    )
    ..cubicTo(cx - rx * 1.03, cy - ry * 0.2, cx - rx * 0.92, cy - ry, cx, cy - ry)
    ..close();
}

Path _torsoPath(AvatarGeometry g, AvatarSilhouette s) {
  final sh = g.shoulderHalf;
  final wa = g.waistHalf;
  final hi = g.hipHalf;
  final masc = s == AvatarSilhouette.masculine;
  final shDrop = masc ? 48.5 : 51.2;
  return Path()
    ..moveTo(50 - g.neckHalf - 0.5, 45.2)
    ..cubicTo(50 - sh * 0.62, 45.6, 50 - sh + (masc ? 1.0 : 2.6), shDrop - 2.0, 50 - sh, shDrop)
    ..cubicTo(50 - sh - 0.5, shDrop + 5.5, 50 - wa - (masc ? 1.8 : 0.8), 66, 50 - wa, g.waistY)
    ..cubicTo(50 - wa - 1.5, 95, 50 - hi - 0.5, 102, 50 - hi, 112)
    ..lineTo(50 + hi, 112)
    ..cubicTo(50 + hi + 0.5, 102, 50 + wa + 1.5, 95, 50 + wa, g.waistY)
    ..cubicTo(50 + wa + (masc ? 1.8 : 0.8), 66, 50 + sh + 0.5, shDrop + 5.5, 50 + sh, shDrop)
    ..cubicTo(
      50 + sh - (masc ? 1.0 : 2.6),
      shDrop - 2.0,
      50 + sh * 0.62,
      45.6,
      50 + g.neckHalf + 0.5,
      45.2,
    )
    ..close();
}

void _paintLegsAndShoes(
  Canvas canvas,
  Avatar a,
  AvatarGeometry g,
  _WcGarment garment,
  Color skin,
  Color skinLight,
  Color skinShade,
  Paint ink,
  Paint fineInk,
  bool front,
) {
  final isPants = garment.bottom == _WcBottom.pantsSlim || garment.bottom == _WcBottom.pantsWide;
  final isWide = garment.bottom == _WcBottom.pantsWide;
  final botBase = a.bottom;
  final botLight = Color.lerp(botBase, const Color(0xFFFFFBF4), 0.22)!;
  final botDark = Color.lerp(botBase, const Color(0xFF342436), 0.24)!;

  if (isPants) {
    // 바지는 허리~골반~두 다리를 하나의 매끈한 수채화 패스로 그려 허벅지 가로 이음선 없이 자연스럽게 연결!
    final lHip = g.hipJoint(-1);
    final rHip = g.hipJoint(1);
    final lKnee = g.knee(-1);
    final rKnee = g.knee(1);
    final lAnkle = g.ankle(-1);
    final rAnkle = g.ankle(1);
    final kneeHalf = g.legWidth * (isWide ? 0.62 : 0.46);
    final ankleHalf = g.legWidth * (isWide ? 0.58 : 0.40);
    final innerTop = isWide ? 1.2 : 1.8;
    final waistY = g.waistY + 1.5;

    final pantsPath = Path()
      ..moveTo(50 - g.waistHalf - 0.3, waistY)
      ..cubicTo(
        50 - g.waistHalf - 1.2,
        96,
        50 - g.hipHalf - 0.2,
        105,
        lKnee.dx - kneeHalf,
        lKnee.dy,
      )
      ..cubicTo(
        lKnee.dx - kneeHalf * 1.04,
        lKnee.dy + 12,
        lAnkle.dx - ankleHalf * 1.06,
        lAnkle.dy - 8,
        lAnkle.dx - ankleHalf,
        lAnkle.dy + 1.5,
      )
      ..lineTo(lAnkle.dx + ankleHalf, lAnkle.dy + 1.5)
      ..cubicTo(
        lAnkle.dx + ankleHalf * 1.04,
        lAnkle.dy - 8,
        lKnee.dx + kneeHalf * 1.02,
        lKnee.dy + 12,
        lKnee.dx + kneeHalf,
        lKnee.dy,
      )
      ..cubicTo(lKnee.dx + kneeHalf, lKnee.dy - 14, 50 - innerTop, 118, 50, 111.5)
      ..cubicTo(
        50 + innerTop,
        118,
        rKnee.dx - kneeHalf,
        rKnee.dy - 14,
        rKnee.dx - kneeHalf,
        rKnee.dy,
      )
      ..cubicTo(
        rKnee.dx - kneeHalf * 1.02,
        rKnee.dy + 12,
        rAnkle.dx - ankleHalf * 1.04,
        rAnkle.dy - 8,
        rAnkle.dx - ankleHalf,
        rAnkle.dy + 1.5,
      )
      ..lineTo(rAnkle.dx + ankleHalf, rAnkle.dy + 1.5)
      ..cubicTo(
        rAnkle.dx + ankleHalf * 1.06,
        rAnkle.dy - 8,
        rKnee.dx + kneeHalf * 1.04,
        rKnee.dy + 12,
        rKnee.dx + kneeHalf,
        rKnee.dy,
      )
      ..cubicTo(
        50 + g.hipHalf + 0.2,
        105,
        50 + g.waistHalf + 1.2,
        96,
        50 + g.waistHalf + 0.3,
        waistY,
      )
      ..close();

    canvas.drawPath(
      pantsPath,
      Paint()
        ..shader =
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [botLight, botBase, botDark],
            ).createShader(
              Rect.fromLTRB(50 - g.hipHalf - 4, waistY, 50 + g.hipHalf + 4, lAnkle.dy + 2),
            ),
    );
    canvas.drawPath(pantsPath, ink);
    // 바지 중앙 지퍼선 + 다리 주름선
    if (front) {
      canvas.drawLine(Offset(50, waistY + 1.5), const Offset(50, 109.5), fineInk);
    }
    for (final (hip, ankle, side) in [(lHip, lAnkle, -1.0), (rHip, rAnkle, 1.0)]) {
      canvas.drawLine(
        Offset(hip.dx + side * 0.5, hip.dy + 12),
        Offset(ankle.dx + side * 0.3, ankle.dy - 6),
        fineInk,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: ankle + const Offset(0, 2.2),
            width: ankleHalf * 1.12,
            height: 4.2,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = skin,
      );
    }
  }

  for (final side in const [-1.0, 1.0]) {
    final hip = g.hipJoint(side);
    final knee = g.knee(side);
    final ankle = g.ankle(side);
    final foot = g.foot(side);

    final topHalf = g.legWidth * 0.48;
    final kneeHalf = g.legWidth * 0.36;
    final ankleHalf = g.legWidth * 0.27;

    if (!isPants) {
      final legPath = Path()
        ..moveTo(hip.dx - topHalf, hip.dy)
        ..cubicTo(
          hip.dx - topHalf,
          (hip.dy + knee.dy) * 0.5,
          knee.dx - kneeHalf,
          knee.dy - 6,
          knee.dx - kneeHalf,
          knee.dy,
        )
        ..cubicTo(
          knee.dx - kneeHalf * 1.05,
          knee.dy + 12,
          ankle.dx - ankleHalf * 1.1,
          ankle.dy - 8,
          ankle.dx - ankleHalf,
          ankle.dy + 1.5,
        )
        ..lineTo(ankle.dx + ankleHalf, ankle.dy + 1.5)
        ..cubicTo(
          ankle.dx + ankleHalf * 1.1,
          ankle.dy - 8,
          knee.dx + kneeHalf * 1.05,
          knee.dy + 12,
          knee.dx + kneeHalf,
          knee.dy,
        )
        ..cubicTo(
          knee.dx + kneeHalf,
          knee.dy - 6,
          hip.dx + topHalf,
          (hip.dy + knee.dy) * 0.5,
          hip.dx + topHalf,
          hip.dy,
        )
        ..close();

      canvas.drawPath(
        legPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [skinShade, skinLight, skinShade],
          ).createShader(Rect.fromLTRB(hip.dx - 8, hip.dy, hip.dx + 8, ankle.dy)),
      );
      // 무릎 수채화 터치
      canvas.drawOval(
        Rect.fromCenter(center: knee, width: kneeHalf * 1.05, height: 3.2),
        Paint()..color = const Color(0xFFE4928B).withValues(alpha: 0.18),
      );
      canvas.drawPath(legPath, ink);

      if (garment.socks && !garment.boots) {
        final sock = Rect.fromLTRB(
          ankle.dx - ankleHalf * 1.08,
          ankle.dy - 6.5,
          ankle.dx + ankleHalf * 1.08,
          ankle.dy + 4.2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(sock, const Radius.circular(2.0)),
          Paint()..color = const Color(0xFFFFFCF8),
        );
        canvas.drawRRect(RRect.fromRectAndRadius(sock, const Radius.circular(2.0)), fineInk);
      }
      if (garment.boots) {
        final boot = Rect.fromLTRB(
          ankle.dx - ankleHalf * 1.35,
          ankle.dy - 14.0,
          ankle.dx + ankleHalf * 1.35,
          ankle.dy + 4.5,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(boot, const Radius.circular(2.8)),
          Paint()..color = const Color(0xFF4C3436),
        );
        canvas.drawRRect(RRect.fromRectAndRadius(boot, const Radius.circular(2.8)), ink);
      }
    }

    // 수채화 구두/로퍼/메리제인
    final shoeBase = garment.isSkirtLike
        ? Color.lerp(a.top, const Color(0xFF422830), 0.62)!
        : const Color(0xFF43323C);
    final shoeRect = Rect.fromCenter(
      center: foot + Offset(side * 0.4, 0.5),
      width: g.legWidth * (a.silhouette == AvatarSilhouette.masculine ? 1.02 : 0.92),
      height: 6.8,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(shoeRect, const Radius.circular(3.4)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(shoeBase, Colors.white, 0.22)!, shoeBase],
        ).createShader(shoeRect),
    );
    if (front && garment.isSkirtLike && !garment.boots) {
      canvas.drawOval(
        Rect.fromCenter(
          center: foot + Offset(side * 0.2, -1.4),
          width: g.legWidth * 0.52,
          height: 2.9,
        ),
        Paint()..color = garment.socks ? const Color(0xFFFFFCF8) : skin,
      );
      canvas.drawLine(
        Offset(shoeRect.left + 1.0, foot.dy - 0.9),
        Offset(shoeRect.right - 1.0, foot.dy - 0.9),
        Paint()
          ..strokeWidth = 0.85
          ..color = shoeBase,
      );
    }
    canvas.drawRRect(RRect.fromRectAndRadius(shoeRect, const Radius.circular(3.4)), ink);
  }
}

void _paintArmsAndHands(
  Canvas canvas,
  Avatar a,
  AvatarGeometry g,
  _WcGarment garment,
  Color skin,
  Color skinLight,
  Color skinShade,
  Paint ink,
  Paint fineInk,
) {
  final longSleeve = garment.longSleeve || garment.outer != _WcOuter.none;
  final sleeveBase = garment.outer != _WcOuter.none && garment.outer != _WcOuter.vest
      ? Color.lerp(a.top, a.bottom, garment.outer == _WcOuter.cardigan ? 0.45 : 0.15)!
      : a.top;
  final sleeveLight = Color.lerp(sleeveBase, const Color(0xFFFFFBF4), 0.24)!;
  final sleeveDark = Color.lerp(sleeveBase, const Color(0xFF3E2630), 0.2)!;

  for (final side in const [-1.0, 1.0]) {
    final s = g.shoulderJoint(side);
    final e = g.elbow(side);
    final w = g.wrist(side);
    final h = g.hand(side);

    final rS = g.armWidth * 0.50;
    final rE = g.armWidth * 0.40;
    final rW = g.armWidth * 0.30;

    Offset perp(Offset a0, Offset b0) {
      final d = b0 - a0;
      final len = d.distance == 0 ? 1.0 : d.distance;
      return Offset(-d.dy / len, d.dx / len);
    }

    final n1 = perp(s, e);
    final n2 = perp(e, w);
    final nMid = Offset((n1.dx + n2.dx) * 0.5, (n1.dy + n2.dy) * 0.5);
    final wJoin = Offset.lerp(w, h, 0.36)!;

    final armPath = Path()
      ..moveTo(s.dx + n1.dx * rS, s.dy + n1.dy * rS)
      ..quadraticBezierTo(
        e.dx + nMid.dx * rE,
        e.dy + nMid.dy * rE,
        wJoin.dx + n2.dx * rW,
        wJoin.dy + n2.dy * rW,
      )
      ..lineTo(wJoin.dx - n2.dx * rW, wJoin.dy - n2.dy * rW)
      ..quadraticBezierTo(
        e.dx - nMid.dx * rE,
        e.dy - nMid.dy * rE,
        s.dx - n1.dx * rS,
        s.dy - n1.dy * rS,
      )
      ..close();

    canvas.drawPath(
      armPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [skinLight, skin, skinShade],
        ).createShader(Rect.fromPoints(s, h).inflate(6)),
    );

    // 긴팔 아우터/니트일 경우 어깨 곡선과 자연스럽게 이어지는 수채화 소매
    if (longSleeve && garment.outer != _WcOuter.vest) {
      final slEnd = Offset.lerp(e, w, 0.72)!;
      final capTop = Offset(s.dx, s.dy - rS * 0.55);
      final sleevePath = Path()
        ..moveTo(s.dx + n1.dx * (rS + 0.6), s.dy + n1.dy * (rS + 0.6))
        ..quadraticBezierTo(
          e.dx + nMid.dx * (rE + 0.7),
          e.dy + nMid.dy * (rE + 0.7),
          slEnd.dx + n2.dx * (rW + 0.7),
          slEnd.dy + n2.dy * (rW + 0.7),
        )
        ..lineTo(slEnd.dx - n2.dx * (rW + 0.7), slEnd.dy - n2.dy * (rW + 0.7))
        ..quadraticBezierTo(
          e.dx - nMid.dx * (rE + 0.7),
          e.dy - nMid.dy * (rE + 0.7),
          s.dx - n1.dx * (rS + 0.6),
          s.dy - n1.dy * (rS + 0.6),
        )
        ..quadraticBezierTo(
          capTop.dx,
          capTop.dy,
          s.dx + n1.dx * (rS + 0.6),
          s.dy + n1.dy * (rS + 0.6),
        )
        ..close();
      canvas.drawPath(
        sleevePath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [sleeveLight, sleeveBase, sleeveDark],
          ).createShader(sleevePath.getBounds()),
      );
      canvas.drawPath(sleevePath, ink);
    }

    // 팔 좌우 외곽선(손목 가로선 없음!)
    canvas.drawPath(
      Path()
        ..moveTo(s.dx + n1.dx * rS, s.dy + n1.dy * rS)
        ..quadraticBezierTo(
          e.dx + nMid.dx * rE,
          e.dy + nMid.dy * rE,
          wJoin.dx + n2.dx * rW,
          wJoin.dy + n2.dy * rW,
        ),
      ink,
    );
    canvas.drawPath(
      Path()
        ..moveTo(s.dx - n1.dx * rS, s.dy - n1.dy * rS)
        ..quadraticBezierTo(
          e.dx - nMid.dx * rE,
          e.dy - nMid.dy * rE,
          wJoin.dx - n2.dx * rW,
          wJoin.dy - n2.dy * rW,
        ),
      ink,
    );

    // 손
    canvas.save();
    canvas.translate(h.dx, h.dy);
    canvas.rotate(-side * 0.14);
    final handRect = Rect.fromCenter(
      center: Offset.zero,
      width: g.armWidth * 0.78,
      height: g.armWidth * 1.2,
    );
    canvas.drawOval(handRect, Paint()..color = skin);
    canvas.drawArc(handRect, -math.pi * 0.15, math.pi * 1.3, false, ink);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-side * g.armWidth * 0.30, -0.6), width: 1.9, height: 3.1),
      Paint()..color = skin,
    );
    canvas.restore();
  }
}

void _paintTorsoAndOutfit(
  Canvas canvas,
  Avatar a,
  AvatarGeometry g,
  _WcGarment garment,
  Color skin,
  Color skinLight,
  Color skinShade,
  Paint ink,
  Paint fineInk,
  bool front,
) {
  final torso = _torsoPath(g, a.silhouette);
  final isPants = garment.bottom == _WcBottom.pantsSlim || garment.bottom == _WcBottom.pantsWide;
  canvas.save();
  if (isPants) {
    // 바지 착용 시 상반신 피부/상의만 허리선까지만 그려 바지 일체형 실루엣을 덮지 않도록 합니다.
    canvas.clipRect(Rect.fromLTWH(0, 0, 100, g.waistY + 2.5));
  }
  canvas.drawPath(
    torso,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [skinLight, skin, skinShade],
      ).createShader(const Rect.fromLTWH(20, 44, 60, 72)),
  );
  canvas.restore();

  // 쇄골 세피아 터치
  if (front) {
    final cPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..strokeCap = StrokeCap.round
      ..color = skinShade.withValues(alpha: 0.65);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(50 + side * 2.0, 50.8)
          ..quadraticBezierTo(
            50 + side * g.shoulderHalf * 0.38,
            51.6,
            50 + side * g.shoulderHalf * 0.65,
            49.8,
          ),
        cPaint,
      );
    }
  }

  final topLight = Color.lerp(a.top, const Color(0xFFFFFBF4), 0.26)!;
  final topDark = Color.lerp(a.top, const Color(0xFF422634), 0.20)!;
  final botLight = Color.lerp(a.bottom, const Color(0xFFFFFBF4), 0.22)!;
  final botDark = Color.lerp(a.bottom, const Color(0xFF34243A), 0.22)!;

  // 퍼프 소매 또는 반소매
  if (garment.puffSleeve || (!garment.longSleeve && garment.outer == _WcOuter.none)) {
    for (final side in const [-1.0, 1.0]) {
      final sj = g.shoulderJoint(side);
      if (garment.puffSleeve) {
        final puff = Path()
          ..moveTo(50 + side * (g.shoulderHalf * 0.56), 48.2)
          ..cubicTo(
            50 + side * (g.shoulderHalf + 4.8),
            47.5,
            50 + side * (g.shoulderHalf + 6.4),
            56.5,
            50 + side * (g.shoulderHalf + 4.0),
            63.0,
          )
          ..quadraticBezierTo(
            50 + side * (g.shoulderHalf + 0.5),
            64.5,
            50 + side * (g.shoulderHalf - 2.4),
            61.5,
          )
          ..close();
        canvas.drawPath(
          puff,
          Paint()
            ..shader = RadialGradient(
              center: Alignment(-side * 0.25, -0.35),
              colors: [topLight, a.top, topDark],
            ).createShader(puff.getBounds()),
        );
        canvas.drawPath(puff, ink);
      } else {
        final sr = Rect.fromCenter(
          center: Offset(sj.dx + side * 2.2, sj.dy + 5.0),
          width: g.armWidth * 1.32,
          height: 15.0,
        );
        canvas.save();
        canvas.translate(sr.center.dx, sr.center.dy);
        canvas.rotate(-side * 0.14);
        final rr = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: sr.width, height: sr.height),
          const Radius.circular(4.0),
        );
        canvas.drawRRect(
          rr,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [topLight, a.top, topDark],
            ).createShader(rr.outerRect),
        );
        canvas.drawRRect(rr, ink);
        canvas.restore();
      }
    }
  }

  // 몸통 위 상의(네크라인 아래)
  final neckDepth = garment.puffSleeve
      ? (front ? 60.5 : 53.0)
      : (a.silhouette == AvatarSilhouette.masculine
            ? (front ? 54.0 : 51.0)
            : (front ? 57.5 : 52.0));
  final bodiceBottom = garment.isSkirtLike ? g.waistY + 1.5 : g.waistY + 5.0;

  canvas.save();
  canvas.clipPath(torso);
  final bodice = Path()
    ..moveTo(0, 46)
    ..lineTo(50 - g.shoulderHalf * 0.54, 48.2)
    ..quadraticBezierTo(50, neckDepth, 50 + g.shoulderHalf * 0.54, 48.2)
    ..lineTo(100, 46)
    ..lineTo(100, bodiceBottom)
    ..lineTo(0, bodiceBottom)
    ..close();
  canvas.drawPath(
    bodice,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [topLight, a.top, topDark],
      ).createShader(const Rect.fromLTWH(20, 46, 60, 48)),
  );

  // 쇼츠일 때만 허리~골반 하의 채우기 (긴바지는 _paintLegsAndShoes에서 일체형으로 이미 그림)
  if (garment.bottom == _WcBottom.shorts) {
    canvas.drawRect(
      Rect.fromLTRB(0, g.waistY + 1.5, 100, 120),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [botLight, a.bottom, botDark],
        ).createShader(Rect.fromLTRB(20, g.waistY, 80, 118)),
    );
  }
  canvas.restore();

  if (isPants) {
    // 긴바지는 허리 위 상체 윤곽선만 그림(바지 실루엣과 자연스럽게 이어짐)
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, 100, g.waistY + 2.0));
    canvas.drawPath(torso, ink);
    canvas.restore();
  } else {
    canvas.drawPath(torso, ink);
  }

  // 아우터(트렌치·롱코트·블레이저·가디건·재킷·후드·베스트)
  if (garment.outer != _WcOuter.none) {
    final outerColor = garment.outer == _WcOuter.cardigan || garment.outer == _WcOuter.vest
        ? a.bottom
        : Color.lerp(a.top, a.bottom, 0.25)!;
    final oLight = Color.lerp(outerColor, const Color(0xFFFFFBF4), 0.22)!;
    final oDark = Color.lerp(outerColor, const Color(0xFF34222D), 0.22)!;
    final hemY = switch (garment.outer) {
      _WcOuter.trench || _WcOuter.coat => 136.0,
      _WcOuter.blazer => 106.0,
      _WcOuter.cardigan => 104.0,
      _ => 96.0,
    };
    final flare = (garment.outer == _WcOuter.trench || garment.outer == _WcOuter.coat) ? 6.5 : 2.2;
    final openFront =
        front &&
        (garment.outer == _WcOuter.trench ||
            garment.outer == _WcOuter.coat ||
            garment.outer == _WcOuter.blazer ||
            garment.outer == _WcOuter.cardigan);

    if (openFront) {
      for (final side in const [-1.0, 1.0]) {
        final panel = Path()
          ..moveTo(50 + side * (g.neckHalf + 1.4), 47.5)
          ..lineTo(50 + side * (g.shoulderHalf + 0.8), 51.0)
          ..lineTo(50 + side * (g.waistHalf + 1.8), g.waistY)
          ..lineTo(50 + side * (g.hipHalf + flare), hemY)
          ..lineTo(50 + side * 3.8, hemY)
          ..lineTo(50 + side * 3.2, 66.0)
          ..close();
        canvas.drawPath(
          panel,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [oLight, outerColor, oDark],
            ).createShader(panel.getBounds()),
        );
        canvas.drawPath(panel, ink);
      }
    } else {
      final coat = Path()
        ..moveTo(50 - g.shoulderHalf - 0.6, 51.0)
        ..lineTo(50 + g.shoulderHalf + 0.6, 51.0)
        ..lineTo(50 + g.hipHalf + flare, hemY)
        ..lineTo(50 - g.hipHalf - flare, hemY)
        ..close();
      canvas.drawPath(
        coat,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [oLight, outerColor, oDark],
          ).createShader(coat.getBounds()),
      );
      canvas.drawPath(coat, ink);
    }
  }

  // 치마 / 원피스 플레어 자락(수채화 주름 + 세피아 라인!)
  if (garment.isSkirtLike) {
    final isDress = garment.bottom == _WcBottom.dressMidi;
    final sBase = isDress ? a.top : a.bottom;
    final sLight = isDress ? topLight : botLight;
    final sDark = isDress ? topDark : botDark;
    final topY = g.waistY - 0.5;
    final botY = switch (garment.bottom) {
      _WcBottom.skirtMini => 118.0,
      _WcBottom.skirtLong => 152.0,
      _ => 132.0,
    };
    final hemHalf = g.hipHalf + (garment.bottom == _WcBottom.skirtMini ? 5.5 : 10.5);
    final skirt = Path()
      ..moveTo(50 - g.waistHalf - 0.5, topY)
      ..cubicTo(50 - g.hipHalf - 3.5, topY + 14, 50 - hemHalf + 1.5, botY - 8, 50 - hemHalf, botY)
      ..quadraticBezierTo(50 - hemHalf * 0.5, botY + 2.8, 50, botY + 1.4)
      ..quadraticBezierTo(50 + hemHalf * 0.5, botY + 2.8, 50 + hemHalf, botY)
      ..cubicTo(
        50 + hemHalf - 1.5,
        botY - 8,
        50 + g.hipHalf + 3.5,
        topY + 14,
        50 + g.waistHalf + 0.5,
        topY,
      )
      ..close();
    canvas.drawPath(
      skirt,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [sLight, sBase, sDark],
        ).createShader(Rect.fromLTRB(50 - hemHalf, topY, 50 + hemHalf, botY + 3)),
    );
    // 수채화 주름선
    for (final frac in const [-0.66, -0.32, 0.0, 0.32, 0.66]) {
      canvas.drawPath(
        Path()
          ..moveTo(50 + g.waistHalf * frac * 0.82, topY + 3.5)
          ..quadraticBezierTo(
            50 + hemHalf * frac * 0.9,
            (topY + botY) * 0.55,
            50 + hemHalf * frac,
            botY + 0.6,
          ),
        fineInk,
      );
    }
    canvas.drawPath(skirt, ink);
  }

  // 디테일: 허리 리본, 벨트, 카라, 넥타이, 머플러
  if (garment.waistBow) {
    final sashColor = Color.lerp(a.bottom, const Color(0xFFFFFAF4), 0.35)!;
    final sash = RRect.fromRectAndRadius(
      Rect.fromLTRB(50 - g.waistHalf - 0.6, g.waistY - 1.6, 50 + g.waistHalf + 0.6, g.waistY + 1.8),
      const Radius.circular(1.2),
    );
    canvas.drawRRect(sash, Paint()..color = sashColor);
    canvas.drawRRect(sash, fineInk);
    _paintRibbonBow(canvas, Offset(50, g.waistY + 0.3), 4.8, sashColor, fineInk);
  } else if (garment.belt) {
    final beltRect = Rect.fromLTRB(
      50 - g.waistHalf - 0.5,
      g.waistY,
      50 + g.waistHalf + 0.5,
      g.waistY + 3.0,
    );
    canvas.drawRect(beltRect, Paint()..color = const Color(0xFF6B4C3B));
    if (front) {
      canvas.drawRect(
        Rect.fromCenter(center: Offset(50, g.waistY + 1.5), width: 3.6, height: 2.8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.85
          ..color = const Color(0xFFE7C785),
      );
    }
  }
  if (front && garment.collar) {
    for (final side in const [-1.0, 1.0]) {
      final col = Path()
        ..moveTo(50, 52.5)
        ..lineTo(50 + side * 6.5, 55.0)
        ..lineTo(50 + side * (g.neckHalf + 2.8), 47.5)
        ..close();
      canvas.drawPath(col, Paint()..color = const Color(0xFFFFFCF7));
      canvas.drawPath(col, fineInk);
    }
  }
  if (front && garment.tie) {
    final tie = Path()
      ..moveTo(48.8, 52.5)
      ..lineTo(51.2, 52.5)
      ..lineTo(52.2, 76.0)
      ..lineTo(50.0, 80.0)
      ..lineTo(47.8, 76.0)
      ..close();
    canvas.drawPath(tie, Paint()..color = Color.lerp(a.bottom, const Color(0xFF2C1E2E), 0.35)!);
    canvas.drawPath(tie, fineInk);
  }
  if (garment.scarf) {
    final sc = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(50, 48.2), width: g.neckHalf * 3.4, height: 6.2),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(sc, Paint()..color = a.bottom);
    canvas.drawRRect(sc, ink);
  }
}

void _paintRibbonBow(Canvas canvas, Offset c, double s, Color color, Paint outline) {
  final dark = Color.lerp(color, const Color(0xFF472A32), 0.24)!;
  final light = Color.lerp(color, Colors.white, 0.28)!;
  for (final side in const [-1.0, 1.0]) {
    final tail = Path()
      ..moveTo(c.dx, c.dy + 0.4)
      ..quadraticBezierTo(
        c.dx + side * s * 0.48,
        c.dy + s * 0.9,
        c.dx + side * s * 0.68,
        c.dy + s * 1.55,
      )
      ..lineTo(c.dx + side * s * 0.30, c.dy + s * 1.45)
      ..quadraticBezierTo(c.dx + side * s * 0.18, c.dy + s * 0.8, c.dx, c.dy + 0.8)
      ..close();
    canvas.drawPath(tail, Paint()..color = dark);
    canvas.drawPath(tail, outline);

    final loop = Path()
      ..moveTo(c.dx, c.dy)
      ..cubicTo(
        c.dx + side * s * 0.7,
        c.dy - s * 0.7,
        c.dx + side * s * 1.2,
        c.dy - s * 0.2,
        c.dx + side * s * 1.05,
        c.dy + s * 0.36,
      )
      ..cubicTo(
        c.dx + side * s * 0.8,
        c.dy + s * 0.68,
        c.dx + side * s * 0.3,
        c.dy + s * 0.24,
        c.dx,
        c.dy + 0.3,
      )
      ..close();
    canvas.drawPath(loop, Paint()..color = light);
    canvas.drawPath(loop, outline);
  }
  canvas.drawCircle(c + const Offset(0, 0.2), s * 0.24, Paint()..color = light);
  canvas.drawCircle(c + const Offset(0, 0.2), s * 0.24, outline);
}

void _paintFace(
  Canvas canvas,
  Avatar a,
  AvatarGeometry g, {
  required bool fem,
  required bool masc,
}) {
  final cx = g.headCenter.dx;
  final eyeY = g.headCenter.dy + 2.0;
  final eyeDx = masc ? 5.2 : 4.8;
  const lashInk = Color(0xFF3A2424);
  final irisTop = Color.lerp(a.hairTone, const Color(0xFF281822), 0.52)!;
  final irisBottom = Color.lerp(a.hairTone, const Color(0xFFE6A788), 0.48)!;

  for (final side in const [-1.0, 1.0]) {
    final e = Offset(cx + side * eyeDx, eyeY);

    // 여성형·중성: 수채화 복숭아 볼터치(남성형은 생략해 확실한 차이!)
    if (!masc) {
      final bc = Offset(cx + side * 7.2, eyeY + 3.6);
      canvas.drawOval(
        Rect.fromCenter(center: bc, width: fem ? 5.8 : 4.6, height: fem ? 3.2 : 2.4),
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFF38EA2).withValues(alpha: fem ? 0.42 : 0.24),
              const Color(0xFFF38EA2).withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCenter(center: bc, width: 6.4, height: 3.8)),
      );
    }

    // 눈 크기·모양(여성형: 크고 반짝이는 아몬드형, 남성형: 날렵하고 또렷한 눈매)
    final eyeW = masc ? 4.2 : (fem ? 4.3 : 4.1);
    final eyeH = masc ? 2.9 : (fem ? 4.2 : 3.6);
    canvas.drawOval(
      Rect.fromCenter(center: e, width: eyeW, height: eyeH),
      Paint()..color = const Color(0xFFFFFDF9),
    );
    final irisRect = Rect.fromCenter(
      center: e + const Offset(0, 0.1),
      width: masc ? 2.9 : (fem ? 3.45 : 3.2),
      height: masc ? 2.6 : (fem ? 3.8 : 3.2),
    );
    canvas.drawOval(
      irisRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [irisTop, irisTop, irisBottom],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(irisRect),
    );
    canvas.drawCircle(
      e + const Offset(0, 0.18),
      masc ? 0.85 : 1.0,
      Paint()..color = const Color(0xFF1F1218),
    );
    canvas.drawCircle(
      e + Offset(-0.75, masc ? -0.55 : -0.78),
      masc ? 0.6 : 0.78,
      Paint()..color = Colors.white,
    );
    if (!masc) {
      canvas.drawCircle(
        e + const Offset(0.68, 0.72),
        0.34,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
    }

    // 아이라인 + 속눈썹
    final lash = masc
        ? (Path()
            ..moveTo(e.dx - side * 2.2, e.dy - 0.6)
            ..quadraticBezierTo(e.dx, e.dy - 1.8, e.dx + side * 2.3, e.dy - 0.8))
        : (Path()
            ..moveTo(e.dx - side * 2.1, e.dy - 0.4)
            ..quadraticBezierTo(e.dx, e.dy - 2.6, e.dx + side * 2.25, e.dy - 0.75)
            ..lineTo(e.dx + side * 2.9, e.dy - 1.3));
    canvas.drawPath(
      lash,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = masc ? 1.1 : 0.95
        ..strokeCap = StrokeCap.round
        ..color = lashInk,
    );

    // 눈썹(남성형은 두껍고 곧게, 여성형은 부드럽고 얇은 아치형)
    canvas.drawPath(
      masc
          ? (Path()
              ..moveTo(e.dx - side * 2.3, e.dy - 3.1)
              ..lineTo(e.dx + side * 2.4, e.dy - 3.5))
          : (Path()
              ..moveTo(e.dx - side * 2.0, e.dy - 3.8)
              ..quadraticBezierTo(e.dx + side * 0.15, e.dy - 4.5, e.dx + side * 2.1, e.dy - 3.6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = masc ? 1.25 : 0.65
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(a.hairTone, lashInk, 0.25)!.withValues(alpha: 0.84),
    );
  }

  // 코
  canvas.drawCircle(
    Offset(cx, eyeY + 2.8),
    0.42,
    Paint()..color = Color.lerp(a.skin, const Color(0xFF7D453D), 0.4)!.withValues(alpha: 0.55),
  );

  // 입술
  final mouthY = eyeY + 5.8;
  if (fem) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, mouthY + 0.45), width: 3.4, height: 1.45),
      Paint()..color = const Color(0xFFEB8492).withValues(alpha: 0.56),
    );
  }
  canvas.drawPath(
    masc
        ? (Path()
            ..moveTo(cx - 2.2, mouthY + 0.2)
            ..quadraticBezierTo(cx, mouthY + 0.9, cx + 2.2, mouthY))
        : (Path()
            ..moveTo(cx - 1.9, mouthY - 0.1)
            ..quadraticBezierTo(cx, mouthY + 1.25, cx + 1.9, mouthY - 0.1)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.72
      ..strokeCap = StrokeCap.round
      ..color = masc ? const Color(0xFF8C534E) : const Color(0xFFB35362),
  );
}

Paint _hairPaint(Color c) => Paint()
  ..shader = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color.lerp(c, const Color(0xFFFFF5E8), 0.22)!,
      c,
      Color.lerp(c, const Color(0xFF281924), 0.22)!,
    ],
    stops: const [0.0, 0.48, 1.0],
  ).createShader(const Rect.fromLTWH(28, 6, 44, 72));

void _paintHairBehind(Canvas canvas, Avatar a, AvatarGeometry g, Paint ink) {
  final hair = _hairPaint(a.hairTone);
  final cx = g.headCenter.dx;
  switch (a.hair) {
    case HairStyle.wave:
      final p = Path()
        ..moveTo(cx - 14.2, 18)
        ..cubicTo(cx - 21.0, 29, cx - 16.5, 41, cx - 21.8, 53)
        ..cubicTo(cx - 23.5, 62, cx - 18.0, 72, cx - 12.5, 76.5)
        ..quadraticBezierTo(cx, 79.5, cx + 12.5, 76.5)
        ..cubicTo(cx + 18.0, 72, cx + 23.5, 62, cx + 21.8, 53)
        ..cubicTo(cx + 16.5, 41, cx + 21.0, 29, cx + 14.2, 18)
        ..close();
      canvas.drawPath(p, hair);
      canvas.drawPath(p, ink);
    case HairStyle.long:
      final p = Path()
        ..moveTo(cx - 14.0, 17)
        ..cubicTo(cx - 17.0, 36, cx - 17.5, 56, cx - 15.5, 74)
        ..quadraticBezierTo(cx, 79.0, cx + 15.5, 74)
        ..cubicTo(cx + 17.5, 56, cx + 17.0, 36, cx + 14.0, 17)
        ..close();
      canvas.drawPath(p, hair);
      canvas.drawPath(p, ink);
    case HairStyle.halfUp:
      final p = Path()
        ..moveTo(cx - 13.8, 19)
        ..cubicTo(cx - 18.0, 34, cx - 15.5, 47, cx - 18.0, 61)
        ..cubicTo(cx - 18.5, 68, cx - 12.0, 74, cx, 75.5)
        ..cubicTo(cx + 12.0, 74, cx + 18.5, 68, cx + 18.0, 61)
        ..cubicTo(cx + 15.5, 47, cx + 18.0, 34, cx + 13.8, 19)
        ..close();
      canvas.drawPath(p, hair);
      canvas.drawPath(p, ink);
    case HairStyle.bob:
      final p = Path()
        ..moveTo(cx - 14.0, 18)
        ..cubicTo(cx - 18.0, 26, cx - 17.4, 38.0, cx - 11.8, 43.0)
        ..quadraticBezierTo(cx, 45.2, cx + 11.8, 43.0)
        ..cubicTo(cx + 17.4, 38.0, cx + 18.0, 26, cx + 14.0, 18)
        ..close();
      canvas.drawPath(p, hair);
      canvas.drawPath(p, ink);
    case HairStyle.ponytail:
      final tail = Path()
        ..moveTo(cx + 9.2, 18)
        ..cubicTo(cx + 21.0, 20, cx + 22.8, 36, cx + 17.8, 54)
        ..cubicTo(cx + 14.8, 56, cx + 11.5, 51, cx + 12.8, 41)
        ..cubicTo(cx + 13.4, 32, cx + 11.0, 25, cx + 7.8, 22)
        ..close();
      canvas.drawPath(tail, hair);
      canvas.drawPath(tail, ink);
    case HairStyle.bun:
      final bun = Rect.fromCenter(center: Offset(cx, 7.6), width: 13.4, height: 10.8);
      canvas.drawOval(bun, hair);
      canvas.drawOval(bun, ink);
    case HairStyle.twinBun:
      for (final side in const [-1.0, 1.0]) {
        final bun = Rect.fromCenter(
          center: Offset(cx + side * 12.5, 11.5),
          width: 10.2,
          height: 9.8,
        );
        canvas.drawOval(bun, hair);
        canvas.drawOval(bun, ink);
      }
    case HairStyle.curly:
      for (var i = 0; i <= 12; i++) {
        final t = math.pi * 0.72 + math.pi * 1.56 * i / 12;
        final c = Offset(
          cx + (g.headRx + 3.6) * math.cos(t),
          g.headCenter.dy + 3.0 + (g.headRy + 4.8) * math.sin(t),
        );
        canvas.drawCircle(c, 5.0, hair);
      }
    case HairStyle.short || HairStyle.buzz:
      break;
  }
}

void _paintHair(Canvas canvas, Avatar a, AvatarGeometry g, Paint ink, Paint fineInk, bool front) {
  final hair = _hairPaint(a.hairTone);
  final cx = g.headCenter.dx;
  final cy = g.headCenter.dy;
  final rx = g.headRx + 1.8;
  final ry = g.headRy + 1.6;

  if (!front) {
    final fullHead = Rect.fromCenter(
      center: g.headCenter + const Offset(0, -0.6),
      width: rx * 2,
      height: ry * 2,
    );
    switch (a.hair) {
      case HairStyle.buzz:
        canvas.save();
        canvas.clipPath(_headPath(g, a.silhouette));
        canvas.drawRect(
          const Rect.fromLTRB(0, 0, 100, 33),
          Paint()..color = a.hairTone.withValues(alpha: 0.65),
        );
        canvas.restore();
        return;
      case HairStyle.wave || HairStyle.halfUp:
        final back = Path()
          ..moveTo(cx - 14.8, 21)
          ..cubicTo(cx - 15.2, 7, cx + 15.2, 7, cx + 14.8, 21)
          ..cubicTo(cx + 19.5, 36, cx + 16.0, 49, cx + 19.8, 62)
          ..cubicTo(cx + 20.5, 70, cx + 13.5, 77, cx, 79.0)
          ..cubicTo(cx - 13.5, 77, cx - 20.5, 70, cx - 19.8, 62)
          ..cubicTo(cx - 16.0, 49, cx - 19.5, 36, cx - 14.8, 21)
          ..close();
        canvas.drawPath(back, hair);
        canvas.drawPath(back, ink);
        if (a.hair == HairStyle.halfUp) {
          _paintRibbonBow(canvas, Offset(cx, 24.5), 4.6, a.top, fineInk);
        }
      case HairStyle.long:
        final back = Path()
          ..moveTo(cx - 14.8, 21)
          ..cubicTo(cx - 15.0, 7, cx + 15.0, 7, cx + 14.8, 21)
          ..cubicTo(cx + 17.5, 40, cx + 17.5, 60, cx + 15.5, 77)
          ..quadraticBezierTo(cx, 81.5, cx - 15.5, 77)
          ..cubicTo(cx - 17.5, 60, cx - 17.5, 40, cx - 14.8, 21)
          ..close();
        canvas.drawPath(back, hair);
        canvas.drawPath(back, ink);
      case HairStyle.bob:
        final bob = Path()
          ..moveTo(cx - 14.8, 21)
          ..cubicTo(cx - 15.0, 7, cx + 15.0, 7, cx + 14.8, 21)
          ..cubicTo(cx + 18.2, 30, cx + 17.2, 39.5, cx + 11.4, 43.0)
          ..quadraticBezierTo(cx, 45.2, cx - 11.4, 43.0)
          ..cubicTo(cx - 17.2, 39.5, cx - 18.2, 30, cx - 14.8, 21)
          ..close();
        canvas.drawPath(bob, hair);
        canvas.drawPath(bob, ink);
      case HairStyle.ponytail:
        canvas.save();
        canvas.clipRect(const Rect.fromLTRB(0, 0, 100, 36));
        canvas.drawOval(fullHead, hair);
        canvas.restore();
        final tail = Path()
          ..moveTo(cx - 3.8, 23)
          ..cubicTo(cx - 10.2, 32, cx - 9.0, 48, cx - 4.4, 62)
          ..quadraticBezierTo(cx, 66.5, cx + 4.4, 62)
          ..cubicTo(cx + 9.0, 48, cx + 10.2, 32, cx + 3.8, 23)
          ..close();
        canvas.drawPath(tail, hair);
        canvas.drawPath(tail, ink);
        _paintRibbonBow(canvas, Offset(cx, 23.0), 4.2, a.top, fineInk);
      case HairStyle.bun:
        canvas.save();
        canvas.clipRect(const Rect.fromLTRB(0, 0, 100, 36));
        canvas.drawOval(fullHead, hair);
        canvas.restore();
        final bun = Rect.fromCenter(center: Offset(cx, 11.5), width: 14.2, height: 11.8);
        canvas.drawOval(bun, hair);
        canvas.drawOval(bun, ink);
      case HairStyle.twinBun:
        canvas.save();
        canvas.clipRect(const Rect.fromLTRB(0, 0, 100, 36));
        canvas.drawOval(fullHead, hair);
        canvas.restore();
        for (final side in const [-1.0, 1.0]) {
          final bun = Rect.fromCenter(
            center: Offset(cx + side * 12.2, 13.5),
            width: 10.8,
            height: 10.4,
          );
          canvas.drawOval(bun, hair);
          canvas.drawOval(bun, ink);
        }
      case HairStyle.curly:
        canvas.save();
        canvas.clipRect(const Rect.fromLTRB(0, 0, 100, 38));
        canvas.drawOval(fullHead, hair);
        canvas.restore();
        _paintHairBehind(canvas, a, g, ink);
      case HairStyle.short:
        canvas.save();
        canvas.clipRect(const Rect.fromLTRB(0, 0, 100, 35.5));
        canvas.drawOval(fullHead, hair);
        canvas.restore();
        canvas.drawArc(fullHead, math.pi * 0.92, math.pi * 1.16, false, ink);
    }
    _paintShine(canvas, g);
    return;
  }

  // 앞모습 크라운 + 커튼 앞머리 + 옆머리
  if (a.hair == HairStyle.buzz) {
    canvas.save();
    canvas.clipPath(_headPath(g, a.silhouette));
    canvas.drawRect(
      Rect.fromLTRB(0, 0, 100, cy - 5.2),
      Paint()..color = a.hairTone.withValues(alpha: 0.65),
    );
    canvas.restore();
    return;
  }

  final crown = Path()
    ..moveTo(cx - rx * 0.96, cy - 0.5)
    ..cubicTo(cx - rx * 1.04, cy - ry * 0.88, cx - rx * 0.45, cy - ry * 1.06, cx, cy - ry * 1.05)
    ..cubicTo(
      cx + rx * 0.45,
      cy - ry * 1.06,
      cx + rx * 1.04,
      cy - ry * 0.88,
      cx + rx * 0.96,
      cy - 0.5,
    )
    ..quadraticBezierTo(cx + rx * 0.72, cy - ry * 0.46, cx, cy - ry * 0.48)
    ..quadraticBezierTo(cx - rx * 0.72, cy - ry * 0.46, cx - rx * 0.96, cy - 0.5)
    ..close();
  canvas.drawPath(crown, hair);
  canvas.drawPath(crown, ink);

  // 부드러운 커튼 시스루 앞머리
  final topY = cy - g.headRy * 0.76;
  final browY = cy - 1.4;
  for (final side in const [-1.0, 1.0]) {
    final curtain = Path()
      ..moveTo(cx + side * 0.7, topY)
      ..cubicTo(
        cx + side * 6.5,
        topY + 1.0,
        cx + side * 12.0,
        topY + 4.5,
        cx + side * 12.6,
        browY + 2.5,
      )
      ..quadraticBezierTo(cx + side * 8.8, browY + 0.2, cx + side * 2.8, browY - 0.4)
      ..quadraticBezierTo(cx + side * 1.4, (topY + browY) * 0.52, cx + side * 0.7, topY)
      ..close();
    canvas.drawPath(curtain, hair);
  }
  if (a.hair != HairStyle.short && a.hair != HairStyle.ponytail) {
    final centerLock = Path()
      ..moveTo(cx - 3.4, topY + 0.4)
      ..quadraticBezierTo(cx - 2.2, (topY + browY) * 0.56, cx - 1.1, browY + 0.2)
      ..quadraticBezierTo(cx + 0.2, browY - 1.1, cx + 1.4, browY + 0.3)
      ..quadraticBezierTo(cx + 2.6, (topY + browY) * 0.55, cx + 3.6, topY + 0.4)
      ..close();
    canvas.drawPath(centerLock, hair);
  }

  // 옆머리 / C컬 / 애교머리
  if (a.hair == HairStyle.wave || a.hair == HairStyle.long || a.hair == HairStyle.halfUp) {
    for (final side in const [-1.0, 1.0]) {
      final lock = Path()
        ..moveTo(cx + side * 12.0, 16)
        ..cubicTo(cx + side * 15.8, 25, cx + side * 16.0, 37, cx + side * 12.5, 52)
        ..quadraticBezierTo(cx + side * 10.2, 49.5, cx + side * 11.2, 37)
        ..quadraticBezierTo(cx + side * 12.0, 26, cx + side * 10.4, 18)
        ..close();
      canvas.drawPath(lock, hair);
      canvas.drawPath(lock, ink);
    }
    if (a.hair == HairStyle.halfUp) {
      _paintRibbonBow(canvas, Offset(cx + 8.6, 14.5), 2.8, a.top, fineInk);
    }
  } else if (a.hair == HairStyle.bob) {
    for (final side in const [-1.0, 1.0]) {
      final cCurl = Path()
        ..moveTo(cx + side * 12.2, 16)
        ..cubicTo(cx + side * 17.2, 24.5, cx + side * 16.8, 36.5, cx + side * 10.0, 41.2)
        ..quadraticBezierTo(cx + side * 8.2, 39.5, cx + side * 10.6, 36.0)
        ..cubicTo(cx + side * 12.6, 31.5, cx + side * 12.4, 24.5, cx + side * 10.6, 18.0)
        ..close();
      canvas.drawPath(cCurl, hair);
      canvas.drawPath(cCurl, ink);
    }
  }

  _paintShine(canvas, g);
}

void _paintShine(Canvas canvas, AvatarGeometry g) {
  final r = Rect.fromCenter(
    center: g.headCenter + const Offset(0, -1.6),
    width: g.headRx * 2 - 4.2,
    height: g.headRy * 2 - 4.2,
  );
  final shine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeCap = StrokeCap.round
    ..color = Colors.white.withValues(alpha: 0.34);
  canvas.drawArc(r, math.pi * 1.15, math.pi * 0.24, false, shine);
  canvas.drawArc(r, math.pi * 1.48, math.pi * 0.14, false, shine);
}
