import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../../core/i18n.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../data/avatar.dart';
import '../../../../data/character_letters.dart';
import '../../../../data/character_letters_text.dart';
import '../../../../data/notes.dart';
import '../../../../widgets/app_text.dart';
import '../../../../widgets/gentle_loop.dart';
import '../reveal.dart';
import 'letter_chrome.dart';

/// 4. 두 모습: 가운데 손잡이를 밀어 사람들 곁의 나와 혼자인 날의 나를 견줘 봅니다.
class TwoSceneCard extends StatefulWidget {
  const TwoSceneCard({
    super.key,
    required this.scene,
    required this.fallbackAvatar,
    this.cardMonths,
    this.alignRight = false,
  });

  final TwoScene scene;
  final Avatar fallbackAvatar;
  final int? cardMonths;
  final bool alignRight;

  @override
  State<TwoSceneCard> createState() => _TwoSceneCardState();
}

class _TwoSceneCardState extends State<TwoSceneCard> with TickerProviderStateMixin {
  double _split = 0.50;
  bool _touched = false;
  bool _revealed = false;
  bool _dragging = false;

  late final GentleLoop _bob = GentleLoop(halfCycle: const Duration(milliseconds: 2000));
  late final AnimationController _glideCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  double _glideFrom = 0.5;
  double _glideTo = 0.5;

  Timer? _teaseDelay;
  AnimationController? _teaseCtrl;

  @override
  void initState() {
    super.initState();
    _glideCtrl.addListener(() {
      if (!mounted) return;
      final p = Curves.easeOutCubic.transform(_glideCtrl.value);
      setState(() => _split = _glideFrom + (_glideTo - _glideFrom) * p);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bob.follow(context);
  }

  @override
  void dispose() {
    _teaseDelay?.cancel();
    _teaseCtrl?.dispose();
    _glideCtrl.dispose();
    _bob.dispose();
    super.dispose();
  }

  void _onReveal() {
    if (_revealed) return;
    _revealed = true;
    if (_touched || MediaQuery.disableAnimationsOf(context)) return;
    _teaseDelay = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || _touched || _dragging) return;
      final ctrl = _teaseCtrl ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2100),
      );
      ctrl.addListener(() {
        if (!mounted || _touched || _dragging) {
          ctrl.stop();
          return;
        }
        setState(() => _split = 0.50 + math.sin(ctrl.value * math.pi * 2) * 0.24);
      });
      ctrl.forward(from: 0);
    });
  }

  void _setSplit(double v) => setState(() => _split = v.clamp(0.04, 0.96));

  void _glideToTarget(double target) {
    final clamped = target.clamp(0.04, 0.96);
    _teaseCtrl?.stop();
    if (MediaQuery.disableAnimationsOf(context)) {
      _setSplit(clamped);
      return;
    }
    _glideFrom = _split;
    _glideTo = clamped;
    _glideCtrl.forward(from: 0);
  }

  /// 화면 낭독기에서 위·아래로 쓸면 한 모습이 다 보이게 옮깁니다.
  void _step(double target) {
    HapticFeedback.selectionClick();
    setState(() => _touched = true);
    _glideToTarget(target);
  }

  @override
  Widget build(BuildContext context) {
    final note = LetterText.note(widget.scene);
    final copy = LetterText.two(widget.scene);
    final palette = AppPalette.of(context);
    final peopleTagAlpha = ((_split - 0.28) / 0.20).clamp(0.0, 1.0);
    final meTagAlpha = ((0.72 - _split) / 0.20).clamp(0.0, 1.0);

    final picture = LetterSceneFrame(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final barX = w * _split;

          return Semantics(
            key: const Key('scene_two_slider'),
            slider: true,
            label: '${LetterText.twoPeople} / ${LetterText.twoMe}',
            value: switch (_split) {
              > 0.55 => LetterText.twoPeople,
              < 0.45 => LetterText.twoMe,
              _ => '${LetterText.twoPeople}, ${LetterText.twoMe}',
            },
            increasedValue: _split < 0.94 ? LetterText.twoPeople : null,
            decreasedValue: _split > 0.06 ? LetterText.twoMe : null,
            onIncrease: _split < 0.94 ? () => _step(0.96) : null,
            onDecrease: _split > 0.06 ? () => _step(0.04) : null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                HapticFeedback.selectionClick();
                setState(() => _touched = true);
                _glideToTarget(d.localPosition.dx / w);
              },
              onHorizontalDragStart: (d) {
                _teaseCtrl?.stop();
                _glideCtrl.stop();
                _dragging = true;
                setState(() {
                  _touched = true;
                  _split = (d.localPosition.dx / w).clamp(0.04, 0.96);
                });
              },
              onHorizontalDragUpdate: (d) {
                if (!_dragging) return;
                _setSplit(d.localPosition.dx / w);
              },
              onHorizontalDragEnd: (_) => _dragging = false,
              onHorizontalDragCancel: () => _dragging = false,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 오른쪽(아래 층): 혼자인 날의 나
                  _TwoHalf(
                    stage: widget.scene.me.stage,
                    notes: widget.scene.me.notes,
                    label: LetterText.twoMe,
                    tagAlpha: meTagAlpha,
                    alignLeft: false,
                    hintVisible: !_touched,
                    fallbackAvatar: widget.fallbackAvatar,
                    bob: _bob,
                    boxSize: Size(w, h),
                  ),
                  // 왼쪽(위 층): 사람들 곁의 나 — 손잡이 자리까지만 자름
                  ClipRect(
                    clipper: _LeftClipper(_split),
                    child: _TwoHalf(
                      stage: widget.scene.people.stage,
                      notes: widget.scene.people.notes,
                      label: LetterText.twoPeople,
                      tagAlpha: peopleTagAlpha,
                      alignLeft: true,
                      hintVisible: !_touched,
                      fallbackAvatar: widget.fallbackAvatar,
                      bob: _bob,
                      boxSize: Size(w, h),
                    ),
                  ),
                  // 세로 나누기 선과 손잡이
                  Positioned(
                    left: barX - 21,
                    top: 0,
                    bottom: 0,
                    width: 42,
                    child: IgnorePointer(
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 3,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFFFBF4),
                              boxShadow: [BoxShadow(color: Color(0x594A3222), blurRadius: 10)],
                            ),
                          ),
                          // 양 끝까지 밀어도 손잡이가 그림 밖으로 반쯤 잘리지 않게 안쪽에 둡니다.
                          Positioned(
                            top: h * 0.62 - 21,
                            left: barX.clamp(26.0, w - 26.0) - barX,
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFFFBF4),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x4D4A3222),
                                    blurRadius: 12,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: CustomPaint(painter: _HandleChevronsPainter(palette.accent)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  LetterHintPill(text: LetterText.twoHint, visible: !_touched),
                ],
              ),
            ),
          );
        },
      ),
    );

    return RevealOnShow(
      onReveal: _onReveal,
      child: Column(
        key: const Key('scene_two'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NoteOverPicture(
            note: note == null
                ? null
                : LetterPastNote(
                    eyebrow: LetterText.pastMe(widget.cardMonths),
                    note: note,
                    alignRight: widget.alignRight,
                  ),
            picture: picture,
          ),
          LetterCopyBlock(copy: copy, sceneKey: 'scene_two'),
        ],
      ),
    );
  }
}

class _TwoHalf extends StatelessWidget {
  const _TwoHalf({
    required this.stage,
    required this.notes,
    required this.label,
    required this.tagAlpha,
    required this.alignLeft,
    required this.hintVisible,
    required this.fallbackAvatar,
    required this.bob,
    required this.boxSize,
  });

  final LetterStage stage;
  final List<String> notes;
  final String label;
  final double tagAlpha;
  final bool alignLeft;
  final bool hintVisible;
  final Avatar fallbackAvatar;
  final GentleLoop bob;
  final Size boxSize;

  static const _leftSlots = [(0.05, 0.17, 0.0), (0.03, 0.39, 0.35), (0.11, 0.59, 0.7)];
  static const _rightSlots = [(0.78, 0.13, 0.2), (0.80, 0.36, 0.55), (0.73, 0.58, 0.85)];

  @override
  Widget build(BuildContext context) {
    final slots = alignLeft ? _leftSlots : _rightSlots;
    final noteSize = (boxSize.width * 0.17).clamp(36.0, 72.0);
    final shownNotes = notes.take(3).toList();
    final still = MediaQuery.disableAnimationsOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        LetterStageArt(stage: stage, fallbackAvatar: fallbackAvatar),
        if (shownNotes.isNotEmpty)
          IgnorePointer(
            child: RepaintBoundary(
              child: ValueListenableBuilder<double>(
                valueListenable: bob,
                builder: (context, loop, _) => Stack(
                  children: [
                    for (final (i, key) in shownNotes.indexed) ...[
                      Builder(
                        builder: (context) {
                          final (fx, fy, phase) = slots[i];
                          final wave = still ? 0.0 : math.sin((loop + phase) * math.pi * 2);
                          return Positioned(
                            left: boxSize.width * fx,
                            top: boxSize.height * fy + wave * 5.0,
                            width: noteSize,
                            height: noteSize,
                            child: Transform.rotate(
                              angle: wave * 0.09,
                              child: Image.asset(
                                noteInfo(key).assetPath,
                                width: noteSize,
                                height: noteSize,
                                cacheWidth: 120,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                                errorBuilder: (_, _, _) => const SizedBox.shrink(),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          left: alignLeft ? boxSize.width * 0.05 : null,
          right: alignLeft ? null : boxSize.width * 0.05,
          bottom: hintVisible
              ? (58 + (MediaQuery.textScalerOf(context).scale(1) - 1) * 32).clamp(58.0, 92.0)
              : 18,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Opacity(
                opacity: tagAlpha,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: boxSize.width * 0.42),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: alignLeft ? Alignment.centerLeft : Alignment.centerRight,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: L.isJa ? null : 'NanumPen',
                        fontFamilyFallback: L.isJa ? null : const ['Pretendard', 'Roboto'],
                        fontSize: L.isJa ? 15.5 : 25,
                        fontWeight: L.isJa ? FontWeight.w800 : FontWeight.w400,
                        color: Colors.white,
                        shadows: const [
                          Shadow(color: Color(0xCC281810), blurRadius: 8, offset: Offset(0, 1)),
                          Shadow(color: Color(0x99281810), blurRadius: 2),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LeftClipper extends CustomClipper<Rect> {
  const _LeftClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(_LeftClipper old) => old.fraction != fraction;
}

class _HandleChevronsPainter extends CustomPainter {
  const _HandleChevronsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final left = Path()
      ..moveTo(size.width * 0.40, size.height * 0.33)
      ..lineTo(size.width * 0.24, size.height * 0.50)
      ..lineTo(size.width * 0.40, size.height * 0.67);
    final right = Path()
      ..moveTo(size.width * 0.60, size.height * 0.33)
      ..lineTo(size.width * 0.76, size.height * 0.50)
      ..lineTo(size.width * 0.60, size.height * 0.67);
    canvas
      ..drawPath(left, p)
      ..drawPath(right, p);
  }

  @override
  bool shouldRepaint(_HandleChevronsPainter old) => old.color != color;
}
