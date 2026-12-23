import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/avatar.dart';
import '../data/models.dart';
import 'paper_doll_avatar.dart';

/// 아바타를 보여 줄 가상 좌표 영역(100×200 기준).
abstract final class AvatarViewport {
  static const full = Rect.fromLTWH(0, 0, 100, 200);

  /// 앞모습 상반신.
  static const upper = Rect.fromLTWH(0, 4, 100, 118);

  /// 프로필 동그라미용 얼굴.
  static const head = Rect.fromLTWH(20, 4, 60, 56);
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
                left: fit.origin.dx + 24 * fit.scale,
                top: fit.origin.dy + 186 * fit.scale,
                width: 52 * fit.scale,
                height: 10 * fit.scale,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: RadialGradient(
                      colors: [
                        avatar.top.withValues(alpha: ground ? 0.30 : 0.18),
                        const Color(0xFF4A374C).withValues(alpha: 0.10),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            Positioned(
              left: fit.origin.dx,
              top: fit.origin.dy,
              width: imgW,
              height: imgH,
              child: PaperDollSprite(avatar: avatar, view: view),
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
