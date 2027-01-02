import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../../data/avatar.dart';
import '../../../../data/character_letters.dart';
import '../../../../data/character_letters_text.dart';
import '../reveal.dart';
import 'letter_chrome.dart';

/// 2. 하루의 하늘: 해를 가로로 끌어 아침에서 밤까지 그날의 나를 넘겨 봅니다.
class DaySceneCard extends StatefulWidget {
  const DaySceneCard({
    super.key,
    required this.scene,
    required this.fallbackAvatar,
    this.cardMonths,
    this.alignRight = false,
  });

  final DayScene scene;
  final Avatar fallbackAvatar;
  final int? cardMonths;
  final bool alignRight;

  @override
  State<DaySceneCard> createState() => _DaySceneCardState();
}

class _DaySceneCardState extends State<DaySceneCard> with TickerProviderStateMixin {
  double _t = 0;
  bool _touched = false;
  bool _revealed = false;
  bool _dragging = false;
  bool _still = false;

  late final AnimationController _snapCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  double _snapFrom = 0;
  double _snapTo = 0;

  Timer? _teaseDelay;
  AnimationController? _teaseCtrl;

  int get _maxIndex => math.max(0, widget.scene.parts.length - 1);
  int get _currentIndex => _t.round().clamp(0, _maxIndex);

  @override
  void initState() {
    super.initState();
    _snapCtrl.addListener(() {
      if (!mounted) return;
      final p = Curves.easeOutCubic.transform(_snapCtrl.value);
      setState(() => _t = _snapFrom + (_snapTo - _snapFrom) * p);
    });
  }

  @override
  void didUpdateWidget(DaySceneCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scene.parts.length != widget.scene.parts.length) {
      _t = _t.clamp(0, _maxIndex.toDouble());
    }
  }

  /// 손가락을 댄 채 화면을 닫으면 끌기 취소가 정리 도중에 불립니다. 그때는 context를 볼 수 없어 미리 읽어 둡니다.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _teaseDelay?.cancel();
    _teaseCtrl?.dispose();
    _snapCtrl.dispose();
    super.dispose();
  }

  void _onReveal() {
    if (_revealed) return;
    _revealed = true;
    if (_maxIndex <= 0 || _touched || _still) return;
    _teaseDelay = Timer(const Duration(milliseconds: 600), () {
      if (!mounted || _touched || _dragging) return;
      final ctrl = _teaseCtrl ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1450),
      );
      ctrl.addListener(() {
        if (!mounted || _touched || _dragging) {
          ctrl.stop();
          return;
        }
        setState(() => _t = math.sin(ctrl.value * math.pi) * math.min(0.42, _maxIndex.toDouble()));
      });
      ctrl.forward(from: 0);
    });
  }

  void _animateTo(double target, {Duration duration = const Duration(milliseconds: 280)}) {
    final clamped = target.clamp(0.0, _maxIndex.toDouble());
    _teaseCtrl?.stop();
    if (_still) {
      setState(() => _t = clamped);
      return;
    }
    _snapFrom = _t;
    _snapTo = clamped;
    _snapCtrl
      ..duration = duration
      ..forward(from: 0);
  }

  void _step(int delta) {
    if (_maxIndex <= 0) return;
    final next = (_currentIndex + delta).clamp(0, _maxIndex);
    if (next == _currentIndex && (_t - next).abs() < 0.01) return;
    HapticFeedback.selectionClick();
    setState(() => _touched = true);
    _animateTo(next.toDouble(), duration: const Duration(milliseconds: 400));
  }

  double _tFromDx(double dx, double width) {
    if (_maxIndex <= 0 || width <= 68) return 0;
    return ((dx - 34) / (width - 68)).clamp(0.0, 1.0) * _maxIndex;
  }

  @override
  Widget build(BuildContext context) {
    final parts = widget.scene.parts;
    if (parts.isEmpty) return const SizedBox.shrink();
    final note = LetterText.note(widget.scene);
    final current = parts[_currentIndex];
    final copy = LetterText.day(current);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final viewH = MediaQuery.sizeOf(context).height;
    final maxBodyH = (viewH * 0.56).clamp(210.0, 480.0);

    final lowIdx = _t.floor().clamp(0, _maxIndex);
    final highIdx = _t.ceil().clamp(0, _maxIndex);
    final frac = (_t - lowIdx).clamp(0.0, 1.0);

    final card = Semantics(
      key: const Key('scene_day_slider'),
      slider: true,
      label: LetterText.dayHint,
      value: LetterText.timeName(current.time),
      increasedValue: _currentIndex < _maxIndex
          ? LetterText.timeName(parts[_currentIndex + 1].time)
          : null,
      decreasedValue: _currentIndex > 0 ? LetterText.timeName(parts[_currentIndex - 1].time) : null,
      onIncrease: _currentIndex < _maxIndex ? () => _step(1) : null,
      onDecrease: _currentIndex > 0 ? () => _step(-1) : null,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: (dark ? Colors.black : const Color(0xFF4A3222)).withValues(
                alpha: dark ? 0.36 : 0.16,
              ),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 하늘 막대(해·달 끌기)
              SizedBox(
                height: 118,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    return GestureDetector(
                      key: const Key('scene_day_sky'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) {
                        HapticFeedback.selectionClick();
                        setState(() => _touched = true);
                        _animateTo(_tFromDx(d.localPosition.dx, w).roundToDouble());
                      },
                      onHorizontalDragStart: (d) {
                        _teaseCtrl?.stop();
                        _snapCtrl.stop();
                        _dragging = true;
                        setState(() {
                          _touched = true;
                          _t = _tFromDx(d.localPosition.dx, w);
                        });
                      },
                      onHorizontalDragUpdate: (d) {
                        if (!_dragging) return;
                        setState(() => _t = _tFromDx(d.localPosition.dx, w));
                      },
                      onHorizontalDragEnd: (_) {
                        _dragging = false;
                        HapticFeedback.selectionClick();
                        _animateTo(_t.roundToDouble());
                      },
                      onHorizontalDragCancel: () {
                        _dragging = false;
                        _animateTo(_t.roundToDouble());
                      },
                      child: RepaintBoundary(
                        child: _DaySky(parts: parts, t: _t, width: w),
                      ),
                    );
                  },
                ),
              ),
              // 아래 그림(옆으로 밀어도 넘어감, 한 번에 최대 2장만 올려 아바타 합성 부담을 줄임)
              LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = math.min(w * 372 / 360, maxBodyH);
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragEnd: (details) {
                      final v = details.primaryVelocity ?? 0;
                      if (v < -140) _step(1);
                      if (v > 140) _step(-1);
                    },
                    child: SizedBox(
                      width: w,
                      height: h,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          LetterStageArt(
                            key: ValueKey('day_stage_${parts[lowIdx].time.name}'),
                            stage: parts[lowIdx].stage,
                            fallbackAvatar: widget.fallbackAvatar,
                          ),
                          if (highIdx != lowIdx)
                            Opacity(
                              opacity: frac,
                              child: LetterStageArt(
                                key: ValueKey('day_stage_${parts[highIdx].time.name}'),
                                stage: parts[highIdx].stage,
                                fallbackAvatar: widget.fallbackAvatar,
                              ),
                            ),
                          LetterHintPill(text: LetterText.dayHint, visible: !_touched),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );

    return RevealOnShow(
      onReveal: _onReveal,
      child: Column(
        key: const Key('scene_day'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NoteOverPicture(
            overlap: 12,
            note: note == null
                ? null
                : LetterPastNote(
                    eyebrow: LetterText.pastMe(widget.cardMonths),
                    note: note,
                    alignRight: widget.alignRight,
                  ),
            picture: card,
          ),
          LetterCopyBlock(copy: copy, sceneKey: 'scene_day'),
        ],
      ),
    );
  }
}

/// 때마다 하늘에 거는 그림. 아침과 낮은 같은 해를 씁니다.
String daySkyArt(DayTime time) => switch (time) {
  DayTime.morning || DayTime.day => 'assets/character/sky_sun.webp',
  DayTime.evening => 'assets/character/sky_dusk.webp',
  DayTime.night => 'assets/character/sky_moon.webp',
};

/// 하늘 막대: 하늘과 별 → 구아슈로 그린 해·달 → 지붕과 창문 불빛 순서로 겹칩니다.
class _DaySky extends StatelessWidget {
  const _DaySky({required this.parts, required this.t, required this.width});

  final List<DayPart> parts;
  final double t;
  final double width;

  static const _orb = 54.0;

  /// 해·달이 걸린 자리. 아침과 밤에는 지붕 바로 위, 한낮에는 가장 높이 떠 있습니다.
  static Offset centerAt(double t, int maxIndex, double width) {
    final frac = maxIndex == 0 ? 0.5 : (t / maxIndex).clamp(0.0, 1.0);
    final lift = (math.sin(math.pi * (frac * 3 + 0.5) / 4) - 0.383) / 0.617;
    return Offset(34 + (width - 68) * frac, 56 - 14 * lift);
  }

  /// 해에서 달로 넘어갈 때 [p]만큼 지났으면 얼마나 내려가 있는지. 한가운데에서는 지붕 뒤에 다 숨습니다.
  static double sinkAt(double p) => 78 * Curves.easeInOut.transform(1 - (2 * p - 1).abs());

  @override
  Widget build(BuildContext context) {
    final maxIdx = parts.length - 1;
    final low = t.floor().clamp(0, maxIdx);
    final high = t.ceil().clamp(0, maxIdx);
    final p = (t - low).clamp(0.0, 1.0);
    final under = daySkyArt(parts[low].time);
    final over = daySkyArt(parts[high].time);
    // 해와 달은 겹쳐 바뀌지 않습니다. 해가 지붕 뒤로 지고, 같은 길로 달이 떠오릅니다.
    final sets = under != over && parts[high].time == DayTime.night;
    final center = centerAt(t, maxIdx, width) + Offset(0, sets ? sinkAt(p) : 0);
    double shown(String art) {
      if (sets) return art == (p < 0.5 ? under : over) ? 1 : 0;
      return art == under ? 1 : (art == over ? p : 0);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _DaySkyPainter(parts: parts, t: t, orb: center, orbRadius: _orb / 2),
        ),
        Positioned(
          left: center.dx - _orb / 2,
          top: center.dy - _orb / 2,
          width: _orb,
          height: _orb,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 낮 해와 저녁 해는 앞 그림을 그대로 두고 다음 그림을 위에 서서히 올립니다.
              // 둘 다 흐리게 하면 가운데에서 하늘이 비칩니다.
              // 이 달에 나올 그림은 안 보일 때도 올려 두어, 끌 때 늦게 뜨지 않습니다.
              for (final art in {for (final part in parts) daySkyArt(part.time)})
                Image.asset(
                  art,
                  key: ValueKey(art),
                  opacity: AlwaysStoppedAnimation(shown(art)),
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
            ],
          ),
        ),
        CustomPaint(
          painter: _RoofsPainter(parts: parts, t: t),
        ),
      ],
    );
  }
}

/// [t] 무렵의 하늘 빛깔(위에서 아래로).
Shader _skyAt(List<DayPart> parts, double t, Rect rect) {
  (Color, Color) of(DayTime time) => switch (time) {
    DayTime.morning => (const Color(0xFFF4B88E), const Color(0xFFFCE6CB)),
    DayTime.day => (const Color(0xFF8FC3E2), const Color(0xFFE3F1F4)),
    DayTime.evening => (const Color(0xFF8A78B4), const Color(0xFFF3AC90)),
    DayTime.night => (const Color(0xFF1B2149), const Color(0xFF55508C)),
  };
  final maxIdx = parts.length - 1;
  final low = t.floor().clamp(0, maxIdx);
  final p = (t - low).clamp(0.0, 1.0);
  final a = of(parts[low].time);
  final b = of(parts[t.ceil().clamp(0, maxIdx)].time);
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color.lerp(a.$1, b.$1, p)!, Color.lerp(a.$2, b.$2, p)!],
  ).createShader(rect);
}

/// 밤 기운(0=낮, 1=밤).
double _nightAt(List<DayPart> parts, double t) {
  double of(DayTime time) => switch (time) {
    DayTime.morning || DayTime.day => 0.0,
    DayTime.evening => 0.35,
    DayTime.night => 1.0,
  };
  final maxIdx = parts.length - 1;
  final low = t.floor().clamp(0, maxIdx);
  final a = of(parts[low].time);
  final b = of(parts[t.ceil().clamp(0, maxIdx)].time);
  return a + (b - a) * (t - low).clamp(0.0, 1.0);
}

class _DaySkyPainter extends CustomPainter {
  const _DaySkyPainter({
    required this.parts,
    required this.t,
    required this.orb,
    required this.orbRadius,
  });

  final List<DayPart> parts;
  final double t;
  final Offset orb;
  final double orbRadius;

  /// 해·달을 감싸는 빛. 밤에는 달무리처럼 옅고 푸른 기가 돕니다.
  static Color _glowOf(DayTime time) => switch (time) {
    DayTime.morning => const Color(0xFFFFEBB4),
    DayTime.day => const Color(0xFFFFF6D2),
    DayTime.evening => const Color(0xFFFFC7A0),
    DayTime.night => const Color(0xFFD9DEFF),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final maxIdx = math.max(0, parts.length - 1);
    final i = t.floor().clamp(0, maxIdx);
    final j = t.ceil().clamp(0, maxIdx);
    final p = (t - i).clamp(0.0, 1.0);
    final night = _nightAt(parts, t);

    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = _skyAt(parts, t, rect));

    final sx = size.width / 360;
    final sy = size.height / 104;

    // 별빛
    final starAlpha = ((night - 0.55) / 0.45).clamp(0.0, 1.0);
    if (starAlpha > 0.01) {
      for (var k = 0; k < 22; k++) {
        final cx = ((k * 67) % 352 + 4) * sx;
        final cy = ((k * 29) % 62 + 6) * sy;
        final r = (0.7 + (k % 3) * 0.45) * sx;
        // 달 가까이의 별은 달빛에 묻힙니다.
        final away = ((Offset(cx, cy) - orb).distance - orbRadius - 3) / 12;
        if (away <= 0) continue;
        canvas.drawCircle(
          Offset(cx, cy),
          r,
          Paint()..color = Colors.white.withValues(alpha: starAlpha * math.min(1, away)),
        );
      }
    }

    // 해·달 둘레의 빛: 가장자리가 보이지 않게 서서히 옅어집니다.
    final glow = Color.lerp(_glowOf(parts[i].time), _glowOf(parts[j].time), p)!;
    final reach = orbRadius * (2.5 - night * 0.3);
    final strength = 0.78 - night * 0.34;
    canvas.drawCircle(
      orb,
      reach,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glow.withValues(alpha: strength),
            glow.withValues(alpha: strength * 0.72),
            glow.withValues(alpha: strength * 0.24),
            glow.withValues(alpha: 0),
          ],
          stops: const [0, 0.4, 0.66, 1],
        ).createShader(Rect.fromCircle(center: orb, radius: reach)),
    );
  }

  @override
  bool shouldRepaint(_DaySkyPainter old) =>
      old.t != t || old.orb != orb || old.parts.length != parts.length;
}

/// 지붕과 창문 불빛. 해·달보다 앞에 있습니다.
class _RoofsPainter extends CustomPainter {
  const _RoofsPainter({required this.parts, required this.t});

  final List<DayPart> parts;
  final double t;

  static const _windows = [
    (24.0, 80.0),
    (60.0, 76.0),
    (69.0, 76.0),
    (106.0, 82.0),
    (152.0, 72.0),
    (158.0, 80.0),
    (198.0, 81.0),
    (240.0, 78.0),
    (249.0, 78.0),
    (268.0, 89.0),
    (290.0, 82.0),
    (316.0, 89.0),
    (344.0, 90.0),
    (12.0, 92.0),
    (130.0, 92.0),
    (214.0, 93.0),
    (284.0, 92.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 360;
    final sy = size.height / 104;

    // 도시 실루엣
    final skyline = Path()
      ..moveTo(0, 104 * sy)
      ..lineTo(0, 84 * sy)
      ..lineTo(18 * sx, 84 * sy)
      ..lineTo(18 * sx, 75 * sy)
      ..lineTo(40 * sx, 75 * sy)
      ..lineTo(40 * sx, 84 * sy)
      ..lineTo(54 * sx, 84 * sy)
      ..lineTo(54 * sx, 70 * sy)
      ..lineTo(80 * sx, 70 * sy)
      ..lineTo(80 * sx, 84 * sy)
      ..lineTo(100 * sx, 84 * sy)
      ..lineTo(100 * sx, 77 * sy)
      ..lineTo(130 * sx, 77 * sy)
      ..lineTo(130 * sx, 84 * sy)
      ..lineTo(146 * sx, 84 * sy)
      ..lineTo(146 * sx, 66 * sy)
      ..lineTo(166 * sx, 66 * sy)
      ..lineTo(166 * sx, 84 * sy)
      ..lineTo(192 * sx, 84 * sy)
      ..lineTo(192 * sx, 76 * sy)
      ..lineTo(216 * sx, 76 * sy)
      ..lineTo(216 * sx, 84 * sy)
      ..lineTo(234 * sx, 84 * sy)
      ..lineTo(234 * sx, 72 * sy)
      ..lineTo(262 * sx, 72 * sy)
      ..lineTo(262 * sx, 84 * sy)
      ..lineTo(284 * sx, 84 * sy)
      ..lineTo(284 * sx, 78 * sy)
      ..lineTo(310 * sx, 78 * sy)
      ..lineTo(310 * sx, 84 * sy)
      ..lineTo(328 * sx, 84 * sy)
      ..lineTo(328 * sx, 68 * sy)
      ..lineTo(350 * sx, 68 * sy)
      ..lineTo(350 * sx, 84 * sy)
      ..lineTo(360 * sx, 84 * sy)
      ..lineTo(360 * sx, 104 * sy)
      ..close();
    // 하늘 빛깔로 먼저 막아, 지붕에 걸린 해·달이 집 안으로 비쳐 보이지 않게 합니다.
    canvas.drawPath(skyline, Paint()..shader = _skyAt(parts, t, Offset.zero & size));
    canvas.drawPath(skyline, Paint()..color = const Color(0x574A3A5A));

    // 창문 불빛
    final night = _nightAt(parts, t);
    final winAlpha = ((night - 0.15) / 0.65).clamp(0.0, 1.0);
    if (winAlpha > 0.01) {
      final wp = Paint()..color = const Color(0xFFFFD98A).withValues(alpha: winAlpha);
      for (final (wx, wy) in _windows) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(wx * sx, wy * sy, 3.6 * sx, 4.6 * sy),
            const Radius.circular(0.8),
          ),
          wp,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RoofsPainter old) => old.t != t || old.parts.length != parts.length;
}
