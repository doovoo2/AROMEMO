import '../core/i18n.dart';
import 'scent_stats.dart';

/// 무료 사용자의 '내 컬렉션' 최대 보유 개수.
const int kFreeCollectionLimit = 5;

/// My Fragrance Diary PRO 요금제.
/// Google Play Billing / App Store Connect 상품 ID와 1:1 매핑됩니다.
enum ProPlan {
  free(
    code: 'free',
    productId: '',
    priceKrw: 0,
    priceUsd: 0,
    priceJpy: 0,
    labelKo: '무료',
    labelEn: 'Free',
    labelJa: '無料',
    periodKo: '',
    periodEn: '',
    periodJa: '',
  ),
  monthly(
    code: 'monthly',
    productId: 'mfd_pro_monthly',
    priceKrw: 4900,
    priceUsd: 3.99,
    priceJpy: 490,
    labelKo: '월간 구독',
    labelEn: 'Monthly',
    labelJa: '月額プラン',
    periodKo: '월 ₩4,900',
    periodEn: '\$3.99 / mo',
    periodJa: '月額 ¥490',
  ),
  annual(
    code: 'annual',
    productId: 'mfd_pro_annual',
    priceKrw: 39000,
    priceUsd: 29.99,
    priceJpy: 3900,
    labelKo: '연간 구독',
    labelEn: 'Annual',
    labelJa: '年額プラン',
    periodKo: '연 ₩39,000',
    periodEn: '\$29.99 / yr',
    periodJa: '年額 ¥3,900',
  ),
  lifetime(
    code: 'lifetime',
    productId: 'mfd_pro_lifetime',
    priceKrw: 79000,
    priceUsd: 59.99,
    priceJpy: 7900,
    labelKo: '평생 소장',
    labelEn: 'Lifetime',
    labelJa: '永久ライセンス',
    periodKo: '₩79,000 (1회 결제)',
    periodEn: '\$59.99 once',
    periodJa: '¥7,900（買い切り）',
  );

  const ProPlan({
    required this.code,
    required this.productId,
    required this.priceKrw,
    required this.priceUsd,
    required this.priceJpy,
    required this.labelKo,
    required this.labelEn,
    required this.labelJa,
    required this.periodKo,
    required this.periodEn,
    required this.periodJa,
  });

  final String code;
  final String productId;
  final int priceKrw;
  final double priceUsd;
  final int priceJpy;
  final String labelKo;
  final String labelEn;
  final String labelJa;
  final String periodKo;
  final String periodEn;
  final String periodJa;

  bool get isPaid => this != ProPlan.free;
  String get label => tr(labelKo, labelEn, labelJa);
  String get priceLabel => tr(periodKo, periodEn, periodJa);

  /// 연간 구독 월 환산 금액 안내.
  String? get subcaption => switch (this) {
    ProPlan.annual => tr('월 ₩3,250 · 34% 할인 · 7일 무료 체험', '\$2.50/mo · Save 37% · 7-day free trial'),
    ProPlan.monthly => tr('언제든 자유롭게 해지 가능', 'Cancel anytime'),
    ProPlan.lifetime => tr('추가 결제 없이 영구 소장 (2년치 가격)', 'Pay once, own forever (2× annual)'),
    ProPlan.free => null,
  };

  static ProPlan fromCode(String? code) =>
      ProPlan.values.where((p) => p.code == code).firstOrNull ?? ProPlan.free;
}

/// 페이월이 열린 맥락(어떤 유료 기능에서 진입했는지).
enum PaywallFeature {
  general,
  removeAds,
  unlimitedCollection,
  layering,
  stats;

  String get headline => switch (this) {
    PaywallFeature.general => tr(
      '나만의 향기 기록을 제한 없이 즐겨보세요',
      'Unlock the full My Fragrance Diary experience',
    ),
    PaywallFeature.removeAds => tr(
      '광고 없이 쾌적하게 향기를 감상하세요',
      'Enjoy an ad-free fragrance diary',
    ),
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

/// 사용자의 현재 PRO 멤버십 상태.
class ProState {
  const ProState({this.plan = ProPlan.free, this.activatedAt});

  factory ProState.fromJson(Map<String, dynamic> json) => ProState(
    plan: ProPlan.fromCode(json['plan'] as String?),
    activatedAt: json['activated_at'] is String
        ? DateTime.tryParse(json['activated_at'] as String)
        : null,
  );

  final ProPlan plan;
  final DateTime? activatedAt;

  bool get isPro => plan.isPaid;

  /// 해당 향기 통계 기간 탭이 잠겨 있는지(무료는 1주일만 허용).
  bool isStatsLocked(StatsRange range) => !isPro && range != StatsRange.lastWeek;

  /// 내 컬렉션에 새 향수([id])를 추가할 수 있는지.
  /// 이미 보유 중이거나 PRO이거나 5개 미만이면 허용합니다.
  bool canAddToCollection(Set<String> currentCollection, String id) =>
      isPro || currentCollection.contains(id) || currentCollection.length < kFreeCollectionLimit;

  Map<String, dynamic> toJson() => {
    'plan': plan.code,
    if (activatedAt != null) 'activated_at': activatedAt!.toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      other is ProState && other.plan == plan && other.activatedAt == activatedAt;

  @override
  int get hashCode => Object.hash(plan, activatedAt);
}
