// 구독이 갱신될 무렵 PRO가 무료로 보이던 문제(27-01-02, iPhone 시험 구매에서 한 번).
// SDK는 받은 지 5분이 안 된 답을 만료일이 지났어도 그대로 주고, 새로 묻지 않는다.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/billing/billing_cache.dart';
import 'package:fragrance_diary/core/billing/billing_service.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

String _iso(Duration fromNow) => DateTime.now().add(fromNow).toUtc().toIso8601String();

Map<String, Object?> _answer({
  required Duration expires,
  Duration asked = Duration.zero,
  bool active = true,
  bool willRenew = true,
}) {
  final pro = {
    'identifier': 'pro',
    'isActive': active,
    'willRenew': willRenew,
    'latestPurchaseDate': _iso(const Duration(days: -30)),
    'originalPurchaseDate': _iso(const Duration(days: -30)),
    'productIdentifier': 'aromemo_pro_monthly',
    'isSandbox': false,
    'ownershipType': 'PURCHASED',
    'store': 'APP_STORE',
    'periodType': 'NORMAL',
    'expirationDate': _iso(expires),
    'verification': 'VERIFIED',
  };
  return {
    'entitlements': {
      'all': {'pro': pro},
      'active': {if (active) 'pro': pro},
      'verification': 'VERIFIED',
    },
    'allPurchaseDates': <String, Object?>{},
    'activeSubscriptions': <String>[],
    'allPurchasedProductIdentifiers': <String>[],
    'nonSubscriptionTransactions': <Object?>[],
    'firstSeen': _iso(const Duration(days: -30)),
    'originalAppUserId': '',
    'allExpirationDates': <String, Object?>{},
    'requestDate': _iso(asked),
  };
}

const _month = Duration(days: 30);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('저장된 답', () {
    const channel = MethodChannel('purchases_flutter');
    late Map<String, Object?>? saved;
    late Map<String, Object?>? server;
    late List<String> calls;

    setUp(() {
      calls = [];
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'invalidateCustomerInfoCache':
            saved = null;
          case 'getCustomerInfo':
            // SDK처럼 저장된 답이 있으면 묻지 않고 그대로 준다.
            return saved ??= server ?? (throw PlatformException(code: '10'));
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    });

    test('만료일이 지난 저장된 답이면 버리고 스토어에 새로 묻는다', () async {
      saved = _answer(expires: const Duration(seconds: -5), asked: const Duration(minutes: -2));
      server = _answer(expires: _month);
      final pro = await RevenueCatBilling().customerInfo();
      expect(pro.isPro, isTrue);
      expect(calls, ['getCustomerInfo', 'invalidateCustomerInfoCache', 'getCustomerInfo']);
    });

    test('판단할 수 있는 답은 다시 묻지 않는다', () async {
      saved = _answer(expires: _month);
      expect((await RevenueCatBilling().customerInfo()).isPro, isTrue);
      saved = _answer(expires: const Duration(days: -2), active: false);
      expect((await RevenueCatBilling().customerInfo()).isConfirmedFree, isTrue);
      expect(calls, ['getCustomerInfo', 'getCustomerInfo']);
    });

    test('새 답도 알 수 없으면 한 번만 묻고, 연결이 안 되면 무료로 확정하지 않는다', () async {
      saved = server = _answer(expires: const Duration(seconds: -5));
      final pro = await RevenueCatBilling().customerInfo();
      expect(pro.isPro || pro.isConfirmedFree, isFalse);
      expect(calls.length, 3);

      saved = _answer(expires: const Duration(seconds: -5));
      server = null;
      await expectLater(RevenueCatBilling().customerInfo(), throwsA(isA<PlatformException>()));
    });

    test('막 끝난 구독은 갱신이 늦게 적히는 것일 수 있어 한 시간까지 무료로 확정하지 않는다', () async {
      for (final (reason, ended, willRenew, free) in [
        ('갱신 예정인데 방금 끝남', const Duration(seconds: -3), true, false),
        ('갱신 예정인데 50분 지남', const Duration(minutes: -50), true, false),
        ('갱신 예정인데 한 시간 넘게 지남', const Duration(minutes: -61), true, true),
        ('해지했거나 결제에 실패한 구독', const Duration(seconds: -3), false, true),
      ]) {
        saved = server = _answer(expires: ended, active: false, willRenew: willRenew);
        final pro = await RevenueCatBilling().customerInfo();
        expect(pro.isPro, isFalse, reason: reason);
        expect(pro.isConfirmedFree, free, reason: reason);
      }
    });
  });

  group('다시 묻기', () {
    late SharedPreferences prefs;
    late FakeBilling service;
    late ProviderContainer container;
    final ids = [for (final p in sampleCatalog.take(8)) p.id];

    ProState monthly(Duration expires) => ProState(
      active: true,
      productId: 'aromemo_pro_monthly',
      expiresAt: DateTime.now().add(expires),
      source: ProSource.store,
    );

    Future<void> start({ProState? last}) async {
      SharedPreferences.setMockInitialValues({
        AuthController.onboardingKey: true,
        PrefsDiaryStore.collectionKey: ids,
      });
      prefs = await SharedPreferences.getInstance();
      if (last != null) await BillingCache(prefs, testStore: true).savePro(null, last);
      final auth = FakeAuthBackend();
      addTearDown(auth.close);
      addTearDown(service.updates.close);
      container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          billingServiceProvider.overrideWithValue(service),
        ],
      );
      container.listen(collectionLimitProvider, (_, _) {});
    }

    bool isPro() => container.read(isProProvider);
    setUp(() => service = FakeBilling());

    testWidgets('앱으로 돌아온 순간 연결이 안 됐어도 조금 뒤 다시 물어 PRO로 돌아온다', (tester) async {
      service.offline = true;
      await start(last: monthly(const Duration(seconds: -5)));
      await tester.pump();
      expect(isPro(), isFalse);

      service
        ..offline = false
        ..current = monthly(_month);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(isPro(), isTrue);
      expect(container.read(collectionProvider).toList(), ids);
      container.dispose();
    });

    testWidgets('갱신이 늦게 적히면 컬렉션을 줄이지 않고 기다렸다가 PRO로 돌아온다', (tester) async {
      service.current = const ProState();
      await start(last: monthly(const Duration(seconds: -5)));
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(isPro(), isFalse);
      expect(container.read(collectionProvider).toList(), ids);

      service.current = monthly(_month);
      await tester.pump(const Duration(seconds: 31));
      await tester.pump();
      expect(isPro(), isTrue);
      expect(container.read(releasedNoticeProvider), 0);
      container.dispose();
    });

    testWidgets('끝까지 알 수 없으면 네 번만 더 묻고 멈추며, 앱을 다시 열면 또 묻는다', (tester) async {
      service.current = const ProState();
      await start(last: monthly(const Duration(seconds: -5)));
      container.read(billingProvider);
      await tester.pump();
      expect(service.asked, 1);
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(minutes: 1));
      }
      expect(service.asked, 5);
      await container.read(billingProvider.notifier).refresh();
      await tester.pump(const Duration(seconds: 6));
      expect(service.asked, 7);
      container.dispose();
    });

    testWidgets('PRO였던 적이 없거나 무료가 확인되면 다시 묻지 않는다', (tester) async {
      service.offline = true;
      await start();
      container.read(billingProvider);
      await tester.pump(const Duration(hours: 1));
      expect(service.asked, 1);
      container.dispose();

      service = FakeBilling();
      await start(last: monthly(const Duration(seconds: -5)));
      container.read(billingProvider);
      await tester.pump(const Duration(hours: 1));
      expect(container.read(proProvider).isConfirmedFree, isTrue);
      expect(service.asked, 1);
      container.dispose();
    });
  });
}
