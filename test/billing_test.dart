import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/billing/billing_cache.dart';
import 'package:fragrance_diary/core/billing/billing_service.dart';
import 'package:fragrance_diary/core/secure_storage_codec.dart';
import 'package:fragrance_diary/data/auth_user.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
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
  String? expiry,
}) {
  final pro = rc.EntitlementInfo(
    'pro',
    active,
    true,
    '',
    '',
    expiry == null ? ProPlan.lifetime.productId : 'aromemo_pro',
    true,
    productPlanIdentifier: expiry == null ? null : 'annual-autorenewing',
    expirationDate: expiry,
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
    '',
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
    SharedPreferences.setMockInitialValues({});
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

  test('기기에 이전 SDK 계정이 남아 있어도 게스트에 이전 구매를 주지 않는다', () async {
    service.user = first;
    service.current = paid;
    start();
    await tick();
    expect(service.logouts, 1);
    expect(container.read(isProProvider), isFalse);
  });

  test('형식이 틀린 ID와 실패한 로그인은 구매와 복원을 막고 다시 시도한다', () async {
    auth.current = a;
    String? response = 'am_bad';
    start(ids: (_) async => response);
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
    auth.current = a;
    start(ids: (uid) async => uid == a.uid ? delayed.future : second);
    await tick();
    auth.emit(null);
    auth.emit(b);
    await tick();
    delayed.complete(first);
    await tick();
    expect(service.logins.length, 1);
    expect(service.logins.single == second && cache.idFor(b.uid) == second, isTrue);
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
      ('test_x', false, TargetPlatform.iOS, true, false),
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

  test('검증 실패, 비활성, 권한 없음, 만료 또는 잘못된 날짜에는 PRO를 주지 않는다', () {
    for (final info in [
      _info(verification: rc.VerificationResult.failed),
      _info(active: false),
      _info(missing: true),
      _info(expiry: DateTime.now().subtract(const Duration(days: 1)).toIso8601String()),
      _info(expiry: 'invalid'),
    ]) {
      expect(proFromCustomer(info).isPro, isFalse);
    }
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

  test('무료 체험과 월 환산은 실제 선택된 옵션과 일치하는 통화로만 표시한다', () {
    final annual = fakeOffer(ProPlan.annual, trial: true);
    expect(annual.hasWeekTrial, isTrue);
    expect(annual.comparison(fakeOffer(ProPlan.monthly))?.discount, 25);
    expect(annual.comparison(fakeOffer(ProPlan.monthly, currency: 'USD')), isNull);
    expect(fakeOffer(ProPlan.annual).hasTrial, isFalse);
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
