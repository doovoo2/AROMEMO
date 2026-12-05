import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/avatar.dart';
import '../data/models.dart';
import '../pixel/avatar_sprite.dart';
import 'fft_watercolor_avatar.dart';
import 'signature_watercolor_avatar.dart';

/// 아바타를 보여 줄 가상 좌표 영역(100×200 기준).
abstract final class AvatarViewport {
  static const full = Rect.fromLTWH(0, 0, 100, 200);

  /// 앞모습 상반신(5.5등신 기본).
  static const upper = Rect.fromLTWH(0, 4, 100, 118);

  /// 프로필 동그라미용 얼굴(5.5등신 기본).
  static const head = Rect.fromLTWH(20, 4, 60, 56);

  static Rect upperFor(Avatar a) =>
      a.effectiveStyle == AvatarStyle.pixel ? const Rect.fromLTWH(0, 10, 100, 126) : upper;

  static Rect headFor(Avatar a) =>
      a.effectiveStyle == AvatarStyle.pixel ? const Rect.fromLTWH(18, 10, 64, 64) : head;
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

  /// 발밑에 아이소메트릭 잔디 타일(또는 스튜디오 받침)을 깔지.
  final bool ground;

  Rect get _effectiveViewport {
    if (viewport == AvatarViewport.head) return AvatarViewport.headFor(avatar);
    if (viewport == AvatarViewport.upper) return AvatarViewport.upperFor(avatar);
    return viewport;
  }

  @override
  Widget build(BuildContext context) {
    final vp = _effectiveViewport;
    final preset = avatar.activePreset;
    final isLayeredWatercolor = avatar.effectiveStyle == AvatarStyle.watercolor;
    if (preset == null && !isLayeredWatercolor) {
      return CustomPaint(
        painter: AvatarPainter(
          avatar: avatar,
          view: view,
          viewport: vp,
          fadeBottom: fadeBottom,
          ground: ground,
        ),
        child: const SizedBox.expand(),
      );
    }

    // 나노바나나 시그니처 일러스트(고정 프리셋 또는 실시간 레이어 수채화 커스텀)를 100×200 좌표에 배치
    final shadowAccent = preset?.accentColor ?? avatar.top;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (size.isEmpty) return const SizedBox.shrink();
        final fit = fitViewport(size, vp);
        final imgW = 100.0 * fit.scale;
        final imgH = 200.0 * fit.scale;

        Widget sprite = Stack(
          clipBehavior: Clip.none,
          children: [
            if (ground || vp == AvatarViewport.full)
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
                        shadowAccent.withValues(alpha: ground ? 0.30 : 0.18),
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
              child: isLayeredWatercolor
                  ? SignatureWatercolorSprite(avatar: avatar, view: view, width: imgW, height: imgH)
                  : Image.asset(
                      preset!.assetFor(view),
                      width: imgW,
                      height: imgH,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                      gaplessPlayback: true,
                    ),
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

class AvatarPainter extends CustomPainter {
  AvatarPainter({
    required this.avatar,
    required this.view,
    required this.viewport,
    this.fadeBottom = false,
    this.ground = false,
  });

  final Avatar avatar;
  final BodyView view;
  final Rect viewport;
  final bool fadeBottom;
  final bool ground;

  @override
  void paint(Canvas canvas, Size size) {
    final fit = fitViewport(size, viewport);
    paintAvatarInBox(
      canvas,
      size,
      avatar: avatar,
      view: view,
      scale: fit.scale,
      origin: fit.origin,
      fadeBottom: fadeBottom,
      ground: ground,
    );
  }

  @override
  bool shouldRepaint(covariant AvatarPainter old) =>
      old.avatar != avatar ||
      old.view != view ||
      old.viewport != viewport ||
      old.fadeBottom != fadeBottom ||
      old.ground != ground;
}

/// 캔버스 상자 안에 FFT 수채화 커스텀 또는 도트 아바타를 그립니다.
void paintAvatarInBox(
  Canvas canvas,
  Size size, {
  required Avatar avatar,
  required BodyView view,
  required double scale,
  required Offset origin,
  bool fadeBottom = false,
  bool ground = false,
}) {
  final bounds = Offset.zero & size;
  canvas.save();
  canvas.clipRect(bounds);
  if (fadeBottom) canvas.saveLayer(bounds, Paint());
  canvas.save();
  canvas.translate(origin.dx, origin.dy);
  canvas.scale(scale);
  if (avatar.effectiveStyle == AvatarStyle.watercolor) {
    paintFftWatercolorAvatar(canvas, avatar, view, ground: ground);
  } else {
    paintPixelAvatar(canvas, avatar, view, ground: ground);
  }
  canvas.restore();
  if (fadeBottom) {
    final band = Rect.fromLTRB(0, size.height * 0.76, size.width, size.height);
    canvas.drawRect(
      band,
      Paint()
        ..blendMode = BlendMode.dstOut
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xFF000000)],
        ).createShader(band),
    );
    canvas.restore();
  }
  canvas.restore();
}
