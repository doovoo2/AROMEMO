import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../data/avatar.dart';
import '../data/diary_place.dart';
import '../data/models.dart';
import 'avatar_painter.dart';
import 'avatar_sprite.dart';

/// 기록 하나를 장면 설정으로: 장소 해시태그(없으면 뿌린 시점) · 뿌린 시각.
DiarySceneSpec diarySceneSpecFor(SprayLog log) => (
  place: DiaryPlace.fromTags(log.tags, occasion: log.occasion),
  phase: DayPhase.of(log.sprayedAt),
);

/// 장소별 나노바나나 고화질 FFT 수채화 배경 일러스트 매핑(21개 장소 → 19종 일러스트).
String watercolorSceneAssetFor(DiaryPlace place) => switch (place) {
  DiaryPlace.bedroom => 'assets/scenes/scene_bedroom_cozy.jpg',
  DiaryPlace.myRoom => 'assets/scenes/scene_bedroom.jpg',
  DiaryPlace.cafe => 'assets/scenes/scene_cafe.jpg',
  DiaryPlace.park => 'assets/scenes/scene_park.jpg',
  DiaryPlace.sea => 'assets/scenes/scene_sea.jpg',
  DiaryPlace.bookstore => 'assets/scenes/scene_bookstore.jpg',
  DiaryPlace.blossom => 'assets/scenes/scene_blossom.jpg',
  DiaryPlace.hanRiver => 'assets/scenes/scene_hanriver.jpg',
  DiaryPlace.hotel => 'assets/scenes/scene_hotel.jpg',
  DiaryPlace.travel => 'assets/scenes/scene_travel.jpg',
  DiaryPlace.theater => 'assets/scenes/scene_theater.jpg',
  DiaryPlace.vanity => 'assets/scenes/scene_vanity.jpg',
  DiaryPlace.dressRoom => 'assets/scenes/scene_dressroom.jpg',
  DiaryPlace.bathroom => 'assets/scenes/scene_bathroom.jpg',
  DiaryPlace.entrance => 'assets/scenes/scene_entrance.jpg',
  DiaryPlace.restaurant => 'assets/scenes/scene_restaurant.jpg',
  DiaryPlace.gallery => 'assets/scenes/scene_gallery.jpg',
  DiaryPlace.office => 'assets/scenes/scene_office.jpg',
  DiaryPlace.mall => 'assets/scenes/scene_mall.jpg',
  DiaryPlace.gym => 'assets/scenes/scene_pilates.jpg',
  DiaryPlace.stadium => 'assets/scenes/scene_stadium.jpg',
};

/// 시간대별 수채화 배경 조명 베일(아침·낮·노을·밤 분위기를 원화 배경 위에 자연스럽게 입힘).
Color? _phaseBackdropOverlay(DayPhase phase) => switch (phase) {
  DayPhase.morning => const Color(0xFFFFD8B0).withValues(alpha: 0.14),
  DayPhase.day => null,
  DayPhase.evening => const Color(0xFFE88A72).withValues(alpha: 0.22),
  DayPhase.night => const Color(0xFF1D2248).withValues(alpha: 0.36),
};

/// 시간대에 따라 아바타에 곱하는 빛 색.
Color? _avatarTint(DayPhase phase) => switch (phase) {
  DayPhase.morning => const Color(0xFFFFF7EF),
  DayPhase.day => null,
  DayPhase.evening => const Color(0xFFFFECE2),
  DayPhase.night => const Color(0xFFE7E8F8),
};

/// 장소 배경 그림. 화면에 보이는 폭만큼만 풀어 메모리를 아낍니다.
class _SceneImage extends StatelessWidget {
  const _SceneImage(this.place, {required this.width});

  final DiaryPlace place;
  final double width;

  @override
  Widget build(BuildContext context) => Image.asset(
    watercolorSceneAssetFor(place),
    fit: BoxFit.cover,
    cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(320, 1024),
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
  );
}

/// 다이어리 장면: 장소 배경 그림 위에 그날의 아바타를 세웁니다. 부모가 준 칸을 가득 채웁니다.
class DiarySceneView extends StatelessWidget {
  const DiarySceneView({super.key, required SprayLog this.log, required this.avatar})
    : place = null,
      silhouette = false;

  /// 기록 없이 장소만 정해 그립니다. [silhouette]이면 아바타를 그림자로만 보입니다(향기 캐릭터).
  const DiarySceneView.at({
    super.key,
    required DiarySceneSpec this.place,
    required this.avatar,
    this.silhouette = false,
  }) : log = null;

  final SprayLog? log;
  final DiarySceneSpec? place;
  final Avatar avatar;
  final bool silhouette;

  @override
  Widget build(BuildContext context) {
    final spec = place ?? diarySceneSpecFor(log!);
    final phaseVeil = _phaseBackdropOverlay(spec.phase);
    final tint = _avatarTint(spec.phase);
    final Widget person = AvatarSprite(avatar: avatar, view: BodyView.front);
    final sprite = silhouette
        ? Opacity(
            opacity: 0.34,
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(Color(0xFF2B3350), BlendMode.srcIn),
              child: person,
            ),
          )
        : person;
    final boxed = Semantics(
      image: true,
      label: silhouette
          ? tr('아직 보이지 않는 향기 캐릭터', 'A Scent Character still in the shadows', 'まだ影しか見えない香りキャラ')
          : tr(
              '${spec.place.label}에서 향수를 뿌린 ${trData(avatar.nickname)}',
              avatar.nickname == const Avatar().nickname
                  ? 'Spraying perfume at ${spec.place.label}'
                  : '${trData(avatar.nickname)} spraying perfume at ${spec.place.label}',
              '${spec.place.label}で香水をつけた${trData(avatar.nickname)}',
            ),
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            // 아바타(1:2)를 장면 높이에 맞춰 가운데에 세웁니다.
            final charH = h * 0.90;
            final charW = charH * 0.5;
            return ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _SceneImage(spec.place, width: w),
                  if (phaseVeil != null) DecoratedBox(decoration: BoxDecoration(color: phaseVeil)),
                  // 발이 바닥에 닿아 보이게 합니다. 없으면 배경 위에 떠 있는 것처럼 보입니다.
                  Positioned(
                    left: (w - charW) / 2,
                    top: h * 0.96 - charH,
                    width: charW,
                    height: charH,
                    child: const GroundShadow(opacity: 0.34),
                  ),
                  Positioned(
                    left: (w - charW) / 2,
                    top: h * 0.96 - charH,
                    width: charW,
                    height: charH,
                    child: tint == null
                        ? sprite
                        : ColorFiltered(
                            colorFilter: ColorFilter.mode(tint, BlendMode.modulate),
                            child: sprite,
                          ),
                  ),
                  CustomPaint(painter: _SunbeamPainter(spec.phase)),
                ],
              ),
            );
          },
        ),
      ),
    );
    return SizedBox.expand(child: boxed);
  }
}

/// 아바타 앞쪽에 얹는 은은한 햇살·노을 빛줄기(밤에는 없음).
class _SunbeamPainter extends CustomPainter {
  _SunbeamPainter(this.phase);

  final DayPhase phase;

  @override
  void paint(Canvas canvas, Size size) {
    if (phase == DayPhase.night) return;
    final Size(width: w, height: h) = size;
    final rayColor = phase == DayPhase.evening ? const Color(0xFFFFD4B0) : const Color(0xFFFFF8E6);
    for (final (x1, x2, alpha) in const [(0.56, 0.88, 0.16), (0.76, 1.04, 0.10)]) {
      final beam = Path()
        ..moveTo(w * x1, 0)
        ..lineTo(w * x2, 0)
        ..lineTo(w * (x2 - 0.34), h)
        ..lineTo(w * (x1 - 0.36), h)
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              rayColor.withValues(alpha: alpha),
              rayColor.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      );
    }
  }

  @override
  bool shouldRepaint(_SunbeamPainter old) => old.phase != phase;
}

/// 홈 카드·인체 맵·공유 카드 뒤에 까는 장소 배경(아바타 없이).
class SceneBackdrop extends StatelessWidget {
  const SceneBackdrop({super.key, required this.spec, this.radius = 22});

  final DiarySceneSpec spec;
  final double radius;

  @override
  Widget build(BuildContext context) {
    // 침실 그림은 이미 어두운 밤이라 시간대 색을 더 얹지 않습니다.
    final veil = spec.place == DiaryPlace.bedroom ? null : _phaseBackdropOverlay(spec.phase);
    return Semantics(
      image: true,
      label: tr(
        '${spec.place.label} 배경',
        '${spec.place.label} background',
        '${spec.place.label}の背景',
      ),
      child: RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _SceneImage(spec.place, width: MediaQuery.widthOf(context)),
              if (veil != null) DecoratedBox(decoration: BoxDecoration(color: veil)),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
