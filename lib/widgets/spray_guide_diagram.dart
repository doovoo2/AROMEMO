import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../data/avatar.dart';
import '../data/models.dart';
import '../data/spray_guide.dart';
import 'app_text.dart';
import 'avatar_painter.dart';
import 'gentle_loop.dart';

/// 향수 상세의 '분사 가이드'용 신체 모형 도식.
/// 추천 부위마다 은은하게 숨 쉬는 동그라미 마커와 안내선 라벨을 표시합니다.
class SprayGuideDiagram extends StatefulWidget {
  const SprayGuideDiagram({
    super.key,
    required this.avatar,
    required this.guide,
    required this.accent,
    this.focusedSpotIndex,
    this.focusTrigger = 0,
  });

  final Avatar avatar;
  final SprayGuide guide;
  final Color accent;

  /// 특정 추천 부위 칩을 탭했을 때 강조할 인덱스(null이면 전체 균등 표시).
  final int? focusedSpotIndex;

  /// 같은 부위 태그를 다시 탭해도 2회 점멸 애니메이션을 재생하기 위한 트리거 카운터.
  final int focusTrigger;

  @override
  State<SprayGuideDiagram> createState() => _SprayGuideDiagramState();
}

class _SprayGuideDiagramState extends State<SprayGuideDiagram> with SingleTickerProviderStateMixin {
  final GentleLoop _pulse = GentleLoop(halfCycle: const Duration(milliseconds: 2200));

  /// 부위 태그 탭 시 2회 선명하게 켜졌다 꺼졌다(점멸) 하는 강조 애니메이션.
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1120),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 화면에 보일 때만, '동작 줄이기'가 꺼져 있을 때만 움직입니다.
    _pulse.setEnabled(
      TickerMode.valuesOf(context).enabled && !MediaQuery.disableAnimationsOf(context),
    );
  }

  @override
  void didUpdateWidget(SprayGuideDiagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusedSpotIndex != null &&
        (widget.focusedSpotIndex != oldWidget.focusedSpotIndex ||
            widget.focusTrigger != oldWidget.focusTrigger)) {
      _blink.forward(from: 0);
    } else if (widget.focusedSpotIndex == null) {
      _blink.stop();
      _blink.value = 1;
    }
  }

  /// 0→1 구간 동안 2번 선명하게 켜졌다(1.0) 꺼졌다(0.15) 후 마지막에 1.0으로 안착.
  double get _blinkIntensity {
    if (widget.focusedSpotIndex == null || !_blink.isAnimating) return 1.0;
    final t = _blink.value;
    if (t < 0.85) {
      // 0..0.85 구간에 2회 완전 점멸 (켜짐 → 꺼짐 → 켜짐 → 꺼짐)
      final phase = (t / 0.85) * 2.0; // 0..2
      final frac = phase - phase.floor();
      // 각 주기: 0~0.55 켜짐, 0.55~1.0 꺼짐
      if (frac < 0.52) {
        return 0.15 + 0.85 * math.sin((frac / 0.52) * math.pi);
      }
      return 0.12;
    }
    // 마지막 0.85..1.0 동안 부드럽게 켜진 상태로 안착
    final settle = ((t - 0.85) / 0.15).clamp(0.0, 1.0);
    return 0.12 + 0.88 * Curves.easeOut.transform(settle);
  }

  late final Listenable _repaint = Listenable.merge([_pulse, _blink]);

  @override
  void dispose() {
    _pulse.dispose();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final showFront = widget.guide.hasFrontParts || !widget.guide.hasBackParts;
    final showBack = widget.guide.hasBackParts;
    final dual = showFront && showBack;
    final extraSpots = [
      for (var i = 0; i < widget.guide.spots.length; i++)
        if (widget.guide.spots[i].isExtra) (index: i, spot: widget.guide.spots[i]),
    ];
    // 신체 그림은 별도 RepaintBoundary에 두어 마커 펄스 프레임마다 다시 그리지 않게 합니다.
    Widget figure(BodyView view) => RepaintBoundary(
      child: AvatarView(
        avatar: widget.avatar,
        view: view,
        viewport: AvatarViewport.upper,
        fadeBottom: true,
      ),
    );
    final frontFigure = showFront ? figure(BodyView.front) : null;
    final backFigure = showBack ? figure(BodyView.back) : null;

    return Container(
      height: 232,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: RadialGradient(
          center: const Alignment(0, -0.1),
          radius: 0.9,
          colors: [
            widget.accent.withValues(alpha: dark ? 0.14 : 0.10),
            theme.colorScheme.onSurface.withValues(alpha: dark ? 0.04 : 0.03),
          ],
        ),
        border: Border.all(
          color: theme.colorScheme.onSurface.withValues(alpha: dark ? 0.10 : 0.07),
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            // 펄스·점멸 애니메이션이 CustomPainter repaint 리스너로만 동작해 위젯 트리 재빌드가 0회입니다.
            child: dual
                ? Row(
                    children: [
                      Expanded(
                        child: _FigurePane(
                          avatar: widget.avatar,
                          figure: frontFigure!,
                          view: BodyView.front,
                          badge: tr('앞모습', 'Front'),
                          guide: widget.guide,
                          accent: widget.accent,
                          focusedSpotIndex: widget.focusedSpotIndex,
                          repaint: _repaint,
                          pulseValue: () =>
                              reduceMotion ? 0.35 : Curves.easeInOut.transform(_pulse.value),
                          blinkValue: () => reduceMotion ? 1.0 : _blinkIntensity,
                          showCallouts: false,
                        ),
                      ),
                      Container(
                        width: 1,
                        margin: const EdgeInsets.symmetric(vertical: 20),
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                      ),
                      Expanded(
                        child: _FigurePane(
                          avatar: widget.avatar,
                          figure: backFigure!,
                          view: BodyView.back,
                          badge: tr('뒷모습', 'Back'),
                          guide: widget.guide,
                          accent: widget.accent,
                          focusedSpotIndex: widget.focusedSpotIndex,
                          repaint: _repaint,
                          pulseValue: () =>
                              reduceMotion ? 0.35 : Curves.easeInOut.transform(_pulse.value),
                          blinkValue: () => reduceMotion ? 1.0 : _blinkIntensity,
                          showCallouts: false,
                        ),
                      ),
                    ],
                  )
                : _FigurePane(
                    avatar: widget.avatar,
                    figure: (showFront ? frontFigure : backFigure)!,
                    view: showFront ? BodyView.front : BodyView.back,
                    badge: showFront ? tr('앞모습 기준', 'Front view') : tr('뒷모습 기준', 'Back view'),
                    guide: widget.guide,
                    accent: widget.accent,
                    focusedSpotIndex: widget.focusedSpotIndex,
                    repaint: _repaint,
                    pulseValue: () =>
                        reduceMotion ? 0.35 : Curves.easeInOut.transform(_pulse.value),
                    blinkValue: () => reduceMotion ? 1.0 : _blinkIntensity,
                    showCallouts: true,
                  ),
          ),
          if (extraSpots.isNotEmpty)
            Positioned(
              right: 10,
              bottom: 10,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final e in extraSpots)
                    _ExtraBadge(
                      label: tr(
                        '${e.spot.label} 위 가볍게',
                        'A light mist on ${trData(e.spot.label)}',
                        '${trData(e.spot.label)}に軽く',
                      ),
                      accent: widget.accent,
                      emphasized: widget.focusedSpotIndex == e.index,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _FigurePane extends StatelessWidget {
  const _FigurePane({
    required this.avatar,
    required this.figure,
    required this.view,
    required this.badge,
    required this.guide,
    required this.accent,
    required this.focusedSpotIndex,
    required this.repaint,
    required this.pulseValue,
    required this.blinkValue,
    required this.showCallouts,
  });

  final Avatar avatar;

  /// 미리 만들어 둔 신체 그림(매 프레임 같은 위젯이라 다시 만들거나 그리지 않음).
  final Widget figure;
  final BodyView view;
  final String badge;
  final SprayGuide guide;
  final Color accent;
  final int? focusedSpotIndex;
  final Listenable repaint;
  final double Function() pulseValue;
  final double Function() blinkValue;
  final bool showCallouts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 22, 8, 6),
            child: Stack(
              fit: StackFit.expand,
              children: [
                figure,
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _GuideTargetPainter(
                      repaint: repaint,
                      avatar: avatar,
                      view: view,
                      guide: guide,
                      accent: accent,
                      focusedSpotIndex: focusedSpotIndex,
                      pulseValue: pulseValue,
                      blinkValue: blinkValue,
                      dark: dark,
                    ),
                  ),
                ),
                if (showCallouts)
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _GuideCalloutPainter(
                        avatar: avatar,
                        view: view,
                        guide: guide,
                        accent: accent,
                        focusedSpotIndex: focusedSpotIndex,
                        dark: dark,
                        textColor: theme.colorScheme.onSurface,
                        fontFamily: theme.textTheme.labelLarge?.fontFamily,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 8,
          left: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface.withValues(alpha: dark ? 0.55 : 0.78),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badge,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 동그라미 마커·펄스만 repaint 리스너로 갱신(텍스트 레이아웃·GPU 블러 0회).
class _GuideTargetPainter extends CustomPainter {
  _GuideTargetPainter({
    required Listenable repaint,
    required this.avatar,
    required this.view,
    required this.guide,
    required this.accent,
    required this.focusedSpotIndex,
    required this.pulseValue,
    required this.blinkValue,
    required this.dark,
  }) : super(repaint: repaint);

  final Avatar avatar;
  final BodyView view;
  final SprayGuide guide;
  final Color accent;
  final int? focusedSpotIndex;
  final double Function() pulseValue;
  final double Function() blinkValue;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = AvatarGeometry.of(avatar);
    final viewport = AvatarViewport.upperFor(avatar);
    final fit = fitViewport(size, viewport);
    final pulse = pulseValue();
    final blink = blinkValue();

    for (var sIdx = 0; sIdx < guide.spots.length; sIdx++) {
      final spot = guide.spots[sIdx];
      if (spot.isExtra) continue;
      final partsInView = [
        for (final p in spot.bodyParts)
          if (p.view == view) p,
      ];
      if (partsInView.isEmpty) continue;

      final dimmed = focusedSpotIndex != null && focusedSpotIndex != sIdx;
      final emphasized = focusedSpotIndex == sIdx;

      for (final part in partsInView) {
        final center = fit.origin + geometry.anchorOf(part) * fit.scale;
        _paintTargetCircle(
          canvas,
          center,
          fit.scale,
          pulse: pulse,
          blink: blink,
          dimmed: dimmed,
          emphasized: emphasized,
        );
      }
    }
  }

  void _paintTargetCircle(
    Canvas canvas,
    Offset c,
    double scale, {
    required double pulse,
    required double blink,
    required bool dimmed,
    required bool emphasized,
  }) {
    final flash = emphasized ? blink : 1.0;
    final baseR =
        math.min(7.8, math.max(5.5, 3.1 * scale)) * (emphasized ? (1.06 + 0.24 * flash) : 1.0);
    final alpha = dimmed ? 0.24 : (emphasized ? flash : 1.0);

    // 바깥 숨 쉬는 파동 링 (RadialGradient 소프트 글로우로 GPU MaskFilter.blur 패스 제거)
    if (!dimmed) {
      final waveR = baseR * (emphasized ? (1.55 + 0.55 * flash) : (1.45 + 0.35 * pulse));
      final glowAlpha = (emphasized ? 0.44 * flash : (0.28 - 0.12 * pulse)) * alpha;
      canvas.drawCircle(
        c,
        waveR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              accent.withValues(alpha: glowAlpha),
              accent.withValues(alpha: glowAlpha * 0.45),
              accent.withValues(alpha: 0),
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(Rect.fromCircle(center: c, radius: waveR)),
      );
      canvas.drawCircle(
        c,
        baseR * (emphasized ? (1.16 + 0.36 * flash) : (1.12 + 0.24 * pulse)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = emphasized ? 1.8 : 1.2
          ..color = accent.withValues(
            alpha: (emphasized ? 0.80 * flash : (0.50 - 0.26 * pulse)) * alpha,
          ),
      );
    }

    // 내부 반투명 채움
    canvas.drawCircle(
      c,
      baseR,
      Paint()..color = accent.withValues(alpha: (emphasized ? 0.42 * flash : 0.18) * alpha),
    );

    // 흰색 외곽 테두리(피부/옷 위에서도 동그라미가 또렷하게 보이도록)
    canvas.drawCircle(
      c,
      baseR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = (dark ? Colors.black : Colors.white).withValues(alpha: 0.88 * alpha),
    );

    // 핵심 동그라미 링
    canvas.drawCircle(
      c,
      baseR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = emphasized ? 2.4 : 1.8
        ..color = accent.withValues(alpha: 0.96 * alpha),
    );

    // 중앙 포인트 도트
    canvas.drawCircle(
      c,
      emphasized ? 2.3 : 1.9,
      Paint()..color = accent.withValues(alpha: 0.96 * alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _GuideTargetPainter old) =>
      old.avatar != avatar ||
      old.view != view ||
      old.guide != guide ||
      old.accent != accent ||
      old.focusedSpotIndex != focusedSpotIndex ||
      old.dark != dark;
}

/// 정적 안내선 + 부위 라벨 칩 페인터(펄스 프레임에는 재실행되지 않고, TextPainter를 즉시 해제).
class _GuideCalloutPainter extends CustomPainter {
  _GuideCalloutPainter({
    required this.avatar,
    required this.view,
    required this.guide,
    required this.accent,
    required this.focusedSpotIndex,
    required this.dark,
    required this.textColor,
    required this.fontFamily,
  });

  final Avatar avatar;
  final BodyView view;
  final SprayGuide guide;
  final Color accent;
  final int? focusedSpotIndex;
  final bool dark;
  final Color textColor;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final geometry = AvatarGeometry.of(avatar);
    final viewport = AvatarViewport.upperFor(avatar);
    final fit = fitViewport(size, viewport);

    final items = <({Offset anchor, String label, bool left, bool emphasized})>[];
    for (var sIdx = 0; sIdx < guide.spots.length; sIdx++) {
      final spot = guide.spots[sIdx];
      if (spot.isExtra) continue;
      final partsInView = [
        for (final p in spot.bodyParts)
          if (p.view == view) p,
      ];
      if (partsInView.isEmpty) continue;
      final emphasized = focusedSpotIndex == sIdx || focusedSpotIndex == null;
      final useRight = items.length.isOdd;
      final chosen = useRight ? partsInView.last : partsInView.first;
      items.add((
        anchor: fit.origin + geometry.anchorOf(chosen) * fit.scale,
        label: trData(spot.label),
        left: !useRight,
        emphasized: emphasized,
      ));
    }
    if (items.isEmpty) return;

    final leftYs = <double>[];
    final rightYs = <double>[];

    double resolveY(double desired, List<double> used) {
      if (size.height < 42.0) return size.height / 2;
      final maxY = size.height - 20.0;
      var y = desired.clamp(22.0, maxY);
      for (final prev in used) {
        if ((y - prev).abs() < 26) {
          y = (prev + 26).clamp(22.0, maxY);
        }
      }
      used.add(y);
      return y;
    }

    for (final item in items) {
      final y = resolveY(item.anchor.dy, item.left ? leftYs : rightYs);
      final tp = TextPainter(
        text: TextSpan(
          text: item.label,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 11,
            fontWeight: item.emphasized ? FontWeight.w700 : FontWeight.w500,
            color: item.emphasized ? accent : textColor.withValues(alpha: 0.55),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      try {
        const hPad = 8.0;
        const vPad = 4.0;
        final pillW = tp.width + hPad * 2;
        final pillH = tp.height + vPad * 2;
        final pillX = item.left ? 6.0 : size.width - pillW - 6.0;
        final pillRect = Rect.fromLTWH(pillX, y - pillH / 2, pillW, pillH);

        final lineStart = Offset(item.anchor.dx + (item.left ? -10 : 10), item.anchor.dy);
        final lineEnd = Offset(item.left ? pillRect.right : pillRect.left, y);
        if ((lineEnd.dx - lineStart.dx).abs() > 4) {
          final midX = (lineStart.dx + lineEnd.dx) * 0.5;
          canvas.drawPath(
            Path()
              ..moveTo(lineStart.dx, lineStart.dy)
              ..quadraticBezierTo(midX, lineEnd.dy, lineEnd.dx, lineEnd.dy),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = item.emphasized ? 1.2 : 0.85
              ..color = accent.withValues(alpha: item.emphasized ? 0.55 : 0.25),
          );
        }

        final rrect = RRect.fromRectAndRadius(pillRect, const Radius.circular(999));
        canvas.drawRRect(
          rrect,
          Paint()..color = (dark ? const Color(0xFF282234) : Colors.white).withValues(alpha: 0.92),
        );
        canvas.drawRRect(
          rrect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0
            ..color = accent.withValues(alpha: item.emphasized ? 0.45 : 0.18),
        );
        tp.paint(canvas, Offset(pillRect.left + hPad, pillRect.top + vPad));
      } finally {
        tp.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GuideCalloutPainter old) =>
      old.avatar != avatar ||
      old.view != view ||
      old.guide != guide ||
      old.accent != accent ||
      old.focusedSpotIndex != focusedSpotIndex ||
      old.dark != dark ||
      old.textColor != textColor ||
      old.fontFamily != fontFamily;
}

class _ExtraBadge extends StatelessWidget {
  const _ExtraBadge({required this.label, required this.accent, required this.emphasized});

  final String label;
  final Color accent;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: emphasized
            ? accent.withValues(alpha: 0.22)
            : (dark ? const Color(0xFF282234) : Colors.white).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: accent.withValues(alpha: emphasized ? 0.85 : 0.45),
          width: emphasized ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.checkroom_rounded, size: 13, color: accent),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(color: accent, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
