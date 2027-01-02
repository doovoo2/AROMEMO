import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:fragrance_diary/core/billing/billing_service.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;

const paid = ProState(active: true, productId: 'aromemo_pro_lifetime', source: ProSource.store);
const free = ProState(source: ProSource.store);
Override proOverride([ProState value = paid]) => proProvider.overrideWithValue(value);

BillingOffer fakeOffer(ProPlan plan, {String currency = 'EUR'}) {
  final price = switch (plan) {
    ProPlan.annual => 36.0,
    ProPlan.monthly => 4.0,
    ProPlan.lifetime => 85.0,
  };
  return BillingOffer(
    rc.Package(
      plan.packageId,
      rc.PackageType.values.byName(plan.name),
      rc.StoreProduct(
        plan.productId,
        '',
        '',
        price,
        '$currency ${price.toInt()},00',
        currency,
        pricePerMonthString: '$currency 3,00',
      ),
      const rc.PresentedOfferingContext('default', null, null),
    ),
  );
}

class FakeBilling implements BillingService {
  @override
  bool enabled = true;
  @override
  bool testStore = true;
  final configured = <String?>[];
  final logins = <String>[];
  String? user;
  int logouts = 0;
  int purchases = 0;
  int restores = 0;
  int syncs = 0;
  int asked = 0;
  bool offline = false;
  bool loginFails = false;
  bool syncFails = false;
  Object? error;
  ProState current = free;
  ProState purchaseResult = paid;
  ProState restoreResult = free;

  /// null이면 맞추기 뒤에도 권한이 그대로다.
  ProState? syncResult;

  /// 계정이 이미 다른 게스트 ID와 이어져 있으면 RevenueCat은 구매를 옮기지 않는다.
  bool loginKeepsPurchase = true;
  Completer<void>? purchaseGate;
  final updates = StreamController<void>.broadcast(sync: true);
  Map<ProPlan, BillingOffer> products = {for (final p in ProPlan.values) p: fakeOffer(p)};

  @override
  Future<void> configure(String? id) async {
    configured.add(id);
    user = id ?? user;
  }

  @override
  Future<String> get appUserId async => user ?? '';
  @override
  Future<bool> get isAnonymous async => user == null;

  @override
  Future<ProState> logIn(String id) async {
    logins.add(id);
    if (loginFails) throw StateError('offline');
    user = id;
    return loginKeepsPurchase ? current : current = free;
  }

  @override
  Future<void> logOut() async {
    logouts++;
    user = null;
    current = free;
  }

  @override
  Future<ProState> customerInfo() async {
    asked++;
    if (offline) throw StateError('offline');
    return current;
  }

  @override
  Stream<void> get changes => updates.stream;

  @override
  Future<Map<ProPlan, BillingOffer>> offerings() async => products;

  @override
  Future<ProState> purchase(BillingOffer offer) async {
    purchases++;
    await purchaseGate?.future;
    if (error != null) throw error!;
    return current = purchaseResult;
  }

  @override
  Future<ProState> restore() async {
    restores++;
    if (error != null) throw error!;
    return current = restoreResult;
  }

  @override
  Future<ProState> sync() async {
    syncs++;
    if (syncFails) throw StateError('offline');
    return current = syncResult ?? current;
  }
}
