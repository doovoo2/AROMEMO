import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../../core/format.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../data/avatar.dart';
import '../../../../data/character_letters.dart';
import '../../../../data/character_letters_text.dart';
import '../../../../data/character_report_text.dart';
import '../../../../data/weather_recommender.dart';
import '../../../../widgets/avatar_sprite.dart';
import '../../../../widgets/gentle_loop.dart';
import '../../../../widgets/scent_globe_art.dart';
import '../reveal.dart';
import 'letter_chrome.dart';

/// 6. 조금 지쳤던 날: 꾹 눌러(1.5초) 온기를 나누면 차가운 색이 따뜻해지고 눈·비가 잦아듭니다.
///
/// `onLongPressStart`를 써서 세로 스크롤하려는 손가락을 가로채지 않습니다.
class TiredSceneCard extends StatefulWidget {
  const TiredSceneCard({
    super.key,
    required this.scene,
    required this.fallbackAvatar,
    this.alignRight = false,
  });

  final TiredScene scene;
  final Avatar fallbackAvatar;
  final bool alignRight;

  @override
  State<TiredSceneCard> createState() => _TiredSceneCardState();
}

class _TiredSceneCardState extends State<TiredSceneCard> with SingleTickerProviderStateMixin {
  bool _done = false;
  bool _holding = false;
  late final AnimationController _warmCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    reverseDuration: const Duration(milliseconds: 1100),
  );
  late final GentleLoop _skyLoop = GentleLoop(halfCycle: const Duration(milliseconds: 2800));

  @override
  void initState() {
    super.initState();
    _warmCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_done && mounted) {
        HapticFeedback.mediumImpact();
        setState(() {
          _done = true;
          _holding = false;
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _skyLoop.follow(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      _done = true;
      _warmCtrl.value = 1;
    }
  }

  @override
  void dispose() {
    _warmCtrl.dispose();
    _skyLoop.dispose();
    super.dispose();
  }

  void _startWarm() {
    if (_done) return;
    HapticFeedback.selectionClick();
    setState(() => _holding = true);
    _warmCtrl.forward();
  }

  void _stopWarm() {
    if (_done || !_holding) return;
    setState(() => _holding = false);
    _warmCtrl.reverse();
  }

  void _completeNow() {
    if (_done) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _done = true;
      _holding = false;
    });
    _warmCtrl.value = 1;
  }

  static List<double> _desatMatrix(double cold) {
    // cold=1일 때 차분한 저채도 푸른 톤, cold=0일 때 원래 따뜻한 색.
    final sat = 1.0 - cold * 0.84;
    final inv = 1.0 - sat;
    const r = 0.2126;
    const g = 0.7152;
    const b = 0.0722;
    return [
      r * inv + sat,
      g * inv,
      b * inv,
      0,
      -6 * cold,
      r * inv,
      g * inv + sat,
      b * inv,
      0,
      -2 * cold,
      r * inv,
      g * inv,
      b * inv + sat,
      0,
      14 * cold,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final copy = LetterText.tired(widget.scene);
    final palette = AppPalette.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final skyAsset = globeSky(widget.scene.log.sprayedAt.month);
    final hillAsset = (kMoodHills[widget.scene.mood] ?? kMoodHills['피곤함']!).asset;
    final avatar = widget.scene.stage.avatar ?? widget.fallbackAvatar;
    final sky = widget.scene.sky;
    final isSnow = sky == WeatherKind.snow;
    final isRain = sky == WeatherKind.rain || sky == WeatherKind.storm;

    final picture = LetterSceneFrame(
      backgroundColor: const Color(0xFFB9BDD3),
      child: Semantics(
        key: const Key('scene_tired_hold'),
        button: !_done,
        label: _done ? LetterText.tiredNote(widget.scene) : LetterText.warmHint,
        onTap: _done ? null : _completeNow,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: _done ? null : (_) => _startWarm(),
          onLongPressEnd: _done ? null : (_) => _stopWarm(),
          onLongPressCancel: _stopWarm,
          child: AnimatedBuilder(
            animation: _warmCtrl,
            builder: (context, _) {
              final w = still ? 1.0 : _warmCtrl.value;
              final cold = 1.0 - w;
              final showRing = !_done && (_holding || w > 0.01);

              return LayoutBuilder(
                builder: (context, constraints) {
                  final boxW = constraints.maxWidth;
                  final boxH = constraints.maxHeight;
                  final avatarH = boxH * 0.80;
                  final avatarW = avatarH * 0.50;

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // 배경 하늘 + 기분 언덕 + 내 아바타(차가운 저채도 → 원래 색)
                      ColorFiltered(
                        colorFilter: ColorFilter.matrix(_desatMatrix(cold)),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              skyAsset,
                              fit: BoxFit.cover,
                              cacheWidth: 720,
                              excludeFromSemantics: true,
                            ),
                            Positioned(
                              left: -boxW * 0.09,
                              right: -boxW * 0.09,
                              bottom: 0,
                              child: Image.asset(
                                hillAsset,
                                fit: BoxFit.fitWidth,
                                cacheWidth: 720,
                                excludeFromSemantics: true,
                              ),
                            ),
                            Positioned(
                              left: (boxW - avatarW) / 2,
                              bottom: boxH * 0.05,
                              width: avatarW,
                              height: avatarH,
                              child: AvatarSprite(avatar: avatar),
                            ),
                          ],
                        ),
                      ),
                      // 차가운 안개 톤(점점 걷힘)
                      if (cold > 0.01)
                        IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  const Color(0xFF4A5682).withValues(alpha: 0.36 * cold),
                                  const Color(0xFF96A0C4).withValues(alpha: 0.14 * cold),
                                ],
                              ),
                            ),
                          ),
                        ),
                      // 따뜻한 온기 번짐(색이 허옇게 뜨지 않게 은은한 황금빛)
                      if (w > 0.01)
                        IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: const Alignment(0, -0.08),
                                radius: 0.25 + 0.65 * w,
                                stops: const [0.0, 0.44, 0.80],
                                colors: [
                                  const Color(0xFFFFDE9E).withValues(alpha: 0.32 * w),
                                  const Color(0xFFFFC482).withValues(alpha: 0.16 * w),
                                  const Color(0x00FFB46E),
                                ],
                              ),
                            ),
                          ),
                        ),
                      // 눈·비(실제로 그런 날씨일 때만)
                      if (isSnow || isRain)
                        IgnorePointer(
                          child: Opacity(
                            opacity: (1 - w * 0.72).clamp(0.15, 1.0),
                            child: RepaintBoundary(
                              child: ValueListenableBuilder<double>(
                                valueListenable: _skyLoop,
                                builder: (context, loop, _) => CustomPaint(
                                  painter: _PrecipitationPainter(
                                    snow: isSnow,
                                    progress: still ? 0.3 : loop,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // 꾹 누르는 동안 오른쪽 위 둥근 진행 눈금
                      Positioned(
                        right: 14,
                        top: 14,
                        child: IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: showRing ? 1 : 0,
                            duration: const Duration(milliseconds: 180),
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: CustomPaint(
                                painter: _HoldRingPainter(progress: w, accent: palette.accent),
                              ),
                            ),
                          ),
                        ),
                      ),
                      LetterHintPill(text: LetterText.warmHint, visible: !_done),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );

    return RevealOnShow(
      child: Column(
        key: const Key('scene_tired'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NoteOverPicture(
            note: LetterPastNote(
              eyebrow: ReportText.meOn(formatMonthDay(widget.scene.log.sprayedAt)),
              note: LetterText.tiredNote(widget.scene),
              alignRight: widget.alignRight,
              cool: true,
            ),
            picture: picture,
          ),
          LetterCopyBlock(
            copy: copy,
            sceneKey: 'scene_tired',
            revealed: _done,
            waitText: LetterText.warmWait,
          ),
        ],
      ),
    );
  }
}

class _PrecipitationPainter extends CustomPainter {
  const _PrecipitationPainter({required this.snow, required this.progress});

  final bool snow;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    var s = 5;
    double r() {
      s = (s * 16807) % 2147483647;
      return s / 2147483647;
    }

    if (snow) {
      final paint = Paint()..color = Colors.white.withValues(alpha: 0.88);
      for (var i = 0; i < 36; i++) {
        final x0 = r() * size.width;
        final y0 = r();
        final rad = 1.6 + r() * 2.8;
        final drift = (r() * 2 - 1) * 34;
        final speed = 0.6 + r() * 0.7;
        final p = (y0 + progress * speed) % 1.0;
        canvas.drawCircle(Offset(x0 + drift * p, p * size.height), rad, paint);
      }
    } else {
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 34; i++) {
        final x0 = r() * size.width;
        final y0 = r();
        final len = 10 + r() * 12;
        final speed = 0.9 + r() * 0.6;
        final p = (y0 + progress * speed) % 1.0;
        final y = p * size.height;
        final x = x0 - p * 18;
        canvas.drawLine(Offset(x, y), Offset(x - 3, y + len), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_PrecipitationPainter old) => old.progress != progress || old.snow != snow;
}

class _HoldRingPainter extends CustomPainter {
  const _HoldRingPainter({required this.progress, required this.accent});

  final double progress;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 4;
    canvas.drawCircle(center, r, Paint()..color = const Color(0x99FFFBF4));
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    if (progress > 0.005) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        -math.pi / 2,
        math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_HoldRingPainter old) => old.progress != progress || old.accent != accent;
}
