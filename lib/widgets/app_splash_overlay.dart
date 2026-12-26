import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../core/theme/app_palette.dart';
import 'app_text.dart';

/// 시작 그림이 보이는 동안 `true`입니다. 저절로 뜨는 창(동의 창)은 이 그림이 사라진 뒤에 엽니다.
final ValueNotifier<bool> splashVisible = ValueNotifier<bool>(false);

/// 앱 실행 직후 2초간 플로럴 수채화 배경 위로 AROMEMO 브랜드 로고를 띄우는 스플래시 오버레이.
class AppSplashOverlay extends StatefulWidget {
  const AppSplashOverlay({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<AppSplashOverlay> createState() => _AppSplashOverlayState();
}

class _AppSplashOverlayState extends State<AppSplashOverlay> with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final AnimationController _exitController;
  late final CurvedAnimation _exitCurve;
  late final Animation<double> _exitOpacity;
  late final Animation<double> _exitScale;
  Timer? _dismissTimer;
  late bool _visible = widget.enabled;
  bool _exiting = false;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _exitController = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
    _exitCurve = CurvedAnimation(parent: _exitController, curve: Curves.easeInOutCubic);
    _exitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(_exitCurve);
    _exitScale = Tween<double>(begin: 1.0, end: 1.035).animate(_exitCurve);
    splashVisible.value = widget.enabled;
    if (widget.enabled) {
      _introController.forward();
      _dismissTimer = Timer(const Duration(milliseconds: 1580), () async {
        if (!mounted) return;
        setState(() => _exiting = true);
        await _exitController.forward();
        if (!mounted) return;
        setState(() => _visible = false);
        splashVisible.value = false;
      });
    }
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    splashVisible.value = false;
    _exitCurve.dispose();
    _introController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 스플래시가 끝난 뒤에도 같은 Stack을 씁니다. 여기서 child만 돌려주면 위젯 자리가 바뀌어
    // 첫 화면 전체가 버려지고 다시 만들어집니다(끊김, 광고 두 번 요청, 그때 누른 것이 사라짐).
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_visible)
          IgnorePointer(
            ignoring: _exiting,
            child: FadeTransition(
              opacity: _exitOpacity,
              child: ScaleTransition(
                scale: _exitScale,
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _introController,
                    builder: (context, _) => _FloralSplashScene(intro: _introController),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FloralSplashScene extends StatelessWidget {
  const _FloralSplashScene({required this.intro});

  final Animation<double> intro;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final palette = AppPalette.of(context);

    final bgTop = isDark ? const Color(0xFF1E161B) : const Color(0xFFFFFBF8);
    final bgMid = isDark ? const Color(0xFF281C24) : const Color(0xFFFAF0EC);
    final bgBottom = isDark ? const Color(0xFF191318) : const Color(0xFFF3E2DC);
    final ink = isDark ? const Color(0xFFF6EFEA) : const Color(0xFF2B2125);
    final gold = isDark ? const Color(0xFFD9BA7A) : const Color(0xFF9C7B3E);
    final muted = ink.withValues(alpha: isDark ? 0.62 : 0.56);

    final introT = Curves.easeOutCubic.transform(intro.value);
    final logoSlide = (1.0 - introT) * 14.0;
    final logoScale = 0.92 + 0.08 * introT;
    final subtitleOpacity = Curves.easeOut.transform(((intro.value - 0.25) / 0.75).clamp(0.0, 1.0));

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [bgTop, bgMid, bgBottom],
          stops: const [0.0, 0.54, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 부드러운 플로럴 수채화 워시 + 코너 보태니컬 작약/유칼립투스 일러스트
          CustomPaint(
            painter: _FloralWatercolorPainter(
              progress: introT,
              isDark: isDark,
              accent: palette.accent,
            ),
          ),
          // 중앙 AROMEMO 브랜드 로고
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Opacity(
                  opacity: introT.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, logoSlide),
                    child: Transform.scale(
                      scale: logoScale,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 92,
                            height: 92,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(26),
                              border: Border.all(
                                color: gold.withValues(alpha: isDark ? 0.35 : 0.28),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: gold.withValues(alpha: isDark ? 0.28 : 0.22),
                                  blurRadius: 30,
                                  offset: const Offset(0, 12),
                                ),
                                BoxShadow(
                                  color: const Color(0xFFE598AE)
                                      .withValues(alpha: isDark ? 0.16 : 0.22),
                                  blurRadius: 42,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(25),
                              child: Image.asset(
                                'assets/app_icon.webp',
                                fit: BoxFit.cover,
                                cacheWidth: 276,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'AROMEMO',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 28,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 8.5,
                              color: ink,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Opacity(
                            opacity: subtitleOpacity,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 26,
                                    height: 1,
                                    color: gold.withValues(alpha: 0.65),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 11),
                                    child: Text(
                                      'My Fragrance Diary',
                                      style: TextStyle(
                                        fontFamily: 'Allura',
                                        fontSize: 27,
                                        height: 1.05,
                                        color: gold,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 26,
                                    height: 1,
                                    color: gold.withValues(alpha: 0.65),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Opacity(
                            opacity: subtitleOpacity,
                            child: Text(
                              tr('오늘의 향기를 기록하다', 'Your Daily Scent Archive', '今日の香りを記す'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 1.4,
                                color: muted,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 수채화 플로럴 블룸 + 코너 작약 꽃잎·유칼립투스 잎·흩날리는 꽃잎을 그리는 페인터.
class _FloralWatercolorPainter extends CustomPainter {
  const _FloralWatercolorPainter({
    required this.progress,
    required this.isDark,
    required this.accent,
  });

  final double progress;
  final bool isDark;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final minDim = math.min(w, h);

    // 1) 수채화 플로럴 배경 워시 (블러쉬 로즈 · 애프리콧 · 세이지)
    void drawWash(Offset center, double radius, Color color, double alpha) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: alpha * 0.35),
            color.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    final washBoost = isDark ? 0.45 : 1.0;
    drawWash(Offset(w * 0.86, h * 0.14), minDim * 0.62, const Color(0xFFF0B4C5), 0.34 * washBoost);
    drawWash(Offset(w * 0.14, h * 0.84), minDim * 0.64, const Color(0xFFF3C3CE), 0.32 * washBoost);
    drawWash(Offset(w * 0.16, h * 0.22), minDim * 0.46, const Color(0xFFF8D8BF), 0.30 * washBoost);
    drawWash(Offset(w * 0.84, h * 0.78), minDim * 0.44, const Color(0xFFC5D8C7), 0.28 * washBoost);
    drawWash(Offset(w * 0.50, h * 0.48), minDim * 0.40, accent, (isDark ? 0.12 : 0.08));

    // 2) 우측 상단 & 좌측 하단 보태니컬 잎사귀 + 겹꽃잎 작약 모티프
    final leafColor = isDark ? const Color(0xFF5F7A63) : const Color(0xFF8CA68E);
    final petalOuter = isDark ? const Color(0xFF9C5D72) : const Color(0xFFECB4C4);
    final petalInner = isDark ? const Color(0xFFC47D94) : const Color(0xFFF7D4DE);
    final stamenGold = isDark ? const Color(0xFFDAB976) : const Color(0xFFE0B45C);

    final floralAlpha = (0.35 + 0.65 * progress).clamp(0.0, 1.0);
    _drawCornerBouquet(
      canvas,
      center: Offset(w * 0.94, h * 0.07),
      scale: minDim * 0.26,
      rotation: 0.25,
      leafColor: leafColor.withValues(alpha: (isDark ? 0.32 : 0.44) * floralAlpha),
      petalOuter: petalOuter.withValues(alpha: (isDark ? 0.30 : 0.56) * floralAlpha),
      petalInner: petalInner.withValues(alpha: (isDark ? 0.26 : 0.62) * floralAlpha),
      stamenColor: stamenGold.withValues(alpha: (isDark ? 0.38 : 0.65) * floralAlpha),
    );
    _drawCornerBouquet(
      canvas,
      center: Offset(w * 0.06, h * 0.93),
      scale: minDim * 0.28,
      rotation: math.pi + 0.30,
      leafColor: leafColor.withValues(alpha: (isDark ? 0.32 : 0.44) * floralAlpha),
      petalOuter: petalOuter.withValues(alpha: (isDark ? 0.30 : 0.56) * floralAlpha),
      petalInner: petalInner.withValues(alpha: (isDark ? 0.26 : 0.62) * floralAlpha),
      stamenColor: stamenGold.withValues(alpha: (isDark ? 0.38 : 0.65) * floralAlpha),
    );

    // 3) 은은하게 흩날리는 꽃잎 6장
    final drift = (1.0 - progress) * -12.0;
    const petals = [
      (0.22, 0.26, 0.55, 13.0),
      (0.79, 0.31, -0.45, 11.0),
      (0.18, 0.64, 0.90, 10.5),
      (0.82, 0.68, -0.80, 12.5),
      (0.68, 0.18, 0.20, 9.5),
      (0.32, 0.80, -0.35, 11.5),
    ];
    final petalPaint = Paint()
      ..color = petalOuter.withValues(alpha: (isDark ? 0.28 : 0.48) * progress)
      ..style = PaintingStyle.fill;
    for (final (px, py, angle, r) in petals) {
      canvas.save();
      canvas.translate(w * px, h * py + drift);
      canvas.rotate(angle + progress * 0.14);
      final path = Path()
        ..moveTo(0, -r)
        ..cubicTo(r * 0.85, -r * 0.4, r * 0.65, r * 0.75, 0, r)
        ..cubicTo(-r * 0.65, r * 0.75, -r * 0.85, -r * 0.4, 0, -r)
        ..close();
      canvas.drawPath(path, petalPaint);
      canvas.restore();
    }
  }

  void _drawCornerBouquet(
    Canvas canvas, {
    required Offset center,
    required double scale,
    required double rotation,
    required Color leafColor,
    required Color petalOuter,
    required Color petalInner,
    required Color stamenColor,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    // 유칼립투스 잎사귀 5장
    final leafPaint = Paint()..color = leafColor;
    const leafAngles = [-2.55, -2.10, 2.25, 2.65, 1.75];
    for (final (i, a) in leafAngles.indexed) {
      canvas.save();
      canvas.rotate(a);
      final len = scale * (i.isEven ? 1.18 : 0.96);
      final wid = scale * 0.28;
      final path = Path()
        ..moveTo(scale * 0.22, 0)
        ..quadraticBezierTo(len * 0.62, -wid, len, 0)
        ..quadraticBezierTo(len * 0.62, wid, scale * 0.22, 0)
        ..close();
      canvas.drawPath(path, leafPaint);
      canvas.restore();
    }

    // 바깥쪽 겹꽃잎 7장
    final outerPaint = Paint()..color = petalOuter;
    for (var i = 0; i < 7; i++) {
      final a = (math.pi * 2 / 7) * i;
      canvas.save();
      canvas.rotate(a);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(scale * 0.42, 0), width: scale * 0.68, height: scale * 0.48),
        outerPaint,
      );
      canvas.restore();
    }

    // 안쪽 꽃잎 6장
    final innerPaint = Paint()..color = petalInner;
    for (var i = 0; i < 6; i++) {
      final a = (math.pi * 2 / 6) * i + 0.28;
      canvas.save();
      canvas.rotate(a);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(scale * 0.24, 0), width: scale * 0.44, height: scale * 0.34),
        innerPaint,
      );
      canvas.restore();
    }

    // 중앙 골드 꽃술
    canvas.drawCircle(Offset.zero, scale * 0.14, Paint()..color = stamenColor);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FloralWatercolorPainter old) =>
      old.progress != progress || old.isDark != isDark || old.accent != accent;
}
