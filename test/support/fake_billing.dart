import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:fragrance_diary/core/billing/billing_service.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;

const paid = ProState(active: true, productId: 'aromemo_pro_lifetime', source: ProSource.store);
const free = ProState(source: ProSource.store);
Override proOverride([ProState value = paid]) => proProvider.overrideWithValue(value);

BillingOffer fakeOffer(ProPlan plan, {bool trial = false, String currency = 'EUR'}) {
  const phase = rc.PricingPhase(
    rc.Period(rc.PeriodUnit.week, 1, 'P1W'),
    null,
    1,
    rc.Price('0', 0, 'EUR'),
    rc.OfferPaymentMode.freeTrial,
  );
  final option = trial
      ? rc.SubscriptionOption(
          'offer',
          plan.productId,
          plan.productId,
          [phase],
          [],
          false,
          null,
          false,
          null,
          phase,
          null,
          null,
          null,
        )
      : null;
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
        defaultOption: option,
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
  bool offline = false;
  bool loginFails = false;
  Object? error;
  ProState current = free;
  ProState purchaseResult = paid;
  ProState restoreResult = free;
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
    return current;
  }

  @override
  Future<void> logOut() async {
    logouts++;
    user = null;
    current = free;
  }

  @override
  Future<ProState> customerInfo() async {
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
}
