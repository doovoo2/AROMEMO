part of 'record_sheet.dart';

/// 시트의 틀과, 키보드·시트 바닥에 맞춘 아래 여백. 적는 칸이 키보드에 가리지 않게 스크롤도 맞춥니다.
mixin _SheetKeyboard on ConsumerState<RecordSheet>, WidgetsBindingObserver {
  final GlobalKey _rootKey = GlobalKey();
  final GlobalKey _customTagFieldKey = GlobalKey();
  final GlobalKey _memoFieldKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  /// 시트 바닥이 화면에서 보이는 바닥(내비게이션 바 위)보다 아래로 내려간 길이.
  double _bottomOverhang = 0;

  /// 시트 바닥 자체가 화면 하단(screenH)보다 아래로 내려간 길이(모서리 반경 등).
  double _sheetBelowScreen = 0;

  /// 직전 프레임의 키보드 높이(열림/닫힘 방향 판별 및 닫힐 때 튕김 방지용).
  double _lastKeyboardHeight = 0;
  bool _keyboardClosing = false;
  Timer? _keyboardClosingResetTimer;

  /// 키보드가 움직일 때마다 올라갑니다. 시트 내용은 그대로 두고 아래 여백·저장 버튼 자리만
  /// 다시 맞추게 합니다(전에는 프레임마다 시트 전체를 다시 만들었음).
  final ValueNotifier<int> _keyboardTick = ValueNotifier(0);

  // 시트가 올라오는 애니메이션이 끝난 뒤·키보드 애니메이션 중에도 다시 재고 스크롤을 맞춥니다.
  final List<Timer> _measureTimers = [];
  final List<Timer> _focusScrollTimers = [];

  final FocusNode _customTagFocus = FocusNode();
  final FocusNode _memoFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _customTagFocus.addListener(_onInputFocusChanged);
    _memoFocus.addListener(_onInputFocusChanged);
    for (final ms in const [350, 700, 1200]) {
      _measureTimers.add(Timer(Duration(milliseconds: ms), _measureBottomOverhang));
    }
    if (widget.focusMemo) {
      // 시트가 거의 다 올라온 뒤에 키보드를 올립니다.
      _measureTimers.add(Timer(const Duration(milliseconds: 380), _memoFocus.requestFocus));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureBottomOverhang());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final t in _measureTimers) {
      t.cancel();
    }
    _cancelFocusScrollTimers();
    _keyboardClosingResetTimer?.cancel();
    _keyboardTick.dispose();
    _scrollController.dispose();
    _customTagFocus.dispose();
    _memoFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureBottomOverhang());
    final view = View.of(context);
    final nextKeyboard = view.viewInsets.bottom / view.devicePixelRatio;
    final closedAt = _staticBlocked(context) + 1;
    final wasOpen = _lastKeyboardHeight > closedAt;
    final isOpening = nextKeyboard > _lastKeyboardHeight + 1.0;
    final isClosing = nextKeyboard < _lastKeyboardHeight - 1.0;
    final isClosedNow = wasOpen && nextKeyboard <= closedAt;
    _lastKeyboardHeight = nextKeyboard;

    if (isClosing || isClosedNow) {
      // 키보드가 내려가는 동안 BouncingScrollPhysics의 오버스크롤 스프링 튕김을 차단합니다.
      _keyboardClosing = true;
      _keyboardClosingResetTimer?.cancel();
      _keyboardClosingResetTimer = Timer(const Duration(milliseconds: 320), () {
        if (mounted && _keyboardClosing) {
          _keyboardClosing = false;
          _keyboardTick.value++;
        }
      });
      _cancelFocusScrollTimers();
      if (isClosedNow && _hasDiaryInputFocus) {
        // 키보드 내리기/뒤로가기로 닫았을 때 포커스도 함께 해제해 재스크롤을 방지합니다.
        _customTagFocus.unfocus();
        _memoFocus.unfocus();
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _clampScrollOffset());
    } else if (isOpening) {
      _keyboardClosing = false;
      _keyboardClosingResetTimer?.cancel();
    }

    _keyboardTick.value++;
    // 키보드가 올라오는 중에만 포커스된 입력창을 시야 안으로 맞춥니다(내려갈 때는 절대 스크롤 X).
    if (isOpening && _hasDiaryInputFocus) {
      _scheduleScrollFocusedInputIntoView(immediateOnly: true);
    }
  }

  void _clampScrollOffset() {
    if (!mounted || !_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final max = pos.maxScrollExtent;
    if (pos.pixels > max) {
      _scrollController.jumpTo(max);
    } else if (pos.pixels < pos.minScrollExtent) {
      _scrollController.jumpTo(pos.minScrollExtent);
    }
  }

  bool get _hasDiaryInputFocus => _customTagFocus.hasFocus || _memoFocus.hasFocus;

  void _onInputFocusChanged() {
    if (!mounted) return;
    setState(() {});
    if (_hasDiaryInputFocus) {
      _scheduleScrollFocusedInputIntoView();
    }
  }

  void _cancelFocusScrollTimers() {
    for (final t in _focusScrollTimers) {
      t.cancel();
    }
    _focusScrollTimers.clear();
  }

  void _scheduleScrollFocusedInputIntoView({bool immediateOnly = false}) {
    _cancelFocusScrollTimers();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollFocusedInputIntoView());
    if (immediateOnly) return;
    // 모바일 OS/웹 브라우저에서 키보드가 150~350ms에 걸쳐 올라온 뒤에도 한 번 더 위치를 맞춥니다.
    for (final ms in const [140, 320]) {
      _focusScrollTimers.add(Timer(Duration(milliseconds: ms), _scrollFocusedInputIntoView));
    }
  }

  void _scrollFocusedInputIntoView() {
    if (!mounted) return;
    final targetKey = _memoFocus.hasFocus
        ? _memoFieldKey
        : (_customTagFocus.hasFocus ? _customTagFieldKey : null);
    final ctx = targetKey?.currentContext;
    if (ctx == null) return;
    // 여기서 viewInsetsOf를 쓰면 시트 전체가 키보드 높이를 구독해 프레임마다 다시 만들어집니다.
    final media = context.getInheritedWidgetOfExactType<MediaQuery>()?.data;
    final keyboard = math.max(media?.viewInsets.bottom ?? 0, _rawKeyboard(context));
    Scrollable.ensureVisible(
      ctx,
      // 키보드 높이가 보고되면 보이는 영역의 중상단(0.35), 보고되지 않는 모바일 브라우저면 상단부(0.18)로 올립니다.
      alignment: keyboard > 0 ? 0.35 : 0.18,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
    );
  }

  /// 시트가 화면 아래 끝까지 닿는 만큼의 키보드 높이. 반으로 접은 폴더블에서는 시트가 위쪽 절반에만 열리고
  /// 키보드는 아래쪽 절반에 뜨므로, 그때는 시트를 가리지 않습니다([MediaQuery]에 남은 높이만 봅니다).
  double _rawKeyboard(BuildContext context) => _onUpperHalf(context)
      ? 0
      : View.of(context).viewInsets.bottom / View.of(context).devicePixelRatio;

  bool _onUpperHalf(BuildContext context) {
    final view = View.of(context);
    return MediaQuery.sizeOf(context).height < view.physicalSize.height / view.devicePixelRatio - 1;
  }

  /// 늘 아래를 가리는 시스템 영역(내비게이션 바·홈 인디케이터)의 높이. 물리 키보드를 붙이면 화면 키보드 없이
  /// 이만큼만 키보드 높이로 보고되기도 해서, 이보다 높을 때만 화면 키보드가 열린 것으로 봅니다(12-30).
  double _staticBlocked(BuildContext context) {
    final view = View.of(context);
    return math.max(
      _onUpperHalf(context) ? 0.0 : view.viewPadding.bottom / view.devicePixelRatio,
      MediaQuery.viewPaddingOf(context).bottom,
    );
  }

  void _measureBottomOverhang() {
    if (!mounted) return;
    final box = _rootKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final screenH = MediaQuery.sizeOf(context).height;
    // 정적인 하단 시스템 영역만 측정합니다. 키보드 높이는 build에서 실시간 반영합니다.
    final staticBlocked = _staticBlocked(context);
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    final sheetBelow = math.max(0.0, bottom - screenH);
    final overhang = math.max(0.0, bottom - (screenH - staticBlocked));
    // 시트가 아직 올라오는 중이면(바닥이 한참 아래) 무시하고, 다 올라온 뒤 다시 잽니다.
    if (overhang > 160) return;
    if ((overhang - _bottomOverhang).abs() > 0.5 || (sheetBelow - _sheetBelowScreen).abs() > 0.5) {
      setState(() {
        _bottomOverhang = overhang;
        _sheetBelowScreen = sheetBelow;
      });
    }
  }

  /// 시트 틀: 위에 붙은 [header], 스크롤되는 [content], 아래에 붙은 [saveBar].
  /// 펼친 폴드·태블릿처럼 넓으면 가운데 640 폭으로(부위 그림·칩이 너무 퍼지지 않게).
  Widget _frame({
    required Widget header,
    required Widget Function(double mapHeight) content,
    required Widget saveBar,
  }) => SafeArea(
    key: _rootKey,
    top: false,
    bottom: false,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxHeight;
            return ListenableBuilder(
              listenable: _keyboardTick,
              builder: (context, child) => _keyboardFrame(context, height, header, child!, saveBar),
              child: content((height * 0.44).clamp(290.0, 390.0)),
            );
          },
        ),
      ),
    ),
  );

  double _keyboardHeight(BuildContext context) =>
      math.max(MediaQuery.viewInsetsOf(context).bottom, _rawKeyboard(context));

  /// 시트 바닥에서 비워 둘 높이. 글래스 시트는 화면 아래로 (아래 여백 + 모서리 반경)만큼 더 내려가 있고,
  /// 안드로이드 내비게이션 바·키보드도 아래를 가립니다. 그래서 정적 여유(_bottomOverhang)와 실시간
  /// 키보드 높이 중 큰 쪽을 비웁니다.
  double _bottomInset(BuildContext context) {
    final keyboard = _keyboardHeight(context);
    return math.max(keyboard > 0 ? keyboard + _sheetBelowScreen : 0.0, _bottomOverhang);
  }

  /// 키보드 높이에 따라 바뀌는 바깥 틀: 위에 붙은 제목, 스크롤되는 가운데, 아래에 붙은 저장 줄.
  /// 키보드가 움직이는 동안에는 이것만 매 프레임 다시 만들고, 받은 위젯들은 그대로 씁니다.
  /// 저장 줄은 스크롤 영역 밖에 있어 내용을 가리지 않습니다.
  Widget _keyboardFrame(
    BuildContext context,
    double height,
    Widget header,
    Widget content,
    Widget saveBar,
  ) {
    final keyboardOpen = _keyboardHeight(context) > _staticBlocked(context) + 1;
    final bottomInset = math.min(_bottomInset(context), height);
    final available = height - bottomInset;
    // 낮은 화면(접은 플립·화면 나누기)이나 키보드가 올라온 작은 폰에서는 제목도 함께 스크롤하고,
    // 그래도 좁으면 저장 줄을 잠시 숨겨 입력칸 자리를 남깁니다.
    final pinHeader = available >= 420;
    final showBar = keyboardOpen ? available >= 300 : available >= 160;
    // viewInsets가 0으로 보고되는 모바일 웹 브라우저에서만 임시 하단 여유를 둡니다.
    // 네이티브 앱에서는 키보드 닫힘 시 여백 급변/튕김을 막기 위해 사용하지 않습니다.
    final extraFocusSlack = (kIsWeb && !keyboardOpen && _hasDiaryInputFocus) ? 280.0 : 0.0;
    // 제목과 저장 줄이 한꺼번에 바뀌어도 입력 중인 칸이 새로 만들어져 키보드가 닫히지 않게,
    // 쓰지 않는 자리는 빈 칸으로 두고 가운데에는 이름표(key)를 붙입니다.
    const nothing = SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 제목이 함께 스크롤될 때도 내용이 시트 손잡이와 겹치지 않게 위를 조금 비웁니다.
        if (pinHeader) header else const SizedBox(height: 14),
        Expanded(
          key: const ValueKey('record-body'),
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: _keyboardClosing
                ? const ClampingScrollPhysics()
                : const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.only(bottom: 20 + extraFocusSlack),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (pinHeader) nothing else header,
                Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: content),
              ],
            ),
          ),
        ),
        if (showBar) saveBar else nothing,
        SizedBox(height: bottomInset),
      ],
    );
  }
}
