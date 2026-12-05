import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/pixel/avatar_sprite.dart';
import 'package:fragrance_diary/pixel/diary_scene.dart';
import 'package:fragrance_diary/pixel/pixel_raster.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';

import 'support/png.dart';

final _sheetDir = Platform.environment['PIXEL_SHEET_DIR'];

/// 검수용: 배경 → 아바타(빛 색 곱하기) → 전경을 한 장으로 합칩니다.
PixelImage _compose(DiarySceneSpec spec, Avatar avatar) {
  final layers = buildDiaryScene(spec);
  const d = sceneDensity;
  final out = PixelImage(layers.back.width, layers.back.height);
  out.pixels.setAll(0, layers.back.pixels);
  final sprite = buildAvatarSprite(avatar, BodyView.front);
  final ox = (sceneAvatarLeft * d).round();
  final oy = (sceneAvatarTop * d).round();
  for (var y = 0; y < sprite.height; y++) {
    for (var x = 0; x < sprite.width; x++) {
      final c = sprite.get(x, y);
      if (c >>> 24 == 0) continue;
      out.blend(ox + x, oy + y, multiplyArgb(c, layers.avatarTint, 1), (c >>> 24) / 255);
    }
  }
  for (var i = 0; i < out.pixels.length; i++) {
    final c = layers.front.pixels[i];
    if (c >>> 24 != 0) out.blend(i % out.width, i ~/ out.width, c | 0xFF000000, (c >>> 24) / 255);
  }
  return out;
}

void main() {
  group('장소 해시태그', () {
    test('장소 프리셋과 직접 쓴 태그를 장면으로 바꾸고, 없으면 내 방', () {
      expect(DiaryPlace.fromTags(const []), DiaryPlace.myRoom);
      expect(DiaryPlace.fromTags(const ['설레임', '데이트']), DiaryPlace.myRoom);
      expect(DiaryPlace.fromTags(const ['카페']), DiaryPlace.cafe);
      expect(DiaryPlace.fromTags(const ['#회사·학교']), DiaryPlace.office);
      expect(DiaryPlace.fromTags(const ['행복함', '야구장']), DiaryPlace.stadium);
      expect(DiaryPlace.fromTags(const ['제주바다여행']), DiaryPlace.sea);
      expect(DiaryPlace.fromTags(const ['바닷가 카페']), DiaryPlace.sea);
      expect(DiaryPlace.fromTags(const ['미술관 데이트']), DiaryPlace.gallery);
      expect(DiaryPlace.fromTags(const ['집']), DiaryPlace.myRoom);
      // 목적 프리셋 '출근·업무'는 장소가 아니라 건너뜁니다.
      expect(DiaryPlace.fromTags(const ['출근·업무']), DiaryPlace.myRoom);
      expect(DiaryPlace.fromTags(const ['필라테스 끝']), DiaryPlace.gym);
      expect(DiaryPlace.fromTags(const ['반신욕']), DiaryPlace.bathroom);
    });

    test('장소 태그가 없으면 "언제?"에 맞는 배경, 장소 태그가 있으면 태그가 먼저', () {
      expect(DiaryPlace.forOccasion(Occasion.bedtime), DiaryPlace.bedroom);
      expect(DiaryPlace.forOccasion(Occasion.afterShower), DiaryPlace.bathroom);
      expect(DiaryPlace.forOccasion(Occasion.afterWorkout), DiaryPlace.gym);
      expect(DiaryPlace.forOccasion(Occasion.beforeWork), DiaryPlace.entrance);
      expect(DiaryPlace.forOccasion(Occasion.goingOut), DiaryPlace.dressRoom);
      expect(DiaryPlace.forOccasion(Occasion.beforeDate), DiaryPlace.vanity);
      expect(DiaryPlace.forOccasion(Occasion.custom), DiaryPlace.myRoom);
      expect(DiaryPlace.fromTags(const [], occasion: Occasion.afterShower), DiaryPlace.bathroom);
      expect(DiaryPlace.fromTags(const ['설레임'], occasion: Occasion.bedtime), DiaryPlace.bedroom);
      expect(DiaryPlace.fromTags(const ['카페'], occasion: Occasion.bedtime), DiaryPlace.cafe);
      // 모든 "언제?"가 서로 다른 배경을 가집니다.
      final places = {for (final o in Occasion.values) DiaryPlace.forOccasion(o)};
      expect(places, hasLength(Occasion.values.length));
    });

    test('시간대와 계절', () {
      expect(DayPhase.of(DateTime(2026, 5, 1, 7)), DayPhase.morning);
      expect(DayPhase.of(DateTime(2026, 5, 1, 13)), DayPhase.day);
      expect(DayPhase.of(DateTime(2026, 5, 1, 18, 30)), DayPhase.evening);
      expect(DayPhase.of(DateTime(2026, 5, 1, 23)), DayPhase.night);
      expect(DayPhase.of(DateTime(2026, 5, 1, 2)), DayPhase.night);
      expect(Season.of(DateTime(2026, 4, 2)), Season.spring);
      expect(Season.of(DateTime(2026, 12, 24)), Season.winter);
      expect(Season.of(DateTime(2026, 7, 2), hint: '단풍 구경'), Season.autumn);
    });
  });

  group('아바타 저장', () {
    test('저장본이 그대로 읽히고, 예전 의상 이름은 실루엣에 맞는 새 의상으로 바뀐다', () {
      const a = Avatar(
        nickname: '향기',
        silhouette: AvatarSilhouette.masculine,
        outfit: AvatarOutfit.gorpcore,
      );
      expect(Avatar.fromJson(a.toJson()), a);
      // 예전(업데이트 3) 저장본: 그림체 값이 있고 의상은 3종 중 하나.
      final legacy = Map<String, dynamic>.of(a.toJson())
        ..['style'] = 'illustration'
        ..['silhouette'] = 'feminine'
        ..['outfit'] = 'onePiece';
      expect(Avatar.fromJson(legacy).outfit, AvatarOutfit.puffDress);
      legacy['silhouette'] = 'masculine';
      legacy['outfit'] = 'knitPants';
      expect(Avatar.fromJson(legacy).outfit, AvatarOutfit.cableKnit);
      // 업데이트 4의 판타지 의상은 실루엣 안 같은 순번의 새 의상으로.
      legacy['outfit'] = 'mageCoat';
      expect(Avatar.fromJson(legacy).outfit, AvatarOutfit.denimJacket);
      legacy['outfit'] = 'petalRobe';
      expect(Avatar.fromJson(legacy).outfit, AvatarOutfit.shirtSlacks);
      legacy['silhouette'] = 'neutral';
      legacy['outfit'] = 'seer';
      expect(Avatar.fromJson(legacy).outfit, AvatarOutfit.longPadding);
      legacy['outfit'] = 'nope';
      expect(Avatar.fromJson(legacy).outfit, AvatarOutfit.hoodieWide);
    });

    test('실루엣을 바꾸면 의상도 같은 자리의 그 실루엣 의상으로', () {
      expect(
        AvatarOutfit.athleisure.forSilhouette(AvatarSilhouette.masculine),
        AvatarOutfit.leatherJacket,
      );
      expect(
        AvatarOutfit.sweatJeans.forSilhouette(AvatarSilhouette.neutral),
        AvatarOutfit.graphicCargo,
      );
      expect(
        AvatarOutfit.blokecore.forSilhouette(AvatarSilhouette.neutral),
        AvatarOutfit.blokecore,
      );
      expect(AvatarOutfit.values, hasLength(45));
    });

    test('꼬마 체형의 뿌림 점은 좌우 대칭이고 서로 겹치지 않는다', () {
      for (final s in AvatarSilhouette.values) {
        final g = AvatarGeometry.of(Avatar(silhouette: s));
        final front = [
          for (final p in BodyPart.values)
            if (p.view == BodyView.front) g.anchorOf(p),
        ];
        for (var i = 0; i < front.length; i++) {
          expect(AvatarViewport.full.contains(front[i]), isTrue);
          for (var j = i + 1; j < front.length; j++) {
            expect((front[i] - front[j]).distance, greaterThanOrEqualTo(9), reason: '$s $i-$j');
          }
        }
        expect(g.anchorOf(BodyPart.wristL).dx + g.anchorOf(BodyPart.wristR).dx, closeTo(100, 0.01));
      }
    });
  });

  group('다이어리 장면', () {
    test('장소 21곳 × 시간대 4 모두 비어 있지 않은 그림', () {
      expect(DiaryPlace.values, hasLength(21));
      for (final place in DiaryPlace.values) {
        for (final phase in DayPhase.values) {
          final layers = buildDiaryScene(
            DiarySceneSpec(
              place: place,
              phase: phase,
              season: Season.values[(place.index + phase.index) % 4],
              perfume: 0xFFE8A0B4,
              sparkles: const [(200.0, 110.0)],
            ),
          );
          expect(layers.back.width, 192);
          expect(layers.back.height, 120);
          expect(layers.front.width, 192);
          expect(layers.back.opaqueCount, 192 * 120, reason: '$place $phase 배경은 빈칸이 없어야 해요');
          expect(layers.front.opaqueCount, greaterThan(0), reason: '$place $phase');
        }
      }
    });

    test('검수용 장면 PNG 쓰기', () {
      final dir = Directory(_sheetDir!)..createSync(recursive: true);
      for (final s in AvatarSilhouette.values) {
        final avatar = Avatar(
          silhouette: s,
          outfit: AvatarOutfit.of(s)[s.index * 3],
          hair: HairStyle.values[s.index * 3],
          topColor: 3,
          bottomColor: 6,
        );
        final places = [
          for (final place in DiaryPlace.values)
            _compose(
              DiarySceneSpec(
                place: place,
                phase: DayPhase.values[place.index % 4],
                season: Season.values[place.index % 4],
                perfume: 0xFFE8A0B4,
                sparkles: const [(200.0, 100.0), (186.0, 128.0)],
              ),
              avatar,
            ),
        ];
        File('${dir.path}/scenes_${s.name}.png')
            .writeAsBytesSync(encodePng(contactSheet(places, 3), scale: 3));
      }
      const avatar = Avatar(hair: HairStyle.long, topColor: 3, bottomColor: 6);
      final phases = [
        for (final place in [DiaryPlace.myRoom, DiaryPlace.park])
          for (final phase in DayPhase.values)
            _compose(
              DiarySceneSpec(
                place: place,
                phase: phase,
                season: Season.values[phase.index],
                perfume: 0xFF9EC0DB,
              ),
              avatar,
            ),
      ];
      File('${dir.path}/phases.png').writeAsBytesSync(encodePng(contactSheet(phases, 4), scale: 2));
    }, skip: _sheetDir == null);
  });
}
