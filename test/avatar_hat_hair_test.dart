import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/widgets/avatar_hat_hair.dart';

/// 모자를 쓴 머리 다듬기. 모자가 뚜껑처럼 떠 보이거나(12-30) 옆머리가 잘린 것처럼 보이지 않아야 합니다(12-31 사용자).
void main() {
  const width = 336, height = 260, hatLeft = 110, hatRight = 225;
  int at(int x, int y) => (y * width + x) * 4;

  /// 모자: 110~225칸, 84줄까지(눈썹은 97줄쯤부터). 모자 옆도 같은 줄까지 모자 속으로 친다.
  (Uint8List, Uint8List) hatOf(int brim) {
    final hat = Uint8List(width * height * 4), hatMask = Uint8List(width * height * 4);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final inside = x >= hatLeft && x <= hatRight;
        if (inside && y >= 20 && y < brim) {
          hat[at(x, y) + 3] = 255;
          hatMask[at(x, y)] = 255;
        }
        if (y < brim) hatMask[at(x, y) + 1] = 255;
      }
    }
    return (hat, hatMask);
  }

  final (hat, hatMask) = hatOf(84);

  /// [hair]가 참인 곳은 머리카락, [face]가 참인 곳은 살갗인 머리 그림.
  (Uint8List, Uint8List) paint(bool Function(int, int) hair, bool Function(int, int) face) {
    final head = Uint8List(width * height * 4), mask = Uint8List(width * height * 4);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = at(x, y), h = hair(x, y);
        if (!h && !face(x, y)) continue;
        head.setAll(i, h ? [60, 40, 30, 255] : [240, 200, 170, 255]);
        mask[i + (h ? 1 : 2)] = 255;
      }
    }
    return (head, mask);
  }

  /// [y]줄에서 머리가 모자 끝 밖으로 나온 폭. [way]는 왼쪽 -1, 오른쪽 1.
  int reach(Uint8List head, int y, int way) {
    final edge = way < 0 ? hatLeft : hatRight;
    var far = 0;
    for (var d = 1; edge + way * d >= 0 && edge + way * d < width; d++) {
      if (head[at(edge + way * d, y) + 3] > 128) far = d;
    }
    return far;
  }

  bool skin(int x, int y) => x >= 130 && x <= 205 && y >= 60 && y < 200;

  test('옆머리는 모자 끝에 붙어 내려오다가 아래로 갈수록 제 폭으로 퍼진다', () {
    // 모자보다 위에서 시작해 옆으로 60칸까지 부푼 머리. 맨 바깥 가닥은 밝다.
    final (head, mask) = paint(
      (x, y) => x >= 50 && x <= 285 && y >= 30 && y < 240,
      (_, _) => false,
    );
    for (var y = 30; y < 240; y++) {
      for (final x in [50, 51, 52, 53, 282, 283, 284, 285]) {
        head[at(x, y)] = 200;
      }
    }
    fitHairUnderHat(hat, hatMask, head, mask, width);
    for (final way in [-1, 1]) {
      expect(reach(head, 80, way), 0, reason: '모자 옆에는 머리가 없다');
      expect(reach(head, 86, way), inInclusiveRange(3, 15), reason: '모자 끝에 붙어 시작한다');
      for (var y = 84; y < 238; y++) {
        final step = reach(head, y + 1, way) - reach(head, y, way);
        expect(step, inInclusiveRange(0, 3), reason: '$y줄에서 가위질한 것처럼 꺾이지 않는다');
      }
      expect(reach(head, 238, way), 60, reason: '아래쪽은 원래 폭 그대로다');
      // 잘라 낸 것이 아니라 눌러 모았으므로, 바깥 가닥이 새 가장자리에 그대로 있다.
      final d = reach(head, 140, way) - 1;
      expect(head[at((way < 0 ? hatLeft : hatRight) + way * d, 140)], greaterThan(150));
    }
  });

  test('조금만 나온 옆머리는 금방 제 폭으로 돌아온다', () {
    final (head, mask) = paint(
      (x, y) => x >= 90 && x <= 245 && y >= 40 && y < 230,
      (_, _) => false,
    );
    fitHairUnderHat(hat, hatMask, head, mask, width);
    expect(head[at(95, 60) + 3], 0);
    expect(reach(head, 86, -1), lessThan(8));
    expect(reach(head, 145, -1), 20);
    expect(reach(head, 145, 1), 20);
  });

  test('모자 밖으로 나온 귀는 누르지 않고, 귀 밑에서 머리가 꺾이지 않는다', () {
    bool ear(int x, int y) => x >= 200 && x <= 232 && y >= 84 && y < 112;
    final (head, mask) = paint(
      (x, y) => x >= 90 && x <= 262 && y >= 40 && y < 240 && !ear(x, y),
      ear,
    );
    fitHairUnderHat(hat, hatMask, head, mask, width);
    for (var y = 86; y < 110; y++) {
      expect(head.sublist(at(231, y), at(231, y) + 4), [240, 200, 170, 255], reason: '$y줄의 귀');
    }
    for (var y = 88; y < 238; y++) {
      final step = reach(head, y + 1, 1) - reach(head, y, 1);
      expect(step.abs(), lessThanOrEqualTo(2), reason: '$y줄');
    }
  });

  test('모자 위로 삐져나온 옅은 머리카락은 남지 않는다', () {
    final (head, mask) = paint((x, y) => x >= 110 && x <= 225 && y >= 40 && y < 230, skin);
    head.setAll(at(150, 15), [60, 40, 30, 200]);
    mask[at(150, 15) + 1] = 10; // 구역 지도에는 머리카락으로 거의 잡히지 않은 가는 가닥
    fitHairUnderHat(hat, hatMask, head, mask, width);
    expect(head[at(150, 15) + 3], 0);
  });

  const skinTone = [240, 200, 170, 255], hairTone = [60, 40, 30, 255];
  List<int> color(Uint8List head, int x, int y) => head.sublist(at(x, y), at(x, y) + 4);

  test('이마에 조금 남은 머리카락 끝은 살갗으로 덮고, 앞머리는 그대로 둔다', () {
    final (tips, tipMask) = paint((x, y) => x >= 150 && x < 156 && y >= 60 && y < 90, skin);
    fitHairUnderHat(hat, hatMask, tips, tipMask, width);
    expect(color(tips, 152, 86), skinTone);
    expect(tipMask[at(152, 86) + 1], 0);

    final (bangs, bangMask) = paint((x, y) => x >= 140 && x < 195 && y >= 60 && y < 110, skin);
    fitHairUnderHat(hat, hatMask, bangs, bangMask, width);
    expect(color(bangs, 152, 86), hairTone);
    expect(color(bangs, 152, 105), hairTone);
  });

  test('옆머리와 이어진 가닥은 짧으면 지우고, 눈썹 아래까지 내려오면 그대로 둔다', () {
    // 이마 왼쪽 끝(127칸)에 닿은 머리. 살갗은 그 오른쪽부터 있다.
    bool face(int x, int y) => x >= 120 && x <= 205 && y >= 60 && y < 200;
    final (short, shortMask) = paint((x, y) => x >= 120 && x < 134 && y >= 60 && y < 90, face);
    fitHairUnderHat(hat, hatMask, short, shortMask, width);
    expect(color(short, 130, 87), skinTone);

    final (long, longMask) = paint((x, y) => x >= 120 && x < 134 && y >= 60 && y < 150, face);
    fitHairUnderHat(hat, hatMask, long, longMask, width);
    expect(color(long, 130, 87), hairTone);
    expect(color(long, 130, 120), hairTone);
  });

  test('이마의 가닥을 지워도 눈썹은 그대로다', () {
    // 97~106줄의 눈썹은 색만 어둡고 구역 지도에는 살갗으로 적혀 있다. 가닥이 눈썹까지 닿는다.
    final (low, lowMask) = hatOf(90);
    final (head, mask) = paint((x, y) => x >= 146 && x < 150 && y >= 60 && y < 97, skin);
    const brow = [70, 45, 35, 255];
    for (var x = 135; x < 160; x++) {
      for (var y = 97; y < 107; y++) {
        head.setAll(at(x, y), brow);
      }
    }
    fitHairUnderHat(low, lowMask, head, mask, width);
    expect(color(head, 148, 92), skinTone);
    for (var x = 135; x < 160; x++) {
      for (var y = 97; y < 107; y++) {
        expect(color(head, x, y), brow, reason: '$x, $y');
      }
    }
  });

  test('모자 끝에 닿은 귀는 지우지 않는다', () {
    // 모자 옆(226칸부터)의 살갗은 모자 속으로 치는 줄(84줄) 위에 있어도 남는다.
    final (head, mask) = paint(
      (x, y) => x >= 90 && x <= 224 && y >= 40 && y < 84,
      (x, y) => x >= 200 && x <= 236 && y >= 76 && y < 150,
    );
    fitHairUnderHat(hat, hatMask, head, mask, width);
    expect(color(head, 232, 78), skinTone);
    expect(color(head, 232, 100), skinTone);
    expect(hairShare(0), 0, reason: '귀와 살갗은 머리카락으로 세지 않는다');
    expect(hairShare(255), 1);
  });

  test('귀 앞을 지나는 모자 천은 귀 뒤에 놓이고, 머리카락 사이의 살갗 점은 남지 않는다', () {
    // 오른쪽 끝(214~225칸, 72~84줄)의 천은 귀 뒤에 놓인다(지도의 G와 B).
    final behind = Uint8List.fromList(hatMask);
    for (var x = 214; x <= hatRight; x++) {
      for (var y = 72; y < 84; y++) {
        behind.setAll(at(x, y), [50, 255, 255, 255]);
      }
    }
    // 귀는 78줄부터. 74줄에는 머리카락 사이로 비친 살갗 점이 하나 있다.
    final (head, mask) = paint(
      (x, y) => x >= 212 && x < 222 && y >= 60 && y < 78 && !(x == 216 && y == 74),
      (x, y) => x == 216 && y == 74 || x >= 212 && x < 222 && y >= 78 && y < 120,
    );
    fitHairUnderHat(hat, behind, head, mask, width);
    expect(color(head, 216, 80), skinTone);
    expect(mask[at(216, 74) + 1], 255, reason: '머리카락처럼 모자 뒤로 간다');
    expect(mask[at(216, 80) + 1], 0);
  });

  test('머리에서 떨어져 나간 조각은 남지 않는다', () {
    final (head, mask) = paint(
      (x, y) =>
          (x >= 90 && x <= 245 && y >= 40 && y < 230) || (x >= 60 && x < 66 && y >= 150 && y < 160),
      (_, _) => false,
    );
    fitHairUnderHat(hat, hatMask, head, mask, width);
    expect(head[at(62, 155) + 3], 0);
    expect(head[at(100, 155) + 3], 255);
  });

  test('모자 그림이 비었으면 아무것도 바꾸지 않는다', () {
    final (head, mask) = paint((x, y) => x >= 50 && x <= 285 && y >= 30 && y < 230, skin);
    final before = Uint8List.fromList(head);
    fitHairUnderHat(Uint8List(hat.length), Uint8List(hat.length), head, mask, width);
    expect(head, before);
  });
}
