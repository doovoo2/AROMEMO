part of 'providers.dart';

/// 스티커마다 그 스티커를 붙인 기록(최근 것부터). 한 기록에 같은 스티커를 두 장 붙여도 한 번만 셉니다.
final stickerDaysProvider = Provider<Map<Sticker, List<SprayLog>>>((ref) {
  final days = <Sticker, List<SprayLog>>{};
  for (final log in ref.watch(logsProvider)) {
    for (final item in log.stickers) {
      final entries = days[item.sticker] ??= [];
      if (entries.lastOrNull != log) entries.add(log);
    }
  }
  return days;
});

/// 일기에 붙인 스티커를 최근 기록부터, 겹치지 않게. 스티커북 표지에 비춥니다.
final usedStickersProvider = Provider<List<Sticker>>(
  (ref) => ref.watch(stickerDaysProvider).keys.toList(),
);

/// 스티커의 자리만 달라졌다면 획득 조건과 향기 캐릭터는 다시 계산할 필요가 없습니다.
final _logsForProgressProvider = Provider<List<SprayLog>>((ref) {
  final logs = ref.watch(logsProvider);
  return ref.read(logsProvider.notifier)._beforeStickers ?? logs;
});
