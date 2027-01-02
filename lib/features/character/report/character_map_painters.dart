part of 'character_map.dart';

class _ChangeLine extends StatelessWidget {
  const _ChangeLine({required this.before, required this.now});

  final CharacterResult before;
  final CharacterResult now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    return Column(
      key: const Key('character_change'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            Text(
              before.character.name,
              style: theme.textTheme.labelMedium?.copyWith(
                color: palette.inkSoft,
                fontWeight: FontWeight.w700,
              ),
            ),
            Icon(Icons.arrow_forward_rounded, size: 15, color: palette.inkSoft),
            Text(
              now.character.name,
              style: theme.textTheme.labelMedium?.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        HandLines(now.changeFrom(before), size: 21, color: palette.accent),
      ],
    );
  }
}

class _AvatarPin extends StatelessWidget {
  const _AvatarPin({required this.avatar, required this.color});

  final Avatar avatar;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 42,
          height: 42,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipOval(
            child: ColoredBox(
              color: palette.paper,
              child: AvatarView(avatar: avatar, viewport: AvatarViewport.head),
            ),
          ),
        ),
        CustomPaint(size: const Size(12, 8), painter: _PinTipPainter(color)),
      ],
    );
  }
}

class _PinTipPainter extends CustomPainter {
  const _PinTipPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PinTipPainter old) => old.color != color;
}

class _MapSectorsPainter extends CustomPainter {
  const _MapSectorsPainter({
    required this.center,
    required this.r1,
    required this.r2,
    required this.picked,
    required this.dark,
    required this.ink,
    required this.border,
    required this.scale,
  });

  final Offset center;
  final double r1;
  final double r2;
  final ScentCharacter picked;
  final bool dark;
  final Color ink;
  final Color border;
  final double scale;

  Path _wedge(int q, bool inner) {
    final a0 = -q * math.pi / 2;
    final gap = inner ? 0.05 : 0.028;
    final start = a0 - gap;
    final sweep = -(math.pi / 2 - gap * 2);
    final outerR = inner ? r1 - 2 : r2;
    final innerR = inner ? 5.0 : r1 + 3;
    final path = Path();
    if (inner) {
      final mid = a0 - math.pi / 4;
      path
        ..moveTo(center.dx + innerR * math.cos(mid), center.dy + innerR * math.sin(mid))
        ..arcTo(Rect.fromCircle(center: center, radius: outerR), start, sweep, false)
        ..close();
    } else {
      path
        ..arcTo(Rect.fromCircle(center: center, radius: outerR), start, sweep, false)
        ..arcTo(Rect.fromCircle(center: center, radius: innerR), start + sweep, -sweep, false)
        ..close();
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final s = scale.clamp(0.01, 1.05);
    canvas.translate(center.dx, center.dy);
    canvas.scale(s);
    canvas.translate(-center.dx, -center.dy);

    for (final c in ScentCharacter.values) {
      final q = _CharacterMapSectionState._quadrant(c);
      final path = _wedge(q, c.forMe);
      canvas.drawPath(path, Paint()..color = _CharacterMapSectionState._sectorColor(c, dark));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = c == picked ? 2.4 : 1.5
          ..strokeJoin = StrokeJoin.round
          ..color = c == picked ? ink : border,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapSectorsPainter old) =>
      old.picked != picked || old.dark != dark || old.scale != scale;
}

class _TrailPainter extends CustomPainter {
  const _TrailPainter({
    required this.points,
    required this.labels,
    required this.color,
    required this.textColor,
    required this.style,
  });

  final List<Offset> points;
  final List<String> labels;
  final Color color;
  final Color textColor;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 + 12);
      path.quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
    }
    final paint = Paint()
      ..color = color.withValues(alpha: 0.78)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 3, metric.length)), paint);
      }
    }
    for (var i = 0; i < labels.length; i++) {
      final p = points[i];
      canvas.drawCircle(p, 14, Paint()..color = color);
      canvas.drawCircle(
        p,
        14,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = textColor,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: style.copyWith(fontSize: 9.5, fontWeight: FontWeight.w800, color: textColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(p.dx - tp.width / 2, p.dy - tp.height / 2));
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      !listEquals(old.points, points) ||
      !listEquals(old.labels, labels) ||
      old.color != color ||
      old.textColor != textColor;
}
