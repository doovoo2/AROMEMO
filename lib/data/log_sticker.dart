import 'stickers.dart';

/// 일기 한 장의 그림 위에 붙인 스티커 하나. [x]·[y]는 그림 칸 안에서 스티커 가운데의 자리(0~1)입니다.
class LogSticker {
  const LogSticker(this.sticker, this.x, this.y);

  final Sticker sticker;
  final double x;
  final double y;

  /// 일기 한 장에 붙일 수 있는 수.
  static const int maxPerLog = 3;

  @override
  bool operator ==(Object other) =>
      other is LogSticker && other.sticker == sticker && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(sticker, x, y);
}
