part of 'providers.dart';

/// 스티커마다 그 스티커를 붙인 기록(최근 것부터). 한 기록에 같은 스티커를 두 장 붙여도 한 번만 셉니다.
final stickerDaysProvider = Provider<Map<Sticker, List<SprayLog>>>((ref) => const {});

/// 일기에 붙인 스티커를 최근 기록부터, 겹치지 않게. 스티커북 표지에 비춥니다.
final usedStickersProvider = Provider<List<Sticker>>(
  (ref) => ref.watch(stickerDaysProvider).keys.toList(),
);
