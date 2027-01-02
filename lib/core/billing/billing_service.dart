import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;

import '../../data/pro_membership.dart';

typedef BillingIdSource = Future<String?> Function(String uid);

Future<String?> fetchBillingId(String uid) async {
  final auth = FirebaseAuth.instance;
  if (auth.currentUser?.uid != uid) return null;
  final functions = FirebaseFunctions.instanceFor(region: 'asia-northeast3');
  final result = await functions.httpsCallable('getBillingId').call<Object?>();
  final data = result.data;
  if (auth.currentUser?.uid != uid || data is! Map) return null;
  return data['billingId'] as String?;
}

bool canConfigureBilling({
  required String key,
  required bool web,
  required TargetPlatform platform,
  required bool debug,
}) =>
    !web &&
    switch (platform) {
          TargetPlatform.android => RegExp(debug ? r'^(goog|test)_[\w-]+$' : r'^goog_[\w-]+$'),
          TargetPlatform.iOS => RegExp(debug ? r'^(appl|test)_[\w-]+$' : r'^appl_[\w-]+$'),
          _ => null,
        }?.hasMatch(key) ==
        true;

enum BillingResult {
  purchased,
  restored,
  nothingToRestore,
  canceled,
  pending,
  owned,
  network,
  // 스토어 결제는 끝났을 수 있지만 권한을 확인하지 못했다. 다시 결제하지 않게 안내한다.
  unverified,
  error,
}

BillingResult billingError(Object error) {
  if (error is! PlatformException) return BillingResult.error;
  // SDK helper는 음수 인덱스나 유한하지 않은 값에서 예외를 던진다.
  final code = int.tryParse(error.code);
  if (code == null || code < 0) return BillingResult.error;
  return switch (rc.PurchasesErrorHelper.getErrorCode(error)) {
    rc.PurchasesErrorCode.purchaseCancelledError => BillingResult.canceled,
    rc.PurchasesErrorCode.paymentPendingError => BillingResult.pending,
    rc.PurchasesErrorCode.productAlreadyPurchasedError => BillingResult.owned,
    rc.PurchasesErrorCode.networkError ||
    rc.PurchasesErrorCode.offlineConnectionError ||
    rc.PurchasesErrorCode.productRequestTimeout ||
    rc.PurchasesErrorCode.apiEndpointBlocked => BillingResult.network,
    _ => BillingResult.error,
  };
}

BillingStore billingStoreOf(rc.Store store) => switch (store) {
  rc.Store.appStore || rc.Store.macAppStore => BillingStore.appStore,
  rc.Store.playStore => BillingStore.playStore,
  // 테스트 스토어 구매는 지금 쓰는 기기의 스토어 관리 화면으로 보낸다.
  rc.Store.unknownStore || rc.Store.testStore => BillingStore.unknown,
  _ => BillingStore.other,
};

/// 이보다 오래된 응답은 지금 무료라는 근거로 쓰지 않는다. SDK도 이때부터 만료일을 지금 시각과 비교한다.
const _staleAfter = Duration(days: 3);

ProState proFromCustomer(rc.CustomerInfo info) {
  final entitlement = info.entitlements.all['pro'];
  // 검증 실패는 권한이 없는 응답까지 포함해 판단을 보류한다.
  // 무료로 확정하면 사용자의 컬렉션이 5개로 줄어든다.
  if (info.entitlements.verification == rc.VerificationResult.failed ||
      entitlement?.verification == rc.VerificationResult.failed) {
    return const ProState();
  }
  final raw = entitlement?.expirationDate;
  final expiry = raw == null ? null : DateTime.tryParse(raw);
  if (raw != null && expiry == null) return const ProState();
  // Play는 구독 ID와 기본 요금제 ID를 별도 필드로 줄 수 있다.
  final product = entitlement?.productIdentifier;
  final base = entitlement?.productPlanIdentifier;
  ProState proFrom(ProSource source) => ProState(
    active: true,
    productId: base == null || base.isEmpty || product!.contains(':') ? product : '$product:$base',
    expiresAt: expiry,
    since: DateTime.tryParse(entitlement!.originalPurchaseDate),
    willRenew: entitlement.willRenew,
    managementUrl: info.managementURL,
    store: billingStoreOf(entitlement.store),
    source: source,
  );
  // 갱신 예정이던 구독이 막 끝났다면 갱신이 서버에 아직 적히지 않은 것일 수 있어, 확인할 때까지 PRO로 둔다.
  ProState unsettled() {
    final pro = entitlement == null ? const ProState() : proFrom(ProSource.cache);
    return pro.awaitingRenewal ? pro : const ProState();
  }

  if (entitlement == null || !entitlement.isActive) {
    // SDK는 저장해 둔 옛 응답을 먼저 준다. 받을 때 살아 있던 구독은 그사이 갱신됐을 수 있어
    // 새 응답이 올 때까지 무료로 확정하지 않는다.
    final asOf = DateTime.tryParse(info.requestDate);
    final lag = entitlement?.willRenew == true ? ProState.renewalGrace : Duration.zero;
    if (asOf != null &&
        ((expiry != null && expiry.add(lag).isAfter(asOf)) ||
            DateTime.now().difference(asOf) > _staleAfter)) {
      return unsettled();
    }
    return const ProState(source: ProSource.store);
  }
  // 활성 응답의 만료일만 지났다면 갱신 결과를 다시 확인할 때까지 기다린다.
  if (expiry != null && !expiry.isAfter(DateTime.now())) return unsettled();
  return proFrom(ProSource.store);
}

class BillingOffer {
  const BillingOffer(this.package);
  final rc.Package package;
  rc.StoreProduct get _product => package.storeProduct;
  String get price => _product.priceString;

  ({String? monthly, int discount})? comparison(BillingOffer? monthly) {
    if (monthly == null ||
        _product.currencyCode.isEmpty ||
        _product.currencyCode != monthly._product.currencyCode) {
      return null;
    }
    final yearly = _product.price;
    final full = monthly._product.price * 12;
    if (!yearly.isFinite || !full.isFinite || yearly <= 0 || full <= yearly) return null;
    return (monthly: _product.pricePerMonthString, discount: ((1 - yearly / full) * 100).round());
  }
}

abstract interface class BillingService {
  bool get enabled;
  bool get testStore;
  Future<void> configure(String? id);
  Future<String> get appUserId;
  Future<bool> get isAnonymous;
  Future<ProState> logIn(String id);
  Future<void> logOut();
  Future<ProState> customerInfo();
  Stream<void> get changes;
  Future<Map<ProPlan, BillingOffer>> offerings();
  Future<ProState> purchase(BillingOffer offer);
  Future<ProState> restore();

  /// 이 기기의 스토어 구매를 지금 계정에 맞춘다. 복원과 달리 로그인 창이 뜨지 않는다.
  Future<ProState> sync();
}

class RevenueCatBilling implements BillingService {
  static const _key = String.fromEnvironment('AROMEMO_RC_KEY');

  @override
  bool get testStore => _key.startsWith('test_');

  @override
  bool get enabled => canConfigureBilling(
    key: _key,
    web: kIsWeb,
    platform: defaultTargetPlatform,
    debug: kDebugMode,
  );

  @override
  Future<void> configure(String? id) async {
    if (!enabled) return;
    // 복원 오류 등에는 식별자가 담길 수 있어 error 로그도 내보내지 않는다.
    await rc.Purchases.setLogHandler((_, _) {});
    await rc.Purchases.setLogLevel(rc.LogLevel.error);
    await rc.Purchases.configure(
      rc.PurchasesConfiguration(_key)
        ..appUserID = id
        ..entitlementVerificationMode = rc.EntitlementVerificationMode.informational,
    );
  }

  @override
  Future<String> get appUserId => rc.Purchases.appUserID;

  @override
  Future<bool> get isAnonymous => rc.Purchases.isAnonymous;

  @override
  Future<ProState> logIn(String id) async =>
      proFromCustomer((await rc.Purchases.logIn(id)).customerInfo);

  @override
  Future<void> logOut() async {
    await rc.Purchases.logOut();
  }

  // SDK는 받은 지 5분이 안 된 답이면 만료일이 지났어도 그대로 주고 새로 묻지 않는다. 그 답으로 알 수 없으면
  // 버리고 한 번 더 묻는다. 그러지 않으면 갱신된 PRO가 앱을 다시 열 때까지 무료로 보인다.
  @override
  Future<ProState> customerInfo() async {
    final saved = proFromCustomer(await rc.Purchases.getCustomerInfo());
    if (saved.source == ProSource.store) return saved;
    await rc.Purchases.invalidateCustomerInfoCache();
    return proFromCustomer(await rc.Purchases.getCustomerInfo());
  }

  // 리스너는 직전 계정의 마지막 응답을 재생할 수 있다. 현재 계정으로 다시 조회한다.
  @override
  Stream<void> get changes {
    final stream = StreamController<void>();
    void changed(rc.CustomerInfo _) => stream.add(null);
    stream.onListen = () => rc.Purchases.addCustomerInfoUpdateListener(changed);
    stream.onCancel = () => rc.Purchases.removeCustomerInfoUpdateListener(changed);
    return stream.stream;
  }

  @override
  Future<Map<ProPlan, BillingOffer>> offerings() async {
    final offering = (await rc.Purchases.getOfferings()).all['default'];
    return {
      for (final plan in ProPlan.values)
        if (offering?.getPackage(plan.packageId) case final package?)
          if (package.storeProduct.priceString.isNotEmpty) plan: BillingOffer(package),
    };
  }

  @override
  Future<ProState> purchase(BillingOffer offer) async {
    final result = await rc.Purchases.purchase(rc.PurchaseParams.package(offer.package));
    return proFromCustomer(result.customerInfo);
  }

  @override
  Future<ProState> restore() async => proFromCustomer(await rc.Purchases.restorePurchases());

  @override
  Future<ProState> sync() async =>
      proFromCustomer((await rc.Purchases.syncPurchasesForResult()).customerInfo);
}
