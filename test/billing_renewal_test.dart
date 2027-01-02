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
      saved = server = _answer(expires: const Duration(hours: -2));
      final pro = await RevenueCatBilling().customerInfo();
      expect(pro.isPro || pro.isConfirmedFree, isFalse);
      expect(calls.length, 3);

      saved = _answer(expires: const Duration(seconds: -5));
      server = null;
      await expectLater(RevenueCatBilling().customerInfo(), throwsA(isA<PlatformException>()));
    });

    test('갱신 예정이던 구독은 갱신이 확인될 때까지 한 시간은 PRO로 두고, 해지한 구독은 바로 끝낸다', () async {
      for (final active in [true, false]) {
        for (final (reason, ended, willRenew, isPro) in [
          ('갱신 예정인데 방금 끝남', const Duration(seconds: -3), true, true),
          ('갱신 예정인데 50분 지남', const Duration(minutes: -50), true, true),
          ('갱신 예정인데 한 시간 넘게 지남', const Duration(minutes: -61), true, false),
          ('해지했거나 결제에 실패한 구독', const Duration(seconds: -3), false, false),
        ]) {
          saved = server = _answer(expires: ended, active: active, willRenew: willRenew);
          final pro = await RevenueCatBilling().customerInfo();
          expect(pro.isPro, isPro, reason: reason);
          expect(pro.awaitingRenewal, isPro, reason: reason);
          // 스토어가 끝났다고 답한 것만 무료로 확정한다.
          expect(pro.isConfirmedFree, !isPro && !active, reason: reason);
          expect(pro.active, isPro, reason: reason);
        }
      }
    });
  });

  group('다시 묻기', () {
    late SharedPreferences prefs;
    late FakeBilling service;
    late ProviderContainer container;
    final ids = [for (final p in sampleCatalog.take(8)) p.id];

    ProState monthly(Duration expires, {bool renews = false, ProSource source = ProSource.store}) =>
        ProState(
          active: true,
          productId: 'aromemo_pro_monthly',
          expiresAt: DateTime.now().add(expires),
          willRenew: renews,
          source: source,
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

    testWidgets('앱을 켰을 때 갱신 예정이던 구독이 막 끝났으면 답이 올 때까지 PRO로 둔다', (tester) async {
      service.offline = true;
      await start(last: monthly(const Duration(minutes: -10), renews: true));
      expect(isPro(), isTrue);
      await tester.pump(const Duration(minutes: 15));
      expect(isPro(), isTrue);
      expect(service.asked, 5);

      // 스토어가 끝났다고 하면 기다리지 않는다.
      service
        ..offline = false
        ..current = free;
      await container.read(billingProvider.notifier).refresh();
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 10));
      expect(isPro(), isFalse);
      expect(container.read(collectionProvider).length, lessThan(ids.length));
      container.dispose();
    });

    testWidgets('갱신 예정이어도 한 시간이 지났거나 해지한 구독이면 PRO로 두지 않는다', (tester) async {
      service.offline = true;
      for (final last in [
        monthly(const Duration(minutes: -61), renews: true),
        monthly(const Duration(seconds: -5)),
      ]) {
        await start(last: last);
        expect(isPro(), isFalse);
        expect(container.read(proProvider).awaitingRenewal, isFalse);
        container.dispose();
      }
    });

    for (final offline in [false, true]) {
      test('앱을 켜 둔 채 만료 시각을 넘겨도 PRO가 끊기지 않는다(오프라인 $offline)', () async {
        // 만료 시각은 실제 시계로 비교하므로 실제로 기다린다.
        service.current = monthly(const Duration(milliseconds: 400), renews: true);
        await start();
        final seen = <bool>[];
        container.listen(isProProvider, (_, next) => seen.add(next));
        await container.read(billingProvider.notifier).refresh();
        final renewed = monthly(_month, renews: true);
        final waiting = ProState(
          active: true,
          productId: service.current.productId,
          expiresAt: service.current.expiresAt,
          willRenew: true,
          source: ProSource.cache,
        );
        service
          ..offline = offline
          ..current = waiting;
        final before = service.asked;
        await Future<void>.delayed(const Duration(milliseconds: 700));
        expect(service.asked, greaterThan(before));
        expect(container.read(proProvider).awaitingRenewal, isTrue);

        service
          ..offline = false
          ..current = renewed;
        await container.read(billingProvider.notifier).refresh();
        expect(container.read(proProvider).awaitingRenewal, isFalse);
        expect(isPro(), isTrue);
        expect(seen, [true]);
        expect(container.read(collectionProvider).toList(), ids);
        container.dispose();
      });
    }

    test('저장해 둔 정보로 켠 채 오프라인에서 만료 시각을 넘겨도 PRO가 끊기지 않는다', () async {
      service.offline = true;
      await start(last: monthly(const Duration(milliseconds: 400), renews: true));
      expect(isPro(), isTrue);
      // 저장된 값으로는 '다음 결제일'이라고 단정하지 않는다.
      expect(container.read(proProvider).willRenew, isNull);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(isPro(), isTrue);
      expect(container.read(proProvider).awaitingRenewal, isTrue);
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
