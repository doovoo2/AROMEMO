import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_art.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/widgets/avatar_compose.dart';
import 'package:fragrance_diary/widgets/avatar_sprite.dart';
import 'package:material_ui/material_ui.dart';

/// 아바타 그림 합치기(색 바꾸기·머리 얹기·안경).
void main() {
  /// 한 가지 색으로 칠한 그림.
  RawArt flat(int w, int h, List<int> rgba) =>
      RawArt(Uint8List.fromList([for (var i = 0; i < w * h; i++) ...rgba]), w, h);

  final ramp = avatarToneArt[1].ramp;
  final skin = rgbOf([ramp[9], ramp[10], ramp[11]]); // 가운데 살색
  List<int> bytes(int rgb) => [(rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255];
  double far(List<double> a, List<double> b) => math.sqrt(
    [for (var i = 0; i < 3; i++) (a[i] - b[i]) * (a[i] - b[i])].reduce((x, y) => x + y),
  );

  ComposeJob job({
    List<int> body = const [120, 130, 140, 255],
    List<int> bodyMask = const [0, 0, 0, 255],
    List<int> head = const [0, 0, 0, 0],
    List<int> headMask = const [0, 0, 0, 255],
    DyeShift? top,
    DyeShift? hair,
    ToneShift? headTone,
    int skinTo = 1,
    List<int>? beard,
    List<int> beardMask = const [0, 0, 0, 255],
    Glasses? glasses,
  }) => ComposeJob(
    body: flat(304, 608, body),
    bodyMask: flat(304, 608, bodyMask),
    head: flat(168, 208, head),
    headMask: flat(168, 208, headMask),
    beard: beard == null ? null : flat(168, 208, beard),
    beardMask: beard == null ? null : flat(168, 208, beardMask),
    bodyTone: ToneShift(ramp, avatarToneArt[skinTo].ramp),
    headTone: headTone,
    hair: hair,
    top: top,
    glasses: glasses,
  );
  List<int> at(Uint8List px, int x, int y) => px.sublist((y * 304 + x) * 4, (y * 304 + x) * 4 + 4);

  test('Lab으로 바꿨다 되돌려도 색이 그대로다', () {
    for (final c in [0x000000, 0xFFFFFF, 0x3A353E, 0xF2C4D4, 0x9EC0DB, 0x123456]) {
      final back = bytes(rgbOf(labOf(c)));
      for (var i = 0; i < 3; i++) {
        expect(back[i], closeTo(bytes(c)[i], 1));
      }
    }
  });

  test('살도 옷도 아닌 곳은 색을 바꿔도 그대로다', () {
    final px = composeAvatar(job(top: DyeShift(labOf(0x78828C), labOf(0xF2C4D4)), skinTo: 5));
    expect(at(px, 150, 500), [120, 130, 140, 255]);
  });

  test('옷의 가운데 색은 고른 색이 되고, 어두운 주름은 어두운 채로 남는다', () {
    for (final c in avatarOutfitColors) {
      final want = labOf(c.toARGB32() & 0xFFFFFF);
      final dye = DyeShift(labOf(0x78828C), want);
      final mid = at(composeAvatar(job(bodyMask: const [0, 255, 0, 255], top: dye)), 150, 500);
      expect(far(labOf((mid[0] << 16) | (mid[1] << 8) | mid[2]), want), lessThan(3), reason: '$c');
      final fold = at(
        composeAvatar(
          job(body: const [60, 65, 70, 255], bodyMask: const [0, 255, 0, 255], top: dye),
        ),
        150,
        500,
      );
      expect(labOf((fold[0] << 16) | (fold[1] << 8) | fold[2])[0], lessThan(want[0]));
    }
  });

  test('검정 옷을 밝은 색으로 바꾸면 그늘은 옅고 윤곽선만 짙다', () {
    double shade(int from, DyeShift dye) {
      final px = at(
        composeAvatar(job(body: [...bytes(from), 255], bodyMask: const [0, 255, 0, 255], top: dye)),
        150,
        500,
      );
      return labOf((px[0] << 16) | (px[1] << 8) | px[2])[0];
    }

    for (final c in avatarOutfitColors) {
      final want = labOf(c.toARGB32() & 0xFFFFFF);
      if (want[0] < 60) continue;
      final dye = DyeShift(labOf(0x262626), want);
      expect(shade(0x131313, dye), inInclusiveRange(want[0] * 0.65, want[0] * 0.9), reason: '$c');
      expect(shade(0x050505, dye), lessThan(want[0] * 0.45), reason: '$c');
    }
  });

  test('피부 단계를 고르면 살색이 그 단계의 색이 된다', () {
    for (var t = 0; t < avatarToneArt.length; t++) {
      final px = at(
        composeAvatar(
          job(body: [...bytes(skin), 255], bodyMask: const [255, 0, 0, 255], skinTo: t),
        ),
        150,
        500,
      );
      final to = avatarToneArt[t].ramp;
      expect(
        far(labOf((px[0] << 16) | (px[1] << 8) | px[2]), [to[9], to[10], to[11]]),
        lessThan(3),
        reason: '$t',
      );
    }
  });

  test('머리카락은 옷 뒤로, 얼굴과 앞머리는 옷 앞으로 온다', () {
    const red = [255, 0, 0, 255];
    // 앞쪽 표시(R)가 없는 머리 그림은 옷에 가려지고, 있으면 옷 위에 보입니다.
    final behind = composeAvatar(job(head: red, headMask: const [0, 255, 0, 255]));
    expect(at(behind, 150, 100), [120, 130, 140, 255]);
    final front = composeAvatar(job(head: red, headMask: const [255, 255, 0, 255]));
    expect(at(front, 150, 100), red);
    // 머리 그림 바깥은 옷 그대로.
    expect(at(front, 20, 100), [120, 130, 140, 255]);
  });

  test('수염은 턱에 얹히고, 머리카락 아래로 숨고, 피부색을 바꿔도 물들지 않는다', () {
    const dark = [40, 30, 28];
    final tone = ToneShift(ramp, avatarToneArt[5].ramp);
    List<int> chin(List<int> mask, {int alpha = 255}) => at(
      composeAvatar(
        job(
          head: [...bytes(skin), 255],
          headMask: [255, ...mask, 255],
          headTone: tone,
          beard: [...dark, alpha],
        ),
      ),
      150,
      100,
    );
    expect(chin(const [0, 255]), [...dark, 255]);
    // 세기가 0인 곳과 머리카락이 덮은 곳은 수염이 없을 때와 같습니다.
    final bare = at(
      composeAvatar(
        job(head: [...bytes(skin), 255], headMask: const [255, 0, 255, 255], headTone: tone),
      ),
      150,
      100,
    );
    expect(chin(const [0, 255], alpha: 0), bare);
    expect(chin(const [255, 0]), [...bytes(skin), 255]);
  });

  test('안경테는 고른 색으로 그려진다', () {
    const eyes = [140.0, 114.0, 186.0, 114.0];
    double red(int color, GlassesShape shape) {
      final px = composeAvatar(
        job(
          head: [...bytes(skin), 255],
          headMask: const [255, 0, 255, 255],
          glasses: Glasses(eyes, shape: shape, color: color),
        ),
      );
      var sum = 0.0;
      for (var i = 0; i < px.length; i += 4) {
        sum += px[i];
      }
      return sum;
    }

    for (final shape in glassesShapes.values) {
      expect(red(0x2B282B, shape), lessThan(red(0xCDB79E, shape)));
    }
  });

  test('안경은 얼굴 위에 그려지고 머리카락 아래로 숨는다', () {
    const eyes = [140.0, 114.0, 186.0, 114.0];
    int changed(List<int> mask) {
      ComposeJob of(Glasses? g) =>
          job(head: [...bytes(skin), 255], headMask: [255, ...mask, 255], glasses: g);
      final plain = composeAvatar(of(null));
      final worn = composeAvatar(
        of(Glasses(eyes, shape: glassesShapes['round_metal']!, color: 0x9A7745)),
      );
      var n = 0;
      for (var i = 0; i < plain.length; i += 4) {
        if ((plain[i] - worn[i]).abs() > 20) n++;
      }
      return n;
    }

    expect(changed(const [0, 255]), greaterThan(80));
    expect(changed(const [255, 0]), 0);
  });

  testWidgets('실제 그림으로 세 크기 모두 머리·얼굴·옷·신발이 그려진다', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final width in const [150.0, 420.0, 600.0]) {
      await tester.binding.setSurfaceSize(Size(width, width * 2));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      await tester.runAsync(() async {
        const avatar = Avatar(skinTone: 4, hairColor: 3, topColor: 2, glassesId: 'round_metal');
        await AvatarSprite.precache(avatar, width: width, dpr: 1);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: key,
              child: const AvatarSprite(avatar: avatar),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage();
        final data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
        int alphaAt(double x, double y) => data.getUint8(
          ((y / 200 * image.height).floor() * image.width + (x / 100 * image.width).floor()) * 4 +
              3,
        );
        // 정수리 · 얼굴 · 가슴 · 허벅지
        for (final (x, y) in const [(50.0, 8.0), (50.0, 21.0), (50.0, 55.0), (45.0, 110.0)]) {
          expect(alphaAt(x, y), greaterThan(240), reason: '$width ($x, $y)');
        }
        expect(alphaAt(4, 60), 0);
      });
    }
  });

  testWidgets('옷 색을 바꾸면 그 옷만 빠짐없이 물들고 안에 입은 옷은 그대로다', (tester) async {
    // 그림 점(608×1216)에서 물들어야 하는 곳과 그대로여야 하는 곳.
    const cases = [
      // 코트: 깃 안쪽과 다리 사이로 보이는 안감까지 물들고, 터틀넥 끝과 가운데는 그대로.
      ('m_charcoal_coat', 1, [(334, 262), (250, 235), (303, 715)], [(266, 184), (300, 300)]),
      // 가디건: 몸판은 물들고, 흰 티셔츠의 허리 끝과 앞섶 옆은 그대로.
      ('w_cardigan_jeans', 9, [(200, 330), (400, 330)], [(245, 407), (261, 229)]),
      // 야구점퍼: 목깃 줄무늬 끝까지 물들고, 소매는 그대로.
      ('m_varsity', 1, [(350, 194)], [(130, 400)]),
    ];
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.binding.setSurfaceSize(const Size(608, 1216));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final (look, color, dyed, kept) in cases) {
      final base = StarterLook.all
          .firstWhere((s) => s.lookId[0] == look[0])
          .applyTo(const Avatar());
      final shots = <ByteData>[];
      for (final top in [null, color]) {
        final avatar = base.copyWith(lookId: look, topColor: top);
        final key = GlobalKey();
        await tester.runAsync(() async {
          await AvatarSprite.precache(avatar, width: 608, dpr: 1);
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: RepaintBoundary(
                key: key,
                child: AvatarSprite(avatar: avatar),
              ),
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
              .toImage();
          expect((image.width, image.height), (608, 1216));
          shots.add((await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!);
        });
      }
      double change((int, int) p) {
        final i = (p.$2 * 608 + p.$1) * 4;
        List<double> lab(ByteData d) =>
            labOf((d.getUint8(i) << 16) | (d.getUint8(i + 1) << 8) | d.getUint8(i + 2));
        return far(lab(shots[0]), lab(shots[1]));
      }

      for (final p in dyed) {
        expect(change(p), greaterThan(20), reason: '$look $p는 물들어야 합니다');
      }
      for (final p in kept) {
        expect(change(p), lessThan(3), reason: '$look $p는 그대로여야 합니다');
      }
    }
  });
}
