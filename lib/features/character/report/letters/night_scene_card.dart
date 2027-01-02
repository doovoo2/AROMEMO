import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../../core/i18n.dart';
import '../../../../data/avatar.dart';
import '../../../../data/character_letters.dart';
import '../../../../data/character_letters_text.dart';
import '../../../../data/weather_recommender.dart';
import '../../../../widgets/app_text.dart';
import '../../../../widgets/gentle_loop.dart';
import '../../../../widgets/perfume_image.dart';
import '../reveal.dart';
import 'letter_chrome.dart';

/// 5. 스탠드: 눌러서 불을 켜면 벽에 그날의 한 줄과 향수병이 비칩니다.
class NightSceneCard extends StatefulWidget {
  const NightSceneCard({
    super.key,
    required this.scene,
    required this.fallbackAvatar,
    this.cardMonths,
    this.alignRight = false,
  });

  final NightScene scene;
  final Avatar fallbackAvatar;
  final int? cardMonths;
  final bool alignRight;

  @override
  State<NightSceneCard> createState() => _NightSceneCardState();
}

class _NightSceneCardState extends State<NightSceneCard> with SingleTickerProviderStateMixin {
  bool _on = false;
  bool _done = false;
  late final AnimationController _lampCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );
  late final GentleLoop _pulse = GentleLoop(halfCycle: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pulse.follow(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      _on = true;
      _done = true;
      _lampCtrl.value = 1;
    }
  }

  @override
  void dispose() {
    _lampCtrl.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.lightImpact();
    final still = MediaQuery.disableAnimationsOf(context);
    setState(() {
      _on = !_on;
      if (_on) _done = true;
    });
    if (still) {
      _lampCtrl.value = _on ? 1 : 0;
    } else {
      _on ? _lampCtrl.forward() : _lampCtrl.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = LetterText.night(widget.scene);
    final note = LetterText.note(widget.scene);
    final wall = LetterText.wall(widget.scene);
    // 이 장면은 늘 침실 그림이라(계산에서 정함) 스탠드 자리가 정해져 있습니다.
    const lampAnchor = Alignment(0.42, -0.20);
    const lampCenterFrac = Offset(0.71, 0.40);
    final still = MediaQuery.disableAnimationsOf(context);
    // 벽에 비치는 그날 정말 눈이 왔을 때만 창밖에 눈을 내립니다.
    final shownLog = widget.scene.line ?? widget.scene.logs.firstOrNull;
    final snowing = shownLog != null && WeatherKind.ofLog(shownLog) == WeatherKind.snow;

    final picture = LetterSceneFrame(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final boxSize = constraints.biggest;
          final w = boxSize.width;
          final h = boxSize.height;

          return Semantics(
            key: const Key('scene_night_lamp'),
            button: true,
            toggled: _on,
            label: LetterText.lampHint,
            onTap: _toggle,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggle,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  LetterStageArt(stage: widget.scene.stage, fallbackAvatar: widget.fallbackAvatar),
                  // 어두운 방 베일 + 따뜻한 호박빛 불빛(색을 허옇게 씻지 않게 은은한 앰버 톤)
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _lampCtrl,
                      builder: (context, _) {
                        final lit = still
                            ? (_on ? 1.0 : 0.0)
                            : Curves.easeOutCubic.transform(_lampCtrl.value);
                        final darkAlpha = 0.72 * (1 - lit);
                        final vignetteOuter = 0.52 * (1 - lit * 0.62);
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            if (darkAlpha > 0.01)
                              ColoredBox(
                                color: const Color(0xFF171B38).withValues(alpha: darkAlpha),
                              ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: lampAnchor,
                                  radius: 0.92,
                                  stops: const [0.0, 0.24, 0.88],
                                  colors: [
                                    const Color(0x00171B38),
                                    const Color(0x00171B38),
                                    const Color(0xFF171B38).withValues(alpha: vignetteOuter),
                                  ],
                                ),
                              ),
                            ),
                            if (lit > 0.01)
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    center: lampAnchor,
                                    radius: 0.35 + 0.58 * lit,
                                    stops: const [0.0, 0.38, 0.78],
                                    colors: [
                                      const Color(0xFFFFD892).withValues(alpha: 0.26 * lit),
                                      const Color(0xFFFFB860).withValues(alpha: 0.12 * lit),
                                      const Color(0x00FFB45A),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  // 침실 창문 밖 잔잔한 눈송이(GentleLoop으로 20초 안에 멈춤)
                  if (snowing)
                    Positioned(
                      left: w * 0.125,
                      top: 0,
                      width: w * 0.26,
                      height: h * 0.37,
                      child: IgnorePointer(
                        child: ClipRect(
                          child: RepaintBoundary(
                            child: ValueListenableBuilder<double>(
                              valueListenable: _pulse,
                              builder: (context, loop, _) => CustomPaint(
                                painter: _WindowSnowPainter(progress: still ? 0.35 : loop),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  // 불을 켜기 전 스탠드 자리의 맥박 고리
                  if (!_on && !still)
                    Positioned(
                      left: w * lampCenterFrac.dx - 33,
                      top: h * lampCenterFrac.dy - 33,
                      width: 66,
                      height: 66,
                      child: IgnorePointer(
                        child: RepaintBoundary(
                          child: ValueListenableBuilder<double>(
                            valueListenable: _pulse,
                            builder: (context, loop, _) {
                              final scale = 0.45 + loop * 0.70;
                              final alpha = (1 - loop).clamp(0.0, 1.0);
                              return Transform.scale(
                                scale: scale,
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFFFFECC4)
                                          .withValues(alpha: 0.85 * alpha),
                                      width: 2,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  // 불을 켜면 벽에 비치는 그날의 한 줄
                  if (wall != null)
                    Positioned(
                      right: w * 0.03,
                      top: h * 0.13,
                      width: (w * 0.36).clamp(96.0, 150.0),
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          opacity: _on ? 1 : 0,
                          duration: still ? Duration.zero : const Duration(milliseconds: 900),
                          curve: Curves.easeOut,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                wall.$1,
                                textAlign: TextAlign.center,
                                maxLines: 6,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: L.isJa ? null : 'NanumPen',
                                  fontFamilyFallback: L.isJa
                                      ? null
                                      : const ['Pretendard', 'Roboto'],
                                  // 한 줄은 40자까지라, 긴 글은 조금 작게 적어 끝까지 보여 줍니다.
                                  fontSize: L.isJa
                                      ? 13
                                      : (wall.$1.characters.length > 20 ? 20 : 24),
                                  fontWeight: L.isJa ? FontWeight.w700 : FontWeight.w400,
                                  height: 1.15,
                                  color: const Color(0xFFFFF1D2),
                                  shadows: const [
                                    Shadow(
                                      color: Color(0xCC3C1E0A),
                                      blurRadius: 8,
                                      offset: Offset(0, 1),
                                    ),
                                    Shadow(color: Color(0x802A1406), blurRadius: 3),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                wall.$2,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xF5FFF1D2),
                                  shadows: [
                                    Shadow(
                                      color: Color(0xCC3C1E0A),
                                      blurRadius: 7,
                                      offset: Offset(0, 1),
                                    ),
                                    Shadow(color: Color(0x802A1406), blurRadius: 2),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  // 불빛 아래 놓인 그 향수병
                  Positioned(
                    right: w * 0.06,
                    bottom: h * 0.09,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _on ? 1 : 0,
                        duration: still ? Duration.zero : const Duration(milliseconds: 850),
                        curve: Curves.easeOut,
                        child: Container(
                          width: 58,
                          height: 66,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                const Color(0xFFFFE6B8).withValues(alpha: 0.45),
                                const Color(0x00FFE6B8),
                              ],
                            ),
                          ),
                          child: Center(
                            child: PerfumeImage(perfume: widget.scene.perfume, size: 48),
                          ),
                        ),
                      ),
                    ),
                  ),
                  LetterHintPill(text: LetterText.lampHint, visible: !_done),
                ],
              ),
            ),
          );
        },
      ),
    );

    return RevealOnShow(
      child: Column(
        key: const Key('scene_night'),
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
          LetterCopyBlock(
            copy: copy,
            sceneKey: 'scene_night',
            revealed: _done,
            waitText: LetterText.lampWait,
          ),
        ],
      ),
    );
  }
}

class _WindowSnowPainter extends CustomPainter {
  const _WindowSnowPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    var s = 5;
    double r() {
      s = (s * 16807) % 2147483647;
      return s / 2147483647;
    }

    final paint = Paint()..color = Colors.white.withValues(alpha: 0.85);
    for (var i = 0; i < 14; i++) {
      final baseX = r() * size.width;
      final baseY = r();
      final sz = (1.4 + r() * 1.6);
      final drift = (r() * 2 - 1) * 14;
      final p = (baseY + progress * 0.45) % 1.0;
      canvas.drawCircle(Offset(baseX + drift * p, p * size.height), sz, paint);
    }
  }

  @override
  bool shouldRepaint(_WindowSnowPainter old) => old.progress != progress;
}
