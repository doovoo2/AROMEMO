import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/state/providers.dart';

/// 스티커를 이미 다 모은 것으로 봅니다. 시험하는 날짜나 시각("새해 첫 향" 등)에 따라
/// 새 스티커 알림이 끼어들지 않게 합니다.
final Override quietStickers = stickerBookProvider.overrideWith(_AllEarned.new);

class _AllEarned extends StickerBookController {
  @override
  Map<Sticker, int> build() => {for (final sticker in Sticker.values) sticker: 20260101};
}
