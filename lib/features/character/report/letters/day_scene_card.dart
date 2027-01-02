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
    if (_maxIndex <= 0 || _touched || MediaQuery.disableAnimationsOf(context)) return;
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
    if (MediaQuery.disableAnimationsOf(context)) {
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
                        child: CustomPaint(
                          size: Size(w, 118),
                          painter: _DaySkyPainter(parts: parts, t: _t),
                        ),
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

class _DaySkyPainter extends CustomPainter {
  const _DaySkyPainter({required this.parts, required this.t});

  final List<DayPart> parts;
  final double t;

  static (Color, Color) _paletteOf(DayTime time) => switch (time) {
    DayTime.morning => (const Color(0xFFF4B88E), const Color(0xFFFCE6CB)),
    DayTime.day => (const Color(0xFF8FC3E2), const Color(0xFFE3F1F4)),
    DayTime.evening => (const Color(0xFF8A78B4), const Color(0xFFF3AC90)),
    DayTime.night => (const Color(0xFF1B2149), const Color(0xFF55508C)),
  };

  /// 밤 기운(0=낮, 1=밤).
  static double _nightOf(DayTime time) => switch (time) {
    DayTime.morning => 0.0,
    DayTime.day => 0.0,
    DayTime.evening => 0.35,
    DayTime.night => 1.0,
  };

  static const _windows = [
    (24.0, 80.0),
    (60.0, 76.0),
    (69.0, 76.0),
    (106.0, 82.0),
    (152.0, 72.0),
    (158.0, 80.0),
    (186.0, 81.0),
    (228.0, 78.0),
    (238.0, 78.0),
    (262.0, 83.0),
    (306.0, 74.0),
    (314.0, 80.0),
    (344.0, 90.0),
    (12.0, 92.0),
    (130.0, 92.0),
    (214.0, 93.0),
    (284.0, 92.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final maxIdx = math.max(0, parts.length - 1);
    final i = t.floor().clamp(0, maxIdx);
    final j = t.ceil().clamp(0, maxIdx);
    final p = (t - i).clamp(0.0, 1.0);
    final a = _paletteOf(parts[i].time);
    final b = _paletteOf(parts[j].time);
    final top = Color.lerp(a.$1, b.$1, p)!;
    final bottom = Color.lerp(a.$2, b.$2, p)!;
    final night = _nightOf(parts[i].time) + (_nightOf(parts[j].time) - _nightOf(parts[i].time)) * p;

    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(rect),
    );

    final sx = size.width / 360;
    final sy = size.height / 104;

    // 별빛
    final starAlpha = ((night - 0.55) / 0.45).clamp(0.0, 1.0);
    if (starAlpha > 0.01) {
      final starPaint = Paint()..color = Colors.white.withValues(alpha: starAlpha);
      for (var k = 0; k < 22; k++) {
        final cx = ((k * 67) % 352 + 4) * sx;
        final cy = ((k * 29) % 62 + 6) * sy;
        final r = (0.7 + (k % 3) * 0.45) * sx;
        canvas.drawCircle(Offset(cx, cy), r, starPaint);
      }
    }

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
    canvas.drawPath(skyline, Paint()..color = const Color(0x574A3A5A));

    // 창문 불빛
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

    // 해 / 달
    final frac = maxIdx == 0 ? 0.5 : (t / maxIdx).clamp(0.0, 1.0);
    final sunX = 34 + (size.width - 68) * frac;
    final sunY = 88 * sy - math.sin(math.pi * (frac * 3 + 0.5) / 4) * 42 * sy;
    final sunPos = Offset(sunX, sunY);
    canvas.drawCircle(sunPos, 27, Paint()..color = const Color(0x59FFE2A6));
    canvas.drawCircle(sunPos, 16, Paint()..color = const Color(0xFFFFC659));

    final moonAlpha = ((night - 0.45) / 0.55).clamp(0.0, 1.0);
    if (moonAlpha > 0.01) {
      canvas.drawCircle(
        sunPos,
        16,
        Paint()..color = const Color(0xFFFFF3D6).withValues(alpha: moonAlpha),
      );
      final crater = Paint()..color = const Color(0xFFEBDCB8).withValues(alpha: moonAlpha);
      canvas.drawCircle(sunPos.translate(-5, -3), 4, crater);
      canvas.drawCircle(sunPos.translate(5, 5), 2.6, crater);
      canvas.drawCircle(sunPos.translate(6, -6), 2, crater);
    }
  }

  @override
  bool shouldRepaint(_DaySkyPainter old) => old.t != t || old.parts.length != parts.length;
}
