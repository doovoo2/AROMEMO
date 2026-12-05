import 'package:material_ui/material_ui.dart';

import '../core/theme/app_palette.dart';

/// 글래스가 굴절할 배경. 컬러 프리셋의 그라데이션 위에 부드러운 색 번짐을 깔고,
/// 최근에 쓴 향수 색([tint])으로 천천히 물들입니다.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, this.tint});

  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppPalette.of(context);
    final blobs = palette.blobs;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: tint ?? blobs[0]),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, warm, _) {
        final t = warm ?? blobs[0];
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [palette.bgTop, palette.bgBottom],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _Blob(
                alignment: const Alignment(-1.1, -0.85),
                size: 360,
                color: t.withValues(alpha: dark ? 0.30 : 0.48),
              ),
              _Blob(
                alignment: const Alignment(1.2, -0.25),
                size: 300,
                color: blobs[1].withValues(alpha: dark ? 0.22 : 0.40),
              ),
              _Blob(
                alignment: const Alignment(-0.7, 0.72),
                size: 320,
                color: blobs[2].withValues(alpha: dark ? 0.18 : 0.34),
              ),
              _Blob(
                alignment: const Alignment(1.0, 1.05),
                size: 300,
                color: blobs[3].withValues(alpha: dark ? 0.16 : 0.32),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.alignment, required this.size, required this.color});

  final Alignment alignment;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
          ),
        ),
      ),
    );
  }
}
