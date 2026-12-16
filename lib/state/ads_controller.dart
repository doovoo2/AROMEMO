import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ads/ads_service.dart';
import '../data/pro_membership.dart';
import 'providers.dart';

/// 캐시가 없는 새 설치·재설치에서 결제가 켜져 있을 때 스토어 PRO 결과를 기다리는 최대 시간.
const kAdBillingWaitTimeout = Duration(seconds: 5);

final adsServiceProvider = Provider<AdsService>((_) => createDefaultAdsService());

final adsProvider = NotifierProvider<AdsController, AdsState>(AdsController.new);

enum AdsPhase {
  /// 시작 전·비활성·PRO 사용자.
  idle,

  /// UMP 동의 확인 중.
  gathering,

  /// 동의 확인 및 SDK 초기화 완료(배너 요청 가능).
  ready,

  /// 동의 거부·오류 등으로 이번 실행에서는 광고 없음.
  unavailable,
}

class AdsState {
  const AdsState({this.phase = AdsPhase.idle, this.privacyOptionsRequired = false});

  final AdsPhase phase;
  final bool privacyOptionsRequired;

  bool get canShowAds => phase == AdsPhase.ready;

  AdsState copyWith({AdsPhase? phase, bool? privacyOptionsRequired}) => AdsState(
    phase: phase ?? this.phase,
    privacyOptionsRequired: privacyOptionsRequired ?? this.privacyOptionsRequired,
  );
}

/// 광고 동의(UMP) 및 MobileAds 초기화 컨트롤러.
///
/// - 인증 준비·온보딩 완료·무료 확정 세 조건이 모두 맞을 때만 UMP와 광고 SDK를 시작합니다.
/// - PRO 사용자는 UMP 요청·SDK 초기화·광고 요청을 모두 0회로 유지합니다.
/// - 실행 중 무료 ↔ PRO가 바뀌면 즉시 반영합니다.
/// - 만 14세 미만이라고 답하면 떠 있던 광고를 내리고, 맞춤형이 아닌 광고로 다시 시작합니다.
class AdsController extends Notifier<AdsState> {
  late AdsService _service;
  Timer? _waitTimer;
  bool _waitTimedOut = false;
  bool _started = false;
  bool _sdkInitialized = false;
  Future<bool>? _sdkInitFuture;
  int _sdkInitGeneration = 0;
  bool? _configuredUnder14;
  bool _showingPrivacyForm = false;
  int _generation = 0;

  bool _stale(int gen) => !ref.mounted || gen != _generation || ref.read(isProProvider);

  @override
  AdsState build() {
    _service = ref.read(adsServiceProvider);
    _waitTimer = null;
    _waitTimedOut = false;
    _started = false;
    _sdkInitialized = false;
    _sdkInitFuture = null;
    _sdkInitGeneration = 0;
    _configuredUnder14 = null;
    _showingPrivacyForm = false;
    _generation = 0;

    ref.onDispose(() {
      _generation++;
      _waitTimer?.cancel();
      _waitTimer = null;
    });

    if (!_service.enabled) return const AdsState();

    ref.listen(authReadyProvider, (_, _) => _evaluate());
    ref.listen(authProvider.select((s) => s.onboardingDone), (_, _) => _evaluate());
    // 중간 Provider(proProvider)만 들으면 갱신이 다음 마이크로태스크로 밀릴 수 있어
    // billingProvider도 직접 구독해 PRO 전환을 동기적으로 감지합니다.
    ref.listen(billingProvider, (_, _) => _evaluate());
    ref.listen(proProvider, (_, _) => _evaluate());
    ref.listen(under14Provider, (_, _) {
      if (!_started) return;
      _stopAndReset();
      _evaluate();
    });

    Future.microtask(_evaluate);
    return const AdsState();
  }

  /// [settled]는 상태가 바뀐 순간이 지난 뒤 다시 확인하는 호출입니다.
  void _evaluate({bool settled = false}) {
    if (!ref.mounted || !_service.enabled) return;
    final authReady = ref.read(authReadyProvider);
    final onboardingDone = ref.read(authProvider).onboardingDone;
    final pro = ref.read(proProvider);
    final connection = ref.read(billingProvider).connection;

    if (!authReady || !onboardingDone || pro.isPro) {
      _stopAndReset();
      return;
    }

    if (_started) return;

    final freeConfirmed =
        connection == BillingConnection.disabled ||
        pro.source == ProSource.store ||
        pro.source == ProSource.cache ||
        _waitTimedOut;

    if (!freeConfirmed) {
      _waitTimer ??= Timer(kAdBillingWaitTimeout, () {
        _waitTimer = null;
        if (!ref.mounted) return;
        _waitTimedOut = true;
        _evaluate();
      });
      return;
    }

    // 로그인 순간에는 proProvider가 아직 게스트의 '무료 확정'일 수 있습니다. 멈추는 것은 바로 하고,
    // 시작은 바뀐 값이 모두 반영된 다음에 한 번 더 확인합니다(기존 PRO 사용자에게 광고 동의 창 방지).
    if (!settled) {
      Future.microtask(() => _evaluate(settled: true));
      return;
    }

    _waitTimer?.cancel();
    _waitTimer = null;
    _started = true;
    final gen = ++_generation;
    unawaited(_runConsentAndInit(gen));
  }

  void _stopAndReset() {
    _waitTimer?.cancel();
    _waitTimer = null;
    _waitTimedOut = false;
    _started = false;
    _generation++;
    if (state.phase != AdsPhase.idle || state.privacyOptionsRequired) {
      state = const AdsState();
    }
  }

  Future<void> _runConsentAndInit(int gen) async {
    state = state.copyWith(phase: AdsPhase.gathering);
    var flowFinished = false;

    final updateFuture = _service
        .requestConsentInfoUpdate(under14: ref.read(under14Provider))
        .catchError((Object _) => false);

    // 공식 UMP 권장 순서: 갱신 응답을 기다리는 동안에도 직전 실행의 동의가 이미 유효하면
    // 병렬로 SDK를 1회만 먼저 초기화합니다.
    unawaited(() async {
      final earlyCanRequest = await _safeCanRequestAds();
      if (_stale(gen) || flowFinished || !earlyCanRequest) return;
      final ok = await _ensureSdkInitialized(gen);
      if (_stale(gen) || flowFinished || !ok) return;
      final privacyRequired = await _safePrivacyOptionsRequired();
      if (_stale(gen) || flowFinished) return;
      state = AdsState(phase: AdsPhase.ready, privacyOptionsRequired: privacyRequired);
    }());

    final updated = await updateFuture;
    if (_stale(gen)) return;

    if (updated) {
      try {
        await _service.loadAndShowConsentFormIfRequired();
      } catch (_) {
        // 오류 원문은 버립니다.
      }
      if (_stale(gen)) return;
    }

    final canRequest = await _safeCanRequestAds();
    final privacyRequired = await _safePrivacyOptionsRequired();
    if (_stale(gen)) return;
    flowFinished = true;

    if (canRequest) {
      final ok = await _ensureSdkInitialized(gen);
      if (_stale(gen)) return;
      state = AdsState(
        phase: ok ? AdsPhase.ready : AdsPhase.unavailable,
        privacyOptionsRequired: privacyRequired,
      );
    } else {
      state = AdsState(phase: AdsPhase.unavailable, privacyOptionsRequired: privacyRequired);
    }
  }

  Future<bool> _ensureSdkInitialized(int gen) async {
    final existing = _sdkInitFuture;
    if (existing != null) {
      if (_sdkInitGeneration == gen) return existing;
      // 나이 답변 등으로 다시 시작했으면 이전 초기화가 끝난 뒤 새 설정을 적용합니다.
      await existing;
      if (_stale(gen)) return false;
      return _ensureSdkInitialized(gen);
    }
    final under14 = ref.read(under14Provider);
    if (_sdkInitialized && _configuredUnder14 == under14) return true;
    final future = () async {
      try {
        await _service.updateRequestConfiguration(under14: under14);
        _configuredUnder14 = under14;
        if (_stale(gen)) return false;
        if (!_sdkInitialized) {
          await _service.initialize();
          _sdkInitialized = true;
        }
        return true;
      } catch (_) {
        return false;
      } finally {
        _sdkInitFuture = null;
      }
    }();
    _sdkInitFuture = future;
    _sdkInitGeneration = gen;
    return future;
  }

  Future<bool> _safeCanRequestAds() async {
    try {
      return await _service.canRequestAds();
    } catch (_) {
      return false;
    }
  }

  Future<bool> _safePrivacyOptionsRequired() async {
    try {
      return await _service.isPrivacyOptionsRequired();
    } catch (_) {
      return false;
    }
  }

  /// 설정 화면의 '광고 개인정보 설정' 버튼에서 UMP 개인정보 옵션 창을 엽니다.
  /// 창이 닫힌 뒤 `canRequestAds()`가 false가 되면 즉시 광고를 중단합니다.
  Future<void> showPrivacyOptionsForm() async {
    if (!ref.mounted || !_service.enabled || ref.read(isProProvider)) return;
    if (_showingPrivacyForm) return;
    _showingPrivacyForm = true;
    final gen = _generation;
    try {
      try {
        await _service.showPrivacyOptionsForm();
      } catch (_) {
        // 오류 원문은 버립니다.
      }
      if (_stale(gen)) return;
      final canRequest = await _safeCanRequestAds();
      final privacyRequired = await _safePrivacyOptionsRequired();
      if (_stale(gen)) return;
      if (canRequest) {
        final ok = await _ensureSdkInitialized(gen);
        if (_stale(gen)) return;
        state = AdsState(
          phase: ok ? AdsPhase.ready : AdsPhase.unavailable,
          privacyOptionsRequired: privacyRequired,
        );
      } else {
        state = AdsState(phase: AdsPhase.unavailable, privacyOptionsRequired: privacyRequired);
      }
    } finally {
      _showingPrivacyForm = false;
    }
  }
}
