import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/paper_doll_manifest.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';
import 'package:fragrance_diary/widgets/paper_doll_avatar.dart';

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

    test('시간대', () {
      expect(DayPhase.of(DateTime(2026, 5, 1, 7)), DayPhase.morning);
      expect(DayPhase.of(DateTime(2026, 5, 1, 13)), DayPhase.day);
      expect(DayPhase.of(DateTime(2026, 5, 1, 18, 30)), DayPhase.evening);
      expect(DayPhase.of(DateTime(2026, 5, 1, 23)), DayPhase.night);
      expect(DayPhase.of(DateTime(2026, 5, 1, 2)), DayPhase.night);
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

    test('도트·시그니처 그림체로 저장된 예전 아바타도 종이인형으로 나온다', () {
      for (final style in ['pixel', 'preset', 'watercolor', null]) {
        for (final outfit in AvatarOutfit.values) {
          final old = Avatar.fromJson({
            'nickname': '예전',
            'avatar_style': ?style,
            'preset': style == 'pixel' ? 'custom' : 'honeyBob',
            'silhouette': outfit.silhouette.name,
            'build': 'sturdy',
            'skin_tone': 4,
            'hair': 'buzz',
            'hair_color': 3,
            'outfit': outfit.name,
            'top_color': 5,
            'bottom_color': 6,
            'accessories': ['beret', 'scarf'],
          });
          expect(old.nickname, '예전');
          expect(old.outfit, outfit);
          final spec = PaperDollSpec.of(old, BodyView.front);
          expect(dollGarments, contains(spec.garment), reason: outfit.name);
          expect(
            spec.male,
            outfit.silhouette == AvatarSilhouette.masculine,
            reason: '${outfit.name} → ${spec.garment}',
          );
          expect(spec.skin, avatarSkinTones[4]);
          expect(spec.hairColor, avatarHairColors[3]);
          // 다시 저장하면 예전 버전 앱도 종이인형으로 읽습니다.
          expect(old.toJson()['avatar_style'], 'watercolor');
          expect(Avatar.fromJson(old.toJson()), old);
        }
      }
    });

    test('뿌림 점은 좌우 대칭이고 서로 겹치지 않는다', () {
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
}
