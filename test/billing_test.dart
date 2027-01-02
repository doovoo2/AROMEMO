import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/billing/billing_cache.dart';
import 'package:fragrance_diary/core/billing/billing_service.dart';
import 'package:fragrance_diary/core/secure_storage_codec.dart';
import 'package:fragrance_diary/data/auth_user.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

String _random() {
  final rng = Random.secure();
  return List.generate(32, (_) => rng.nextInt(16).toRadixString(16)).join();
}

rc.CustomerInfo _info({
  bool active = true,
  bool missing = false,
  rc.VerificationResult verification = rc.VerificationResult.verified,
  rc.VerificationResult proVerification = rc.VerificationResult.notRequested,
  String? expiry,
  String bought = '',
  DateTime? requested,
  String? product,
  String? base = 'annual-autorenewing',
  rc.Store store = rc.Store.playStore,
}) {
  final pro = rc.EntitlementInfo(
    'pro',
    active,
    true,
    bought,
    bought,
    product ?? (expiry == null ? ProPlan.lifetime.productId : 'aromemo_pro'),
    true,
    store: store,
    productPlanIdentifier: expiry == null ? null : base,
    expirationDate: expiry,
    verification: proVerification,
  );
  return rc.CustomerInfo(
    rc.EntitlementInfos({if (!missing) 'pro': pro}, {}, verification: verification),
    {},
    [],
    [],
    [],
    '',
    '',
    {},
    requested?.toUtc().toIso8601String() ?? '',
    managementURL: 'https://play.google.com/store/account/subscriptions',
  );
}

void main() {
  late SharedPreferences prefs;
  late FakeBilling service;
  late FakeAuthBackend auth;
  late BillingCache cache;
  late AuthAccount a;
  late AuthAccount b;
  late String first;
  late String second;
  late ProviderContainer container;
  late BillingController controller;
  int requests = 0;

  setUp(() async {
    // 게스트로 이미 시작한 기기가 기본이다. 새로 설치한 기기는 이 값을 지우고 시작한다.
    SharedPreferences.setMockInitialValues({AuthController.onboardingKey: true});
    prefs = await SharedPreferences.getInstance();
    cache = BillingCache(prefs, testStore: true);
    service = FakeBilling();
    auth = FakeAuthBackend();
    addTearDown(auth.close);
    addTearDown(service.updates.close);
    a = AuthAccount(uid: _random(), provider: SocialProvider.google);
    b = AuthAccount(uid: _random(), provider: SocialProvider.google);
    first = 'am_${_random()}';
    second = 'am_${_random()}';
    requests = 0;
  });

  void start({BillingIdSource? ids, bool ready = true}) {
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(auth, ready: ready),
        billingServiceProvider.overrideWithValue(service),
        billingIdSourceProvider.overrideWithValue(
          ids ??
              (uid) async {
                requests++;
                return uid == a.uid ? first : second;
              },
        ),
      ],
    );
    addTearDown(container.dispose);
    controller = container.read(billingProvider.notifier);
  }

  Future<void> tick() => Future<void>.delayed(Duration.zero);

  test('인증 준비 전에는 초기화하지 않고, 준비 후 캐시된 계정으로 한 번만 초기화한다', () async {
    auth.current = a;
    await cache.saveId(a.uid, first);
    await cache.savePro(a.uid, paid);
    start(ready: false);
    await tick();
    expect(service.configured, isEmpty);
    container.updateOverrides([
      sharedPreferencesProvider.overrideWithValue(prefs),
      ...authTestOverrides(auth),
      billingServiceProvider.overrideWithValue(service),
      billingIdSourceProvider.overrideWithValue((_) async {
        requests++;
        return first;
      }),
    ]);
    await container.pump();
    await controller.refresh();
    expect(service.configured.length, 1);
    expect(service.configured.single == first, isTrue);
    expect(service.logins, isEmpty);
    expect(requests, 0);
    expect(container.read(proSourceProvider), ProSource.store);
    expect(container.read(isProProvider), isFalse);
  });

  test('게스트 → 로그인 → 로그아웃 → 다른 계정 → 탈퇴에서 ID를 분리하고 캐시를 지운다', () async {
    start();
    await tick();
    expect(service.configured.single == null, isTrue);
    expect(service.logouts, 0);
    auth.emit(a);
    await tick();
    expect(requests, 1);
    expect(service.logins.single == first, isTrue);
    final raw = prefs.getString(BillingCache.idKey)!;
    expect(
      raw.startsWith(SecureStorageCodec.prefix) && !raw.contains(first) && !raw.contains(a.uid),
      isTrue,
    );
    expect(cache.idFor(b.uid) == null, isTrue);
    service.current = paid;
    service.updates.add(null);
    await tick();
    expect(container.read(isProProvider), isTrue);
    auth.emit(null);
    await tick();
    expect(service.logouts, 1);
    expect(prefs.containsKey(BillingCache.idKey), isFalse);
    expect(container.read(isProProvider), isFalse);
    auth.emit(b);
    await tick();
    expect(requests, 2);
    expect(service.logins.last == second, isTrue);
    await container.read(authProvider.notifier).deleteAccount();
    await tick();
    expect(service.logouts, 2);
    expect(prefs.containsKey(BillingCache.idKey), isFalse);
    expect(service.configured.length, 1);
  });

  group('새 폰·재설치에서 PRO가 계정에서 떨어지지 않는다', () {
    test('로그인 화면에 있는 동안 결제를 켜지 않고, 로그인하면 처음부터 계정으로 연결한다', () async {
      await prefs.remove(AuthController.onboardingKey);
      service.current = paid;
      start();
      await tick();
      await controller.refresh();
      expect(service.configured, isEmpty, reason: '게스트로 먼저 켜면 구매가 게스트로 옮겨 간다');
      auth.emit(a);
      await tick();
      expect(service.configured, [first]);
      expect(service.logins, isEmpty);
      expect(container.read(isProProvider), isTrue);
      expect(service.syncs, 0);
    });

    test('게스트로 시작을 고르면 그때 게스트로 연결한다', () async {
      await prefs.remove(AuthController.onboardingKey);
      start();
      await tick();
      expect(service.configured, isEmpty);
      container.read(authProvider.notifier).continueAsGuest();
      await tick();
      expect(service.configured, [null]);
      expect(container.read(billingProvider).connection, BillingConnection.connected);
    });

    test('계정 ID를 받지 못하면 게스트로 켜지 않고 다시 시도한다', () async {
      auth.current = a;
      String? response;
      start(ids: (_) async => response);
      await controller.refresh();
      expect(service.configured, isEmpty);
      expect(container.read(billingProvider).connection, BillingConnection.retry);
      response = first;
      await controller.refresh();
      expect(service.configured, [first]);
      expect(container.read(billingProvider).connection, BillingConnection.connected);
    });

    test('게스트 PRO가 로그인할 때 구매가 옮겨지지 않으면 무료로 확정하기 전에 한 번 맞춘다', () async {
      final ids = [for (final p in sampleCatalog.take(8)) p.id];
      await prefs.setStringList(PrefsDiaryStore.collectionKey, ids);
      service
        ..current = paid
        ..loginKeepsPurchase = false
        ..syncResult = paid;
      start();
      container.listen(collectionLimitProvider, (_, _) {});
      await tick();
      expect(container.read(isProProvider), isTrue);
      final seen = <bool>[];
      container.listen(proProvider, (_, pro) => seen.add(pro.isConfirmedFree));
      auth.emit(a);
      await tick();
      await controller.refresh();
      expect(service.logins, [first]);
      expect(service.syncs, 1);
      expect(service.restores, 0);
      expect(container.read(isProProvider), isTrue);
      expect(seen, isNot(contains(true)), reason: '중간에 무료로 확정하면 컬렉션이 5개로 줄어든다');
      expect(container.read(collectionProvider).toList(), ids);
    });

    test('맞추기에 실패하면 무료로 확정하지 않고 다음 확인 때 다시 맞춘다', () async {
      service
        ..current = paid
        ..loginKeepsPurchase = false
        ..syncFails = true
        ..syncResult = paid;
      start();
      await tick();
      auth.emit(a);
      await tick();
      expect(container.read(proProvider).isConfirmedFree, isFalse);
      expect(container.read(billingProvider).connection, BillingConnection.retry);
      service.syncFails = false;
      await controller.refresh();
      expect(service.syncs, 2);
      expect(container.read(isProProvider), isTrue);
    });

    test('무료 게스트가 로그인하거나 다른 계정으로 바꿀 때는 구매를 옮기지 않는다', () async {
      service.loginKeepsPurchase = false;
      start();
      await tick();
      auth.emit(a);
      await tick();
      auth.emit(b);
      await tick();
      expect(service.logins, [first, second]);
      expect(service.syncs, 0);
    });
  });

  test('기기에 이전 SDK 계정이 남아 있어도 게스트에 이전 구매를 주지 않는다', () async {
    service.user = first;
    service.current = paid;
    start();
    await tick();
    expect(service.logouts, 1);
    expect(container.read(isProProvider), isFalse);
  });

  test('형식이 틀린 ID와 실패한 로그인은 구매와 복원을 막고 다시 시도한다', () async {
    String? response = 'am_bad';
    start(ids: (_) async => response);
    await tick();
    auth.emit(a);
    await controller.refresh(paywall: true);
    expect(await controller.purchase(ProPlan.annual), BillingResult.network);
    expect(service.logins, isEmpty);
    expect(prefs.containsKey(BillingCache.idKey), isFalse);
    response = first;
    service.loginFails = true;
    expect(await controller.purchase(ProPlan.annual), BillingResult.network);
    expect(await controller.restore(), BillingResult.network);
    expect(service.purchases + service.restores, 0);
    expect(container.read(billingProvider).connection, BillingConnection.retry);
    service.loginFails = false;
    await controller.refresh(paywall: true);
    expect(await controller.purchase(ProPlan.annual), BillingResult.purchased);
    expect(service.purchases, 1);
  });

  test('요청 도중 계정이 바뀌면 이전 응답을 무시한다', () async {
    final delayed = Completer<String>();
    start(ids: (uid) async => uid == a.uid ? delayed.future : second);
    await tick();
    auth.emit(a);
    await tick();
    auth.emit(null);
    auth.emit(b);
    await tick();
    delayed.complete(first);
    await tick();
    expect(service.logins.length, 1);
    expect(service.logins.single == second && cache.idFor(b.uid) == second, isTrue);
  });

  test('처음 연결하기 전에 계정이 바뀌면 이전 계정으로 연결하지 않는다', () async {
    final delayed = Completer<String>();
    auth.current = a;
    start(ids: (uid) async => uid == a.uid ? delayed.future : second);
    await tick();
    auth.emit(null);
    auth.emit(b);
    await tick();
    delayed.complete(first);
    await tick();
    expect(service.configured, [second]);
    expect(service.logins, isEmpty);
    expect(cache.idFor(b.uid) == second, isTrue);
  });

  test('중복 결제와 로그아웃 직전 시작한 구매 결과를 차단한다', () async {
    auth.current = a;
    start();
    await controller.refresh(paywall: true);
    service.purchaseGate = Completer<void>();
    final pending = controller.purchase(ProPlan.annual);
    await tick();
    expect(await controller.restore(), BillingResult.canceled);
    auth.emit(null);
    await tick();
    service.purchaseGate!.complete();
    expect(await pending, BillingResult.canceled);
    await tick();
    expect(container.read(isProProvider), isFalse);
    expect(service.logouts, 1);
    expect(service.purchases, 1);
    expect(service.restores, 0);
  });

  test('지원하지 않는 빌드와 키가 없는 빌드는 무료이며 예전 구매 정보는 폐기한다', () async {
    for (final (key, web, platform, debug, allowed) in [
      ('', false, TargetPlatform.android, true, false),
      ('test_x', true, TargetPlatform.android, true, false),
      ('test_x', false, TargetPlatform.iOS, true, true),
      ('test_x', false, TargetPlatform.iOS, false, false),
      ('appl_x', false, TargetPlatform.iOS, false, true),
      ('goog_x', false, TargetPlatform.iOS, false, false),
      ('appl_x', false, TargetPlatform.android, false, false),
      ('test_x', false, TargetPlatform.android, false, false),
      ('test_x', false, TargetPlatform.android, true, true),
      ('goog_x', false, TargetPlatform.android, false, true),
      ('sk_x', false, TargetPlatform.android, true, false),
    ]) {
      expect(canConfigureBilling(key: key, web: web, platform: platform, debug: debug), allowed);
    }
    service.enabled = false;
    await cache.savePro(null, paid);
    await prefs.setString(BillingCache.legacyKey, '{"plan":"annual"}');
    start();
    await controller.refresh(paywall: true);
    expect(service.configured, isEmpty);
    expect(container.read(isProProvider), isFalse);
    expect(prefs.containsKey(BillingCache.legacyKey), isFalse);
  });

  test('검증 실패나 모순된 만료일은 무료 확정에 쓰지 않는다', () {
    for (final info in [
      _info(verification: rc.VerificationResult.failed),
      _info(verification: rc.VerificationResult.failed, missing: true),
      _info(verification: rc.VerificationResult.failed, active: false),
      _info(proVerification: rc.VerificationResult.failed),
      _info(expiry: '2020-01-01T00:00:00Z'),
      _info(expiry: 'invalid'),
      _info(active: false, expiry: 'invalid'),
    ]) {
      final state = proFromCustomer(info);
      expect(state.isPro, isFalse);
      expect(state.isConfirmedFree, isFalse);
    }
  });

  test('스토어가 권한 없음이나 비활성을 확인하면 무료로 확정한다', () {
    for (final info in [
      _info(missing: true),
      _info(active: false),
      _info(active: false, expiry: '2020-01-01T00:00:00Z'),
    ]) {
      final state = proFromCustomer(info);
      expect(state.isPro, isFalse);
      expect(state.isConfirmedFree, isTrue);
    }
  });

  // SDK는 저장해 둔 옛 응답을 먼저 준다. 3일이 지난 응답은 만료일을 지금 시각과 비교하므로,
  // 그사이 갱신된 구독도 비활성으로 나온다.
  test('응답을 받을 때 살아 있던 구독이나 3일 넘은 응답은 무료로 확정하지 않는다', () {
    final now = DateTime.now();
    DateTime ago(int days) => now.subtract(Duration(days: days));
    for (final (reason, info, free) in [
      (
        '7일 전 응답 뒤 갱신됨',
        _info(active: false, expiry: ago(2).toIso8601String(), requested: ago(7)),
        false,
      ),
      (
        '방금 받은 응답에서 이미 끝난 구독',
        _info(active: false, expiry: ago(2).toIso8601String(), requested: now),
        true,
      ),
      ('권한이 없는 옛 응답', _info(missing: true, requested: ago(7)), false),
      (
        '받을 때 이미 끝났던 옛 응답',
        _info(active: false, expiry: ago(9).toIso8601String(), requested: ago(7)),
        false,
      ),
      ('권한이 없는 새 응답', _info(missing: true, requested: now), true),
      ('이틀 된 응답', _info(missing: true, requested: ago(2)), true),
    ]) {
      final state = proFromCustomer(info);
      expect(state.isPro, isFalse, reason: reason);
      expect(state.isConfirmedFree, free, reason: reason);
    }
  });

  test('검증에 실패하지 않은 활성 구독과 평생권은 PRO로 인식한다', () {
    for (final v in rc.VerificationResult.values.where((v) => v != rc.VerificationResult.failed)) {
      expect(proFromCustomer(_info(verification: v)).isPro, isTrue);
    }
    final pro = proFromCustomer(
      _info(expiry: DateTime.now().add(const Duration(days: 1)).toIso8601String()),
    );
    expect(pro.plan, ProPlan.annual);
    expect(pro.isSubscription, isTrue);
    expect(pro.willRenew, isTrue);
    expect(pro.managementUrl, isNotNull);
    expect(proFromCustomer(_info()).plan, ProPlan.lifetime);
  });

  // App Store 상품 ID에는 ':'을 쓸 수 없어 Play와 이름이 다릅니다. iPhone에서 사고 안드로이드에서 로그인해도 알아봅니다.
  test('App Store 상품 ID로 온 PRO도 월간·연간·평생을 알아보고, 캐시에서 읽어도 같다', () async {
    const ids = {
      ProPlan.monthly: 'aromemo_pro_monthly',
      ProPlan.annual: 'aromemo_pro_annual',
      ProPlan.lifetime: 'aromemo_pro_lifetime',
    };
    for (final platform in const [TargetPlatform.iOS, TargetPlatform.android]) {
      debugDefaultTargetPlatformOverride = platform;
      for (final MapEntry(key: plan, value: id) in ids.entries) {
        final lifetime = plan == ProPlan.lifetime;
        final expiry = lifetime
            ? null
            : DateTime.now().add(const Duration(days: 1)).toIso8601String();
        final state = proFromCustomer(
          _info(product: id, base: null, expiry: expiry, store: rc.Store.appStore),
        );
        expect(state.plan, plan, reason: '$platform $id');
        expect(state.isSubscription, !lifetime, reason: id);
        await cache.savePro(a.uid, state);
        expect(cache.readPro(a.uid).isPro, isTrue, reason: id);
        expect(cache.readPro(a.uid).plan, plan, reason: id);
      }
    }
    debugDefaultTargetPlatformOverride = null;
  });

  test('상품 ID는 스토어마다 서로 겹치지 않고, 모르는 상품은 요금제로 읽지 않는다', () {
    for (final plan in ProPlan.values) {
      for (final id in {plan.productId, plan.appleId, plan.name}) {
        expect(ProPlan.fromProduct(id), plan, reason: id);
      }
      // App Store Connect가 받는 글자(영문·숫자·마침표·밑줄·줄표)와 길이.
      expect(plan.appleId, matches(RegExp(r'^[A-Za-z0-9._-]{1,100}$')));
    }
    for (final id in const [null, '', 'aromemo_pro', 'aromemo_pro_annual_2', 'weekly']) {
      expect(ProPlan.fromProduct(id), isNull, reason: '$id');
    }
  });

  test('PRO를 처음 산 날을 스토어에서 받아 캐시에도 남긴다(스티커북의 석 달째 단골)', () async {
    expect(proFromCustomer(_info()).since, isNull, reason: '날짜가 비어 있을 때');
    final state = proFromCustomer(_info(bought: '2026-05-31T01:00:00Z'));
    expect(state.since, DateTime.utc(2026, 5, 31, 1));
    await cache.savePro(a.uid, state);
    expect(cache.readPro(a.uid).since, state.since);
    await cache.savePro(a.uid, paid);
    expect(cache.readPro(a.uid).since, isNull);
    expect(cache.readPro(a.uid).isPro, isTrue);
  });

  for (final (reason, response) in [
    ('서명 검증 실패', _info(verification: rc.VerificationResult.failed)),
    ('잘못된 만료일', _info(expiry: 'invalid')),
    ('활성 상태인데 이미 지난 만료일', _info(expiry: '2020-01-01T00:00:00Z')),
    (
      '갱신되기 전에 받아 둔 응답',
      _info(
        active: false,
        expiry: DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
        requested: DateTime.now().subtract(const Duration(days: 7)),
      ),
    ),
  ]) {
    test('$reason 시 컬렉션과 캐시를 보존하고 이후 무료 확정과 재구독을 반영한다', () async {
      final ids = [for (final p in sampleCatalog.take(8)) p.id];
      await prefs.setStringList(PrefsDiaryStore.collectionKey, ids);
      service.current = paid;
      start();
      container.listen(collectionLimitProvider, (_, _) {});
      await tick();
      expect(container.read(isProProvider), isTrue);
      final lastConfirmed = prefs.getString(BillingCache.proKey);
      expect(lastConfirmed, isNotNull);

      service.current = proFromCustomer(response);
      service.updates.add(null);
      await controller.refresh();
      await tick();
      expect(container.read(collectionProvider).toList(), ids);
      expect(prefs.getStringList(PrefsDiaryStore.collectionKey), ids);
      expect(CollectionController.releasedOf(prefs), isEmpty);
      expect(container.read(releasedNoticeProvider), 0);
      expect(container.read(isProProvider), isFalse);
      expect(prefs.getString(BillingCache.proKey), lastConfirmed);

      service.current = proFromCustomer(_info(active: false));
      await controller.refresh();
      await tick();
      expect(container.read(collectionProvider).toList(), ids.sublist(3));
      expect(CollectionController.releasedOf(prefs), ids.take(3));
      expect(cache.readPro(null).isPro, isFalse);

      service.current = paid;
      await controller.refresh();
      await tick();
      expect(container.read(collectionProvider).toList(), ids);
      expect(CollectionController.releasedOf(prefs), isEmpty);
    });
  }

  test('구매·복원 응답 검증에 실패하면 오류를 알리고 미보유로 확정하지 않는다', () async {
    final failed = proFromCustomer(_info(verification: rc.VerificationResult.failed));
    service
      ..purchaseResult = failed
      ..restoreResult = failed;
    start();
    await controller.refresh(paywall: true);
    expect(await controller.purchase(ProPlan.annual), BillingResult.unverified);
    expect(container.read(proProvider).isConfirmedFree, isFalse);
    expect(await controller.restore(), BillingResult.error);
    expect(container.read(proProvider).isConfirmedFree, isFalse);
    expect(container.read(billingProvider).busy, isFalse);
    service.restoreResult = paid;
    expect(await controller.restore(), BillingResult.restored);
  });

  test('오프라인 시작 시 계정과 환경이 맞는 암호화 캐시만 쓰고 스토어 결과로 교체한다', () async {
    await prefs.setString(BillingCache.proKey, '{"active":true}');
    expect(cache.readPro(null).isPro, isFalse);
    await cache.savePro(null, paid);
    expect(prefs.getString(BillingCache.proKey)!.startsWith(SecureStorageCodec.prefix), isTrue);
    expect(cache.readPro(a.uid).isPro, isFalse);
    expect(BillingCache(prefs, testStore: false).readPro(null).isPro, isFalse);
    service.offline = true;
    start();
    expect(container.read(proSourceProvider), ProSource.cache);
    await tick();
    expect(container.read(isProProvider), isTrue);
    service.offline = false;
    await controller.refresh();
    expect(container.read(proSourceProvider), ProSource.store);
    expect(cache.readPro(null).isPro, isFalse);
  });

  test('만료된 암호화 캐시에서 무료로 시작한다', () async {
    final data =
        '{"uid":null,"testStore":true,"active":true,"productId":"annual","expiresAt":"2020-01-01T00:00:00Z"}';
    await prefs.setString(BillingCache.proKey, SecureStorageCodec.encryptString(prefs, data));
    service.offline = true;
    start();
    expect(container.read(proSourceProvider), ProSource.cache);
    expect(container.read(isProProvider), isFalse);
  });

  test('결제 취소·보류·이미 소유·네트워크·기타를 구분하고 결과에 권한이 있어야 활성화한다', () async {
    start();
    await controller.refresh(paywall: true);
    for (final (error, result) in [
      (rc.PurchasesErrorCode.purchaseCancelledError, BillingResult.canceled),
      (rc.PurchasesErrorCode.paymentPendingError, BillingResult.pending),
      (rc.PurchasesErrorCode.productAlreadyPurchasedError, BillingResult.owned),
      (rc.PurchasesErrorCode.networkError, BillingResult.network),
      (rc.PurchasesErrorCode.offlineConnectionError, BillingResult.network),
      (rc.PurchasesErrorCode.storeProblemError, BillingResult.error),
    ]) {
      service.error = PlatformException(code: error.index.toString());
      expect(await controller.purchase(ProPlan.annual), result);
      expect(container.read(billingProvider).busy, isFalse);
      expect(container.read(isProProvider), isFalse);
    }
    service.error = null;
    for (final code in ['-1', 'NaN', 'Infinity', '1.2', 'unknown']) {
      expect(billingError(PlatformException(code: code)), BillingResult.error);
    }
    service.purchaseResult = free;
    expect(await controller.purchase(ProPlan.annual), BillingResult.error);
    expect(container.read(isProProvider), isFalse);
    expect(await controller.restore(), BillingResult.nothingToRestore);
    service.restoreResult = paid;
    expect(await controller.restore(), BillingResult.restored);
    expect(container.read(isProProvider), isTrue);
  });

  test('월 환산과 할인율은 일치하는 통화로만 계산하고 무료 체험 필드가 없다', () {
    final annual = fakeOffer(ProPlan.annual);
    expect(annual.comparison(fakeOffer(ProPlan.monthly))?.discount, 25);
    expect(annual.comparison(fakeOffer(ProPlan.monthly))?.monthly, 'EUR 3,00');
    expect(annual.comparison(fakeOffer(ProPlan.monthly, currency: 'USD')), isNull);
  });

  test('lib/ 전체에 무료 체험 문구와 코드가 남아 있지 않다', () {
    final forbidden = RegExp(
      r'무료 체험|7일 무료|free trial|無料体験|freePhase|hasTrial',
      caseSensitive: false,
    );
    final hits = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final content = entity.readAsStringSync();
      if (forbidden.hasMatch(content)) {
        hits.add(entity.path.replaceAll(r'\', '/'));
      }
    }
    expect(hits, isEmpty, reason: '무료 체험 잔여 항목 발견: $hits');
  });

  // 저절로 여는 곳은 샘플을 기록한 바로 뒤 하나뿐입니다(27-01-01 사용자 결정, sample_pro_offer_test).
  test('showPaywallSheet는 사용자 탭 처리와 샘플 기록 뒤에만 호출되고 다른 자동 호출 경로가 없다', () {
    const allowedCalls = {
      'lib/features/catalog/my_bottle_card.dart': 1,
      'lib/features/catalog/sample_end_sheet.dart': 1,
      'lib/features/character/scent_character_screen.dart': 1,
      'lib/features/history/scent_stats_sheet.dart': 1,
      'lib/features/record/record_sheet.dart': 1,
      'lib/features/record/sample_pro_offer.dart': 1,
      'lib/features/settings/settings_sheet.dart': 1,
      'lib/features/stickers/sticker_book_screen.dart': 1,
      'lib/features/verdict/sample_verdict_screen.dart': 1,
      'lib/widgets/collection_room.dart': 2,
      'lib/widgets/record_gate.dart': 1,
    };
    final autoTriggers = RegExp(
      r'\b(initState|didChangeDependencies|didUpdateWidget|addPostFrameCallback|Timer)\b',
    );
    final tapContext = RegExp(
      r'\b(onTap|onPressed|onUpgrade|onApply|onAddTap)\s*:|Future<void>\s+(_add|_save|toggleCollection|offerProAfterSample)\s*\(|void\s+openPro\s*\(|Future<bool>\s+(_ensureLayeringUnlocked|openSampleVerdict)\s*\(|if \(preferred == null && space\.isEmpty\) \{|if \(available\(kind\)\) return kind;|if \(seePro != true \|\| !context\.mounted\) return false;|case SampleEnd\.toFull:',
    );
    final found = <String, int>{};

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final rel = entity.path.replaceAll(r'\', '/');
      if (rel == 'lib/widgets/paywall_sheet.dart') continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        // 주석 줄은 제외합니다.
        if (line.trimLeft().startsWith('//')) continue;
        if (!line.contains('showPaywallSheet(')) continue;
        found[rel] = (found[rel] ?? 0) + 1;
        // 호출 위쪽 문맥(최대 16줄)에 자동 실행 훅이 없고 사용자 동작 처리기 안인지 확인합니다.
        final start = i - 16 < 0 ? 0 : i - 16;
        final contextBlock = lines.sublist(start, i + 1).join('\n');
        expect(autoTriggers.hasMatch(contextBlock), isFalse, reason: '$rel:${i + 1} 자동 호출 문맥 감지');
        expect(tapContext.hasMatch(contextBlock), isTrue, reason: '$rel:${i + 1} 사용자 탭 처리기 밖 호출');
      }
    }

    expect(found, allowedCalls);
    expect(found.values.fold<int>(0, (a, b) => a + b), 12);
    final offers = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart'))
          for (final _ in 'offerProAfterSample('.allMatches(f.readAsStringSync()))
            f.path.split(RegExp(r'[/\\]')).last,
    ]..sort();
    expect(offers, ['record_sheet.dart', 'sample_pro_offer.dart'], reason: '새 기록을 저장한 뒤 한 곳');

    // 컬렉션이 찼을 때의 PRO 안내는 collection_room.dart 한 곳에 모았다. 담기·저장·기록 단추에서만 부른다.
    final roomCallers = <String, int>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final rel = entity.path.replaceAll(r'\', '/');
      if (rel == 'lib/widgets/collection_room.dart') continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].contains('chooseCollectionKind(')) continue;
        roomCallers[rel] = (roomCallers[rel] ?? 0) + 1;
        final block = lines.sublist(i - 16 < 0 ? 0 : i - 16, i + 1).join('\n');
        expect(autoTriggers.hasMatch(block), isFalse, reason: '$rel:${i + 1}');
        expect(
          block,
          matches(
            RegExp(
              r'Future<(void|bool)>\s+(_add|_save|_register|toggleCollection|ensureCanRecord)\(',
            ),
          ),
          reason: '$rel:${i + 1}',
        );
      }
    }
    // 직접 등록의 _register는 등록 단추(_save)에서만 부릅니다.
    final custom = File('lib/features/catalog/custom_perfume_screen.dart').readAsStringSync();
    expect('_register('.allMatches(custom), hasLength(2));
    expect(custom, contains('closing = await _register();'));
    expect(roomCallers, {
      'lib/features/catalog/add_perfume_screen.dart': 1,
      'lib/features/catalog/custom_perfume_screen.dart': 1,
      'lib/widgets/collection_toggle.dart': 1,
      'lib/widgets/record_gate.dart': 1,
    });

    // 살까 말까 결과(openSampleVerdict)·병 구분 바꾸기(_pickKind)·다 쓴 샘플 정하기도 사용자 탭 처리 안에서만 부릅니다.
    final verdictCallers = {
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File &&
            entity.path.endsWith('.dart') &&
            entity.readAsStringSync().contains('openSampleVerdict('))
          entity.path.replaceAll(r'\', '/'),
    };
    expect(verdictCallers, {
      'lib/features/verdict/sample_verdict_screen.dart',
      'lib/features/home/wear_check_card.dart',
      'lib/features/catalog/my_bottle_card.dart',
    });
    for (final (path, method) in const [
      ('lib/features/home/wear_check_card.dart', '_openVerdict'),
      ('lib/features/catalog/my_bottle_card.dart', 'openSampleVerdict'),
      ('lib/features/catalog/my_bottle_card.dart', '_pickKind'),
      ('lib/features/catalog/my_bottle_card.dart', 'showSampleEndSheet'),
      ('lib/features/home/sample_end_card.dart', 'showSampleEndSheet'),
    ]) {
      final lines = File(path).readAsLinesSync();
      var tapBindings = 0;
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        if (!RegExp('\\b$method\\b').hasMatch(line)) continue;
        if (RegExp('Future<void>\\s+$method\\s*\\(').hasMatch(line)) continue;
        final start = i - 4 < 0 ? 0 : i - 4;
        final ctx = lines.sublist(start, i + 1).join('\n');
        expect(autoTriggers.hasMatch(ctx), isFalse, reason: '$path:${i + 1} 자동 호출 금지');
        expect(
          RegExp('(onTap|onPressed|onOpen|onOpenVerdict)\\s*:\\s*[\\s\\S]*\\b$method\\b')
              .hasMatch(ctx),
          isTrue,
          reason: '$path:${i + 1}의 $method는 탭 콜백에 연결되어야 함',
        );
        tapBindings++;
      }
      expect(tapBindings, greaterThanOrEqualTo(1), reason: '$path의 $method 탭 연결 확인');
    }

    // 레이어링 PRO 확인은 조합 누르기·길게 눌러 불러오기·향수 추가 세 곳에서만 부릅니다.
    final record = File('lib/features/record/record_sheet.dart').readAsStringSync();
    expect(RegExp(r'await _ensureLayeringUnlocked\(\)').allMatches(record), hasLength(3));
    expect(record, contains("case 'load':\n        if (await _ensureLayeringUnlocked())"));

    // _add / _save / 책갈피(toggleCollection)도 탭 콜백에서만 호출되고 자동 훅에서 호출되지 않는지 확인합니다.
    for (final (path, method) in const [
      ('lib/features/catalog/add_perfume_screen.dart', '_add'),
      ('lib/features/catalog/custom_perfume_screen.dart', '_save'),
      ('lib/features/catalog/catalog_screen.dart', 'toggleCollection'),
      ('lib/features/catalog/perfume_detail_screen.dart', 'toggleCollection'),
    ]) {
      final lines = File(path).readAsLinesSync();
      var tapBindings = 0;
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        if (!RegExp('\\b$method\\b').hasMatch(line)) continue;
        // 메서드 선언 줄은 제외합니다.
        if (RegExp('Future<void>\\s+$method\\s*\\(').hasMatch(line)) continue;
        final start = i - 4 < 0 ? 0 : i - 4;
        final ctx = lines.sublist(start, i + 1).join('\n');
        expect(
          autoTriggers.hasMatch(ctx),
          isFalse,
          reason: '$path:${i + 1} 자동 호출 훅에서 $method 호출 금지',
        );
        expect(
          RegExp('(onTap|onPressed|onAdd)\\s*:\\s*[\\s\\S]*\\b$method\\b').hasMatch(ctx),
          isTrue,
          reason: '$path:${i + 1}의 $method는 탭 콜백에 연결되어야 함',
        );
        tapBindings++;
      }
      expect(tapBindings, greaterThanOrEqualTo(1), reason: '$path의 $method 탭 연결 확인');
    }
    // 책갈피를 부르는 파일은 위에서 확인한 두 화면뿐입니다.
    final bookmarkCallers = {
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File &&
            entity.path.endsWith('.dart') &&
            entity.readAsStringSync().contains('toggleCollection('))
          entity.path.replaceAll(r'\', '/'),
    };
    expect(bookmarkCallers, {
      'lib/widgets/collection_toggle.dart',
      'lib/features/catalog/catalog_screen.dart',
      'lib/features/catalog/perfume_detail_screen.dart',
    });
  });

  test('앱에 가짜 구매와 고정 가격이 없고 저장소에 결제 키가 없다', () {
    final files = Process.runSync('git', [
      'ls-files',
      '--cached',
      '--others',
      '--exclude-standard',
      '--',
      'lib',
      'tool',
      'android',
    ]);
    expect(files.exitCode, 0);
    final key = RegExp(r'\b(test|goog|sk)_[A-Za-z0-9]{16,}');
    final legacy = RegExp(
      r'\bactivate\(|resetToFree|mfd_pro_|price(Krw|Usd|Jpy)|[₩¥]\d|\$\d+\.\d\d',
    );
    final issues = <String>[];
    for (final path in (files.stdout as String).split(RegExp(r'\r?\n'))) {
      if (path.isEmpty || !File(path).existsSync()) continue;
      final text = String.fromCharCodes(File(path).readAsBytesSync());
      if (key.hasMatch(text) ||
          (path.startsWith('lib/') &&
              path.endsWith('.dart') &&
              legacy.hasMatch(File(path).readAsStringSync()))) {
        issues.add(path);
      }
    }
    expect(issues, isEmpty);
  });
}
