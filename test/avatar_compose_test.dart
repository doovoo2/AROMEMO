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
    List<int>? hat,
    List<int> hatMask = const [255, 0, 0, 255],
    DyeShift? hatDye,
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
    hat: hat == null ? null : flat(168, 208, hat),
    hatMask: hat == null ? null : flat(168, 208, hatMask),
    hatDye: hatDye,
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

  test('모자 바로 아래 이마의 광택은 살색으로 가라앉고, 볼의 광택과 눈썹은 그대로다', () {
    const w = 168, h = 208, face = [200, 150, 120, 255], shine = [250, 235, 225, 255];
    final head = flat(w, h, face), hat = flat(w, h, const [0, 0, 0, 0]);
    final hatMask = flat(w, h, const [0, 0, 0, 255]);
    void fill(RawArt art, int top, int bottom, int left, int right, List<int> c) {
      for (var y = top; y < bottom; y++) {
        for (var x = left; x < right; x++) {
          art.rgba.setAll((y * w + x) * 4, c);
        }
      }
    }

    // 40줄까지 모자, 46줄까지 옅은 그늘. 이마(41~48줄)와 볼(80~90줄)에 광택, 49줄에 눈썹.
    fill(hat, 0, 40, 0, w, const [30, 60, 160, 255]);
    fill(hatMask, 0, 40, 0, w, const [255, 0, 0, 255]);
    fill(hat, 40, 46, 0, w, const [70, 40, 38, 20]);
    fill(head, 41, 48, 70, 100, shine);
    fill(head, 80, 90, 110, 130, shine);
    fill(head, 49, 51, 70, 100, const [60, 40, 30, 255]);
    final out = composeAvatar(
      ComposeJob(
        body: flat(304, 608, const [0, 0, 0, 0]),
        bodyMask: flat(304, 608, const [0, 0, 0, 255]),
        head: head,
        headMask: flat(w, h, const [255, 0, 255, 255]),
        bodyTone: ToneShift(ramp, ramp),
        hat: hat,
        hatMask: hatMask,
      ),
    );
    const left = avatarHeadLeft ~/ 2;
    expect(at(out, left + 85, 43)[2], lessThan(165)); // 광택은 225, 살은 120
    expect(at(out, left + 85, 43)[2], greaterThan(110));
    expect(at(out, left + 120, 85), shine);
    expect(at(out, left + 85, 50), const [60, 40, 30, 255]);
    expect(at(out, left + 20, 100), face);
  });

  test('모자는 머리와 옷을 덮고 고른 색으로 물들며, 그늘은 머리에만 지고, 속으로 들어간 머리는 안 보인다', () {
    const blue = [108, 141, 186, 255], hair = [90, 60, 40, 255];
    final lab = labOf(0x6C8DBA);
    // 머리 틀 안의 한 점(150, 100).
    List<int> put(ComposeJob j) => at(composeAvatar(j), 150, 100);
    // 모자 천은 머리카락과 옷보다 앞에 있다.
    expect(put(job(head: hair, headMask: const [0, 255, 0, 255], hat: blue)), blue);
    expect(put(job(hat: blue)), blue);
    final pink = put(job(hat: blue, hatDye: DyeShift(lab, labOf(0xD88FA8))));
    expect(far(labOf((pink[0] << 16) | (pink[1] << 8) | pink[2]), labOf(0xD88FA8)), lessThan(3));
    // 그늘(R이 0)은 머리를 어둡게만 하고, 머리가 없는 곳의 옷에는 지지 않는다.
    const shade = [70, 40, 38, 77], off = [0, 0, 0, 255];
    final face = put(
      job(
        head: const [240, 200, 170, 255],
        headMask: const [255, 0, 0, 255],
        hat: shade,
        hatMask: off,
      ),
    );
    expect(face[0], closeTo(240 + (70 - 240) * 77 / 255, 1));
    expect(put(job(hat: shade, hatMask: off)), [120, 130, 140, 255]);
    // 모자 속으로 들어간 머리(G)는 지워지고 뒤의 옷이 보인다.
    expect(
      put(
        job(
          head: hair,
          headMask: const [255, 255, 0, 255],
          hat: const [0, 0, 0, 0],
          hatMask: const [0, 255, 0, 255],
        ),
      ),
      [120, 130, 140, 255],
    );
    // 같은 자리라도 귀는 머리카락이 아니므로 지우지 않는다.
    const ear = [240, 200, 170, 255];
    expect(
      put(
        job(
          head: ear,
          headMask: const [255, 0, 255, 255],
          hat: const [0, 0, 0, 0],
          hatMask: const [0, 255, 0, 255],
        ),
      ),
      ear,
    );
    // 모자 옆면이 귀와 겹치면 귀가 앞에 보인다. 그 자리의 머리카락은 모자에 가린다(12-31 사용자).
    const front = [0, 255, 255, 255];
    expect(put(job(head: ear, headMask: const [255, 0, 255, 255], hat: blue, hatMask: front)), ear);
    expect(
      put(job(head: hair, headMask: const [255, 255, 0, 255], hat: blue, hatMask: front)),
      blue,
    );
    // 천의 가장자리가 반쯤 비치는 곳에서도 뒤의 머리카락이 이어져, 바탕이 새어 보이지 않는다.
    const edge = [80, 100, 130, 128];
    final seam = put(
      job(head: hair, headMask: const [255, 255, 0, 255], hat: edge, hatMask: front),
    );
    expect(seam[3], 255);
    expect(seam[2], inExclusiveRange(hair[2], blue[2]));
  });

  test('버킷햇의 챙 안쪽은 얼굴과 머리 뒤에 놓이고, 머리에는 그늘만 진다', () {
    const blue = [80, 100, 130, 255], inner = [102, 0, 255, 255]; // R = 그늘의 세기
    List<int> put(ComposeJob j) => at(composeAvatar(j), 150, 100);
    final face = put(
      job(
        head: const [240, 200, 170, 255],
        headMask: const [255, 0, 0, 255],
        hat: blue,
        hatMask: inner,
      ),
    );
    expect(face[0], closeTo(240 + (70 - 240) * 102 / 255, 1));
    // 머리가 없는 곳에서는 천이 보이고 옷을 가린다.
    expect(put(job(hat: blue, hatMask: inner)), blue);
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
