import 'package:material_ui/material_ui.dart';

/// 샘플로 담은 향수의 공통 그림: 뚜껑 달린 작은 유리 샘플병.
/// 특정 제품을 본뜨지 않은 자체 그림이고, 속의 빛깔만 향수마다 다릅니다.
class SampleVial extends StatelessWidget {
  const SampleVial({super.key, required this.color, this.size = 96, this.semanticLabel});

  /// 향수의 대표색(속에 든 향수의 빛깔).
  final Color color;

  /// 그림의 높이(px). 너비는 높이의 0.72배로 병 그림과 같습니다.
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: semanticLabel,
    child: SizedBox(
      width: size * 0.72,
      height: size,
      child: CustomPaint(
        painter: _VialPainter(color: color, dark: Theme.of(context).brightness == Brightness.dark),
      ),
    ),
  );
}

class _VialPainter extends CustomPainter {
  const _VialPainter({required this.color, required this.dark});

  final Color color;
  final bool dark;

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  @override
  void paint(Canvas canvas, Size s) {
    final h = s.height;
    final cx = s.width / 2;
    final outline = dark ? const Color(0xFFD9CDD3) : const Color(0xFF9C8B93);
    // 너무 옅은 색은 유리와 구별되게, 너무 짙은 색은 빛이 비치게 맞춥니다.
    final hsl = HSLColor.fromColor(color);
    final juice = hsl
        .withLightness(hsl.lightness.clamp(0.52, 0.74))
        .withSaturation(hsl.saturation.clamp(0.0, 0.72))
        .toColor();

    Rect box(double top, double bottom, double width) =>
        Rect.fromLTRB(cx - h * width / 2, h * top, cx + h * width / 2, h * bottom);
    RRect round(Rect r, double radius) => RRect.fromRectAndRadius(r, Radius.circular(h * radius));

    // 바닥 그림자
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, h * 0.955), width: h * 0.30, height: h * 0.05),
      Paint()
        ..color = juice.withValues(alpha: 0.34)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 0.022),
    );

    // 유리병
    final glass = box(0.37, 0.95, 0.245);
    final body = RRect.fromRectAndCorners(
      glass,
      topLeft: Radius.circular(h * 0.035),
      topRight: Radius.circular(h * 0.035),
      bottomLeft: Radius.circular(h * 0.065),
      bottomRight: Radius.circular(h * 0.065),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: dark ? 0.30 : 0.92),
            Colors.white.withValues(alpha: dark ? 0.14 : 0.55),
            Colors.white.withValues(alpha: dark ? 0.26 : 0.86),
          ],
        ).createShader(glass),
    );

    // 향수: 유리 두께만큼 안쪽에, 위는 살짝 둥근 수면
    final inner = glass.deflate(h * 0.018);
    canvas.save();
    canvas.clipRRect(round(inner, 0.05));
    final top = h * 0.47;
    final liquid = Rect.fromLTRB(inner.left, top, inner.right, inner.bottom);
    canvas.drawRect(
      liquid,
      Paint()
        ..shader = LinearGradient(
          colors: [
            _mix(juice, Colors.black, 0.12),
            _mix(juice, Colors.white, 0.28),
            _mix(juice, Colors.black, 0.16),
          ],
          stops: const [0, 0.42, 1],
        ).createShader(liquid),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, top), width: inner.width, height: h * 0.028),
      Paint()..color = _mix(juice, Colors.white, 0.52),
    );
    // 분사 대롱
    canvas.drawLine(
      Offset(cx, glass.top),
      Offset(cx + h * 0.012, h * 0.89),
      Paint()
        ..strokeWidth = h * 0.012
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.62),
    );
    canvas.restore();

    // 종이 라벨: 글자 대신 물방울 하나
    final label = Rect.fromLTRB(glass.left, h * 0.60, glass.right, h * 0.80);
    canvas.drawRect(
      label,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFEFE6DE), Color(0xFFFFFCF8), Color(0xFFEDE2DA)],
          stops: [0, 0.4, 1],
        ).createShader(label),
    );
    final drop = Path()
      ..moveTo(cx, h * 0.642)
      ..cubicTo(cx + h * 0.010, h * 0.672, cx + h * 0.036, h * 0.690, cx + h * 0.036, h * 0.718)
      ..arcToPoint(Offset(cx - h * 0.036, h * 0.718), radius: Radius.circular(h * 0.036))
      ..cubicTo(cx - h * 0.036, h * 0.690, cx - h * 0.010, h * 0.672, cx, h * 0.642)
      ..close();
    canvas.drawPath(drop, Paint()..color = _mix(juice, Colors.black, 0.10));

    // 유리 윤곽과 세로 빛
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (h * 0.011).clamp(0.7, 2.2)
        ..color = outline.withValues(alpha: 0.72),
    );
    canvas.drawRRect(
      round(Rect.fromLTWH(glass.left + h * 0.028, h * 0.41, h * 0.018, h * 0.49), 0.012),
      Paint()..color = Colors.white.withValues(alpha: 0.66),
    );

    // 금속 목과 뚜껑
    final neck = box(0.335, 0.375, 0.16);
    canvas.drawRRect(
      round(neck, 0.010),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFB9A9A0), Color(0xFFF6EEE8), Color(0xFFAE9D95)],
          stops: [0, 0.4, 1],
        ).createShader(neck),
    );
    final cap = box(0.10, 0.345, 0.18);
    canvas.drawRRect(
      round(cap, 0.030),
      Paint()
        ..shader = LinearGradient(
          colors: dark
              ? const [Color(0xFFB8A7AF), Color(0xFFF3E9ED), Color(0xFFA7969E)]
              : const [Color(0xFFE3D6DB), Color(0xFFFFFFFF), Color(0xFFD9CAD1)],
          stops: const [0, 0.38, 1],
        ).createShader(cap),
    );
    canvas.drawRRect(
      round(cap, 0.030),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (h * 0.010).clamp(0.7, 2.0)
        ..color = outline.withValues(alpha: 0.66),
    );
  }

  @override
  bool shouldRepaint(_VialPainter old) => old.color != color || old.dark != dark;
}
