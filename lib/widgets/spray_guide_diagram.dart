import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../data/avatar.dart';
import '../data/models.dart';
import '../data/spray_guide.dart';
import 'avatar_painter.dart';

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

class _SprayGuideDiagramState extends State<SprayGuideDiagram> with TickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

  /// 부위 태그 탭 시 2회 선명하게 켜졌다 꺼졌다(점멸) 하는 강조 애니메이션.
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1120),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // '동작 줄이기'가 켜져 있으면 펄스 값을 쓰지 않으므로 틱도 멈춰 배터리를 아낍니다.
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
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
    // 신체 그림은 펄스 애니메이션 밖에서 한 번만 만들어 둡니다. 그래야 매 프레임에는
    // 동그라미 표시만 다시 그리고, 아바타(이미지 겹·페이드 마스크)는 다시 만들거나 그리지 않습니다.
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
            // 펄스가 도는 동안 상세 화면 전체가 아니라 이 도식만 다시 그리도록 경계를 둡니다.
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: Listenable.merge([_pulse, _blink]),
                builder: (context, _) {
                  final pulse = reduceMotion ? 0.35 : Curves.easeInOut.transform(_pulse.value);
                  final blink = reduceMotion ? 1.0 : _blinkIntensity;
                  if (dual) {
                    return Row(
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
                            pulse: pulse,
                            blink: blink,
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
                            pulse: pulse,
                            blink: blink,
                            showCallouts: false,
                          ),
                        ),
                      ],
                    );
                  }
                  return _FigurePane(
                    avatar: widget.avatar,
                    figure: (showFront ? frontFigure : backFigure)!,
                    view: showFront ? BodyView.front : BodyView.back,
                    badge: showFront ? tr('앞모습 기준', 'Front view') : tr('뒷모습 기준', 'Back view'),
                    guide: widget.guide,
                    accent: widget.accent,
                    focusedSpotIndex: widget.focusedSpotIndex,
                    pulse: pulse,
                    blink: blink,
                    showCallouts: true,
                  );
                },
              ),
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
    required this.pulse,
    required this.blink,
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
  final double pulse;
  final double blink;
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
                CustomPaint(
                  painter: _GuideFigurePainter(
                    avatar: avatar,
                    view: view,
                    guide: guide,
                    accent: accent,
                    focusedSpotIndex: focusedSpotIndex,
                    pulse: pulse,
                    blink: blink,
                    dark: dark,
                    showCallouts: showCallouts,
                    textColor: theme.colorScheme.onSurface,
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

class _GuideFigurePainter extends CustomPainter {
  _GuideFigurePainter({
    required this.avatar,
    required this.view,
    required this.guide,
    required this.accent,
    required this.focusedSpotIndex,
    required this.pulse,
    required this.blink,
    required this.dark,
    required this.showCallouts,
    required this.textColor,
  });

  final Avatar avatar;
  final BodyView view;
  final SprayGuide guide;
  final Color accent;
  final int? focusedSpotIndex;
  final double pulse;
  final double blink;
  final bool dark;
  final bool showCallouts;
  final Color textColor;

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = AvatarGeometry.of(avatar);
    final viewport = AvatarViewport.upperFor(avatar);
    final fit = fitViewport(size, viewport);

    // 1) 추천 부위 동그라미 마커 그리기 (신체 모형은 아래 AvatarView 레이어가 담당)
    final callouts = <({Offset anchor, String label, bool left, bool emphasized})>[];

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
        _paintTargetCircle(canvas, center, fit.scale, dimmed: dimmed, emphasized: emphasized);
      }

      if (showCallouts) {
        // 좌우 대칭 부위면 번갈아 왼쪽/오른쪽 대표점을 골라 라벨이 겹치지 않게 배치합니다.
        final useRight = callouts.length.isOdd;
        final chosen = useRight ? partsInView.last : partsInView.first;
        callouts.add((
          anchor: fit.origin + geometry.anchorOf(chosen) * fit.scale,
          label: trData(spot.label),
          left: !useRight,
          emphasized: emphasized || focusedSpotIndex == null,
        ));
      }
    }

    // 3) 넓은 단일 뷰에서는 안내선 + 부위 라벨 칩까지 깔끔하게 표시
    if (showCallouts && callouts.isNotEmpty) {
      _paintCallouts(canvas, size, callouts);
    }
  }

  void _paintTargetCircle(
    Canvas canvas,
    Offset c,
    double scale, {
    required bool dimmed,
    required bool emphasized,
  }) {
    final flash = emphasized ? blink : 1.0;
    final baseR =
        math.min(7.8, math.max(5.5, 3.1 * scale)) * (emphasized ? (1.06 + 0.24 * flash) : 1.0);
    final alpha = dimmed ? 0.24 : (emphasized ? flash : 1.0);

    // 바깥 숨 쉬는 파동 링 (+ 선택 시 2회 선명한 점멸 후광!)
    if (!dimmed) {
      final waveR = baseR * (emphasized ? (1.28 + 0.52 * flash) : (1.22 + 0.30 * pulse));
      canvas.drawCircle(
        c,
        waveR,
        Paint()
          ..color = accent.withValues(
            alpha: (emphasized ? 0.44 * flash : (0.26 - 0.12 * pulse)) * alpha,
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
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

  void _paintCallouts(
    Canvas canvas,
    Size size,
    List<({Offset anchor, String label, bool left, bool emphasized})> items,
  ) {
    final leftYs = <double>[];
    final rightYs = <double>[];

    double resolveY(double desired, List<double> used) {
      var y = desired.clamp(22.0, size.height - 20.0);
      for (final prev in used) {
        if ((y - prev).abs() < 26) {
          y = (prev + 26).clamp(22.0, size.height - 20.0);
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
            fontSize: 11,
            fontWeight: item.emphasized ? FontWeight.w700 : FontWeight.w500,
            color: item.emphasized ? accent : textColor.withValues(alpha: 0.55),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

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
    }
  }

  @override
  bool shouldRepaint(covariant _GuideFigurePainter old) =>
      old.avatar != avatar ||
      old.view != view ||
      old.guide != guide ||
      old.accent != accent ||
      old.focusedSpotIndex != focusedSpotIndex ||
      old.pulse != pulse ||
      old.blink != blink ||
      old.dark != dark ||
      old.showCallouts != showCallouts;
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
