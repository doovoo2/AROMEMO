import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 손으로 뜯어 붙인 마스킹 테이프 한 조각.
///
/// 양 끝은 뜯긴 자리처럼 들쭉날쭉하고 종이 심이 하얗게 드러나며, 붙일 때 생긴 잔주름과 옅은 그림자가 있습니다.
/// 모양은 [seed]로만 정해져, 같은 기록에는 늘 같은 조각이 붙습니다.
class MaskingTape extends StatelessWidget {
  const MaskingTape({
    super.key,
    required this.color,
    required this.seed,
    this.width = 92,
    this.height = 24,
  });

  final Color color;
  final int seed;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(width, height),
    painter: _TapePainter(
      color: color,
      seed: seed,
      dark: Theme.of(context).brightness == Brightness.dark,
    ),
  );
}

class _TapePainter extends CustomPainter {
  _TapePainter({required this.color, required this.seed, required this.dark});

  final Color color;
  final int seed;
  final bool dark;

  /// 뜯긴 끝 하나. 위에서 아래로 내려가며 안쪽으로 들어간 길이를 정합니다.
  /// 비스듬히 뜯긴 큰 결, 한 번 크게 파인 자리, 그 위의 잔 톱니를 겹쳐 가위로 자른 끝과 다르게 만듭니다.
  static List<Offset> _tear(math.Random r, double height) {
    final slant = (r.nextDouble() - 0.5) * 11;
    final bite = 1.5 + r.nextDouble() * 4;
    final biteAt = 0.15 + r.nextDouble() * 0.7;
    final points = <Offset>[];
    var y = 0.0;
    while (y < height) {
      final t = y / height;
      final hollow = bite * math.exp(-math.pow((t - biteAt) * 4.5, 2));
      final n = r.nextDouble();
      points.add(Offset(6 + slant * (t - 0.5) + hollow + n * n * 2.6, y));
      y += 0.5 + r.nextDouble() * 1.7;
    }
    points.add(Offset(6 + slant * 0.5 + r.nextDouble(), height));
    return points;
  }

  /// 색이 있는 겉면이 먼저 뜯겨 하얀 종이 심이 드러난 띠. 너비가 자리마다 다릅니다.
  static Path _core(math.Random r, List<Offset> edge, double dir) {
    final phase = r.nextDouble() * 6;
    final path = Path()..addPolygon(edge, false);
    for (final p in edge.reversed) {
      final wide = 1.5 + math.sin(phase + p.dy * 0.42) * 1.0 + r.nextDouble() * 0.9;
      path.lineTo(p.dx + dir * math.max(0.4, wide), p.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    final w = size.width;
    final h = size.height;
    final left = _tear(r, h);
    final right = [for (final p in _tear(r, h)) Offset(w - p.dx, p.dy)];

    // 긴 쪽은 거의 곧지만, 손으로 붙여 가운데가 아주 살짝 휩니다.
    final sag = (r.nextDouble() - 0.5) * 1.8;
    final body = Path()
      ..moveTo(left.first.dx, 0)
      ..quadraticBezierTo(w / 2, sag, right.first.dx, 0);
    for (final p in right.skip(1)) {
      body.lineTo(p.dx, p.dy);
    }
    body.quadraticBezierTo(w / 2, h + sag, left.last.dx, h);
    for (final p in left.reversed.skip(1)) {
      body.lineTo(p.dx, p.dy);
    }
    body.close();

    canvas.drawPath(
      body.shift(const Offset(0.5, 1.2)),
      Paint()
        ..color = Colors.black.withValues(alpha: dark ? 0.34 : 0.15)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
    );

    canvas
      ..save()
      ..clipPath(body);
    final area = Offset.zero & size;
    // 얇은 종이라 뒤의 종이가 조금 비칩니다.
    canvas.drawRect(area.inflate(3), Paint()..color = color.withValues(alpha: 0.88));

    // 붙이며 생긴 주름: 넓고 흐린 명암 서너 줄이 비스듬히 지나갑니다.
    for (var i = 0; i < 4; i++) {
      final x = w * (0.12 + i * 0.22 + r.nextDouble() * 0.12);
      final lean = (r.nextDouble() - 0.5) * 12;
      final half = 2 + r.nextDouble() * 3.5;
      final band = Path()
        ..moveTo(x - half, -1)
        ..lineTo(x + half, -1)
        ..lineTo(x + lean + half, h + 1)
        ..lineTo(x + lean - half, h + 1)
        ..close();
      canvas.drawPath(
        band,
        Paint()
          ..color = (i.isEven ? Colors.white : Colors.black).withValues(
            alpha: i.isEven ? (dark ? 0.10 : 0.26) : 0.045,
          )
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.2 + r.nextDouble()),
      );
    }

    // 크레이프 종이의 가는 세로 결.
    final grain = Paint()..strokeWidth = 0.5;
    for (var x = 1.5; x < w; x += 1.1 + r.nextDouble() * 1.8) {
      final light = r.nextDouble() < 0.65;
      grain.color = (light ? Colors.white : Colors.black).withValues(
        alpha: light ? 0.08 + r.nextDouble() * 0.12 : 0.015 + r.nextDouble() * 0.025,
      );
      final top = r.nextDouble() * h * 0.6 - 2;
      canvas.drawLine(
        Offset(x, top),
        Offset(x + (r.nextDouble() - 0.5) * 1.6, top + h * (0.25 + r.nextDouble() * 0.7)),
        grain,
      );
    }

    // 뜯긴 자리에 드러난 하얀 종이 심.
    final core = Paint()..color = Colors.white.withValues(alpha: dark ? 0.36 : 0.72);
    canvas
      ..drawPath(_core(r, left, 1), core)
      ..drawPath(_core(r, right, -1), core)
      ..restore();
  }

  @override
  bool shouldRepaint(_TapePainter old) =>
      old.color != color || old.seed != seed || old.dark != dark;
}
