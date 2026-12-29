import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_art.dart';
import 'package:fragrance_diary/data/avatar_legacy.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';
import 'package:fragrance_diary/widgets/avatar_sprite.dart';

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
    test('저장본이 그대로 읽히고, 모르는 값이 있어도 그릴 수 있는 모습이 나온다', () {
      const a = Avatar(
        nickname: '향기',
        male: true,
        lookId: 'm_navy_suit',
        topColor: 3,
        faceId: 'soft',
        hairId: 'two_block',
        skinTone: 4,
        hairColor: 7,
        beardId: 'goatee',
        glassesId: 'round_metal',
        glassesColor: 3,
      );
      expect(Avatar.fromJson(a.toJson()), a);
      final odd = Avatar.fromJson({
        ...a.toJson(),
        'wc_style_id': 'nope',
        'doll_face': 'nope',
        'wc_hair_id': 'nope',
        'skin_tone': 99,
        'hair_color': -3,
        'top_color': 99,
        'beard': 'nope',
        'doll_glasses': 'nope',
        'glasses_color': 99,
      });
      final spec = AvatarSpec.of(odd);
      expect(AvatarLook.of(odd).male, isTrue);
      expect(avatarHeadArt, contains(spec.head));
      expect(spec.skin, avatarSkinTones.length - 1);
      expect(spec.beard, isNull);
      expect(spec.glasses, isNull);
      expect(AvatarSpec.of(odd.copyWith(glassesId: 'round_metal')).frameColor, 5);

      // 수염·안경테 색이 없던 때의 저장본은 수염 없음, 처음 테 색으로 읽힙니다.
      final old = a.toJson()
        ..remove('beard')
        ..remove('glasses_color');
      expect(Avatar.fromJson(old).beardId, isNull);
      expect(Avatar.fromJson(old).glassesColor, 0);
    });

    test('수염은 남성 얼굴의 앞모습에만, 테 색은 안경을 썼을 때만 붙는다', () {
      const man = Avatar(
        male: true,
        lookId: 'm_navy_suit',
        faceId: 'sharp',
        beardId: 'full',
        glassesId: 'round_metal',
        glassesColor: 2,
      );
      expect(AvatarSpec.of(man).beard, 'sharp__full');
      expect(AvatarSpec.of(man).frameColor, 2);
      expect(AvatarSpec.of(man, BodyView.back).beard, isNull);
      expect(AvatarSpec.of(man, BodyView.back).frameColor, isNull);
      expect(AvatarSpec.of(man.copyWith(glassesId: 'square_acetate')).frameColor, 2);
      expect(AvatarSpec.of(man.copyWith(glassesId: null)).frameColor, isNull);
      expect(AvatarSpec.of(man.copyWith(male: false, lookId: 'w_trench')).beard, isNull);
      // 다른 수염·다른 테 색은 다른 그림입니다.
      expect(AvatarSpec.of(man.copyWith(beardId: null)), isNot(AvatarSpec.of(man)));
      expect(AvatarSpec.of(man.copyWith(glassesColor: 1)), isNot(AvatarSpec.of(man)));
    });

    test('예전 그림체(도트·시그니처·종이인형)로 저장된 아바타도 성별과 색을 지켜 나온다', () {
      for (final style in ['pixel', 'preset', 'watercolor', null]) {
        for (final (who, look) in [
          ('masculine', null),
          ('feminine', null),
          ('neutral', null),
          ('masculine', 'male_cas_cargo'),
          ('feminine', 'gst_tweed_lav'),
        ]) {
          final old = Avatar.fromJson({
            'nickname': '예전',
            'avatar_style': ?style,
            'preset': style == 'pixel' ? 'custom' : 'honeyBob',
            'silhouette': who,
            'build': 'sturdy',
            'skin_tone': 4,
            'hair': 'buzz',
            'hair_color': 3,
            'outfit': 'gorpcore',
            'wc_style_id': ?look,
            'top_color': 5,
            'bottom_color': 6,
            'accessories': ['beret', 'scarf'],
          });
          expect(old.nickname, '예전');
          final spec = AvatarSpec.of(old);
          expect(avatarOutfitArt, contains(spec.look), reason: '$who $look');
          expect(AvatarLook.of(old).male, who == 'masculine', reason: '$who $look → ${spec.look}');
          expect(spec.skin, 4);
          expect(spec.hairColor, anyOf(3, isNull));
          expect(Avatar.fromJson(old.toJson()), old);
        }
      }
    });

    test('종이인형 아바타의 옷 이름은 모두 성별이 같은 지금 옷으로 이어진다', () {
      for (final MapEntry(key: look, value: names) in legacyLooks.entries) {
        final now = AvatarLook.planned.where((l) => l.id == look);
        expect(now, hasLength(1), reason: look);
        for (final old in names.split(' ')) {
          expect(lookIdFromLegacy(old), look);
          expect(AvatarLook.of(Avatar(lookId: old)).category.isMale, now.single.male, reason: old);
        }
      }
    });

    test('뿌림 점은 그림 안에 있고 서로 겹치지 않는다', () {
      for (final male in [false, true]) {
        final g = AvatarGeometry.of(Avatar(male: male));
        final front = [
          for (final p in BodyPart.values)
            if (p.view == BodyView.front) g.anchorOf(p),
        ];
        for (var i = 0; i < front.length; i++) {
          expect(AvatarViewport.full.contains(front[i]), isTrue);
          expect(AvatarViewport.upper.contains(front[i]), isTrue);
          for (var j = i + 1; j < front.length; j++) {
            // 상반신 그림이 전보다 커서(폭 100 → 76), 화면에서의 거리는 전의 9와 같습니다.
            expect(
              (front[i] - front[j]).distance,
              greaterThanOrEqualTo(7.2),
              reason: '$male $i-$j',
            );
          }
        }
      }
    });
  });
}
