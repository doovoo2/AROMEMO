import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/avatar.dart';
import '../data/models.dart';

/// 나노바나나 시그니처 수채화 아바타 위에 수채화+세피아 잉크 화풍으로 액세서리를 얹는 페인터.
/// 좌표계: 100×200 (512×1024 나노바나나 스프라이트 기준 정밀 캘리브레이션).
class AvatarAccessoriesOverlay extends StatelessWidget {
  const AvatarAccessoriesOverlay({
    super.key,
    required this.accessories,
    required this.view,
    required this.accent,
  });

  final Set<AvatarAccessory> accessories;
  final BodyView view;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (accessories.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        painter: _AccessoriesPainter(
          accessories: accessories,
          front: view != BodyView.back,
          accent: accent,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _AccessoriesPainter extends CustomPainter {
  _AccessoriesPainter({required this.accessories, required this.front, required this.accent});

  final Set<AvatarAccessory> accessories;
  final bool front;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 100.0;
    final sy = size.height / 200.0;
    canvas.save();
    canvas.scale(sx, sy);

    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF472F2A).withValues(alpha: 0.78);
    final fineInk = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.50
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF563932).withValues(alpha: 0.56);

    // 1) 베레모 (정수리 위 감성 울 베레모)
    if (accessories.contains(AvatarAccessory.beret)) {
      _paintBeret(canvas, ink, fineInk);
    }

    // 2) 헤드폰 (정수리 밴드 + 양 귀 쿠션, 앞·뒤 모두 자연스럽게!)
    if (accessories.contains(AvatarAccessory.headphones)) {
      _paintHeadphones(canvas, ink, fineInk);
    }

    // 3) 안경 (앞모습 눈 위 얇은 앤틱 골드 안경테)
    if (front && accessories.contains(AvatarAccessory.glasses)) {
      _paintGlasses(canvas);
    }

    // 4) 드롭 귀걸이 (양 귀 아래 진주+골드 드롭)
    if (front && accessories.contains(AvatarAccessory.earrings)) {
      _paintEarrings(canvas, fineInk);
    }

    // 5) 에어팟 (양 귀 안쪽 화이트 무선 이어버드)
    if (front && accessories.contains(AvatarAccessory.airpods)) {
      _paintAirpods(canvas, fineInk);
    }

    // 6) 줄이어폰 (양 귀 화이트 이어폰 + 쇄골·가슴으로 떨어지는 감성 유선 줄)
    if (front && accessories.contains(AvatarAccessory.wiredEarphones)) {
      _paintWiredEarphones(canvas, fineInk);
    }

    // 7) 진주 목걸이 (앞모습 쇄골 위 우아한 진주+펜던트)
    if (front && accessories.contains(AvatarAccessory.necklace)) {
      _paintNecklace(canvas, fineInk);
    }

    // 8) 겨울 목도리 (목 전체를 포근하게 감싸는 체크/파스텔 머플러 + 술, 앞·뒤 모두!)
    if (accessories.contains(AvatarAccessory.scarf)) {
      _paintScarf(canvas, ink, fineInk);
    }

    // 9) 겨울 장갑 (양손 포근한 니트 벙어리 장갑, 앞·뒤 모두!)
    if (accessories.contains(AvatarAccessory.gloves)) {
      _paintGloves(canvas, ink, fineInk);
    }

    canvas.restore();
  }

  void _paintBeret(Canvas canvas, Paint ink, Paint fineInk) {
    final base = Color.lerp(accent, const Color(0xFFB55C6E), 0.35)!;
    final light = Color.lerp(base, const Color(0xFFFFFAF4), 0.34)!;
    final dark = Color.lerp(base, const Color(0xFF42222C), 0.25)!;
    canvas.save();
    canvas.translate(52.5, 11.5);
    canvas.rotate(0.16);
    final beret = Path()
      ..moveTo(-16.5, 4.0)
      ..cubicTo(-19.5, -5.0, -7.0, -10.5, 3.0, -9.5)
      ..cubicTo(14.0, -8.5, 19.5, -2.0, 16.0, 4.5)
      ..quadraticBezierTo(0, 7.2, -16.5, 4.0)
      ..close();
    canvas.drawPath(
      beret,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, base, dark],
        ).createShader(beret.getBounds()),
    );
    canvas.drawPath(beret, ink);
    // 꼭지
    canvas.drawPath(
      Path()
        ..moveTo(0, -9.2)
        ..quadraticBezierTo(1.2, -12.6, 2.8, -11.8),
      ink,
    );
    canvas.restore();
  }

  void _paintHeadphones(Canvas canvas, Paint ink, Paint fineInk) {
    final bandColor = const Color(0xFFF3EAE2);
    final cupColor = Color.lerp(accent, const Color(0xFFE7D6CC), 0.55)!;
    final cushionColor = const Color(0xFF5D4640);

    // 머리 위 아치형 헤드밴드
    final band = Path()
      ..moveTo(33.5, 29.5)
      ..cubicTo(32.0, 8.5, 68.0, 8.5, 66.5, 29.5);
    canvas.drawPath(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = bandColor,
    );
    canvas.drawPath(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = const Color(0xFF5C423A).withValues(alpha: 0.72),
    );

    // 양쪽 오버이어 이어컵
    for (final side in const [-1.0, 1.0]) {
      final cx = 50 + side * 15.8;
      // 안쪽 쿠션
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx - side * 1.4, 31.2), width: 3.4, height: 10.8),
          const Radius.circular(2.0),
        ),
        Paint()..color = cushionColor,
      );
      // 바깥 쉘
      final cup = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx + side * 0.6, 31.2), width: 4.6, height: 11.4),
        const Radius.circular(2.4),
      );
      canvas.drawRRect(
        cup,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [const Color(0xFFFFFDF9), cupColor],
          ).createShader(cup.outerRect),
      );
      canvas.drawRRect(cup, ink);
      // 골드 링 포인트
      canvas.drawCircle(
        Offset(cx + side * 0.8, 31.2),
        1.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6
          ..color = const Color(0xFFCFA56C),
      );
    }
  }

  void _paintGlasses(Canvas canvas) {
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = const Color(0xFF9C7648);
    final lensFill = Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.14);
    for (final side in const [-1.0, 1.0]) {
      final c = Offset(50 + side * 4.5, 29.8);
      final r = Rect.fromCenter(center: c, width: 7.4, height: 5.4);
      canvas.drawOval(r, lensFill);
      canvas.drawOval(r, gold);
      // 미세 빛반사
      canvas.drawLine(
        Offset(c.dx - 1.8, c.dy - 1.2),
        Offset(c.dx - 0.5, c.dy - 1.9),
        Paint()
          ..strokeWidth = 0.6
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.72),
      );
    }
    // 코 브릿지
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(50, 29.8), width: 2.2, height: 1.4),
      math.pi,
      math.pi,
      false,
      gold,
    );
  }

  void _paintEarrings(Canvas canvas, Paint fineInk) {
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = const Color(0xFFD2A45A);
    for (final side in const [-1.0, 1.0]) {
      final ex = 50 + side * 12.6;
      canvas.drawLine(Offset(ex, 33.8), Offset(ex, 37.8), gold);
      // 반짝이는 진주 물방울
      final drop = Rect.fromCenter(center: Offset(ex, 39.2), width: 2.8, height: 3.6);
      canvas.drawOval(drop, Paint()..color = const Color(0xFFFFFDF8));
      canvas.drawOval(drop, fineInk);
      canvas.drawCircle(Offset(ex - 0.4, 38.5), 0.55, Paint()..color = Colors.white);
    }
  }

  void _paintAirpods(Canvas canvas, Paint fineInk) {
    for (final side in const [-1.0, 1.0]) {
      final ex = 50 + side * 12.2;
      // 이어버드 헤드
      canvas.drawCircle(Offset(ex, 32.0), 1.45, Paint()..color = const Color(0xFFFFFEFC));
      canvas.drawCircle(Offset(ex, 32.0), 1.45, fineInk);
      // 짧은 스템
      final stem = RRect.fromRectAndRadius(
        Rect.fromLTWH(ex - 0.55, 32.8, 1.1, 3.6),
        const Radius.circular(0.6),
      );
      canvas.drawRRect(stem, Paint()..color = const Color(0xFFFFFEFC));
      canvas.drawRRect(stem, fineInk);
    }
  }

  void _paintWiredEarphones(Canvas canvas, Paint fineInk) {
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.95
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFFDFB);
    final wireOutline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.55
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF6B5A56).withValues(alpha: 0.42);

    // 좌·우 이어폰에서 가슴 중앙 Y분기점까지 부드럽게 흐르는 유선 줄
    final leftPath = Path()
      ..moveTo(37.8, 33.0)
      ..cubicTo(36.2, 42.5, 42.5, 48.0, 50.0, 55.0);
    final rightPath = Path()
      ..moveTo(62.2, 33.0)
      ..cubicTo(63.8, 42.5, 57.5, 48.0, 50.0, 55.0);
    final stemPath = Path()
      ..moveTo(50.0, 55.0)
      ..quadraticBezierTo(51.5, 62.0, 49.0, 70.5);

    for (final p in [leftPath, rightPath, stemPath]) {
      canvas.drawPath(p, wireOutline);
      canvas.drawPath(p, wire);
    }
    // 이어폰 헤드 + 마이크 리모컨
    for (final side in const [-1.0, 1.0]) {
      final c = Offset(50 + side * 12.2, 32.3);
      canvas.drawCircle(c, 1.45, Paint()..color = const Color(0xFFFFFEFC));
      canvas.drawCircle(c, 1.45, fineInk);
    }
    final remote = RRect.fromRectAndRadius(
      const Rect.fromLTWH(56.5, 44.5, 1.8, 4.2),
      const Radius.circular(0.8),
    );
    canvas.drawRRect(remote, Paint()..color = const Color(0xFFFFFEFC));
    canvas.drawRRect(remote, fineInk);
  }

  void _paintNecklace(Canvas canvas, Paint fineInk) {
    final chain = Path()
      ..moveTo(43.2, 41.8)
      ..quadraticBezierTo(50.0, 48.5, 56.8, 41.8);
    canvas.drawPath(
      chain,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75
        ..color = const Color(0xFFD4A762),
    );
    // 5개의 작은 진주 알 + 중앙 드롭 펜던트
    for (var i = 0; i < 7; i++) {
      final t = i / 6.0;
      final x = 43.6 + t * 12.8;
      final y = 42.2 + 4 * t * (1 - t) * 3.8;
      canvas.drawCircle(Offset(x, y), 0.95, Paint()..color = const Color(0xFFFFFDF8));
      canvas.drawCircle(Offset(x, y), 0.95, fineInk);
    }
    // 중앙 하트/진주 펜던트
    final pCenter = const Offset(50.0, 48.2);
    canvas.drawCircle(pCenter, 1.7, Paint()..color = const Color(0xFFFFFCF6));
    canvas.drawCircle(
      pCenter,
      1.7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.65
        ..color = const Color(0xFFCFA056),
    );
  }

  void _paintScarf(Canvas canvas, Paint ink, Paint fineInk) {
    final base = Color.lerp(accent, const Color(0xFFD48894), 0.45)!;
    final light = Color.lerp(base, const Color(0xFFFFFAF4), 0.36)!;
    final stripe = const Color(0xFFFFF8EE).withValues(alpha: 0.72);

    // 아래로 길게 늘어진 목도리 끝자락
    final tail = Path()
      ..moveTo(51.5, 44.5)
      ..lineTo(59.8, 44.5)
      ..quadraticBezierTo(61.5, 57.0, 60.2, 68.5)
      ..lineTo(52.2, 68.5)
      ..quadraticBezierTo(52.8, 57.0, 51.5, 44.5)
      ..close();
    canvas.drawPath(
      tail,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, base],
        ).createShader(tail.getBounds()),
    );
    // 체크 무늬 + 프린지 술
    canvas.drawLine(
      const Offset(55.8, 45.0),
      const Offset(56.0, 68.0),
      Paint()
        ..strokeWidth = 1.1
        ..color = stripe,
    );
    canvas.drawLine(
      const Offset(52.2, 62.5),
      const Offset(60.2, 62.5),
      Paint()
        ..strokeWidth = 1.1
        ..color = stripe,
    );
    canvas.drawPath(tail, ink);
    for (var i = 0; i < 5; i++) {
      final fx = 52.8 + i * 1.75;
      canvas.drawLine(Offset(fx, 68.5), Offset(fx - 0.2, 72.2), fineInk);
    }

    // 목을 폭신하게 감싸는 머플러 본체
    final wrap = RRect.fromRectAndRadius(
      const Rect.fromLTRB(39.0, 38.2, 61.2, 46.8),
      const Radius.circular(4.4),
    );
    canvas.drawRRect(
      wrap,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, base, Color.lerp(base, const Color(0xFF4D2B34), 0.22)!],
        ).createShader(wrap.outerRect),
    );
    canvas.drawLine(
      const Offset(40.2, 42.5),
      const Offset(60.0, 42.5),
      Paint()
        ..strokeWidth = 1.1
        ..color = stripe,
    );
    canvas.drawRRect(wrap, ink);
  }

  void _paintGloves(Canvas canvas, Paint ink, Paint fineInk) {
    final base = Color.lerp(accent, const Color(0xFFEBDCD0), 0.58)!;
    final cuff = const Color(0xFFFFFAF4);

    // 512x1024 나노바나나 스탠딩 포즈의 양손 위치
    for (final side in const [-1.0, 1.0]) {
      final hx = 50 + side * 32.0;
      final hy = 102.5;
      canvas.save();
      canvas.translate(hx, hy);
      canvas.rotate(-side * 0.26);

      // 벙어리 장갑 손등
      final mitten = RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, 1.6), width: 6.4, height: 10.6),
        const Radius.circular(3.2),
      );
      canvas.drawRRect(mitten, Paint()..color = base);
      canvas.drawRRect(mitten, ink);
      // 엄지
      final thumb = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(-side * 3.0, 0.2), width: 2.6, height: 4.8),
        const Radius.circular(1.3),
      );
      canvas.drawRRect(thumb, Paint()..color = base);
      canvas.drawRRect(thumb, ink);
      // 폭신한 니트 손목 시보리
      final cuffRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, -4.0), width: 6.8, height: 3.0),
        const Radius.circular(1.4),
      );
      canvas.drawRRect(cuffRect, Paint()..color = cuff);
      canvas.drawRRect(cuffRect, fineInk);

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_AccessoriesPainter old) =>
      old.front != front ||
      old.accent != accent ||
      old.accessories.length != accessories.length ||
      !old.accessories.containsAll(accessories);
}
