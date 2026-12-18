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
      '5개 제한 없이 모든 향수를 담고 기록하세요',
      'Add and log every perfume, with no 5-bottle limit',
      '5本の制限なしで、すべての香水を追加・記録',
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

/// PRO 권한이 발급된 결제 스토어(교차 플랫폼 구독 관리 경로 결정에 사용).
enum BillingStore {
  appStore,
  playStore,
  other,
  unknown;

  static BillingStore fromName(String? value) {
    if (value == null || value.isEmpty) return unknown;
    for (final store in values) {
      if (store.name == value) return store;
    }
    return unknown;
  }
}

class ProState {
  const ProState({
    this.active = false,
    this.productId,
    this.expiresAt,
    this.willRenew,
    this.managementUrl,
    this.store = BillingStore.unknown,
    this.source = ProSource.none,
  });

  final bool active;
  final String? productId;
  final DateTime? expiresAt;
  // 로컬 캐시에는 갱신 여부를 저장하지 않는다.
  final bool? willRenew;
  final String? managementUrl;
  final BillingStore store;
  final ProSource source;

  bool get isPro => active && (expiresAt == null || expiresAt!.isAfter(DateTime.now()));

  /// 스토어가 무료라고 확인한 상태. 오프라인·확인 전·만료 시각만 지난 상태는 아닙니다.
  bool get isConfirmedFree => source == ProSource.store && !active;
  ProPlan? get plan => ProPlan.fromProduct(productId);
  bool get isSubscription => isPro && plan != ProPlan.lifetime && expiresAt != null;

  /// 해당 향기 통계 기간 탭이 잠겨 있는지(무료는 1주일만 허용).
  bool isStatsLocked(StatsRange range) => !isPro && range != StatsRange.lastWeek;

  /// 내 컬렉션에 새 향수([id])를 추가할 수 있는지.
  /// 이미 보유 중이거나 PRO이거나 5개 미만이면 허용합니다.
  bool canAddToCollection(Set<String> currentCollection, String id) =>
      isPro || currentCollection.contains(id) || currentCollection.length < kFreeCollectionLimit;

  /// 향수([id])를 기록할 수 있는지. 무료는 내 컬렉션에 담은 향수만 기록합니다.
  bool canRecord(Set<String> collection, String id) => isPro || collection.contains(id);
}
