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
  bool _configured = false;
  bool _wantsOffers = false;
  String? _uid;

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
    _uid = ready ? ref.read(authProvider).account?.uid : null;
    if (!_service.enabled) return const BillingState(connection: BillingConnection.disabled);
    if (!ready) return const BillingState();
    final initial = _initialPro();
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
    // 새 계정 확인을 기다립니다(기존 PRO 사용자가 로그인할 때 광고 SDK가 먼저 켜지지 않게).
    final keepGuestPro = !signedOut && !initial && state.pro.isPro;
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
    final end = pro.expiresAt;
    if (!pro.isPro || end == null) return;
    _expiry = Timer(end.difference(DateTime.now()), () {
      if (!ref.mounted) return;
      // 갱신됐을 수 있으므로 스토어가 확인할 때까지 '무료 확정'으로 보지 않습니다(컬렉션 정리 방지).
      state = state.copyWith(pro: const ProState(source: ProSource.cache));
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
    try {
      String? id = uid == null ? null : _cache.idFor(uid);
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
        if (id == null) {
          id = await ref.read(billingIdSourceProvider)(uid);
          if (!_current(session)) return false;
          if (id == null || !BillingCache.validId(id)) throw const FormatException();
          unawaited(_cache.saveId(uid, id));
        }
        if (await _service.appUserId != id) {
          if (!_current(session)) return false;
          final linked = await _service.logIn(id);
          if (await _service.appUserId != id) throw StateError('Account unavailable');
          _accept(session, linked);
        }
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
  }

  Future<void> refresh({bool paywall = false}) {
    _wantsOffers |= paywall;
    if (!_service.enabled || !ref.read(authReadyProvider)) return Future.value();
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
