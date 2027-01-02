import 'stickers.dart';

/// 일기 한 장의 그림 위에 붙인 스티커 하나. [x]·[y]는 그림 칸 안에서 스티커 가운데의 자리(0~1)입니다.
class LogSticker {
  const LogSticker(this.sticker, this.x, this.y);

  final Sticker sticker;
  final double x;
  final double y;

  /// 일기 한 장에 붙일 수 있는 수.
  static const int maxPerLog = 3;

  static final _names = Sticker.values.asNameMap();

  static double _coordinate(double v) => (v.clamp(0.0, 1.0) * 1000).round() / 1000;

  static List<LogSticker> normalized(Iterable<LogSticker> items) {
    if (items.isEmpty) return const [];
    return List.unmodifiable(
      items
          .where((s) => s.x.isFinite && s.y.isFinite)
          .take(maxPerLog)
          .map((s) => LogSticker(s.sticker, _coordinate(s.x), _coordinate(s.y))),
    );
  }

  Map<String, Object> toJson() => {'name': sticker.name, 'x': x, 'y': y};

  /// 잘못된 한 장 때문에 나머지 스티커나 일기를 잃지 않습니다.
  static Iterable<LogSticker> decode(Object? raw) sync* {
    if (raw is! List) return;
    for (final item in raw) {
      if (item case {'name': String name, 'x': num x, 'y': num y}) {
        final sticker = _names[name];
        if (sticker != null) yield LogSticker(sticker, x.toDouble(), y.toDouble());
      }
    }
  }

  @override
  bool operator ==(Object other) =>
      other is LogSticker && other.sticker == sticker && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(sticker, x, y);
}
