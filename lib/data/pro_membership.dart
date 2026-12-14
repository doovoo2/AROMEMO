import '../core/i18n.dart';
import 'scent_stats.dart';

/// 무료 사용자의 '내 컬렉션' 최대 보유 개수.
const int kFreeCollectionLimit = 5;

/// 스토어 상품과 기본 Offering의 패키지 대응.
enum ProPlan {
  monthly(r'$rc_monthly', 'aromemo_pro:monthly-autorenewing'),
  annual(r'$rc_annual', 'aromemo_pro:annual-autorenewing'),
  lifetime(r'$rc_lifetime', 'aromemo_pro_lifetime');

  const ProPlan(this.packageId, this.productId);

  final String packageId;
  final String productId;

  String get label => switch (this) {
    monthly => tr('월간 구독', 'Monthly', '月額プラン'),
    annual => tr('연간 구독', 'Annual', '年額プラン'),
    lifetime => tr('평생 소장', 'Lifetime', '永久ライセンス'),
  };

  static ProPlan? fromProduct(String? id) =>
      values.where((plan) => plan.productId == id || plan.name == id).firstOrNull;
}

/// 페이월이 열린 맥락(어떤 유료 기능에서 진입했는지).
enum PaywallFeature {
  general,
  removeAds,
  unlimitedCollection,
  layering,
  stats;

  String get headline => switch (this) {
    PaywallFeature.general => tr('나만의 향기 기록을 제한 없이 즐겨보세요', 'Unlock the full AROMEMO experience'),
    PaywallFeature.removeAds => tr('광고 없이 쾌적하게 향기를 감상하세요', 'Enjoy an ad-free fragrance diary'),
    PaywallFeature.unlimitedCollection => tr(
      '내 컬렉션 5개 제한을 풀고 무제한으로 관리하세요',
      'Remove the 5-bottle limit and track your whole collection',
    ),
    PaywallFeature.layering => tr(
      '향수 레이어링 & 나만의 조합을 해금하세요',
      'Unlock perfume layering & saved combos',
    ),
    PaywallFeature.stats => tr(
      '이번 달 · 3개월 · 전체 향기 통계를 확인하세요',
      'Unlock Monthly, 3-Month & All-Time scent stats',
    ),
  };
}

enum ProSource { none, cache, store }

class ProState {
  const ProState({
    this.active = false,
    this.productId,
    this.expiresAt,
    this.willRenew,
    this.managementUrl,
    this.source = ProSource.none,
  });

  final bool active;
  final String? productId;
  final DateTime? expiresAt;
  // 로컬 캐시에는 갱신 여부를 저장하지 않는다.
  final bool? willRenew;
  final String? managementUrl;
  final ProSource source;

  bool get isPro => active && (expiresAt == null || expiresAt!.isAfter(DateTime.now()));
  ProPlan? get plan => ProPlan.fromProduct(productId);
  bool get isSubscription => isPro && plan != ProPlan.lifetime && expiresAt != null;

  /// 해당 향기 통계 기간 탭이 잠겨 있는지(무료는 1주일만 허용).
  bool isStatsLocked(StatsRange range) => !isPro && range != StatsRange.lastWeek;

  /// 내 컬렉션에 새 향수([id])를 추가할 수 있는지.
  /// 이미 보유 중이거나 PRO이거나 5개 미만이면 허용합니다.
  bool canAddToCollection(Set<String> currentCollection, String id) =>
      isPro || currentCollection.contains(id) || currentCollection.length < kFreeCollectionLimit;
}
