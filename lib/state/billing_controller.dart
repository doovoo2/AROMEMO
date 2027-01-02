part of 'providers.dart';

final billingServiceProvider = Provider<BillingService>((_) => RevenueCatBilling());
final billingIdSourceProvider = Provider<BillingIdSource>((_) => fetchBillingId);
final billingProvider = NotifierProvider<BillingController, BillingState>(BillingController.new);
final proProvider = Provider<ProState>((ref) => ref.watch(billingProvider.select((s) => s.pro)));
final isProProvider = Provider<bool>((ref) => ref.watch(proProvider).isPro);
final proSourceProvider = Provider<ProSource>((ref) => ref.watch(proProvider).source);

enum BillingConnection { disabled, waiting, connected, retry }

class BillingState {
  const BillingState({
    this.connection = BillingConnection.waiting,
    this.pro = const ProState(),
    this.offers = const {},
    this.busy = false,
    this.loading = false,
    this.loadError,
  });

  final BillingConnection connection;
  final ProState pro;
  final Map<ProPlan, BillingOffer> offers;
  final bool busy;
  final bool loading;
  final BillingResult? loadError;

  BillingState copyWith({
    BillingConnection? connection,
    ProState? pro,
    Map<ProPlan, BillingOffer>? offers,
    bool? busy,
    bool? loading,
    BillingResult? loadError,
  }) => BillingState(
    connection: connection ?? this.connection,
    pro: pro ?? this.pro,
    offers: offers ?? this.offers,
    busy: busy ?? this.busy,
    loading: loading ?? this.loading,
    loadError: loading != null ? loadError : this.loadError,
  );
}

class BillingController extends Notifier<BillingState> {
  late final BillingService _service;
  late final BillingCache _cache;
  StreamSubscription<void>? _updates;
  Timer? _expiry;

  // 앱으로 막 돌아와 연결이 안 됐거나 갱신이 서버에 늦게 적히면, 다음에 앱을 열 때까지 기다리지 않고 다시 묻는다.
  static const _recheckAfter = [
    Duration(seconds: 5),
    Duration(seconds: 30),
    Duration(minutes: 2),
    Duration(minutes: 10),
  ];
  Timer? _recheck;
  int _rechecks = 0;

  bool _configured = false;
  bool _wantsOffers = false;
  String? _uid;

  // 게스트가 PRO인 채로 로그인했다. 계정이 이미 다른 게스트 ID와 이어져 있으면 RevenueCat은 구매를
  // 옮기지 않으므로, 무료로 확정하기 전에 이 기기의 스토어 구매를 계정에 한 번 맞춘다.
  bool _guestWasPro = false;

  // 위의 일을 마치지 못한 채 앱을 다시 켰다(12-30). 연결 문제가 아닌데도 또 실패하면 그만 기다린다.
  bool _resumedLink = false;

  void _resumeLink() => _guestWasPro = _resumedLink = _cache.linkPending(_uid);

  // SDK 계정 변경, 조회, 결제를 직렬화한다. 계정이 바뀌면 이전 응답은 폐기한다.
  int _session = 0;
  Future<void> _tail = Future.value();
  bool _current(int session) => ref.mounted && session == _session;

  @override
  BillingState build() {
    _service = ref.read(billingServiceProvider);
    _cache = BillingCache(ref.read(sharedPreferencesProvider), testStore: _service.testStore);
    unawaited(_cache.removeLegacy());
    ref.onDispose(() {
      _expiry?.cancel();
      _recheck?.cancel();
      _updates?.cancel();
    });
    // 중간 Provider를 거치면 다음 프레임까지 로그아웃 알림이 늦어질 수 있다.
    var ready = ref.read(authReadyProvider);
    ref.listen(authReadyProvider, (_, next) {
      ready = next;
      if (next) _changeAccount(ref.read(authProvider).account?.uid, initial: true);
    });
    ref.listen(authProvider.select((s) => s.account?.uid), (_, next) {
      if (ready && next != _uid) _changeAccount(next);
    });
    // 로그인 화면에서 게스트로 시작하면 이때 처음 연결한다. 로그인은 위의 계정 변경이 처리한다.
    ref.listen(authProvider.select((s) => s.onboardingDone), (_, done) {
      if (done && _uid == null) unawaited(refresh());
    });
    _uid = ready ? ref.read(authProvider).account?.uid : null;
    if (!_service.enabled) return const BillingState(connection: BillingConnection.disabled);
    if (!ready) return const BillingState();
    final initial = _initialPro();
    _resumeLink();
    // build가 상태를 반환한 다음에만 SDK 작업이 시작된다.
    final session = _session;
    _tail = _tail.then((_) => _refresh(session, false));
    return BillingState(pro: initial);
  }

  void _changeAccount(String? next, {bool initial = false}) {
    final signedOut = _uid != null && _uid != next;
    _session++;
    _uid = next;
    if (signedOut) {
      _expiry?.cancel();
      unawaited(_cache.clearAccount());
      // 빠르게 다른 계정으로 전환해도 로그아웃은 건너뛰지 않는다.
      _tail = _tail.then((_) => _logout());
    }
    if (!_service.enabled) return;
    // 게스트로 산 PRO는 새 계정에 연결하는 동안 유지합니다. 무료였다면 '무료 확정'을 물려받지 않고
    // 새 계정 확인을 기다립니다.
    final keepGuestPro = !signedOut && !initial && state.pro.isPro;
    if (keepGuestPro && next != null) {
      _guestWasPro = true;
      _resumedLink = false;
      unawaited(_cache.saveLink(next));
    } else {
      _resumeLink();
    }
    state = BillingState(pro: keepGuestPro ? state.pro : _initialPro());
    unawaited(refresh());
  }

  ProState _initialPro() {
    final pro = _cache.readPro(_uid);
    _scheduleExpiry(pro);
    return pro;
  }

  void _scheduleExpiry(ProState pro) {
    _expiry?.cancel();
    final end = pro.awaitingRenewal ? pro.proUntil : pro.expiresAt;
    if (!pro.isPro || end == null) return;
    _expiry = Timer(end.difference(DateTime.now()), () {
      if (!ref.mounted) return;
      // 갱신 예정이던 구독은 확인하는 동안 PRO로 남습니다. 아니어도 갱신됐을 수 있으므로 스토어가 확인할 때까지
      // '무료 확정'으로 보지 않습니다(컬렉션 정리 방지).
      final next = state.pro.isPro ? state.pro : _cache.readPro(_uid);
      _scheduleExpiry(next);
      state = state.copyWith(pro: next);
      unawaited(refresh());
    });
  }

  void _accept(int session, ProState pro) {
    if (!_current(session)) return;
    _scheduleExpiry(pro);
    state = state.copyWith(pro: pro);
    // 미확정 응답으로 마지막 정상 결제 정보를 덮어쓰지 않는다.
    if (pro.source == ProSource.store) unawaited(_cache.savePro(_uid, pro));
  }

  Future<void> _logout() async {
    if (!_configured) return;
    try {
      if (!await _service.isAnonymous) await _service.logOut();
    } catch (_) {
      // SDK는 로그아웃 후 새 익명 고객 조회에 실패할 수도 있다. 다음 연결 때 재확인한다.
    }
  }

  Future<bool> _connect(int session) async {
    if (!_current(session)) return false;
    final uid = _uid;
    // 새로 설치해 로그인 화면에 있는 동안 게스트로 먼저 연결하면, SDK가 스토어의 구매를 찾아 원래 계정에서
    // 게스트로 옮겨 버린다. 로그인하거나 게스트로 시작할 때까지 기다린다.
    if (uid == null && !_configured && !ref.read(authProvider).onboardingDone) return false;
    try {
      String? id = uid == null ? null : _cache.idFor(uid);
      // 같은 이유로 계정 ID를 받은 다음에 처음 연결한다.
      if (uid != null && id == null) {
        id = await ref.read(billingIdSourceProvider)(uid);
        if (!_current(session)) return false;
        if (id == null || !BillingCache.validId(id)) throw const FormatException();
        unawaited(_cache.saveId(uid, id));
      }
      if (!_configured) {
        await _service.configure(id);
        _configured = true;
        if (!ref.mounted) return false;
        _updates = _service.changes.listen((_) {
          if (ref.mounted && state.connection == BillingConnection.connected) {
            final current = _session;
            _tail = _tail.then((_) => _readCustomer(current));
          }
        }, onError: (Object _) {});
      }
      if (!_current(session)) return false;
      if (uid == null) {
        // configure(null)은 SDK에 직전 로그인 ID가 남아 있으면 그 ID를 다시 쓴다.
        if (!await _service.isAnonymous) {
          await _logout();
          if (!await _service.isAnonymous) throw StateError('Guest unavailable');
        }
      } else {
        ProState? linked;
        if (await _service.appUserId != id) {
          if (!_current(session)) return false;
          linked = await _service.logIn(id!);
          if (await _service.appUserId != id) throw StateError('Account unavailable');
        }
        if (!_current(session)) return false;
        if (_guestWasPro) {
          if (linked?.isPro != true) {
            try {
              linked = await _service.sync();
            } catch (error) {
              if (!_resumedLink || billingError(error) == BillingResult.network) rethrow;
            }
          }
          if (!_current(session)) return false;
          _guestWasPro = false;
          unawaited(_cache.clearLink());
        }
        if (linked != null) _accept(session, linked);
      }
      if (!_current(session)) return false;
      state = state.copyWith(connection: BillingConnection.connected);
      return true;
    } catch (_) {
      if (_current(session)) state = state.copyWith(connection: BillingConnection.retry);
      return false;
    }
  }

  Future<void> _readCustomer(int session) async {
    if (!_current(session)) return;
    try {
      _accept(session, await _service.customerInfo());
    } catch (_) {
      // 오프라인에서는 마지막 유효 상태와 만료 시각을 유지한다.
    }
    if (_current(session)) _recheckLater(session);
  }

  void _recheckLater(int session) {
    _recheck?.cancel();
    final pro = state.pro;
    if (pro.isPro && !pro.awaitingRenewal || pro.isConfirmedFree) return;
    if (_rechecks == _recheckAfter.length) return;
    // 이 기기에서 확인된 PRO가 없었다면 기다릴 갱신도 없다.
    if (_cache.readPro(_uid).productId == null) return;
    _recheck = Timer(_recheckAfter[_rechecks++], () {
      _tail = _tail.then((_) => _readCustomer(session));
    });
  }

  Future<void> refresh({bool paywall = false}) {
    _wantsOffers |= paywall;
    if (!_service.enabled || !ref.read(authReadyProvider)) return Future.value();
    _recheck?.cancel();
    _rechecks = 0;
    final session = _session;
    if (paywall) state = state.copyWith(loading: true);
    return _tail = _tail.then((_) => _refresh(session, _wantsOffers));
  }

  Future<void> _refresh(int session, bool loadOffers) async {
    final connected = await _connect(session);
    if (!_current(session)) return;
    if (connected) await _readCustomer(session);
    if (!loadOffers || !_current(session)) return;
    if (!_configured) {
      state = state.copyWith(loading: false, loadError: BillingResult.network);
      return;
    }
    try {
      final offers = await _service.offerings();
      if (!_current(session)) return;
      state = state.copyWith(
        offers: offers,
        loading: false,
        loadError: offers.isEmpty ? BillingResult.error : null,
      );
    } catch (error) {
      if (_current(session)) {
        state = state.copyWith(loading: false, offers: const {}, loadError: billingError(error));
      }
    }
  }

  Future<BillingResult> purchase(ProPlan plan) {
    final offer = state.offers[plan];
    if (offer == null || state.pro.isPro) return Future.value(BillingResult.error);
    return _transaction(offer);
  }

  Future<BillingResult> restore() => _transaction(null);

  Future<BillingResult> _transaction(BillingOffer? offer) {
    if (!_service.enabled || !ref.read(authReadyProvider) || state.busy) {
      return Future.value(BillingResult.canceled);
    }
    final session = _session;
    state = state.copyWith(busy: true);
    final result = _tail.then((_) async {
      try {
        if (!await _connect(session)) return BillingResult.network;
        if (!_current(session)) return BillingResult.canceled;
        if (offer != null && state.pro.isPro) return BillingResult.owned;
        final pro = offer == null ? await _service.restore() : await _service.purchase(offer);
        if (!_current(session)) return BillingResult.canceled;
        _accept(session, pro);
        if (!pro.isPro) {
          if (offer == null) {
            return pro.isConfirmedFree ? BillingResult.nothingToRestore : BillingResult.error;
          }
          return pro.isConfirmedFree ? BillingResult.error : BillingResult.unverified;
        }
        return offer == null ? BillingResult.restored : BillingResult.purchased;
      } catch (error) {
        return billingError(error);
      } finally {
        if (_current(session)) state = state.copyWith(busy: false);
      }
    });
    _tail = result.then((_) {});
    return result;
  }
}
