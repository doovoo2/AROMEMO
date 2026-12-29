import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/avatar.dart';
import '../data/models.dart';
import 'avatar_sprite.dart';

/// 아바타를 보여 줄 가상 좌표 영역(100×200 기준).
abstract final class AvatarViewport {
  /// 전신. 그림의 빈 양옆은 빼서 좁은 칸에서도 크게 보입니다.
  static const full = Rect.fromLTWH(17, 2, 68, 197);

  /// 앞모습 상반신. 위쪽 단추가 귀를 가리지 않게 머리 위를 조금 비웁니다.
  static const upper = Rect.fromLTWH(12, -4, 76, 114);

  /// 프로필 동그라미용 얼굴.
  static const head = Rect.fromLTWH(29, 2.5, 42, 39);
}

/// 가상 좌표를 캔버스에 맞추는 배율과 원점(비율 유지, 가운데 정렬).
({double scale, Offset origin}) fitViewport(Size size, Rect viewport) {
  final scale = math.min(size.width / viewport.width, size.height / viewport.height);
  final origin =
      Offset(
        (size.width - viewport.width * scale) / 2,
        (size.height - viewport.height * scale) / 2,
      ) -
      viewport.topLeft * scale;
  return (scale: scale, origin: origin);
}

/// 아바타(1:2 칸) 발밑의 납작한 그림자. 아바타와 같은 칸에 그 뒤에 깝니다.
class GroundShadow extends StatelessWidget {
  const GroundShadow({super.key, required this.opacity});

  final double opacity;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _GroundShadowPainter(opacity));
}

class _GroundShadowPainter extends CustomPainter {
  const _GroundShadowPainter(this.opacity);

  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    const color = Color(0xFF3A2C3A);
    final radius = size.width * 0.29;
    canvas
      ..translate(size.width / 2, size.height * 0.949)
      ..scale(1, 0.2)
      ..drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: opacity * 0.75),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.55, 1],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
      );
  }

  @override
  bool shouldRepaint(_GroundShadowPainter old) => old.opacity != opacity;
}

class AvatarView extends StatelessWidget {
  const AvatarView({
    super.key,
    required this.avatar,
    this.view = BodyView.front,
    this.viewport = AvatarViewport.full,
    this.fadeBottom = false,
    this.ground = false,
  });

  final Avatar avatar;
  final BodyView view;
  final Rect viewport;
  final bool fadeBottom;

  /// 발밑 그림자를 더 진하게 깔지.
  final bool ground;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (size.isEmpty) return const SizedBox.shrink();
        final fit = fitViewport(size, viewport);
        final imgW = 100.0 * fit.scale;
        final imgH = 200.0 * fit.scale;

        Widget sprite = Stack(
          clipBehavior: Clip.none,
          children: [
            if (viewport == AvatarViewport.full)
              Positioned(
                left: fit.origin.dx,
                top: fit.origin.dy,
                width: imgW,
                height: imgH,
                child: GroundShadow(opacity: ground ? 0.30 : 0.20),
              ),
            Positioned(
              left: fit.origin.dx,
              top: fit.origin.dy,
              width: imgW,
              height: imgH,
              child: AvatarSprite(avatar: avatar, view: view),
            ),
          ],
        );

        if (fadeBottom) {
          sprite = ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
              stops: [0.0, 0.78, 1.0],
            ).createShader(bounds),
            child: sprite,
          );
        }

        return ClipRect(child: sprite);
      },
    );
  }
}
