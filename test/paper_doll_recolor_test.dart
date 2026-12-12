import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/widgets/paper_doll_avatar.dart';
import 'package:material_ui/material_ui.dart';

/// 색을 미리 계산해 두는 방식으로 바꾸기 전의 픽셀별 계산(결과가 같아야 하는 기준).
Uint8List _perPixel(Uint8List s, Color c, double m) {
  final lift = 0.35 + 0.5 * (0.3 * c.r + 0.59 * c.g + 0.11 * c.b);
  final out = Uint8List(s.length);
  for (var i = 0; i < s.length; i += 4) {
    final a = s[i + 3];
    if (a == 0) continue;
    final g = s[i] / 255;
    int px(double ch) {
      final v = g <= m ? ch * (g / m) : ch + (1 - ch) * math.min(1.0, (g - m) / (1 - m)) * lift;
      return (v * (a / 255) * 255).round().clamp(0, 255);
    }

    out[i] = px(c.r);
    out[i + 1] = px(c.g);
    out[i + 2] = px(c.b);
    out[i + 3] = a;
  }
  return out;
}

void main() {
  test('빠른 색 바꾸기가 픽셀별 계산과 같은 결과를 낸다', () {
    final px = Uint8List(256 * 256 * 4);
    for (var i = 0; i < 256 * 256; i++) {
      px[i * 4] = i & 255; // 모든 명도 × 모든 알파
      px[i * 4 + 3] = i >> 8;
    }
    for (final (color, mid) in const [
      (Color(0xFF1E1A18), 0.31),
      (Color(0xFFC8A26B), 0.62),
      (Color(0xFFFFFFFF), 0.5),
    ]) {
      expect(recolorLayer(px, color, mid: mid), _perPixel(px, color, mid));
    }
  });

  testWidgets('큰 아바타(다른 스레드에서 물들임)도 모든 부위가 그려진다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(300, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.runAsync(() async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: key,
            child: const PaperDollSprite(
              avatar: Avatar(wcStyleId: defaultWcStyleId),
              view: BodyView.front,
              width: 300,
              height: 600,
            ),
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
      }
      final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
          .toImage();
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
      int alphaAt(double x, double y) => data.getUint8(
        ((y * image.height).floor() * image.width + (x * image.width).floor()) * 4 + 3,
      );
      // 머리 위(머리카락) · 얼굴 · 몸통(의상)
      for (final (x, y) in const [(0.5, 0.075), (0.5, 0.14), (0.5, 0.3)]) {
        expect(alphaAt(x, y), greaterThan(200), reason: '$x, $y');
      }
    });
    await tester.pumpWidget(const SizedBox());
  });
}
