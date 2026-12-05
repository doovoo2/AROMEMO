import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/pixel/avatar_sprite.dart';
import 'package:fragrance_diary/pixel/pixel_raster.dart';

import 'support/png.dart';

/// PIXEL_SHEET_DIR 환경 변수를 주면 검수용 PNG 모음을 그 폴더에 씁니다.
final _sheetDir = Platform.environment['PIXEL_SHEET_DIR'];

Avatar _variant(AvatarOutfit outfit, int i) => Avatar(
  hair: HairStyle.values[i % HairStyle.values.length],
  outfit: outfit,
  silhouette: outfit.silhouette,
  skinTone: i % avatarSkinTones.length,
  hairColor: (i * 3) % avatarHairColors.length,
  topColor: (i * 3 + 1) % avatarOutfitColors.length,
  bottomColor: (i * 7 + 2) % avatarOutfitColors.length,
);

/// 한 줄에서 불투명한 칸의 가장 왼쪽~오른쪽 폭.
int _rowSpan(PixelImage img, int y) {
  var lo = img.width;
  var hi = -1;
  for (var x = 0; x < img.width; x++) {
    if (img.pixels[y * img.width + x] >>> 24 == 0) continue;
    if (x < lo) lo = x;
    hi = x;
  }
  return hi < 0 ? 0 : hi - lo + 1;
}

void main() {
  group('도트 아바타(택틱스)', () {
    test('의상 45종 × 체형 3종 × 앞뒤, 헤어 10종 × 실루엣 3종 × 앞뒤 모두 그림이 비어 있지 않다', () {
      void check(Avatar a, BodyView view) {
        final img = buildAvatarSprite(a, view);
        expect(img.width, (100 * avatarPixelUnit).round());
        expect(img.height, (200 * avatarPixelUnit).round());
        expect(
          img.opaqueCount,
          greaterThan(img.width * img.height ~/ 6),
          reason: '${a.silhouette} ${a.hair} ${a.outfit} $view',
        );
      }

      for (final outfit in AvatarOutfit.values) {
        for (final build in AvatarBuild.values) {
          for (final view in const [BodyView.front, BodyView.back]) {
            check(Avatar(silhouette: outfit.silhouette, outfit: outfit, build: build), view);
          }
        }
      }
      for (final hair in HairStyle.values) {
        for (final s in AvatarSilhouette.values) {
          for (final view in const [BodyView.front, BodyView.back]) {
            check(Avatar(silhouette: s, outfit: AvatarOutfit.of(s)[hair.index], hair: hair), view);
          }
        }
      }
    });

    test('실루엣마다 의상 15가지가 모두 다른 그림이다', () {
      for (final s in AvatarSilhouette.values) {
        final outfits = AvatarOutfit.of(s);
        expect(outfits, hasLength(15));
        final seen = <String>{};
        for (final o in outfits) {
          expect(o.silhouette, s);
          final a = Avatar(silhouette: s, outfit: o);
          for (final view in const [BodyView.front, BodyView.back]) {
            final px = buildAvatarSprite(a, view).pixels.join(',');
            expect(seen.add(px), isTrue, reason: '$o $view 그림이 다른 의상과 같아요');
          }
        }
      }
    });

    test('남성형은 어깨가 넓고, 여성형은 어깨보다 골반이 넓다', () {
      final fem = AvatarGeometry.of(const Avatar(silhouette: AvatarSilhouette.feminine));
      final neu = AvatarGeometry.of(const Avatar(silhouette: AvatarSilhouette.neutral));
      final masc = AvatarGeometry.of(const Avatar(silhouette: AvatarSilhouette.masculine));
      expect(masc.shoulderHalf - fem.shoulderHalf, greaterThanOrEqualTo(5));
      expect(neu.shoulderHalf, inExclusiveRange(fem.shoulderHalf, masc.shoulderHalf));
      expect(fem.hipHalf, greaterThan(fem.shoulderHalf));
      expect(masc.shoulderHalf, greaterThan(masc.hipHalf));
      expect(masc.legX, greaterThan(fem.legX));

      // 그림에서도: 같은 옷 자리(바지 차림)로 어깨 줄 폭을 잽니다.
      int shoulders(AvatarSilhouette s) {
        final a = Avatar(silhouette: s, outfit: AvatarOutfit.of(s)[1], hair: HairStyle.short);
        final img = buildAvatarSprite(a, BodyView.front);
        return _rowSpan(img, (80 * avatarPixelUnit).round());
      }

      expect(
        shoulders(AvatarSilhouette.masculine),
        greaterThan(shoulders(AvatarSilhouette.feminine) + 3),
      );
    });

    test('같은 아바타는 늘 같은 그림이고, 그림과 상관없는 이름은 캐시 키에 들어가지 않는다', () {
      const a = Avatar(hair: HairStyle.ponytail);
      expect(
        buildAvatarSprite(a, BodyView.front).pixels,
        buildAvatarSprite(a, BodyView.front).pixels,
      );
      expect(
        avatarSpriteKey(a, BodyView.front),
        avatarSpriteKey(a.copyWith(nickname: '다른 이름'), BodyView.front),
      );
      expect(avatarSpriteKey(a, BodyView.front), isNot(avatarSpriteKey(a, BodyView.back)));
    });

    test('검수용 PNG 모음 쓰기', () {
      final dir = Directory(_sheetDir!)..createSync(recursive: true);
      for (final s in AvatarSilhouette.values) {
        final outfits = AvatarOutfit.of(s);
        for (final view in const [BodyView.front, BodyView.back]) {
          final sprites = [
            for (var i = 0; i < outfits.length; i++)
              buildAvatarSprite(_variant(outfits[i], i), view),
          ];
          File('${dir.path}/outfits_${s.name}_${view.name}.png')
              .writeAsBytesSync(encodePng(contactSheet(sprites, 5), scale: 4));
        }
      }
      // 실루엣 비교: 같은 머리·색·자리 의상으로 체형 3종씩.
      final compare = [
        for (final s in AvatarSilhouette.values)
          for (final b in AvatarBuild.values)
            buildAvatarSprite(
              Avatar(
                silhouette: s,
                build: b,
                outfit: AvatarOutfit.of(s)[1],
                hair: HairStyle.short,
                topColor: 3,
                bottomColor: 6,
              ),
              BodyView.front,
            ),
      ];
      File('${dir.path}/silhouettes.png')
          .writeAsBytesSync(encodePng(contactSheet(compare, 3), scale: 4));
      File('${dir.path}/ground.png').writeAsBytesSync(
        encodePng(
          contactSheet([
            buildAvatarGround(),
            buildAvatarSprite(_variant(AvatarOutfit.suit, 2), BodyView.front),
          ], 2),
          scale: 4,
        ),
      );
      expect(PixelImage(1, 1).opaqueCount, 0);
    }, skip: _sheetDir == null);
  });
}
