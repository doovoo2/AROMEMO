import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../data/avatar.dart';
import '../../data/models.dart';
import '../../widgets/avatar_painter.dart';
import 'spray_effect.dart';

/// 내 아바타 위의 분사 부위 맵. 탭하면 +1(노트 이펙트), 길게 누르면 −1.
class BodyMap extends StatefulWidget {
  const BodyMap({
    super.key,
    required this.avatar,
    required this.view,
    required this.counts,
    required this.selected,
    required this.onTapPart,
    required this.onLongPressPart,
    required this.accent,
    required this.effect,
    this.canIncrement = true,
    this.breakdown,
  });

  final Avatar avatar;
  final BodyView view;
  final Map<BodyPart, int> counts;
  final BodyPart? selected;
  final ValueChanged<BodyPart> onTapPart;
  final ValueChanged<BodyPart> onLongPressPart;
  final Color accent;
  final SprayEffect effect;
  final bool canIncrement;

  /// 레이어링 중이면 부위별로 향수마다의 (색, 횟수). 동그라미 아래에 [1][2]처럼 나눠 보여 줍니다.
  final Map<BodyPart, List<(Color, int)>>? breakdown;

  @override
  State<BodyMap> createState() => _BodyMapState();
}

class _BurstEntry {
  _BurstEntry(this.id, this.center, this.seed, this.intensity);

  final int id;
  final Offset center;
  final int seed;
  final int intensity;
}

class _BodyMapState extends State<BodyMap> with SingleTickerProviderStateMixin {
  static const _popLife = Duration(milliseconds: 420);

  late final Ticker _ticker;
  Duration _now = Duration.zero;
  final Map<BodyPart, Duration> _pops = {};
  final List<_BurstEntry> _bursts = [];
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  void _onTick(Duration elapsed) {
    setState(() {
      _now = elapsed;
      _pops.removeWhere((_, start) => elapsed - start > _popLife);
    });
    if (_pops.isEmpty) {
      _ticker.stop();
      _now = Duration.zero;
    }
  }

  void _celebrate(BodyPart part, Offset center, int intensity) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    final start = _ticker.isActive ? _now : Duration.zero;
    _pops[part] = start;
    if (!_ticker.isActive) _ticker.start();
    setState(() {
      _seq++;
      _bursts.add(_BurstEntry(_seq, center, _seq * 7919 + part.index, intensity));
      // 연달아 눌러도 화면이 가득 차지 않게 최근 6개만 남깁니다.
      if (_bursts.length > 6) _bursts.removeAt(0);
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight.isFinite ? constraints.maxHeight : w * 2;
        final front = widget.view == BodyView.front;
        final fit = fitViewport(
          Size(w, h),
          front ? AvatarViewport.upperFor(widget.avatar) : AvatarViewport.full,
        );
        final geometry = AvatarGeometry.of(widget.avatar);
        Offset toLocal(Offset p) => fit.origin + p * fit.scale;
        final parts = [
          for (final p in BodyPart.values)
            if (p.view == widget.view) p,
        ];
        final hitRadius = math.max(20.0, 9 * fit.scale);

        BodyPart? hitTest(Offset local) {
          BodyPart? best;
          var bestDistance = double.infinity;
          for (final p in parts) {
            final d = (toLocal(geometry.anchorOf(p)) - local).distance;
            if (d < bestDistance) {
              bestDistance = d;
              best = p;
            }
          }
          return bestDistance <= hitRadius ? best : null;
        }

        void addSpray(BodyPart p) {
          final canInc = widget.canIncrement;
          final nextCount = (widget.counts[p] ?? 0) + 1;
          widget.onTapPart(p);
          if (canInc) _celebrate(p, toLocal(geometry.anchorOf(p)), nextCount);
        }

        // 화면 읽기에서 부위를 하나씩 고르는 칸. 이웃 부위의 칸과 겹치지 않는 크기까지만 키웁니다.
        Rect spotRect(BodyPart p) {
          final c = toLocal(geometry.anchorOf(p));
          var width = 48.0;
          var height = 48.0;
          for (final other in parts) {
            if (other == p) continue;
            final d = toLocal(geometry.anchorOf(other)) - c;
            if (d.dx.abs() >= d.dy.abs()) {
              width = math.min(width, d.dx.abs());
            } else {
              height = math.min(height, d.dy.abs());
            }
          }
          return Rect.fromCenter(center: c, width: width, height: height);
        }

        return Semantics(
          container: true,
          explicitChildNodes: true,
          label: front
              ? tr('앞모습 아바타 분사 부위', 'Spray spots on the front of the avatar')
              : tr('뒷모습 아바타 분사 부위', 'Spray spots on the back of the avatar'),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // 그림 전체가 버튼 하나로 읽히지 않게 하고, 아래 부위별 칸이 대신 읽힙니다.
            excludeFromSemantics: true,
            onTapUp: (d) {
              final p = hitTest(d.localPosition);
              if (p != null) addSpray(p);
            },
            onLongPressStart: (d) {
              final p = hitTest(d.localPosition);
              if (p != null) widget.onLongPressPart(p);
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: AvatarView(
                      avatar: widget.avatar,
                      view: widget.view,
                      viewport: front ? AvatarViewport.upper : AvatarViewport.full,
                      fadeBottom: front,
                    ),
                  ),
                ),
                CustomPaint(
                  size: Size(w, h),
                  painter: _BodyMapPainter(
                    geometry: geometry,
                    parts: parts,
                    counts: widget.counts,
                    breakdown: widget.breakdown,
                    selected: widget.selected,
                    scale: fit.scale,
                    origin: fit.origin,
                    accent: widget.accent,
                    liquid: widget.effect.tint,
                    dark: theme.brightness == Brightness.dark,
                    fontFamily: theme.textTheme.labelLarge?.fontFamily,
                    pops: Map.of(_pops),
                    now: _now,
                    popLife: _popLife,
                  ),
                ),
                // 화면 읽기 전용: 그리는 것도, 손가락을 받는 것도 없습니다.
                for (final p in parts)
                  Positioned.fromRect(
                    rect: spotRect(p),
                    child: Semantics(
                      container: true,
                      button: true,
                      selected: p == widget.selected,
                      label: p.label,
                      value: tr(
                        '${widget.counts[p] ?? 0}회',
                        enCount(widget.counts[p] ?? 0, 'spray'),
                        '${widget.counts[p] ?? 0}回',
                      ),
                      onTapHint: tr('1회 더하기', 'add one spray', '1回追加'),
                      onLongPressHint: tr('1회 빼기', 'remove one spray', '1回減らす'),
                      onTap: () => addSpray(p),
                      onLongPress: (widget.counts[p] ?? 0) > 0
                          ? () => widget.onLongPressPart(p)
                          : null,
                    ),
                  ),
                for (final b in _bursts)
                  Positioned(
                    key: ValueKey(b.id),
                    left: b.center.dx - NoteBurst.origin.dx,
                    top: b.center.dy - NoteBurst.origin.dy,
                    width: NoteBurst.size.width,
                    height: NoteBurst.size.height,
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: NoteBurst(
                          effect: widget.effect,
                          seed: b.seed,
                          intensity: b.intensity,
                          onDone: () {
                            if (mounted) setState(() => _bursts.removeWhere((e) => e.id == b.id));
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BodyMapPainter extends CustomPainter {
  _BodyMapPainter({
    required this.geometry,
    required this.parts,
    required this.counts,
    required this.breakdown,
    required this.selected,
    required this.scale,
    required this.origin,
    required this.accent,
    required this.liquid,
    required this.dark,
    required this.fontFamily,
    required this.pops,
    required this.now,
    required this.popLife,
  });

  final AvatarGeometry geometry;
  final List<BodyPart> parts;
  final Map<BodyPart, int> counts;
  final Map<BodyPart, List<(Color, int)>>? breakdown;
  final BodyPart? selected;
  final double scale;
  final Offset origin;
  final Color accent;
  final Color liquid;
  final bool dark;

  /// 숫자 글꼴. 앱 테마 글꼴을 그대로 써서 화면의 다른 글자와 어긋나지 않게 합니다.
  final String? fontFamily;
  final Map<BodyPart, Duration> pops;
  final Duration now;
  final Duration popLife;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in parts) {
      _paintSpot(canvas, p);
    }
  }

  void _paintSpot(Canvas canvas, BodyPart p) {
    final c = origin + geometry.anchorOf(p) * scale;
    final count = counts[p] ?? 0;
    var r = math.min(14.0, math.max(9.0, 4.6 * scale));
    final popStart = pops[p];
    if (popStart != null) {
      final t = clamp01((now - popStart).inMicroseconds / popLife.inMicroseconds);
      r *= 1 + 0.38 * math.sin(t * math.pi);
    }

    if (p == selected) {
      canvas.drawCircle(
        c,
        r + 4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = accent.withValues(alpha: 0.9),
      );
    }

    if (count == 0) {
      canvas.drawCircle(
        c,
        r,
        Paint()..color = (dark ? Colors.black : Colors.white).withValues(alpha: 0.55),
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = accent.withValues(alpha: 0.7),
      );
      final plus = Paint()
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: 0.85);
      final a = r * 0.38;
      canvas.drawLine(c - Offset(a, 0), c + Offset(a, 0), plus);
      canvas.drawLine(c - Offset(0, a), c + Offset(0, a), plus);
      return;
    }

    canvas.drawCircle(
      c,
      r * 1.9,
      Paint()
        ..color = liquid.withValues(alpha: 0.26)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.7),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: [Color.lerp(accent, Colors.white, 0.25)!, accent])
            .createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: '$count',
        style: TextStyle(
          color: Colors.white,
          fontFamily: fontFamily,
          fontSize: count >= 10 ? r * 0.84 : r * 1.05,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();

    final segments = breakdown?[p];
    if (segments != null && segments.isNotEmpty) _paintBreakdown(canvas, c, r, segments);
  }

  /// 동그라미 아래 향수별 횟수 칸: 각 향수 색 바탕에 흰 숫자.
  void _paintBreakdown(Canvas canvas, Offset c, double r, List<(Color, int)> segments) {
    const gap = 2.0;
    const padX = 3.5;
    final fontSize = math.max(9.0, r * 0.78);
    final h = fontSize + 4;
    final painters = [
      for (final (_, n) in segments)
        TextPainter(
          text: TextSpan(
            text: '$n',
            style: TextStyle(
              color: Colors.white,
              fontFamily: fontFamily,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final widths = [for (final tp in painters) math.max(h, tp.width + padX * 2)];
    final total = widths.fold<double>(0, (s, w) => s + w) + gap * (widths.length - 1);
    var x = c.dx - total / 2;
    final top = c.dy + r + 3;
    // 배경과 섞이지 않게 얇은 흰 테두리를 먼저 깝니다.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - 1.5, top - 1.5, total + 3, h + 3),
        Radius.circular(h / 2 + 1.5),
      ),
      Paint()..color = (dark ? Colors.black : Colors.white).withValues(alpha: 0.85),
    );
    for (final (i, (color, _)) in segments.indexed) {
      final rect = Rect.fromLTWH(x, top, widths[i], h);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(h / 2)),
        Paint()..color = color,
      );
      final tp = painters[i];
      tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
      x += widths[i] + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _BodyMapPainter oldDelegate) =>
      oldDelegate.selected != selected ||
      oldDelegate.scale != scale ||
      oldDelegate.origin != origin ||
      oldDelegate.accent != accent ||
      oldDelegate.liquid != liquid ||
      oldDelegate.dark != dark ||
      oldDelegate.fontFamily != fontFamily ||
      oldDelegate.now != now ||
      !mapEquals(oldDelegate.counts, counts) ||
      !_sameBreakdown(oldDelegate.breakdown, breakdown) ||
      !mapEquals(oldDelegate.pops, pops);
}

bool _sameBreakdown(Map<BodyPart, List<(Color, int)>>? a, Map<BodyPart, List<(Color, int)>>? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null || a.length != b.length) return false;
  for (final e in a.entries) {
    if (!listEquals(e.value, b[e.key])) return false;
  }
  return true;
}
