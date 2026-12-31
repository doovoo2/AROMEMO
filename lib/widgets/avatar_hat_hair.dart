import 'dart:math' as math;
import 'dart:typed_data';

/// 모자를 쓴 머리로 다듬습니다. [head]와 [mask](머리 그림과 구역 지도)를 바로 고칩니다.
///
/// 모자 그림 한 장을 모든 머리 모양에 얹으므로, 그대로 두면 모자가 뚜껑처럼 떠 보입니다(12-30 사용자).
/// 그래서 모자 옆으로 부푼 머리를 모자 끝에 붙이고, 아래로 갈수록 제 폭으로 퍼지게 합니다.
/// 모자 높이에서 잘라 내면 가위질한 것처럼 보이므로(12-31 사용자), 자르지 않고 가로로 눌러 원래의
/// 결과 곱슬한 가장자리를 살립니다.
///
/// [hatMask]의 G는 모자 속으로 들어가 안 보이는 곳, B는 머리 뒤에 놓이는 곳(챙 안쪽, 귀 뒤)입니다.
void fitHairUnderHat(Uint8List hat, Uint8List hatMask, Uint8List head, Uint8List mask, int width) =>
    _HatHair(hat, hatMask, head, mask, width).fit();

/// 구역 지도의 머리카락 값([value], 0~255)으로 본 머리카락의 몫. 귀와 살갗은 0입니다.
double hairShare(int value) => ((value - 20) / 60).clamp(0.0, 1.0);

class _HatHair {
  _HatHair(this.hat, this.hatMask, this.head, this.mask, this.width)
    : height = head.length ~/ (4 * width),
      unit = width / 336;

  final Uint8List hat, hatMask, head, mask;
  final int width, height;

  /// 원본 그림의 1픽셀. 그림을 줄여 읽었으면 1보다 작습니다.
  final double unit;

  /// 모자가 덮는 칸의 왼쪽 끝과 오른쪽 끝.
  late int left = width, right = -1;

  /// 칸마다 모자 속이 끝나는 줄.
  late final line = List.filled(width, 0);

  int at(int x, int y) => (y * width + x) * 4;

  int alpha(int x, int y) => head[at(x, y) + 3];

  /// 이마가 놓이는 칸. 머리 그림은 모두 얼굴 자리를 맞춰 그렸습니다.
  late final browLeft = (127 * unit).round(), browRight = (201 * unit).round();

  /// 눈썹이 시작하는 줄(얼굴마다 97~103).
  late final browTop = (96 * unit).round();

  bool outside(int x) => x < left || x > right;

  void fit() {
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = at(x, y);
        if (hat[i + 3] > 127 && hatMask[i] > 127 && hatMask[i + 2] < 128) {
          left = math.min(left, x);
          right = math.max(right, x);
        }
      }
    }
    if (right < 0) return;
    for (var x = 0; x < width; x++) {
      while (line[x] < height && hatMask[at(x, line[x]) + 1] > 8) {
        line[x]++;
      }
    }
    _tidyForehead();
    _fitSides();
    _hideInside();
    _tidyEars();
  }

  /// 모자 옆으로 나온 머리를, 모자 끝에서 눌렸다가 아래로 갈수록 제 폭으로 퍼지게 합니다.
  /// 모자 높이에서 가로로 잘라 내면 옆머리 윗부분이 가위질한 것처럼 평평해집니다(12-31 사용자).
  void _fitSides() {
    _fall(left, -1);
    _fall(right, 1);
    _dropLoose();
  }

  /// [edge]칸에서 [way] 쪽(왼쪽 -1, 오른쪽 1)의 머리를 맞춥니다.
  void _fall(int edge, int way) {
    var hem = height - 1;
    while (hem > 0 && hat[at(edge, hem) + 3] <= 127) {
      hem--;
    }
    // 모자 천이 끝나기 직전부터 머리가 보이게 해, 모서리에 빈틈이 생기지 않게 합니다.
    final from = math.min(line[edge - way * (3 * unit).round()], hem);
    final room = way < 0 ? edge + 1 : width - edge;
    int col(int d) => edge + way * d;
    bool hair(int d, int y) => alpha(col(d), y) > 96 && mask[at(col(d), y) + 1] > 60;

    // 모자 아랫선에서 머리가 모자 밖으로 나온 만큼. 많이 나올수록 더 천천히 퍼집니다.
    var reach = 0;
    for (var y = from; y < from + 8 * unit && y < height; y++) {
      for (var d = room - 1; d > reach; d--) {
        if (hair(d, y)) reach = d;
      }
    }
    for (var d = 0; d < room; d++) {
      for (var y = 0; y < from; y++) {
        final i = at(col(d), y);
        if (hat[i + 3] > 127) continue;
        head[i + 3] = (head[i + 3] * (1 - hairShare(mask[i + 1])) + 0.5).toInt();
      }
    }
    final span = (reach * 3.0).clamp(20 * unit, 150 * unit);
    final row = Uint8List(room * 4), zone = Uint8List(room * 4);
    var beside = 0.0;
    for (var y = from; y < from + span && y < height; y++) {
      // 모자 밖으로 나온 귀는 그대로 두고, 그 바깥의 머리만 맞춥니다.
      var ear = 0;
      for (var n = math.max(y - 2, 0); n <= math.min(y + 2, height - 1); n++) {
        for (var d = ear; d < 12 * unit && d < room; d++) {
          if (alpha(col(d), n) > 200 && mask[at(col(d), n) + 1] <= 20) ear = d + 1;
        }
      }
      // 귀가 끝나는 곳에서 머리가 꺾이지 않게, 귀 밑에서는 조금씩 모자 끝으로 돌아갑니다.
      beside = math.max(ear.toDouble(), beside - 0.8 * unit);
      ear = beside.round();
      final wide = 0.1 + 0.9 * math.sin((y - from) / span * math.pi / 2);
      for (var d = 0; d < room; d++) {
        for (var c = 0; c < 4; c++) {
          row[d * 4 + c] = head[at(col(d), y) + c];
          zone[d * 4 + c] = mask[at(col(d), y) + c];
        }
      }
      for (var d = ear; d < room; d++) {
        // 새 칸 하나에 들어가는 원래 칸들의 평균.
        final start = ear + (d - ear) / wide, end = start + 1 / wide, i = at(col(d), y);
        final sum = List.filled(7, 0.0);
        for (var n = start.floor(); n < end && n < room; n++) {
          final part = math.min(n + 1, end) - math.max(n, start), a = row[n * 4 + 3] * part;
          for (var c = 0; c < 3; c++) {
            sum[c] += row[n * 4 + c] * a;
            sum[4 + c] += zone[n * 4 + c] * a;
          }
          sum[3] += a;
        }
        for (var c = 0; c < 3 && sum[3] > 0; c++) {
          head[i + c] = (sum[c] / sum[3] + 0.5).toInt();
          mask[i + c] = (sum[4 + c] / sum[3] + 0.5).toInt();
        }
        head[i + 3] = (sum[3] * wide + 0.5).toInt().clamp(0, 255);
      }
    }
  }

  /// 모자 아래 이마에 가는 가닥이나 앞머리 끝만 조금 남으면 긁힌 자국처럼 보이므로 살갗으로 덮습니다.
  /// 앞머리처럼 길게 내려온 머리와 옆머리에서 이어진 머리는 그대로 두고, 눈썹은 건드리지 않습니다.
  void _tidyForehead() {
    final from = math.max(left, browLeft), to = math.min(right, browRight);
    bool zone(int x, int y) => x >= from && x <= to && y >= line[x] && y < browTop && y < height;
    bool bare(int x, int y) =>
        alpha(x, y) > 250 && mask[at(x, y) + 1] <= 20 && mask[at(x, y) + 2] > 200;

    final lights = <double>[];
    for (var x = from; x <= to; x++) {
      for (var y = line[x]; zone(x, y); y++) {
        if (bare(x, y)) lights.add(_light(x, y));
      }
    }
    if (lights.isEmpty) return;
    lights.sort();
    // 가닥 끝의 가는 털은 구역 지도에 살갗으로 적혀 있어 어두운 색으로도 찾습니다.
    final dark = lights[lights.length ~/ 2] * 0.78;
    // 눈썹이 있는 곳은 색으로 가리지 않고 구역 지도의 머리카락만 봅니다. 두 눈썹 사이는 색으로도 봅니다.
    bool browless(int x, int y) =>
        y < browTop || x > 155 * unit && x < 173 * unit && y < browTop + 10 * unit;
    bool hair(int x, int y) => mask[at(x, y) + 1] > 20 || browless(x, y) && _light(x, y) < dark;
    bool within(int x, int y) => x >= from && x <= to && y >= line[x] && y < height;

    // [start]와 이어진 점을 모읍니다. 이미 본 점은 건너뜁니다.
    List<int> spread(int start, Uint8List seen, bool Function(int, int) same) {
      final found = [start];
      seen[start] = 1;
      for (var k = 0; k < found.length; k++) {
        for (var n = 0; n < 9; n++) {
          final x = found[k] % width + n % 3 - 1, y = found[k] ~/ width + n ~/ 3 - 1;
          if (!within(x, y) || seen[y * width + x] == 1 || !same(x, y)) continue;
          seen[y * width + x] = 1;
          found.add(y * width + x);
        }
      }
      return found;
    }

    // 이마 안에 따로 떨어진 머리카락 덩어리.
    final seen = Uint8List(width * height), split = Uint8List(width * height), bits = <int>[];
    var deepest = 0;
    for (var x = from; x <= to; x++) {
      for (var y = line[x]; zone(x, y); y++) {
        if (seen[y * width + x] == 1 || !hair(x, y)) continue;
        final found = spread(y * width + x, seen, hair);
        final deep = found.fold(0, (d, i) => math.max(d, i ~/ width - line[i % width]));
        if (!found.any((i) => i % width == from || i % width == to)) {
          deepest = math.max(deepest, deep);
          bits.addAll(found);
          continue;
        }
        // 옆머리나 관자놀이의 그늘과 이어진 것은, 모자 바로 밑에 짧게 남은 머리카락만 지웁니다.
        // 눈썹 높이까지 내려온 가닥은 일부만 지우면 점이 남으므로 그대로 둡니다.
        if (deep > 10 * unit) continue;
        for (final i in found) {
          if (split[i] == 1 || mask[i * 4 + 1] <= 20) continue;
          final lock = spread(i, split, (x, y) => mask[at(x, y) + 1] > 20);
          if (lock.every((i) => i ~/ width <= browTop)) bits.addAll(lock);
        }
      }
    }
    if (bits.isEmpty || deepest > 10 * unit) return;

    // [i]에서 아래로 이어진 가닥 끝. [edge]보다 밝아지기 전에 눈썹에 닿으면 null입니다.
    List<int>? tip(int i, double edge) {
      final found = <int>[];
      for (var n = i + width; n ~/ width < browTop + 6 * unit; n += width) {
        if (_light(n % width, n ~/ width) >= edge) return found;
        found.add(n);
      }
      return null;
    }

    final gone = <int>{}, pad = math.max((1.5 * unit).round(), 1);
    for (final i in bits) {
      // 가닥 끝이 눈썹 바로 위까지 이어지면 거기까지, 눈썹으로 이어지면 눈썹 위쪽만 지웁니다.
      // 얼굴이 어두우면 가닥과 눈썹 사이도 어두우므로, 가닥보다 밝아지는 곳도 끝으로 봅니다.
      final end = tip(i, dark) ?? tip(i, _light(i % width, i ~/ width) * 1.3);
      if (end != null) gone.addAll(end);
      if (end != null || i ~/ width < browTop) gone.add(i);
      for (var y = i ~/ width - pad; y <= i ~/ width + pad; y++) {
        for (var x = i % width - pad; x <= i % width + pad; x++) {
          if (within(x, y) && browless(x, y)) gone.add(y * width + x);
        }
      }
    }
    // 둘레의 깨끗한 살갗 색을 가까울수록 많이 섞습니다.
    final reach = (12 * unit).round(), filled = <int, List<double>>{};
    for (final i in gone) {
      final x = i % width, y = i ~/ width, sum = [0.0, 0.0, 0.0];
      var weight = 0.0;
      for (var ny = math.max(y - reach, 0); ny <= y + reach && ny < browTop; ny++) {
        for (var nx = math.max(x - reach, from); nx <= math.min(x + reach, to); nx++) {
          if (gone.contains(ny * width + nx) || !bare(nx, ny) || hair(nx, ny)) continue;
          final far = (nx - x) * (nx - x) + (ny - y) * (ny - y), w = 1 / (far * far);
          for (var c = 0; c < 3; c++) {
            sum[c] += head[at(nx, ny) + c] * w;
          }
          weight += w;
        }
      }
      if (weight > 0) filled[i] = [for (final v in sum) v / weight];
    }
    filled.forEach((i, color) {
      for (var c = 0; c < 3; c++) {
        head[i * 4 + c] = (color[c] + 0.5).toInt();
      }
      mask[i * 4 + 1] = 0;
      mask[i * 4 + 2] = 255;
    });
  }

  double _light(int x, int y) {
    final i = at(x, y);
    return (head[i] + head[i + 1] + head[i + 2]) / 3;
  }

  /// 모자 위와 모자 속 높은 곳에는 머리카락이 한 올도 남지 않게 합니다. 아래쪽은 귀가 닿으므로 건드리지 않습니다.
  void _hideInside() {
    for (var x = left; x <= right; x++) {
      for (var y = 0; y < height && hat[at(x, y) + 3] <= 127; y++) {
        head[at(x, y) + 3] = 0;
      }
    }
    for (var x = 0; x < width; x++) {
      for (var y = 0; y < line[x] - 14 * unit; y++) {
        if (hatMask[at(x, y) + 1] > 250) head[at(x, y) + 3] = 0;
      }
    }
  }

  /// 모자 앞에 보이는 귀([hatMask]의 G와 B가 함께 켜진 곳)에서, 아래의 귀와 이어지지 않은 점은
  /// 머리카락처럼 모자 뒤로 보냅니다. 머리카락 사이로 조금 비치던 살갗이 모자 위에 점으로 뜨지 않게 합니다.
  void _tidyEars() {
    bool front(int i) => hat[i + 3] > 127 && hatMask[i + 1] > 127 && hatMask[i + 2] > 127;
    for (var x = 0; x < width; x++) {
      var joined = true;
      for (var y = height - 1; y >= 0; y--) {
        final i = at(x, y);
        if (!front(i)) continue;
        joined = joined && head[i + 3] > 40 && mask[i + 1] <= 50;
        if (!joined) mask[i + 1] = 255;
      }
    }
  }

  /// 머리에서 떨어져 나간 머리카락 조각을 지웁니다. 모자 폭 밖만 봅니다.
  void _dropLoose() {
    final seen = Uint8List(width * height), queue = <int>[];
    void visit(int i) {
      if (seen[i] == 1 || head[i * 4 + 3] <= 40) return;
      seen[i] = 1;
      queue.add(i);
    }

    for (var i = 0; i < seen.length; i++) {
      if (!outside(i % width)) visit(i);
    }
    while (queue.isNotEmpty) {
      final i = queue.removeLast(), x = i % width;
      if (x > 0) visit(i - 1);
      if (x < width - 1) visit(i + 1);
      if (i >= width) visit(i - width);
      if (i < seen.length - width) visit(i + width);
    }
    for (var i = 0; i < seen.length; i++) {
      if (seen[i] == 0 && outside(i % width)) head[i * 4 + 3] = 0;
    }
  }
}
