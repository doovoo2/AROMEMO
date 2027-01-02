import '../core/i18n.dart';
import 'bottle_supply.dart';
import 'scent_stats.dart';

/// 무료 컬렉션은 본품과 샘플을 따로 셉니다. 샘플은 한 번에 써 보는 만큼만입니다(12-27에 8개에서 줄임).
const int kFreeCollectionLimit = 5;
const int kFreeSampleLimit = 3;

/// 무료 사용자가 같은 샘플을 이만큼 기록하면, 그때부터 뿌릴 때마다 PRO를 안내합니다(27-01-01 사용자 결정).
const int kSampleProWears = 3;

int freeLimitFor(BottleKind kind) =>
    kind == BottleKind.sample ? kFreeSampleLimit : kFreeCollectionLimit;

int collectionCount(Set<String> ids, Map<String, BottleSetting> settings, BottleKind kind) =>
    ids.where((id) => (settings[id]?.kind ?? BottleKind.full) == kind).length;

/// 스토어 상품과 기본 Offering의 패키지 대응.
enum ProPlan {
  monthly(r'$rc_monthly', 'aromemo_pro:monthly-autorenewing', 'aromemo_pro_monthly'),
  annual(r'$rc_annual', 'aromemo_pro:annual-autorenewing', 'aromemo_pro_annual'),
  lifetime(r'$rc_lifetime', 'aromemo_pro_lifetime', 'aromemo_pro_lifetime');

  const ProPlan(this.packageId, this.productId, this.appleId);

  final String packageId;

  /// Google Play의 `구독:기본 요금제`(평생은 일회성 상품).
  final String productId;

  /// App Store의 상품 ID. Play의 꼴은 ':' 때문에 App Store Connect가 받지 않습니다. 한 번 저장하면 바꾸거나
  /// 다시 쓸 수 없습니다(2027-01-01 사용자 확인, docs/IRREVERSIBLE_DECISIONS.md).
  final String appleId;

  String get label => switch (this) {
    monthly => tr('월간 구독', 'Monthly', '月額プラン'),
    annual => tr('연간 구독', 'Annual', '年額プラン'),
    lifetime => tr('평생 소장', 'Lifetime', '永久ライセンス'),
  };

  /// 스토어가 준 상품 ID의 요금제. 산 스토어와 지금 기기가 다를 수 있어 두 스토어의 이름을 늘 함께 봅니다.
  /// 이름 그대로인 것은 RevenueCat 테스트 스토어의 상품입니다.
  static ProPlan? fromProduct(String? id) => values
      .where((plan) => plan.productId == id || plan.appleId == id || plan.name == id)
      .firstOrNull;
}

/// 페이월이 열린 맥락(어떤 유료 기능에서 진입했는지).
enum PaywallFeature {
  general,
  unlimitedCollection,

  /// 무료 사용자가 같은 샘플을 [kSampleProWears]번째 기록할 때부터 저절로 열립니다.
  sample,
  layering,
  verdict,
  stats,
  character,
  stickers;

  String get headline => switch (this) {
    PaywallFeature.general => tr(
      '모은 향수도, 쌓인 일기도\n제한 없이 즐겨요',
      'Every perfume, every page,\nwithout limits',
      '集めた香水も、書いた日記も、\n制限なしで',
    ),
    PaywallFeature.verdict => tr(
      '모든 향수의 살까 말까 결과를 확인하세요',
      'See the verdict for every perfume',
      'すべての香りの「買う？やめる？」が見られます',
    ),
    PaywallFeature.unlimitedCollection => tr(
      '본품 $kFreeCollectionLimit병 · 샘플 $kFreeSampleLimit개 제한 없이 모든 향수를 담고 기록하세요',
      'Add and log every perfume beyond $kFreeCollectionLimit full bottles & $kFreeSampleLimit samples',
      'フルボトル$kFreeCollectionLimit本・サンプル$kFreeSampleLimit本の制限なしで、すべての香水を追加・記録',
    ),
    PaywallFeature.sample => tr(
      '자꾸 손이 가는 향이네요\nPRO라면 샘플도 본품도 제한 없이',
      'You keep reaching for this one\nGo unlimited with PRO',
      'つい手が伸びる香りですね\nPROなら本数の制限なし',
    ),
    PaywallFeature.layering => tr(
      '향수 레이어링 & 나만의 조합을 해금하세요',
      'Unlock perfume layering & saved combos',
    ),
    PaywallFeature.stats => tr(
      '이번 달 · 3개월 · 전체 향기 통계를 확인하세요',
      'Unlock Monthly, 3-Month & All-Time scent stats',
    ),
    PaywallFeature.character => tr(
      '자리마다 다른 나와 마음 달력,\n나를 담은 향수병까지 만나 보세요',
      'See a different you in each place,\nyour mood calendar, and you in a bottle',
      '場所ごとのわたしも気分カレンダーも、\nぜんぶ見られます',
    ),
    PaywallFeature.stickers => tr(
      '향기 클럽에 입장하고\nPRO 스티커를 모아 보세요',
      'Join the scent club and\ncollect the PRO stickers',
      '香りクラブに入って、\nPROステッカーを集めよう',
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
    this.since,
    this.willRenew,
    this.managementUrl,
    this.store = BillingStore.unknown,
    this.source = ProSource.none,
  });

  final bool active;
  final String? productId;
  final DateTime? expiresAt;

  /// PRO를 처음 산 날(스토어가 알려 준 값). 스티커북의 '석 달째 단골'에 씁니다.
  final DateTime? since;
  // 캐시에서 읽을 때는 갱신을 확인하는 동안에만 true다. 그 밖에는 알 수 없어 null이다.
  final bool? willRenew;
  final String? managementUrl;
  final BillingStore store;
  final ProSource source;

  /// 갱신될 예정이던 구독은 스토어가 갱신을 확인할 때까지 만료 뒤 이만큼 PRO로 둡니다(27-01-02 사용자).
  /// 갱신 기록이 늦게 도착해도 돈을 낸 사람에게 '업그레이드'가 보이지 않게 하기 위해서입니다.
  static const renewalGrace = Duration(hours: 1);

  /// PRO로 두는 마지막 시각. 평생 이용권은 null입니다.
  DateTime? get proUntil => willRenew == true ? expiresAt?.add(renewalGrace) : expiresAt;

  bool get isPro => active && (expiresAt == null || proUntil!.isAfter(DateTime.now()));

  /// 만료 시각이 지나 갱신을 확인하고 있는 PRO인지.
  bool get awaitingRenewal => isPro && expiresAt != null && !expiresAt!.isAfter(DateTime.now());

  /// 스토어가 무료라고 확인한 상태. 오프라인·확인 전·만료 시각만 지난 상태는 아닙니다.
  bool get isConfirmedFree => source == ProSource.store && !active;
  ProPlan? get plan => ProPlan.fromProduct(productId);
  bool get isSubscription => isPro && plan != ProPlan.lifetime && expiresAt != null;

  /// 해당 향기 통계 기간 탭이 잠겨 있는지(무료는 1주일만 허용).
  bool isStatsLocked(StatsRange range) => !isPro && range != StatsRange.lastWeek;

  /// 내 컬렉션에 새 향수([id])를 추가할 수 있는지.
  /// 담아 둔 향수도 종류를 바꾸면 새 종류에 자리가 있어야 합니다.
  bool canAddToCollection(
    Set<String> currentCollection,
    String id, {
    Map<String, BottleSetting> settings = const {},
    BottleKind? kind,
  }) {
    final before = settings[id]?.kind ?? BottleKind.full;
    final target = kind ?? before;
    return isPro ||
        (currentCollection.contains(id) && before == target) ||
        collectionCount(currentCollection, settings, target) < freeLimitFor(target);
  }

  /// 향수([id])를 기록할 수 있는지. 무료는 내 컬렉션에 담은 향수만 기록합니다.
  bool canRecord(Set<String> collection, String id) => isPro || collection.contains(id);
}
