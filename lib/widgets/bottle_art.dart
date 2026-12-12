import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

/// 제품 사진 대신 쓰는 병 실루엣 일러스트(자체 그림이라 저작권 걱정이 없음).
class BottleArt extends StatelessWidget {
  const BottleArt({super.key, required this.perfume, this.size = 96});

  final Perfume perfume;

  /// 병의 높이(px). 너비는 높이의 0.72배.
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 0.72,
      height: size,
      child: CustomPaint(
        painter: _BottlePainter(
          color: perfume.color,
          shape: perfume.shape,
          monogram: _monogram(perfume.brand),
          dark: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }

  static String _monogram(String brand) {
    final words = brand.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length >= 2) {
      return (words[0].characters.first + words[1].characters.first).toUpperCase();
    }
    return brand.characters.take(2).toString().toUpperCase();
  }
}

class _BottlePainter extends CustomPainter {
  _BottlePainter({
    required this.color,
    required this.shape,
    required this.monogram,
    required this.dark,
  });

  final Color color;
  final BottleShape shape;
  final String monogram;
  final bool dark;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;

    // 뚜껑
    final capW = w * (shape == BottleShape.tall ? 0.36 : 0.44);
    final capH = h * 0.16;
    final capRect = RRect.fromRectAndRadius(
      Rect.fromLTWH((w - capW) / 2, 0, capW, capH),
      Radius.circular(capW * 0.16),
    );
    canvas.drawRRect(
      capRect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Color.lerp(color, Colors.black, 0.6)!,
            Color.lerp(color, Colors.black, 0.25)!,
            Color.lerp(color, Colors.black, 0.65)!,
          ],
          stops: const [0, 0.45, 1],
        ).createShader(capRect.outerRect),
    );

    // 목
    final neckW = capW * 0.55;
    final neckH = h * 0.05;
    canvas.drawRect(
      Rect.fromLTWH((w - neckW) / 2, capH, neckW, neckH),
      Paint()..color = Color.lerp(color, Colors.white, 0.55)!.withValues(alpha: 0.9),
    );

    // 몸통
    final top = capH + neckH;
    final bodyRect = switch (shape) {
      BottleShape.classic => Rect.fromLTWH(w * 0.06, top, w * 0.88, h - top),
      BottleShape.tall => Rect.fromLTWH(w * 0.17, top, w * 0.66, h - top),
      BottleShape.round => Rect.fromLTWH(
        w * 0.02,
        top + (h - top) * 0.05,
        w * 0.96,
        (h - top) * 0.95,
      ),
      BottleShape.square => Rect.fromLTWH(w * 0.04, top, w * 0.92, h - top),
    };
    final radius = switch (shape) {
      BottleShape.round => bodyRect.width * 0.48,
      BottleShape.square => w * 0.08,
      BottleShape.tall => w * 0.12,
      BottleShape.classic => w * 0.2,
    };
    final body = RRect.fromRectAndRadius(bodyRect, Radius.circular(radius));
    canvas.drawRRect(body, Paint()..color = Colors.white.withValues(alpha: dark ? 0.10 : 0.55));

    // 향수(액체)와 빛 반사
    canvas.save();
    canvas.clipRRect(body);
    final liquid = Rect.fromLTRB(
      bodyRect.left,
      bodyRect.top + bodyRect.height * 0.18,
      bodyRect.right,
      bodyRect.bottom,
    );
    canvas.drawRect(
      liquid,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.72),
            Color.lerp(color, Colors.black, 0.25)!.withValues(alpha: 0.95),
          ],
        ).createShader(liquid),
    );
    final glint = Rect.fromLTWH(
      bodyRect.left + bodyRect.width * 0.12,
      bodyRect.top + bodyRect.height * 0.08,
      bodyRect.width * 0.11,
      bodyRect.height * 0.78,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(glint, Radius.circular(glint.width)),
      Paint()..color = Colors.white.withValues(alpha: 0.38),
    );
    canvas.restore();

    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, w * 0.02)
        ..color = Colors.white.withValues(alpha: dark ? 0.28 : 0.75),
    );

    // 라벨 + 모노그램
    final label = Rect.fromCenter(
      center: Offset(bodyRect.center.dx, bodyRect.top + bodyRect.height * 0.58),
      width: bodyRect.width * 0.58,
      height: bodyRect.height * 0.26,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(label, Radius.circular(label.height * 0.2)),
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: monogram,
        style: TextStyle(
          color: Color.lerp(color, Colors.black, 0.62),
          fontSize: label.height * 0.48,
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    try {
      tp.paint(canvas, label.center - Offset(tp.width / 2, tp.height / 2));
    } finally {
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(_BottlePainter old) =>
      old.color != color || old.shape != shape || old.monogram != monogram || old.dark != dark;
}
