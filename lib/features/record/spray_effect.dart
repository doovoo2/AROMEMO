import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/notes.dart';

/// 분사할 때 보여 줄 이펙트: 대표 노트 그림(최대 3장) + 노트 계열별 화려한 입자.
/// 예) 어벤투스 = 파인애플·자작나무·블랙커런트 → 과즙 진주 방울(프루티) + 실크 연기(스모키) + 미스트 분출.
class SprayEffect {
  const SprayEffect({required this.sprites, required this.kinds, required this.tint});

  final List<String> sprites;
  final List<NoteKind> kinds;
  final Color tint;

  factory SprayEffect.forPerfume(Perfume? perfume, Color fallbackTint) {
    if (perfume == null) {
      return SprayEffect(
        sprites: const ['assets/notes/droplet.png'],
        kinds: const [NoteKind.aquatic],
        tint: fallbackTint,
      );
    }
    final infos = [for (final n in perfume.signatureNotes) noteInfo(n)];
    final sprites = <String>[];
    final kinds = <NoteKind>[];
    for (final i in infos) {
      if (!sprites.contains(i.assetPath)) sprites.add(i.assetPath);
      if (!kinds.contains(i.kind)) kinds.add(i.kind);
    }
    return SprayEffect(
      sprites: sprites.take(3).toList(),
      kinds: kinds.take(3).toList(),
      tint: perfume.color,
    );
  }
}

/// 분사 한 번의 화려한 애니메이션(약 1.85초). 끝나면 [onDone]을 부릅니다.
class NoteBurst extends StatefulWidget {
  const NoteBurst({
    super.key,
    required this.effect,
    required this.seed,
    required this.onDone,
    this.intensity = 1,
  });

  final SprayEffect effect;
  final int seed;
  final VoidCallback onDone;

  /// 같은 부위에 여러 번 뿌릴수록(1~4) 더 화려해지는 강도.
  final int intensity;

  static const Size size = Size(280, 280);

  /// 상자 안에서 분사 지점이 놓이는 위치(위로 화려하게 피어오를 공간 확보).
  static const Offset origin = Offset(140, 175);

  @override
  State<NoteBurst> createState() => _NoteBurstState();
}

class _NoteBurstState extends State<NoteBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1850),
  );

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone();
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sprites = widget.effect.sprites;
    final intensity = widget.intensity.clamp(1, 4);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _EffectPainter(
                  t: t,
                  kinds: widget.effect.kinds,
                  seed: widget.seed,
                  tint: widget.effect.tint,
                  intensity: intensity,
                ),
              ),
            ),
            for (var i = 0; i < sprites.length; i++) _sprite(sprites[i], i, sprites.length, t),
          ],
        );
      },
    );
  }

  Widget _sprite(String asset, int i, int n, double t) {
    final delay = i * 0.055;
    final lt = clamp01((t - delay) / (1 - delay));
    if (lt <= 0) return const SizedBox.shrink();

    final rnd = math.Random(widget.seed * 13 + i);
    final jitter = rnd.nextDouble() - 0.5;
    final reach = rnd.nextDouble();
    final swayDir = i.isEven ? 1.0 : -1.0;

    // 우아한 부채꼴 + S자 부유 궤적
    final spread = n == 1 ? 0.0 : i / (n - 1) - 0.5;
    final angle = -math.pi / 2 + spread * 1.75 + jitter * 0.28;
    final travel = Curves.easeOutCubic.transform(clamp01(lt / 0.72));
    final distance = 22 + (62 + reach * 20) * travel;
    final sway = math.sin(lt * math.pi * 2.4 + i) * 7.5 * swayDir * travel;
    final pos =
        NoteBurst.origin +
        Offset(
          math.cos(angle) * distance + sway,
          math.sin(angle) * distance - 32 * Curves.easeOut.transform(lt),
        );

    final pop = lt < 0.2
        ? Curves.easeOutBack.transform(lt / 0.2)
        : 1.0 + 0.06 * math.sin((lt - 0.2) * math.pi * 3) - 0.14 * ((lt - 0.2) / 0.8);
    final opacity = lt < 0.58 ? clamp01(lt * 7) : clamp01(1 - (lt - 0.58) / 0.42);
    final haloColor = i < widget.effect.kinds.length
        ? widget.effect.kinds[i].color
        : widget.effect.tint;
    const s = 44.0;
    const box = 60.0;
    return Positioned(
      left: pos.dx - box / 2,
      top: pos.dy - box / 2,
      width: box,
      height: box,
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: math.sin(lt * math.pi * 2.2 + i) * 0.22 + spread * 0.25,
          child: Transform.scale(
            scale: 0.3 + 0.7 * pop,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 노트 뒤 은은한 진주빛 후광 오브
                Container(
                  width: box,
                  height: box,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.52),
                        haloColor.withValues(alpha: 0.34),
                        haloColor.withValues(alpha: 0),
                      ],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
                Image.asset(
                  asset,
                  width: s,
                  height: s,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 분사 미스트 + 향기 실크 리본 + 노트 계열별 화려한 시그니처 파티클.
class _EffectPainter extends CustomPainter {
  _EffectPainter({
    required this.t,
    required this.kinds,
    required this.seed,
    required this.tint,
    required this.intensity,
  });

  final double t;
  final List<NoteKind> kinds;
  final int seed;
  final Color tint;
  final int intensity;

  @override
  void paint(Canvas canvas, Size size) {
    const o = NoteBurst.origin;
    final baseRnd = math.Random(seed * 17 + 3);

    // 1) 공통: 아토마이저 미스트 분출 + 프리즘 후광 + 실크 향기 리본
    _atomizerMistCone(canvas, o, baseRnd);
    _prismaticShockwave(canvas, o);
    _silkyScentRibbons(canvas, o, baseRnd);

    // 2) 향수 노트 계열별 시그니처 파티클
    for (var k = 0; k < kinds.length; k++) {
      final rnd = math.Random(seed * 31 + k * 11);
      final c = kinds[k].color;
      switch (kinds[k]) {
        case NoteKind.citrus:
          _diamondSparkles(canvas, o, rnd, c, count: 12);
          _champagneBubbles(canvas, o, rnd, Color.lerp(c, Colors.white, 0.35)!);
        case NoteKind.fruity:
          _dewdropPearls(canvas, o, rnd, c);
          _diamondSparkles(canvas, o, rnd, Color.lerp(c, const Color(0xFFFFF2C2), 0.45)!, count: 7);
        case NoteKind.floral:
          _blossomPetals(canvas, o, rnd, c);
          _diamondSparkles(canvas, o, rnd, const Color(0xFFFFDCEB), count: 8);
        case NoteKind.green:
          _botanicalLeaves(canvas, o, rnd, c);
          _dewdropPearls(canvas, o, rnd, Color.lerp(c, const Color(0xFFCCF5D8), 0.45)!, count: 8);
        case NoteKind.herbal:
          _botanicalLeaves(canvas, o, rnd, c);
          _champagneBubbles(canvas, o, rnd, Color.lerp(c, Colors.white, 0.5)!);
        case NoteKind.spicy:
          _crimsonSparks(canvas, o, rnd, c);
          _sunburstRays(canvas, o, c, alphaScale: 0.55);
        case NoteKind.woody:
          _sunburstRays(canvas, o, c, alphaScale: 0.75);
          _goldenFireflies(canvas, o, rnd, c, rising: false);
        case NoteKind.smoky:
          _velvetSmoke(canvas, o, rnd, c);
        case NoteKind.amber:
          _sunburstRays(canvas, o, c, alphaScale: 0.85);
          _goldenFireflies(canvas, o, rnd, c, rising: true);
        case NoteKind.sweet:
          _pastelCloudGlow(canvas, o, rnd, c);
          _floatingHeartsAndStars(canvas, o, rnd, c);
        case NoteKind.musk:
          _opalPowder(canvas, o, rnd, c);
          _diamondSparkles(canvas, o, rnd, const Color(0xFFF6ECFF), count: 9);
        case NoteKind.aquatic:
          _crystalRipples(canvas, o, c);
          _dewdropPearls(canvas, o, rnd, c);
          _champagneBubbles(canvas, o, rnd, Color.lerp(c, Colors.white, 0.55)!);
        case NoteKind.leather:
          _velvetSmoke(canvas, o, rnd, Color.lerp(c, const Color(0xFF9A9CA3), 0.45)!);
          _goldenFireflies(canvas, o, rnd, c, rising: false);
        case NoteKind.other:
          _diamondSparkles(canvas, o, rnd, c, count: 14);
          _opalPowder(canvas, o, rnd, c);
      }
    }

    // 3) 연타 콤보 시 추가 별빛 링 반짝임
    if (intensity >= 2) {
      _comboGlints(canvas, o, math.Random(seed * 97), intensity);
    }
  }

  /// 아토마이저에서 미세 안개가 부채꼴로 촤악 분사되는 효과(초반 0.0~0.55).
  void _atomizerMistCone(Canvas canvas, Offset o, math.Random rnd) {
    final mt = clamp01(t / 0.58);
    if (mt >= 1) return;
    final ease = Curves.easeOutQuart.transform(mt);
    final fade = (1 - mt) * clamp01(mt * 8);

    // 부드러운 부채꼴 안개 베일
    final coneAngle = -math.pi * 0.5 + (seed.isEven ? 0.16 : -0.16);
    final coneLen = 22 + 78 * ease;
    final spread = 0.56;
    final conePath = Path()
      ..moveTo(o.dx, o.dy)
      ..lineTo(
        o.dx + math.cos(coneAngle - spread) * coneLen,
        o.dy + math.sin(coneAngle - spread) * coneLen,
      )
      ..quadraticBezierTo(
        o.dx + math.cos(coneAngle) * (coneLen * 1.18),
        o.dy + math.sin(coneAngle) * (coneLen * 1.18),
        o.dx + math.cos(coneAngle + spread) * coneLen,
        o.dy + math.sin(coneAngle + spread) * coneLen,
      )
      ..close();
    canvas.drawPath(
      conePath,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.42 * fade),
            Color.lerp(tint, Colors.white, 0.5)!.withValues(alpha: 0.24 * fade),
            tint.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(Rect.fromCircle(center: o, radius: coneLen))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    // 미세 분사 물방울 입자 34개
    final count = 28 + intensity * 6;
    for (var i = 0; i < count; i++) {
      final a = coneAngle + (rnd.nextDouble() - 0.5) * spread * 2.4;
      final dist = (10 + rnd.nextDouble() * 88) * ease;
      final r = (0.9 + rnd.nextDouble() * 2.2) * (1 - 0.45 * mt);
      final p = o + Offset(math.cos(a) * dist, math.sin(a) * dist - 8 * mt);
      final col = i % 3 == 0 ? Colors.white : Color.lerp(tint, Colors.white, 0.55)!;
      canvas.drawCircle(p, r, Paint()..color = col.withValues(alpha: 0.82 * fade));
    }
  }

  /// 분사 지점에서 퍼져 나가는 이중 프리즘 후광 링.
  void _prismaticShockwave(Canvas canvas, Offset o) {
    final e1 = Curves.easeOutCubic.transform(clamp01(t / 0.65));
    final fade1 = 1 - clamp01(t / 0.65);
    if (fade1 > 0) {
      // 메인 오라 블룸
      final bloomR = 14 + (38 + intensity * 6) * e1;
      canvas.drawCircle(
        o,
        bloomR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.52 * fade1),
              tint.withValues(alpha: 0.34 * fade1),
              tint.withValues(alpha: 0),
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(Rect.fromCircle(center: o, radius: bloomR)),
      );
      // 외곽 파동 링
      canvas.drawCircle(
        o,
        10 + (54 + intensity * 7) * e1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * fade1
          ..color = Color.lerp(tint, Colors.white, 0.25)!.withValues(alpha: 0.62 * fade1),
      );
    }

    // 두 번째 진주빛 시머 링(약간 지연)
    final t2 = clamp01((t - 0.08) / 0.62);
    if (t2 > 0 && t2 < 1) {
      final e2 = Curves.easeOutCubic.transform(t2);
      canvas.drawCircle(
        o,
        8 + 42 * e2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * (1 - t2)
          ..color = Colors.white.withValues(alpha: 0.72 * (1 - t2)),
      );
    }
  }

  /// 실크처럼 우아하게 피어오르는 향기 리본과 반짝이 궤적.
  void _silkyScentRibbons(Canvas canvas, Offset o, math.Random rnd) {
    final ribbonColors = [
      Color.lerp(tint, Colors.white, 0.35)!,
      kinds.isNotEmpty ? Color.lerp(kinds.first.color, Colors.white, 0.25)! : tint,
      const Color(0xFFFFF3E6),
    ];
    for (var i = 0; i < 3; i++) {
      final delay = i * 0.07;
      final lt = clamp01((t - delay) / 0.85);
      if (lt <= 0 || lt >= 1) continue;
      final alpha = math.sin(math.pi * lt);
      final dir = (i - 1).toDouble();
      final rise = 14 + 86 * Curves.easeOutCubic.transform(lt);
      final baseX = o.dx + dir * (14 + 16 * lt);

      final path = Path()..moveTo(baseX, o.dy - rise + 34);
      for (var seg = 0; seg < 4; seg++) {
        final wave = ((seg + i).isEven ? 1 : -1) * (8.5 + seg * 1.4);
        path.relativeQuadraticBezierTo(wave, -6, 0, -12);
      }

      // 부드러운 글로우 외곽선
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.0 * (1 - lt * 0.45)
          ..strokeCap = StrokeCap.round
          ..color = ribbonColors[i].withValues(alpha: 0.26 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
      );
      // 선명한 실크 코어 라인
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * (1 - lt * 0.35)
          ..strokeCap = StrokeCap.round
          ..color = ribbonColors[i].withValues(alpha: 0.72 * alpha),
      );
    }
  }

  /// 4각 다이아몬드 별빛 반짝임(시트러스·플로럴·머스크·기타).
  void _diamondSparkles(Canvas canvas, Offset o, math.Random rnd, Color c, {int count = 10}) {
    final e = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < count; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final reach = rnd.nextDouble();
      final grow = rnd.nextDouble();
      final phase = rnd.nextDouble();
      final d = 14 + (38 + reach * 48) * e;
      final p = o + Offset(math.cos(a) * d, math.sin(a) * d - 24 * t);
      final twinkle = 0.55 + 0.45 * math.sin(t * 16 + phase * 10);
      final s = (3.8 + grow * 4.8) * math.sin(math.pi * clamp01(t * 1.08)) * twinkle;
      if (s <= 0.3) continue;

      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(t * 2.4 + i);
      final star = Path()
        ..moveTo(0, -s * 1.25)
        ..quadraticBezierTo(0, 0, s, 0)
        ..quadraticBezierTo(0, 0, 0, s * 1.25)
        ..quadraticBezierTo(0, 0, -s, 0)
        ..quadraticBezierTo(0, 0, 0, -s * 1.25)
        ..close();
      // 별빛 글로우
      canvas.drawCircle(
        Offset.zero,
        s * 0.9,
        Paint()
          ..color = c.withValues(alpha: 0.3 * (1 - t))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawPath(
        star,
        Paint()
          ..color = Color.lerp(c, Colors.white, 0.45)!.withValues(alpha: 0.96 * (1 - t * 0.85)),
      );
      canvas.restore();
    }
  }

  /// 샴페인 기포(시트러스·허브·아쿠아).
  void _champagneBubbles(Canvas canvas, Offset o, math.Random rnd, Color c) {
    for (var i = 0; i < 11; i++) {
      final x = (rnd.nextDouble() - 0.5) * 72;
      final rise = (28 + rnd.nextDouble() * 76) * Curves.easeOut.transform(t);
      final r = 2.4 + rnd.nextDouble() * 4.5 + 1.8 * t;
      final p = o + Offset(x + math.sin(t * 9 + i * 1.3) * 6, -rise - 8);
      final fade = 1 - t;
      canvas.drawCircle(p, r, Paint()..color = c.withValues(alpha: 0.14 * fade));
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25
          ..color = Color.lerp(c, Colors.white, 0.35)!.withValues(alpha: 0.85 * fade),
      );
      canvas.drawCircle(
        p + Offset(-r * 0.34, -r * 0.34),
        r * 0.28,
        Paint()..color = Colors.white.withValues(alpha: 0.85 * fade),
      );
    }
  }

  /// 과즙·물방울 진주 펄(프루티·아쿠아·그린).
  void _dewdropPearls(Canvas canvas, Offset o, math.Random rnd, Color c, {int count = 16}) {
    for (var i = 0; i < count; i++) {
      final a = -math.pi * (0.12 + 0.76 * rnd.nextDouble());
      final speed = 64 + rnd.nextDouble() * 62;
      final r = (2.8 + rnd.nextDouble() * 3.8) * (1 - 0.38 * t);
      final light = rnd.nextDouble();
      final p = o + Offset(math.cos(a), math.sin(a)) * speed * t + Offset(0, 76 * t * t);
      final fade = 1 - t * 0.92;
      final col = Color.lerp(c, Colors.white, light * 0.42)!;
      canvas.drawCircle(p, r, Paint()..color = col.withValues(alpha: 0.9 * fade));
      canvas.drawCircle(
        p + Offset(-r * 0.3, -r * 0.32),
        r * 0.34,
        Paint()..color = Colors.white.withValues(alpha: 0.8 * fade),
      );
    }
  }

  /// 플로럴: 3D처럼 빙글빙글 흩날리는 벚꽃·장미 꽃잎.
  void _blossomPetals(Canvas canvas, Offset o, math.Random rnd, Color c) {
    final e = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 14; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final reach = rnd.nextDouble();
      final baseRot = rnd.nextDouble() * math.pi * 2;
      final light = rnd.nextDouble();
      final flipSpeed = 4.5 + rnd.nextDouble() * 4.0;
      final d = 16 + (42 + reach * 44) * e;
      final flutter = math.sin(t * 7 + i * 1.5) * 9;
      final p = o + Offset(math.cos(a) * d + flutter, math.sin(a) * d * 0.75 - 24 * t + 34 * t * t);
      final alpha = 0.94 * (1 - t * 0.85);
      final scaleX = 0.32 + 0.68 * math.cos(t * flipSpeed + i).abs();

      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(baseRot + t * 3.2 * (i.isEven ? 1 : -1));
      canvas.scale(scaleX, 1.0);
      // 벚꽃잎 모양(끝에 귀여운 V자 컷)
      final petal = Path()
        ..moveTo(0, 5.5)
        ..cubicTo(-5.5, 2.5, -5.8, -3.5, -1.8, -5.6)
        ..lineTo(0, -3.4)
        ..lineTo(1.8, -5.6)
        ..cubicTo(5.8, -3.5, 5.5, 2.5, 0, 5.5)
        ..close();
      final petalColor = Color.lerp(c, Colors.white, 0.16 + light * 0.42)!;
      canvas.drawPath(
        petal,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(petalColor, Colors.white, 0.35)!, petalColor],
          ).createShader(const Rect.fromLTWH(-6, -6, 12, 12))
          ..colorFilter = ColorFilter.mode(
            Colors.white.withValues(alpha: alpha),
            BlendMode.modulate,
          ),
      );
      canvas.restore();
    }
  }

  /// 그린·허브: 바람에 살랑이는 보태니컬 나뭇잎.
  void _botanicalLeaves(Canvas canvas, Offset o, math.Random rnd, Color c) {
    final e = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 10; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final reach = rnd.nextDouble();
      final base = rnd.nextDouble();
      final tone = rnd.nextDouble();
      final d = 14 + (36 + reach * 40) * e;
      final p =
          o +
          Offset(
            math.cos(a) * d + math.sin(t * 7 + i) * 8,
            math.sin(a) * d * 0.72 - 16 * t + 26 * t * t,
          );
      final fade = 0.92 * (1 - t * 0.85);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(base * math.pi * 2 + t * 2.8 * (i.isEven ? 1 : -1));
      const s = 7.2;
      final leaf = Path()
        ..moveTo(-s, 0)
        ..quadraticBezierTo(-s * 0.1, -s * 0.85, s, 0)
        ..quadraticBezierTo(-s * 0.1, s * 0.85, -s, 0)
        ..close();
      canvas.drawPath(
        leaf,
        Paint()..color = Color.lerp(c, Colors.white, tone * 0.25)!.withValues(alpha: fade),
      );
      canvas.drawLine(
        const Offset(-s, 0),
        const Offset(s * 0.85, 0),
        Paint()
          ..strokeWidth = 0.75
          ..color = Colors.white.withValues(alpha: 0.65 * fade),
      );
      canvas.restore();
    }
  }

  /// 스파이시: 화려하게 흩어지는 루비·골드 불꽃 스파크.
  void _crimsonSparks(Canvas canvas, Offset o, math.Random rnd, Color c) {
    for (var i = 0; i < 18; i++) {
      final a = -math.pi * (0.08 + 0.84 * rnd.nextDouble());
      final speed = 55 + rnd.nextDouble() * 75;
      final hue = rnd.nextDouble();
      final e = Curves.easeOutQuad.transform(t);
      final vx = math.cos(a) * speed;
      final vy = math.sin(a) * speed;
      final p = o + Offset(vx * e, vy * e - 12 * t);
      final flicker = 0.55 + 0.45 * math.sin(t * 42 + i * 1.9);
      final alpha = clamp01((1 - t) * flicker);
      final col = Color.lerp(c, const Color(0xFFFFDE8A), hue)!;
      canvas.drawLine(
        p - Offset(vx, vy) * 0.08 * (1 - t),
        p,
        Paint()
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round
          ..color = col.withValues(alpha: alpha * 0.72),
      );
      canvas.drawCircle(p, 2.0, Paint()..color = Colors.white.withValues(alpha: alpha * 0.9));
    }
  }

  /// 스모키·레더: 실크 베일처럼 겹겹이 피어오르는 몽환적인 연기.
  void _velvetSmoke(Canvas canvas, Offset o, math.Random rnd, Color c) {
    final smoke = Color.lerp(const Color(0xFF9390A2), c, 0.32)!;
    for (var i = 0; i < 10; i++) {
      final phase = rnd.nextDouble();
      final drift = rnd.nextDouble() - 0.5;
      final height = rnd.nextDouble();
      final delay = i * 0.055;
      final lt = clamp01((t - delay) / (1 - delay));
      if (lt <= 0) continue;
      final sway = math.sin(lt * 3.6 + i * 1.4 + phase * 2) * (10 + 8 * lt);
      final p = o + Offset(drift * 22 + sway, -(10 + (78 + height * 28) * lt));
      final r = 7 + 26 * lt;
      final alpha = 0.44 * (1 - lt) * clamp01(lt * 5);
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..color = smoke.withValues(alpha: alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.58),
      );
      // 은은한 연기 링
      canvas.drawOval(
        Rect.fromCenter(center: p, width: r * 1.25, height: r * 0.65),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: alpha * 0.42),
      );
    }
  }

  /// 우디·앰버·스파이시: 부채꼴로 퍼지는 따뜻한 황금빛 햇살 줄기.
  void _sunburstRays(Canvas canvas, Offset o, Color c, {double alphaScale = 0.8}) {
    final e = Curves.easeOutCubic.transform(t);
    final fade = math.sin(math.pi * clamp01(t * 1.05)) * alphaScale;
    if (fade <= 0) return;

    // 중심 따뜻한 빛 번짐
    final glowR = 24 + 54 * e;
    canvas.drawCircle(
      o,
      glowR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(c, Colors.white, 0.3)!.withValues(alpha: 0.46 * fade),
            c.withValues(alpha: 0.16 * fade),
            c.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: o, radius: glowR)),
    );

    // 8줄기 부드러운 빛의 광선
    for (var i = 0; i < 8; i++) {
      final a = -math.pi * 0.92 + math.pi * 0.84 * i / 7 + (seed % 5) * 0.03;
      final len = (36 + (i.isEven ? 34 : 18)) * e;
      final tip = o + Offset(math.cos(a) * len, math.sin(a) * len);
      canvas.drawLine(
        o + Offset(math.cos(a) * 10, math.sin(a) * 10),
        tip,
        Paint()
          ..strokeWidth = 2.6 * (1 - t * 0.6)
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            colors: [
              Color.lerp(c, const Color(0xFFFFF5D6), 0.5)!.withValues(alpha: 0.58 * fade),
              c.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromPoints(o, tip)),
      );
    }
  }

  /// 우디·앰버·레더: 반딧불이처럼 은은히 떠오르는 황금빛 입자.
  void _goldenFireflies(Canvas canvas, Offset o, math.Random rnd, Color c, {required bool rising}) {
    final e = Curves.easeOut.transform(t);
    for (var i = 0; i < 14; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final reach = rnd.nextDouble();
      final size = rnd.nextDouble();
      final d = 12 + (28 + reach * 34) * e;
      final drift = math.sin(t * 6 + i * 1.7) * 6;
      final p =
          o + Offset(math.cos(a) * d + drift, math.sin(a) * d * 0.65 - (rising ? 46 : 16) * t);
      final r = 2.0 + size * 2.6;
      final alpha = (0.75 + 0.25 * math.sin(t * 14 + i)) * (1 - t);
      canvas.drawCircle(
        p,
        r * 2.1,
        Paint()
          ..color = c.withValues(alpha: 0.32 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(
        p,
        r * 0.75,
        Paint()..color = Color.lerp(c, Colors.white, 0.55)!.withValues(alpha: 0.92 * alpha),
      );
    }
  }

  /// 스위트: 솜사탕 파스텔 구름 + 둥실둥실 하트·별빛.
  void _pastelCloudGlow(Canvas canvas, Offset o, math.Random rnd, Color c) {
    final e = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 6; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = 10 + (18 + rnd.nextDouble() * 24) * e;
      final p = o + Offset(math.cos(a) * d, math.sin(a) * d * 0.65 - 16 * t);
      final r = 14 + 22 * e;
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..color = Color.lerp(c, const Color(0xFFFFD6E8), 0.4)!.withValues(alpha: 0.28 * (1 - t))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.55),
      );
    }
  }

  void _floatingHeartsAndStars(Canvas canvas, Offset o, math.Random rnd, Color c) {
    final e = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 9; i++) {
      final a = -math.pi * (0.12 + 0.76 * rnd.nextDouble());
      final reach = rnd.nextDouble();
      final d = 18 + (38 + reach * 38) * e;
      final p = o + Offset(math.cos(a) * d + math.sin(t * 6 + i) * 6, math.sin(a) * d - 28 * t);
      final s = (4.2 + (i % 3) * 1.4) * math.sin(math.pi * clamp01(t * 1.06));
      if (s <= 0.3) continue;
      final alpha = 0.92 * (1 - t * 0.85);
      final col = i.isEven
          ? Color.lerp(c, const Color(0xFFFF96B8), 0.5)!
          : Color.lerp(c, const Color(0xFFFFF3C6), 0.55)!;

      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(math.sin(t * 4 + i) * 0.3);
      if (i.isEven) {
        // 작은 하트
        final heart = Path()
          ..moveTo(0, s * 0.8)
          ..cubicTo(-s * 1.2, 0, -s * 1.0, -s * 1.0, 0, -s * 0.35)
          ..cubicTo(s * 1.0, -s * 1.0, s * 1.2, 0, 0, s * 0.8)
          ..close();
        canvas.drawPath(heart, Paint()..color = col.withValues(alpha: alpha));
      } else {
        // 4각 별빛
        final star = Path()
          ..moveTo(0, -s)
          ..quadraticBezierTo(0, 0, s * 0.85, 0)
          ..quadraticBezierTo(0, 0, 0, s)
          ..quadraticBezierTo(0, 0, -s * 0.85, 0)
          ..quadraticBezierTo(0, 0, 0, -s)
          ..close();
        canvas.drawPath(star, Paint()..color = col.withValues(alpha: alpha));
      }
      canvas.restore();
    }
  }

  /// 머스크·파우더리: 진주빛 오팔 분첩 구름 + 보케 오브.
  void _opalPowder(Canvas canvas, Offset o, math.Random rnd, Color c) {
    final e = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 8; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final reach = rnd.nextDouble();
      final p = o + Offset(math.cos(a), math.sin(a) * 0.72) * (10 + 38 * e * (0.55 + reach * 0.65));
      final r = 12 + 22 * e;
      final col = i.isEven
          ? Color.lerp(c, Colors.white, 0.45)!
          : Color.lerp(c, const Color(0xFFFFDFEC), 0.4)!;
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..color = col.withValues(alpha: 0.28 * (1 - t))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.58),
      );
    }
    // 둥실 뜨는 진주 보케 원들
    for (var i = 0; i < 9; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = 14 + (32 + rnd.nextDouble() * 34) * e;
      final p = o + Offset(math.cos(a) * d, math.sin(a) * d - 20 * t);
      final r = 2.6 + rnd.nextDouble() * 4.0;
      canvas.drawCircle(p, r, Paint()..color = Colors.white.withValues(alpha: 0.42 * (1 - t)));
    }
  }

  /// 아쿠아: 투명하게 겹쳐 퍼지는 크리스탈 물결 링.
  void _crystalRipples(Canvas canvas, Offset o, Color c) {
    for (var i = 0; i < 4; i++) {
      final lt = clamp01((t - i * 0.1) / 0.68);
      if (lt <= 0 || lt >= 1) continue;
      final e = Curves.easeOutCubic.transform(lt);
      canvas.drawOval(
        Rect.fromCenter(center: o, width: 12 + 92 * e, height: 8 + 46 * e),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9 * (1 - lt * 0.6)
          ..color = Color.lerp(c, Colors.white, 0.25)!.withValues(alpha: 0.7 * (1 - lt)),
      );
    }
  }

  /// 연타(2회 이상) 시 추가되는 우아한 글리터 링.
  void _comboGlints(Canvas canvas, Offset o, math.Random rnd, int level) {
    final e = Curves.easeOutCubic.transform(t);
    final radius = 34 + (26 + level * 8) * e;
    final count = 6 + level * 2;
    for (var i = 0; i < count; i++) {
      final a = math.pi * 2 * i / count + t * 1.4;
      final p = o + Offset(math.cos(a) * radius, math.sin(a) * radius * 0.72 - 14 * t);
      final s = (2.6 + (i.isEven ? 1.8 : 0.8)) * math.sin(math.pi * t);
      if (s <= 0.2) continue;
      canvas.drawCircle(
        p,
        s,
        Paint()..color = Colors.white.withValues(alpha: 0.88 * (1 - t * 0.7)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EffectPainter oldDelegate) => oldDelegate.t != t;
}
