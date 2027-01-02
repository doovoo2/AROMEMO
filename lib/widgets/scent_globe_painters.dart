part of 'scent_globe.dart';

class _Orb {
  _Orb({required this.day, required this.hx, required this.hy, required this.phase})
    : x = hx,
      y = hy;

  final ReportDay day;
  final double hx;
  final double hy;
  final double phase;
  double x;
  double y;
  double vx = 0;
  double vy = 0;
}

class _MistDrop {
  const _MistDrop({
    required this.dx,
    required this.dy,
    required this.radius,
    required this.color,
    required this.delay,
    this.word,
  });

  final double dx;
  final double dy;
  final double radius;
  final Color color;
  final double delay;
  final String? word;
}

class _HillLayer {
  const _HillLayer({
    required this.mood,
    required this.count,
    required this.art,
    required this.cumRatio,
    required this.index,
  });

  final String mood;
  final int count;
  final HillArt art;
  final double cumRatio;
  final int index;
}

List<_HillLayer> _buildHillLayers(CharacterReport report) {
  final moods = report.moods;
  final total = moods.fold<int>(0, (s, e) => s + e.$2.length);
  var acc = 0;
  return [
    for (final (i, (mood, logs)) in moods.indexed)
      () {
        acc += logs.length;
        return _HillLayer(
          mood: mood,
          count: logs.length,
          art: kMoodHills[mood]!,
          cumRatio: total == 0 ? 0.0 : acc / total,
          index: i,
        );
      }(),
  ];
}

List<_Orb> _buildOrbList(CharacterReport report) {
  final placed = <Offset>[];
  final orbs = <_Orb>[];
  for (final (i, day) in report.days.indexed) {
    final seed = day.date.year * 10000 + day.date.month * 100 + day.date.day + i * 97;
    final rng = math.Random(seed);
    var nx = 0.0;
    var ny = -0.4;
    for (var k = 0; k < 360; k++) {
      final a = rng.nextDouble() * math.pi * 2;
      final d = math.sqrt(rng.nextDouble()) * 0.78;
      nx = math.cos(a) * d;
      ny = math.sin(a) * d;
      final inHills = ny > 0.14;
      final onAvatar = nx.abs() < 0.25 && ny > -0.74;
      final onSun = Offset(nx - 0.50, ny + 0.52).distance < 0.20;
      final minGap = (0.20 - k * 0.0003).clamp(0.06, 0.20);
      final crowded = placed.any((o) => (Offset(nx, ny) - o).distance < minGap);
      if (!inHills && !onAvatar && !onSun && !crowded) break;
    }
    placed.add(Offset(nx, ny));
    orbs.add(_Orb(day: day, hx: nx, hy: ny, phase: rng.nextDouble() * math.pi * 2));
  }
  return orbs;
}

List<_MistDrop> _buildMistDrops(
  List<(String, List<dynamic>)> moods,
  Color accent,
  math.Random rng,
) => [
  for (var i = 0; i < 20; i++)
    () {
      final isWord = i % 5 == 0 && moods.isNotEmpty;
      final mood = moods.isEmpty ? null : moods[(isWord ? i ~/ 5 : i) % moods.length].$1;
      final color = mood != null ? kMoodHills[mood]!.fill : accent;
      return _MistDrop(
        dx: isWord ? 46 + (i ~/ 5) * 18.0 : 34 + rng.nextDouble() * 84,
        dy: isWord ? -28 + (i ~/ 5) * 18.0 : (rng.nextDouble() - 0.5) * 86,
        radius: 2.0 + rng.nextDouble() * 4.2,
        color: color,
        delay: i * 0.015,
        word: isWord ? trOf(ReportText.moodWords[mood]!) : null,
      );
    }(),
];

class _HillStrip extends StatelessWidget {
  const _HillStrip({
    required this.hill,
    required this.width,
    required this.imgH,
    required this.cacheWidth,
    required this.selected,
    required this.dimmed,
    required this.onTap,
  });

  final _HillLayer hill;
  final double width;
  final double imgH;
  final int cacheWidth;
  final bool selected;
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: dimmed ? 0.42 : 1.0,
    child: Semantics(
      button: true,
      selected: selected,
      label: ReportText.hillPicked(hill.mood, hill.count),
      child: GestureDetector(
        key: Key('globe_hill_${hill.mood}'),
        behavior: HitTestBehavior.translucent,
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: imgH - 3,
              bottom: 0,
              child: ColoredBox(color: hill.art.fill),
            ),
            Image.asset(
              hill.art.asset,
              width: width,
              height: imgH,
              fit: BoxFit.fill,
              cacheWidth: cacheWidth,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ],
        ),
      ),
    ),
  );
}

double _stepOrbsPhysics(List<_Orb> orbs, double accel, double dt) {
  var maxMove = 0.0;
  for (final (i, o) in orbs.indexed) {
    final kick = (accel * 0.018).clamp(-6.5, 6.5);
    o.vx += ((o.hx - o.x) * 5.2 - o.vx * 1.8 - kick * (0.55 + (i % 5) * 0.12)) * dt;
    o.vy += ((o.hy - o.y) * 5.2 - o.vy * 1.8 - kick.abs() * 0.25 * ((i % 4) - 1.2)) * dt;
    o.x += o.vx * dt;
    o.y += o.vy * dt;
    final dist = Offset(o.x, o.y).distance;
    const maxR = 0.84;
    if (dist > maxR) {
      final nx = o.x / dist;
      final ny = o.y / dist;
      final dot = o.vx * nx + o.vy * ny;
      o.x = nx * maxR;
      o.y = ny * maxR;
      if (dot > 0) {
        o.vx -= 1.65 * dot * nx;
        o.vy -= 1.65 * dot * ny;
      }
    }
    final err = Offset(o.x - o.hx, o.y - o.hy).distance + Offset(o.vx, o.vy).distance * 0.15;
    if (err > maxMove) maxMove = err;
  }
  return maxMove;
}

class _GlobeAvatar extends StatelessWidget {
  const _GlobeAvatar({
    required this.avatar,
    required this.clipR,
    required this.avatarW,
    required this.avatarH,
    required this.openT,
  });

  final Avatar avatar;
  final double clipR;
  final double avatarW;
  final double avatarH;
  final double openT;

  @override
  Widget build(BuildContext context) {
    final localT = ((openT - 0.28) / 0.38).clamp(0.0, 1.0);
    final ease = Curves.easeOutBack.transform(localT);
    final opacity = (localT * 1.8).clamp(0.0, 1.0);
    return Positioned(
      left: clipR - avatarW / 2,
      top: clipR * 1.84 - avatarH + 20 * (1 - ease),
      width: avatarW,
      height: avatarH,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const GroundShadow(opacity: 0.28),
              AvatarSprite(avatar: avatar, width: avatarW, height: avatarH),
            ],
          ),
        ),
      ),
    );
  }
}

class _BaseGlowPainter extends CustomPainter {
  const _BaseGlowPainter({
    required this.center,
    required this.width,
    required this.colors,
    required this.fallback,
  });

  final Offset center;
  final double width;
  final List<Color> colors;
  final Color fallback;

  @override
  void paint(Canvas canvas, Size size) {
    final palette = colors.isEmpty ? [fallback] : colors.take(5).toList();
    final step = palette.length == 1 ? 0.0 : width / (palette.length - 1);
    final startX = center.dx - (palette.length == 1 ? 0 : width / 2);
    for (final (i, color) in palette.indexed) {
      final rect = Rect.fromCenter(
        center: Offset(startX + i * step, center.dy),
        width: width * 0.42,
        height: 16,
      );
      canvas.drawOval(
        rect,
        Paint()
          ..color = color.withValues(alpha: 0.34)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
  }

  @override
  bool shouldRepaint(_BaseGlowPainter old) => old.colors.length != colors.length;
}

class _OrbsPainter extends CustomPainter {
  const _OrbsPainter({
    required this.orbs,
    required this.front,
    required this.radius,
    required this.openT,
    required this.shimmer,
    required this.selectedDay,
    required this.selectedMood,
  });

  final List<_Orb> orbs;
  final bool front;
  final double radius;
  final double openT;
  final double shimmer;
  final ReportDay? selectedDay;
  final String? selectedMood;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final total = math.max(1, orbs.length);
    for (final (i, o) in orbs.indexed) {
      final isFront = i % 3 != 0;
      if (isFront != front) continue;
      final start = 0.42 + (i / total) * 0.38;
      final pop = ((openT - start) / 0.20).clamp(0.0, 1.0);
      if (pop <= 0) continue;

      final isPicked = selectedDay == o.day;
      var alpha = 1.0;
      if (selectedDay != null) {
        alpha = isPicked ? 1.0 : 0.36;
      } else if (selectedMood != null) {
        alpha = o.day.mood == selectedMood ? 1.0 : 0.16;
      }

      final driftX = math.sin(shimmer * math.pi * 2 + o.phase) * 2.2;
      final driftY = math.cos(shimmer * math.pi * 2 + o.phase) * 2.6;
      final pos = Offset(center.dx + o.x * radius + driftX, center.dy + o.y * radius + driftY);
      final scale = (isPicked ? 1.4 : 1.0) * Curves.easeOutBack.transform(pop).clamp(0.0, 1.25);
      final glowR = (radius * 0.145) * scale;
      final color = o.day.mood != null ? kMoodHills[o.day.mood]!.fill : const Color(0xFFFFF1D6);
      final soft = Color.lerp(color, Colors.white, 0.55)!;

      canvas.drawCircle(
        pos,
        glowR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: alpha),
              soft.withValues(alpha: 0.92 * alpha),
              color.withValues(alpha: 0.85 * alpha),
              color.withValues(alpha: 0.35 * alpha),
              color.withValues(alpha: 0),
            ],
            stops: const [0.0, 0.24, 0.48, 0.65, 1.0],
          ).createShader(Rect.fromCircle(center: pos, radius: glowR)),
      );
      canvas.drawCircle(
        pos,
        (radius * 0.032) * scale,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_OrbsPainter old) => true;
}

class _GlassPainter extends CustomPainter {
  const _GlassPainter({required this.radius});

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x005B3F57), Color(0x185B3F57), Color(0x524A3222)],
          stops: [0.80, 0.94, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    final shine = Path()
      ..moveTo(center.dx - radius * 0.82, center.dy - radius * 0.34)
      ..arcToPoint(
        Offset(center.dx - radius * 0.32, center.dy - radius * 0.84),
        radius: Radius.circular(radius * 0.9),
      )
      ..quadraticBezierTo(
        center.dx - radius * 0.56,
        center.dy - radius * 0.62,
        center.dx - radius * 0.70,
        center.dy - radius * 0.29,
      )
      ..close();
    canvas.drawPath(
      shine,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x9AFFFFFF), Color(0x00FFFFFF)],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.9),
      0.36,
      0.46,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.38),
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) => old.radius != radius;
}

class _MistPainter extends CustomPainter {
  const _MistPainter({
    required this.origin,
    required this.t,
    required this.drops,
    required this.ink,
  });

  final Offset origin;
  final double t;
  final List<_MistDrop> drops;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    for (final d in drops) {
      if (t <= d.delay) continue;
      final u = ((t - d.delay) / (1 - d.delay)).clamp(0.0, 1.0);
      final s = Curves.easeOutCubic.transform(u);
      final fade = (u < 0.14 ? u / 0.14 : 1 - math.pow((u - 0.14) / 0.86, 2).toDouble()).clamp(
        0.0,
        1.0,
      );
      final pos = Offset(origin.dx - d.dx * s, origin.dy + d.dy * s + 16 * u * u);
      if (d.word case final word?) {
        final tp = TextPainter(
          text: TextSpan(
            text: word,
            style: TextStyle(
              fontFamily: 'NanumPen',
              fontSize: 18,
              color: ink.withValues(alpha: fade),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
        tp.dispose();
      } else {
        canvas.drawCircle(pos, d.radius, Paint()..color = d.color.withValues(alpha: 0.82 * fade));
      }
    }
  }

  @override
  bool shouldRepaint(_MistPainter old) => old.t != t;
}
