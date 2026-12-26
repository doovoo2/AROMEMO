import 'bottle_supply.dart';
import 'models.dart';

class WearCost {
  const WearCost({
    required this.uses,
    required this.perUse,
    required this.lastMonthPerUse,
    required this.currency,
  });

  final int uses;
  final double perUse;
  final double? lastMonthPerUse;
  final PriceCurrency currency;
}

WearCost? wearCostFor(String perfumeId, List<SprayLog> logs, BottleSetting setting, DateTime now) {
  final price = setting.price;
  if (price == null) return null;
  final month = now.isUtc ? DateTime.utc(now.year, now.month) : DateTime(now.year, now.month);
  final opened = setting.openedAt;
  var uses = 0;
  var previous = 0;
  for (final log in logs) {
    final at = log.sprayedAt;
    if (at.isAfter(now) || (opened != null && at.isBefore(opened))) continue;
    // 향수별 분사 수를 따로 적지 않던 시절의 레이어링도 한 번으로 셉니다.
    if (log.perfumeId != perfumeId && !log.layeredPerfumeIds.contains(perfumeId)) continue;
    uses++;
    if (at.isBefore(month)) previous++;
  }
  if (uses == 0) return null;
  return WearCost(
    uses: uses,
    perUse: price.amount / uses,
    lastMonthPerUse: previous == 0 ? null : price.amount / previous,
    currency: price.currency,
  );
}
