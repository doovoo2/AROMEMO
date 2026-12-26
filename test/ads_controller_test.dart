import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/ads/ads_service.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/state/ads_controller.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_ads.dart';
import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

class _ControlledBilling extends BillingController {
  _ControlledBilling(this._initial);

  final BillingState _initial;

  @override
  BillingState build() => _initial;

  void emit(BillingState next) => state = next;
}

void main() {
  late SharedPreferences prefs;
  late FakeAuthBackend auth;
  late FakeAdsService ads;

  setUp(() async {
    SharedPreferences.setMockInitialValues({AuthController.onboardingKey: true});
    prefs = await SharedPreferences.getInstance();
    auth = FakeAuthBackend();
    ads = FakeAdsService();
    addTearDown(auth.close);
  });

  Future<void> flush() async {
    for (var i = 0; i < 6; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  ProviderContainer createContainer({
    required BillingState billingState,
    bool authReady = true,
    bool onboardingDone = true,
    AdsService? service,
  }) {
    if (!onboardingDone) {
      prefs.remove(AuthController.onboardingKey);
    }
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(auth, ready: authReady),
        billingProvider.overrideWith(() => _ControlledBilling(billingState)),
        adsEnabledProvider.overrideWithValue(true),
        adsServiceProvider.overrideWithValue(service ?? ads),
      ],
    );
    addTearDown(container.dispose);
    container.listen(adsProvider, (_, _) {});
    return container;
  }

  group('AdsController — PRO 사용자는 광고 SDK 미사용', () {
    for (final (label, pro) in [
      (
        '캐시 PRO',
        const ProState(active: true, productId: 'aromemo_pro_lifetime', source: ProSource.cache),
      ),
      ('스토어 PRO', paid),
    ]) {
      test('$label 이면 UMP·요청 설정·초기화·광고 요청이 모두 0회다', () async {
        final container = createContainer(
          billingState: BillingState(connection: BillingConnection.connected, pro: pro),
        );
        await flush();

        final state = container.read(adsProvider);
        expect(state.phase, AdsPhase.idle);
        expect(state.canShowAds, isFalse);
        expect(state.privacyOptionsRequired, isFalse);
        expect(ads.consentUpdateCalls, 0);
        expect(ads.consentFormCalls, 0);
        expect(ads.canRequestCalls, 0);
        expect(ads.privacyStatusCalls, 0);
        expect(ads.requestConfigCalls, 0);
        expect(ads.initializeCalls, 0);
        expect(ads.bannerRequests, isEmpty);
      });
    }
  });

  group('AdsController — 만 14세 미만이라고 답한 기기', () {
    const disabled = BillingState(connection: BillingConnection.disabled);

    test('답하지 않았거나 14세 이상이면 연령 설정을 붙이지 않는다', () async {
      createContainer(billingState: disabled);
      await flush();
      expect(ads.consentUnder14, [false]);
      expect(ads.configUnder14, [false]);
    });

    test('저장된 답변이 있으면 처음부터 아동 보호 설정으로 시작한다', () async {
      await prefs.setBool(Under14Controller.storageKey, true);
      final container = createContainer(billingState: disabled);
      await flush();
      expect(container.read(adsProvider).canShowAds, isTrue);
      expect(ads.consentUnder14, [true]);
      expect(ads.configUnder14, [true]);
    });

    test('실행 중 답하면 광고를 내렸다가 새 설정으로 다시 켜고 초기화는 한 번만 한다', () async {
      final container = createContainer(billingState: disabled);
      final phases = <AdsPhase>[];
      await flush();
      container.listen(adsProvider, (_, next) => phases.add(next.phase));

      await container.read(under14Provider.notifier).set(true);
      await flush();
      expect(phases.first, AdsPhase.idle, reason: '이미 떠 있던 맞춤형 광고를 먼저 내린다');
      expect(container.read(adsProvider).canShowAds, isTrue);
      expect(ads.configUnder14, [false, true]);
      expect(ads.initializeCalls, 1);

      await container.read(under14Provider.notifier).set(false);
      await flush();
      expect(container.read(adsProvider).canShowAds, isTrue);
      expect(ads.configUnder14, [false, true, false]);
      expect(ads.initializeCalls, 1);
    });

    test('첫 초기화가 끝나기 전에 답해도 아동 보호 설정이 적용된 뒤에만 광고를 켠다', () async {
      final container = createContainer(billingState: disabled);
      container.listen(adsProvider, (_, next) {
        if (next.canShowAds) expect(ads.configUnder14.last, container.read(under14Provider));
      });
      for (var i = 0; i < 12; i++) {
        await Future<void>.value();
        if (ads.configUnder14.isNotEmpty) break;
      }
      expect(ads.configUnder14, [false]);
      await container.read(under14Provider.notifier).set(true);
      await flush();
      expect(container.read(adsProvider).canShowAds, isTrue);
      expect(ads.configUnder14.last, isTrue);
    });
  });

  group('AdsController — 동의(UMP) 및 초기화 순서', () {
    test('무료 + 동의 필요 없음이면 요청 설정 뒤 initialize 1회 후 ready가 된다', () async {
      ads
        ..updateSucceeds = true
        ..canRequest = false
        ..onShowConsentForm = () => ads.canRequest = true;

      final container = createContainer(
        billingState: const BillingState(connection: BillingConnection.disabled),
      );
      await flush();

      final state = container.read(adsProvider);
      expect(state.phase, AdsPhase.ready);
      expect(state.canShowAds, isTrue);
      expect(state.privacyOptionsRequired, isFalse);
      expect(ads.consentUpdateCalls, 1);
      expect(ads.consentFormCalls, 1);
      expect(ads.requestConfigCalls, 1);
      expect(ads.initializeCalls, 1);
      expect(
        ads.callLog.indexOf('updateRequestConfiguration'),
        lessThan(ads.callLog.indexOf('initialize')),
      );
    });

    test('동의 창 표시 후 canRequestAds가 false이면 initialize 0회, unavailable이 된다', () async {
      ads
        ..updateSucceeds = true
        ..canRequest = false
        ..privacyRequired = true;

      final container = createContainer(
        billingState: const BillingState(connection: BillingConnection.disabled),
      );
      await flush();

      final state = container.read(adsProvider);
      expect(state.phase, AdsPhase.unavailable);
      expect(state.canShowAds, isFalse);
      expect(state.privacyOptionsRequired, isTrue);
      expect(ads.consentUpdateCalls, 1);
      expect(ads.consentFormCalls, 1);
      expect(ads.requestConfigCalls, 0);
      expect(ads.initializeCalls, 0);
    });

    test('requestConsentInfoUpdate 실패 + 전 실행 동의 있음이면 initialize 1회 후 ready가 된다', () async {
      ads
        ..updateSucceeds = false
        ..canRequest = true;

      final container = createContainer(
        billingState: const BillingState(connection: BillingConnection.disabled),
      );
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.ready);
      expect(ads.consentUpdateCalls, 1);
      expect(ads.consentFormCalls, 0);
      expect(ads.initializeCalls, 1);
    });

    test('requestConsentInfoUpdate 실패 + 전 실행 동의 없음이면 initialize 0회, unavailable이 된다', () async {
      ads
        ..updateSucceeds = false
        ..canRequest = false;

      final container = createContainer(
        billingState: const BillingState(connection: BillingConnection.disabled),
      );
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.unavailable);
      expect(ads.consentUpdateCalls, 1);
      expect(ads.consentFormCalls, 0);
      expect(ads.initializeCalls, 0);
    });

    test('전 실행 동의가 유효하면 갱신 응답 대기 중에도 1회 초기화하고, 이후 동의 거부 시 즉시 unavailable로 전환한다', () async {
      final gate = Completer<bool>();
      ads
        ..updateGate = gate
        ..canRequest = true
        ..onShowConsentForm = () => ads.canRequest = false;

      final container = createContainer(
        billingState: const BillingState(connection: BillingConnection.disabled),
      );
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.ready);
      expect(ads.initializeCalls, 1);

      gate.complete(true);
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.unavailable);
      expect(ads.initializeCalls, 1);
    });
  });

  group('AdsController — 시작 전제 조건과 5초 대기', () {
    test('인증 준비 전에는 시작하지 않고 준비 완료 뒤에 시작한다', () async {
      final container = createContainer(
        billingState: const BillingState(connection: BillingConnection.disabled),
        authReady: false,
      );
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.idle);
      expect(ads.consentUpdateCalls, 0);
      expect(ads.initializeCalls, 0);

      container.updateOverrides([
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(auth, ready: true),
        billingProvider.overrideWith(
          () => _ControlledBilling(const BillingState(connection: BillingConnection.disabled)),
        ),
        adsEnabledProvider.overrideWithValue(true),
        adsServiceProvider.overrideWithValue(ads),
      ]);
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.ready);
      expect(ads.consentUpdateCalls, 1);
      expect(ads.initializeCalls, 1);
    });

    test('온보딩 전에는 시작하지 않고 게스트 계속하기 이후 시작한다', () async {
      final container = createContainer(
        billingState: const BillingState(connection: BillingConnection.disabled),
        onboardingDone: false,
      );
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.idle);
      expect(ads.consentUpdateCalls, 0);
      expect(ads.initializeCalls, 0);

      container.read(authProvider.notifier).continueAsGuest();
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.ready);
      expect(ads.consentUpdateCalls, 1);
      expect(ads.initializeCalls, 1);
    });

    testWidgets('ProSource.none + 결제 켜짐이면 5초 안에 PRO 도착 시 광고를 전혀 시작하지 않는다', (tester) async {
      final billing = _ControlledBilling(
        const BillingState(connection: BillingConnection.waiting, pro: ProState()),
      );
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          billingProvider.overrideWith(() => billing),
          adsEnabledProvider.overrideWithValue(true),
          adsServiceProvider.overrideWithValue(ads),
        ],
      );
      addTearDown(container.dispose);
      container.listen(adsProvider, (_, _) {});

      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(container.read(adsProvider).phase, AdsPhase.idle);
      expect(ads.consentUpdateCalls, 0);
      expect(ads.initializeCalls, 0);

      billing.emit(const BillingState(connection: BillingConnection.connected, pro: paid));
      await tester.pump(const Duration(seconds: 5));

      expect(container.read(adsProvider).phase, AdsPhase.idle);
      expect(ads.consentUpdateCalls, 0);
      expect(ads.initializeCalls, 0);
    });

    testWidgets('ProSource.none + 결제 켜짐이면 5초 안에 무료 스토어 결과가 오면 즉시 시작한다', (tester) async {
      final billing = _ControlledBilling(
        const BillingState(connection: BillingConnection.waiting, pro: ProState()),
      );
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          billingProvider.overrideWith(() => billing),
          adsEnabledProvider.overrideWithValue(true),
          adsServiceProvider.overrideWithValue(ads),
        ],
      );
      addTearDown(container.dispose);
      container.listen(adsProvider, (_, _) {});

      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(ads.consentUpdateCalls, 0);

      billing.emit(const BillingState(connection: BillingConnection.connected, pro: free));
      await tester.pump(Duration.zero);

      expect(container.read(adsProvider).phase, AdsPhase.ready);
      expect(ads.consentUpdateCalls, 1);
      expect(ads.initializeCalls, 1);
    });

    testWidgets('ProSource.none + 결제 켜짐이면 5초 초과 시 무료로 보고 시작한다', (tester) async {
      final billing = _ControlledBilling(
        const BillingState(connection: BillingConnection.waiting, pro: ProState()),
      );
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          billingProvider.overrideWith(() => billing),
          adsEnabledProvider.overrideWithValue(true),
          adsServiceProvider.overrideWithValue(ads),
        ],
      );
      addTearDown(container.dispose);
      container.listen(adsProvider, (_, _) {});

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 4900));
      expect(container.read(adsProvider).phase, AdsPhase.idle);
      expect(ads.consentUpdateCalls, 0);
      expect(ads.initializeCalls, 0);

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(container.read(adsProvider).phase, AdsPhase.ready);
      expect(ads.consentUpdateCalls, 1);
      expect(ads.initializeCalls, 1);
    });
  });

  group('AdsController — 실행 중 PRO 전환과 개인정보 옵션', () {
    test('무료 → PRO는 즉시 idle로 바뀌고, PRO → 무료(만료·환불)는 다시 흐름을 시작하되 SDK는 중복 초기화하지 않는다', () async {
      final billing = _ControlledBilling(
        const BillingState(connection: BillingConnection.connected, pro: free),
      );
      ads.privacyRequired = true;
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          billingProvider.overrideWith(() => billing),
          adsEnabledProvider.overrideWithValue(true),
          adsServiceProvider.overrideWithValue(ads),
        ],
      );
      addTearDown(container.dispose);
      container.listen(adsProvider, (_, _) {});
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.ready);
      expect(container.read(adsProvider).privacyOptionsRequired, isTrue);
      expect(ads.initializeCalls, 1);

      // 무료 → PRO
      billing.emit(const BillingState(connection: BillingConnection.connected, pro: paid));
      await flush();
      expect(container.read(adsProvider).phase, AdsPhase.idle);
      expect(container.read(adsProvider).privacyOptionsRequired, isFalse);

      // PRO 상태에서 개인정보 옵션 호출 시 무시
      await container.read(adsProvider.notifier).showPrivacyOptionsForm();
      expect(ads.privacyFormCalls, 0);

      // PRO → 무료(만료·환불)
      billing.emit(const BillingState(connection: BillingConnection.connected, pro: free));
      await flush();
      expect(container.read(adsProvider).phase, AdsPhase.ready);
      expect(container.read(adsProvider).privacyOptionsRequired, isTrue);
      expect(ads.consentUpdateCalls, 2);
      expect(ads.initializeCalls, 1);
    });

    test('동의 확인 도중 PRO가 되면 진행 중인 결과를 버리고 initialize를 호출하지 않는다', () async {
      final gate = Completer<bool>();
      ads
        ..updateGate = gate
        ..canRequest = false;
      final billing = _ControlledBilling(
        const BillingState(connection: BillingConnection.connected, pro: free),
      );
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          billingProvider.overrideWith(() => billing),
          adsEnabledProvider.overrideWithValue(true),
          adsServiceProvider.overrideWithValue(ads),
        ],
      );
      addTearDown(container.dispose);
      container.listen(adsProvider, (_, _) {});
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.gathering);
      billing.emit(const BillingState(connection: BillingConnection.connected, pro: paid));
      ads.canRequest = true;
      gate.complete(true);
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.idle);
      expect(ads.consentFormCalls, 0);
      expect(ads.initializeCalls, 0);
    });

    test('개인정보 옵션 창 닫힘 뒤 canRequestAds가 false가 되면 unavailable로 전환한다', () async {
      ads
        ..privacyRequired = true
        ..canRequest = true
        ..onShowPrivacyOptionsForm = () => ads.canRequest = false;

      final container = createContainer(
        billingState: const BillingState(connection: BillingConnection.disabled),
      );
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.ready);
      expect(container.read(adsProvider).privacyOptionsRequired, isTrue);

      await container.read(adsProvider.notifier).showPrivacyOptionsForm();
      expect(ads.privacyFormCalls, 1);
      expect(container.read(adsProvider).phase, AdsPhase.unavailable);
      expect(container.read(adsProvider).canShowAds, isFalse);
      expect(container.read(adsProvider).privacyOptionsRequired, isTrue);

      // 다시 동의하면 ready로 복귀
      ads.onShowPrivacyOptionsForm = () => ads.canRequest = true;
      await container.read(adsProvider.notifier).showPrivacyOptionsForm();
      expect(container.read(adsProvider).phase, AdsPhase.ready);
      expect(ads.initializeCalls, 1);
    });

    test('비활성 환경(DisabledAdsService)에서는 시작하지 않고 idle을 유지한다', () async {
      final container = createContainer(
        billingState: const BillingState(connection: BillingConnection.disabled),
        service: const DisabledAdsService(),
      );
      await flush();

      expect(container.read(adsProvider).phase, AdsPhase.idle);
      expect(container.read(adsProvider).privacyOptionsRequired, isFalse);
    });
  });
}
