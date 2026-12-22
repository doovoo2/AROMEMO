import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../data/avatar.dart';
import '../data/diary_place.dart';
import '../data/models.dart';
import '../pixel/avatar_sprite.dart';
import '../pixel/diary_scene.dart';
import '../pixel/pixel_sprite.dart';
import 'signature_watercolor_avatar.dart';
import 'watercolor_scene.dart';

/// 기록 하나를 장면 설정으로: 장소 해시태그(없으면 뿌린 시점) · 뿌린 시각 · 계절 · 향수 색 · 뿌린 부위.
DiarySceneSpec diarySceneSpecFor(SprayLog log, Avatar avatar, Color perfumeColor) {
  final g = AvatarGeometry.of(avatar);
  final parts = log.points.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return DiarySceneSpec(
    place: DiaryPlace.fromTags(log.tags, occasion: log.occasion),
    phase: DayPhase.of(log.sprayedAt),
    season: Season.of(log.sprayedAt, hint: '${log.tags.join(' ')} ${log.memo ?? ''}'),
    perfume: perfumeColor.toARGB32(),
    sparkles: [
      for (final e in parts.take(4))
        (
          sceneAvatarLeft + g.anchorOf(e.key).dx * sceneAvatarScale,
          sceneAvatarTop + g.anchorOf(e.key).dy * sceneAvatarScale,
        ),
    ],
  );
}

class _BuiltScene {
  _BuiltScene(DiarySceneLayers layers)
    : back = PixelSprite.from(layers.back),
      front = PixelSprite.from(layers.front),
      tint = Color(layers.avatarTint);

  final PixelSprite back;
  final PixelSprite front;
  final Color tint;
}

final _scenes = <String, _BuiltScene>{};

_BuiltScene _sceneFor(DiarySceneSpec spec) {
  final key = spec.key;
  final hit = _scenes.remove(key);
  if (hit != null) return _scenes[key] = hit;
  final built = _BuiltScene(buildDiaryScene(spec));
  _scenes[key] = built;
  while (_scenes.length > 24) {
    _scenes.remove(_scenes.keys.first);
  }
  return built;
}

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
  DiaryPlace.gallery || DiaryPlace.office || DiaryPlace.mall => 'assets/scenes/scene_gallery.jpg',
  DiaryPlace.gym => 'assets/scenes/scene_pilates.jpg',
  DiaryPlace.stadium => 'assets/scenes/scene_city.jpg',
};

/// 시간대별 수채화 배경 조명 베일(아침·낮·노을·밤 분위기를 원화 배경 위에 자연스럽게 입힘).
Color? _phaseBackdropOverlay(DayPhase phase) => switch (phase) {
  DayPhase.morning => const Color(0xFFFFD8B0).withValues(alpha: 0.14),
  DayPhase.day => null,
  DayPhase.evening => const Color(0xFFE88A72).withValues(alpha: 0.22),
  DayPhase.night => const Color(0xFF1D2248).withValues(alpha: 0.36),
};

/// 다이어리 장면: 아바타가 FFT 수채화 스타일이면 나노바나나 고화질 수채화 배경으로,
/// 도트 스타일이면 픽셀 배경으로 자연스럽게 맞춰 그립니다.
class DiarySceneView extends StatelessWidget {
  const DiarySceneView({
    super.key,
    required this.log,
    required this.avatar,
    required this.perfumeColor,
    this.aspectRatio = sceneWidth / sceneHeight,
    this.expand = false,
  });

  final SprayLog log;
  final Avatar avatar;
  final Color perfumeColor;
  final double aspectRatio;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final spec = diarySceneSpecFor(log, avatar, perfumeColor);
    final preset = avatar.activePreset;
    final useWatercolor = avatar.usesWatercolorScene;

    Widget content;
    if (useWatercolor) {
      content = LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          // 수채화 5.5등신 캐릭터를 장면 높이에 맞춰 우아하게 중앙 배치
          final charH = h * 0.90;
          final charW = charH * 0.5;
          final left = (w - charW) / 2;
          final top = h * 0.96 - charH;
          final tint = watercolorAvatarTint(spec.phase);

          Widget character;
          if (preset != null) {
            final dpr = MediaQuery.devicePixelRatioOf(context);
            final targetCacheW = charW < 96 ? (charW * dpr).ceil().clamp(160, 256) : null;
            character = Image.asset(
              preset.frontAsset,
              width: charW,
              height: charH,
              cacheWidth: targetCacheW,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
            );
            if (tint != const Color(0xFFFFFFFF)) {
              character = ColorFiltered(
                colorFilter: ColorFilter.mode(tint, BlendMode.modulate),
                child: character,
              );
            }
          } else {
            character = SignatureWatercolorSprite(
              avatar: avatar,
              view: BodyView.front,
              width: charW,
              height: charH,
              ambientTint: tint,
            );
          }

          final bgAsset = watercolorSceneAssetFor(spec.place);
          final phaseVeil = _phaseBackdropOverlay(spec.phase);
          final dpr = MediaQuery.devicePixelRatioOf(context);
          final sceneCacheW = (constraints.maxWidth * dpr).ceil().clamp(320, 1024);

          return ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 1) 나노바나나 고화질 FFT 수채화 배경 일러스트
                Image.asset(
                  bgAsset,
                  fit: BoxFit.cover,
                  cacheWidth: sceneCacheW,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => CustomPaint(painter: _WatercolorBackPainter(spec)),
                ),
                // 2) 시간대별(아침/노을/밤) 수채화 분위기 베일
                if (phaseVeil != null) DecoratedBox(decoration: BoxDecoration(color: phaseVeil)),
                // 3) 중앙 시그니처 수채화 아바타
                Positioned(left: left, top: top, width: charW, height: charH, child: character),
                // 4) 햇살 빛줄기 · 향수 반짝임 · 계절 꽃잎
                CustomPaint(painter: _WatercolorFrontPainter(spec)),
              ],
            ),
          );
        },
      );
    } else if (preset != null) {
      // HD 픽셀 프리셋 + 픽셀 배경
      content = LayoutBuilder(
        builder: (context, constraints) {
          final scene = _sceneFor(spec);
          final charH = constraints.maxHeight * 0.88;
          final charW = charH * 0.5;
          final left = (constraints.maxWidth - charW) / 2;
          final top = constraints.maxHeight * 0.95 - charH;
          Widget charImg = Image.asset(
            preset.frontAsset,
            width: charW,
            height: charH,
            cacheWidth: (charW * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(1, 512),
            fit: BoxFit.fill,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
          );
          if (scene.tint != const Color(0xFFFFFFFF)) {
            charImg = ColorFiltered(
              colorFilter: ColorFilter.mode(
                Color.lerp(Colors.white, scene.tint, 0.55)!,
                BlendMode.modulate,
              ),
              child: charImg,
            );
          }
          return ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _SceneLayerPainter(scene.back)),
                Positioned(left: left, top: top, width: charW, height: charH, child: charImg),
                CustomPaint(painter: _SceneLayerPainter(scene.front)),
              ],
            ),
          );
        },
      );
    } else {
      content = CustomPaint(painter: _ScenePainter(spec, avatar), size: Size.infinite);
    }

    final boxed = Semantics(
      image: true,
      label: tr(
        '${spec.place.label}에서 향수를 뿌린 ${trData(avatar.nickname)}',
        avatar.nickname == const Avatar().nickname
            ? 'Spraying perfume at ${spec.place.label}'
            : '${trData(avatar.nickname)} spraying perfume at ${spec.place.label}',
        '${spec.place.label}で香水をつけた${trData(avatar.nickname)}',
      ),
      child: RepaintBoundary(child: content),
    );
    if (expand) return SizedBox.expand(child: boxed);
    return AspectRatio(aspectRatio: aspectRatio, child: boxed);
  }
}

class _WatercolorBackPainter extends CustomPainter {
  _WatercolorBackPainter(this.spec);

  final DiarySceneSpec spec;

  @override
  void paint(Canvas canvas, Size size) => paintWatercolorSceneBack(canvas, size, spec);

  @override
  bool shouldRepaint(_WatercolorBackPainter old) => old.spec.key != spec.key;
}

class _WatercolorFrontPainter extends CustomPainter {
  _WatercolorFrontPainter(this.spec);

  final DiarySceneSpec spec;

  @override
  void paint(Canvas canvas, Size size) => paintWatercolorSceneFront(canvas, size, spec);

  @override
  bool shouldRepaint(_WatercolorFrontPainter old) => old.spec.key != spec.key;
}

class _SceneLayerPainter extends CustomPainter {
  _SceneLayerPainter(this.sprite);

  final PixelSprite sprite;

  @override
  void paint(Canvas canvas, Size size) {
    sprite.paint(canvas, Offset.zero & size);
  }

  @override
  bool shouldRepaint(_SceneLayerPainter old) => old.sprite != sprite;
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.spec, this.avatar);

  final DiarySceneSpec spec;
  final Avatar avatar;

  @override
  void paint(Canvas canvas, Size size) {
    final scene = _sceneFor(spec);
    final s = size.width / sceneWidth;
    final dst = Offset.zero & size;
    canvas.save();
    canvas.clipRect(dst);
    scene.back.paint(canvas, dst);

    canvas.save();
    canvas.translate(sceneAvatarLeft * s, sceneAvatarTop * s);
    canvas.scale(sceneAvatarScale * s);
    final filter = scene.tint == const Color(0xFFFFFFFF)
        ? null
        : ColorFilter.mode(scene.tint, BlendMode.modulate);
    paintPixelAvatar(canvas, avatar, BodyView.front, colorFilter: filter);
    canvas.restore();

    scene.front.paint(canvas, dst);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.spec.key != spec.key || old.avatar != avatar;
}

/// 뿌리기 기록 화면의 인체 맵 뒤에 까는 장면(아바타 없이).
/// [watercolor]가 true면 FFT 수채화 배경, false면 픽셀 배경을 그립니다.
class SceneBackdrop extends StatelessWidget {
  const SceneBackdrop({
    super.key,
    required this.spec,
    this.watercolor = false,
    this.focus = const Offset(200, 112),
    this.radius = 22,
  });

  final DiarySceneSpec spec;
  final bool watercolor;
  final Offset focus;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final wash = Theme.of(context).colorScheme.surface;
    return Semantics(
      image: true,
      label: tr(
        '${spec.place.label} 배경',
        '${spec.place.label} background',
        '${spec.place.label}の背景',
      ),
      child: RepaintBoundary(
        child: watercolor
            ? ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      watercolorSceneAssetFor(spec.place),
                      fit: BoxFit.cover,
                      cacheWidth:
                          (MediaQuery.sizeOf(context).width *
                                  MediaQuery.devicePixelRatioOf(context))
                              .ceil()
                              .clamp(320, 1024),
                      filterQuality: FilterQuality.medium,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) =>
                          CustomPaint(painter: _WatercolorBackdropPainter(spec, wash)),
                    ),
                    if (spec.place != DiaryPlace.bedroom)
                      if (_phaseBackdropOverlay(spec.phase) case final veil?)
                        DecoratedBox(decoration: BoxDecoration(color: veil)),
                    DecoratedBox(decoration: BoxDecoration(color: wash.withValues(alpha: 0.14))),
                  ],
                ),
              )
            : CustomPaint(
                painter: _BackdropPainter(spec, focus, radius, wash),
                size: Size.infinite,
              ),
      ),
    );
  }
}

class _WatercolorBackdropPainter extends CustomPainter {
  _WatercolorBackdropPainter(this.spec, this.wash);

  final DiarySceneSpec spec;
  final Color wash;

  @override
  void paint(Canvas canvas, Size size) {
    paintWatercolorSceneBack(canvas, size, spec);
    canvas.drawRect(Offset.zero & size, Paint()..color = wash.withValues(alpha: 0.16));
  }

  @override
  bool shouldRepaint(_WatercolorBackdropPainter old) =>
      old.spec.key != spec.key || old.wash != wash;
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.spec, this.focus, this.radius, this.wash);

  final DiarySceneSpec spec;
  final Offset focus;
  final double radius;
  final Color wash;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final s = math.max(size.width / sceneWidth, size.height / sceneHeight);
    final w = sceneWidth * s;
    final h = sceneHeight * s;
    final left = math.min(0.0, math.max(size.width - w, size.width / 2 - focus.dx * s));
    final top = math.min(0.0, math.max(size.height - h, size.height / 2 - focus.dy * s));
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(box, Radius.circular(radius)));
    _sceneFor(spec).back.paint(canvas, Rect.fromLTWH(left, top, w, h));
    canvas.drawRect(box, Paint()..color = wash.withValues(alpha: 0.18));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.spec.key != spec.key || old.focus != focus || old.wash != wash || old.radius != radius;
}
