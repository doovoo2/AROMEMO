import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/tokens.dart';
import '../../data/avatar.dart';
import '../../data/catalog_sort.dart';
import '../../data/diary_place.dart';
import '../../data/layering_combo.dart';
import '../../data/models.dart';
import '../../data/pro_membership.dart';
import '../../data/record_tags.dart';
import '../../data/spray_guide.dart';
import '../../data/weather_service.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/glass_sheet_style.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/avatar_painter.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/diary_scene_view.dart';
import '../../widgets/note_tile.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/pill_toggle.dart';
import '../../widgets/record_gate.dart';
import '../../widgets/surface_card.dart';
import '../avatar/avatar_editor_screen.dart';
import '../catalog/add_perfume_screen.dart';
import '../../pixel/diary_scene.dart';
import 'body_map.dart';
import 'spray_effect.dart';
import 'newest_per_key.dart';
import 'record_sheet_route.dart';
import 'record_weather_row.dart';

/// '뿌리기' 글래스 시트: 향수 → 시점 → 내 아바타 위 부위·횟수 → 저장.
///
/// [initial]을 주면 그 향수로 엽니다. 무료인데 컬렉션에 없는 향수면 먼저 담을지 묻습니다.
/// 담은 향수가 하나도 없으면 고를 것이 없는 시트 대신 향수 찾기부터 열고, 고르면 그 향수로 이어 갑니다.
Future<void> showRecordSheet(BuildContext context, {Perfume? initial}) async {
  if (initial == null) {
    final container = ProviderScope.containerOf(context, listen: false);
    if (container.read(collectionProvider).isEmpty) {
      final id = await Navigator.of(context).push(AddPerfumeScreen.route(pickMode: true));
      if (id == null || !context.mounted) return;
      initial = container.read(catalogByIdProvider)[id];
    }
  }
  if (initial != null && !await ensureCanRecord(context, initial)) return;
  if (!context.mounted) return;
  HapticFeedback.mediumImpact();
  return pushRecordSheet(
    context,
    quality: appSheetQuality(context),
    builder: (hasDraft) => RepaintBoundary(
      child: RecordSheet(initial: initial, hasDraft: hasDraft),
    ),
  );
}

class RecordSheet extends ConsumerStatefulWidget {
  const RecordSheet({super.key, this.initial, this.hasDraft});

  final Perfume? initial;

  /// 닫을 때 물어볼 만한 적던 내용이 있는지 알려 줄 곳.
  final ValueNotifier<bool>? hasDraft;

  @override
  ConsumerState<RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends ConsumerState<RecordSheet> with WidgetsBindingObserver {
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _customTagFocus.addListener(_onInputFocusChanged);
    _memoFocus.addListener(_onInputFocusChanged);
    _customTagController.addListener(_syncDraft);
    _memoController.addListener(_syncDraft);
    for (final ms in const [350, 700, 1200]) {
      _measureTimers.add(Timer(Duration(milliseconds: ms), _measureBottomOverhang));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureBottomOverhang());
  }

  /// 다시 적어야 하는 것만 셉니다. 향수만 고른 것은 다시 고르면 되므로 묻지 않습니다.
  bool get _hasDraft =>
      _total > 0 ||
      _layeredIds.isNotEmpty ||
      _tags.isNotEmpty ||
      _photoBase64 != null ||
      _pickingPhoto ||
      _customTagController.text.trim().isNotEmpty ||
      _memoController.text.trim().isNotEmpty;

  void _syncDraft() => widget.hasDraft?.value = _hasDraft;

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _syncDraft();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureBottomOverhang());
    final view = View.of(context);
    final nextKeyboard = view.viewInsets.bottom / view.devicePixelRatio;
    final wasOpen = _lastKeyboardHeight > 0.5;
    final isOpening = nextKeyboard > _lastKeyboardHeight + 1.0;
    final isClosing = nextKeyboard < _lastKeyboardHeight - 1.0;
    final isClosedNow = wasOpen && nextKeyboard <= 0.5;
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
    final view = View.of(context);
    final rawKeyboard = view.viewInsets.bottom / view.devicePixelRatio;
    // 여기서 viewInsetsOf를 쓰면 시트 전체가 키보드 높이를 구독해 프레임마다 다시 만들어집니다.
    final media = context.getInheritedWidgetOfExactType<MediaQuery>()?.data;
    final keyboard = math.max(media?.viewInsets.bottom ?? 0, rawKeyboard);
    Scrollable.ensureVisible(
      ctx,
      // 키보드 높이가 보고되면 보이는 영역의 중상단(0.35), 보고되지 않는 모바일 브라우저면 상단부(0.18)로 올립니다.
      alignment: keyboard > 0 ? 0.35 : 0.18,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
    );
  }

  void _measureBottomOverhang() {
    if (!mounted) return;
    final box = _rootKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final view = View.of(context);
    final dpr = view.devicePixelRatio;
    final screenH = view.physicalSize.height / dpr;
    // 정적인 하단 시스템 영역(내비게이션 바·홈 인디케이터)만 측정합니다. 키보드 높이는 build에서 실시간 반영합니다.
    final staticBlocked = math.max(
      view.viewPadding.bottom / dpr,
      MediaQuery.viewPaddingOf(context).bottom,
    );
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

  /// '언제?' 칩 순서(하루 흐름대로). 지금 시간에 맞는 시점은 처음부터 골라 둡니다.
  static const _occasionOrder = [
    Occasion.afterShower,
    Occasion.beforeWork,
    Occasion.goingOut,
    Occasion.beforeDate,
    Occasion.afterWorkout,
    Occasion.bedtime,
    Occasion.custom,
  ];

  /// '어떤 향수?' 정렬 칩 순서.
  static const _sortOrder = [
    CatalogSort.defaultOrder,
    CatalogSort.brand,
    CatalogSort.family,
    CatalogSort.concentration,
    CatalogSort.name,
  ];

  final DateTime _openedAt = DateTime.now();
  late String? _perfumeId = widget.initial?.id;
  late String? _pinnedId = widget.initial?.id;
  final List<String> _layeredIds = [];
  late final Occasion _suggested = Occasion.suggestFor(_openedAt);
  late Occasion _occasion = _suggested;
  BodyView _view = BodyView.front;

  /// 향수별 부위·횟수(향수 ID → 부위 → 횟수). 향수를 고르기 전에 누른 횟수는 '' 아래에 둡니다.
  final Map<String, Map<BodyPart, int>> _countsBy = {};

  /// 지금 부위를 탭하면 횟수가 더해지는 향수(메인 또는 레이어링 향수).
  String? _activeId;

  /// 되돌리기용 이전 상태들(최근 60개). 향수를 바꾸거나 레이어링을 뺀 것도 되돌립니다.
  final List<_SprayState> _history = [];
  BodyPart? _selected;
  bool _searching = false;
  String _query = '';
  CatalogSort _sort = CatalogSort.defaultOrder;
  bool _ascending = true;
  String? _categoryFilter;
  final Set<String> _precached = {};

  // Step 4: 해시태그 · 한 줄 메모(30자) · 사진 첨부
  RecordTagCategory _tagCategory = RecordTagCategory.mood;
  final List<String> _tags = [];
  final TextEditingController _customTagController = TextEditingController();
  final TextEditingController _memoController = TextEditingController();
  final FocusNode _customTagFocus = FocusNode();
  final FocusNode _memoFocus = FocusNode();
  String? _photoBase64;
  Uint8List? _photoBytes;
  bool _pickingPhoto = false;

  /// 지금 탭이 들어가는 향수의 키.
  String get _activeKey => _activeId ?? _perfumeId ?? '';

  /// 이번 기록에 뿌리는 향수들(메인 → 레이어링 순).
  List<String> get _sprayIds => [?_perfumeId, ..._layeredIds];

  /// 레이어링 중인지(향수가 둘 이상).
  bool get _layering => _perfumeId != null && _layeredIds.isNotEmpty;

  /// 모든 향수를 합친 부위별 횟수.
  Map<BodyPart, int> get _counts => SprayLog.mergePerfumePoints(_countsBy);

  /// 지금 뿌리는 향수의 부위별 횟수.
  Map<BodyPart, int> get _activeCounts => _countsBy[_activeKey] ?? const {};

  int _totalOf(String id) => (_countsBy[id] ?? const {}).values.fold(0, (sum, v) => sum + v);

  int get _total => _countsBy.keys.fold(0, (sum, id) => sum + _totalOf(id));

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _customTagFocus.removeListener(_onInputFocusChanged);
    _memoFocus.removeListener(_onInputFocusChanged);
    for (final t in _measureTimers) {
      t.cancel();
    }
    _cancelFocusScrollTimers();
    _keyboardClosingResetTimer?.cancel();
    _keyboardTick.dispose();
    _scrollController.dispose();
    _customTagController.dispose();
    _memoController.dispose();
    _customTagFocus.dispose();
    _memoFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheSelected();
  }

  /// 분사 이펙트의 노트 그림을 미리 읽어 첫 탭에서 깜빡이지 않게 합니다.
  void _precacheSelected() {
    final id = _activeId ?? _perfumeId;
    if (id == null || _precached.contains(id)) return;
    final p = ref.read(catalogByIdProvider)[id];
    if (p == null) return;
    _precached.add(id);
    for (final s in SprayEffect.forPerfume(p, Colors.transparent).sprites) {
      precacheImage(AssetImage(s), context);
    }
  }

  String _nameOf(String id) => ref.read(catalogByIdProvider)[id]?.nameLocal ?? '';

  /// 메인 향수를 고릅니다. 같은 향수를 한 번 더 누르면 선택을 취소합니다.
  /// 이미 다른 향수로 횟수를 눌러 두었다면 그 횟수는 초기화합니다(되돌리기로 복구 가능).
  void _selectPerfume(String id, {bool allowToggleOff = true}) {
    HapticFeedback.selectionClick();
    final prev = _perfumeId;
    if (id == prev) {
      if (!allowToggleOff) return;
      final hadCounts = _totalOf(id) > 0;
      setState(() {
        if (hadCounts) _snapshot();
        _countsBy.remove(id);
        if (_layeredIds.isNotEmpty) {
          _perfumeId = _layeredIds.removeAt(0);
          _activeId = _perfumeId;
        } else {
          _perfumeId = null;
          _activeId = null;
        }
      });
      if (hadCounts) {
        showAppToast(
          context,
          tr(
            '${_nameOf(id)} 선택을 취소했어요 · 되돌리기로 복구할 수 있어요',
            'Deselected ${_nameOf(id)} · Undo brings sprays back',
            '${_nameOf(id)}の選択を解除しました · 「元に戻す」で復元できます',
          ),
          icon: Icons.undo_rounded,
        );
      }
      return;
    }
    final cleared = prev != null && _totalOf(prev) > 0;
    setState(() {
      if (cleared) _snapshot();
      if (prev == null) {
        // 향수를 고르기 전에 누른 횟수는 처음 고른 향수의 것으로 옮깁니다.
        final pending = _countsBy.remove('');
        if (pending != null && pending.isNotEmpty) _countsBy[id] = pending;
      } else {
        _countsBy.remove(prev);
      }
      _perfumeId = id;
      // 레이어링해 둔 향수를 메인으로 고르면 그 향수의 횟수는 그대로 메인 것이 됩니다.
      _layeredIds.remove(id);
      _activeId = id;
    });
    _precacheSelected();
    if (cleared) {
      showAppToast(
        context,
        tr(
          '향수를 바꿔서 ${_nameOf(prev)}의 횟수를 초기화했어요 · 되돌리기로 복구할 수 있어요',
          'Switched perfume · ${_nameOf(prev)} sprays were cleared (Undo brings them back)',
          '香水を切り替えたため${_nameOf(prev)}の回数をリセットしました · 「元に戻す」で復元できます',
        ),
        icon: Icons.restart_alt_rounded,
      );
    }
  }

  /// 레이어링 중 지금 뿌리는 향수를 바꿉니다(이후 탭은 이 향수로 셉니다).
  void _setActive(String id) {
    if (id == _activeKey) return;
    HapticFeedback.selectionClick();
    setState(() => _activeId = id);
    _precacheSelected();
  }

  void _addLayered(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      _layeredIds.add(id);
      _activeId = id;
    });
    _precacheSelected();
    showAppToast(
      context,
      tr(
        '지금 뿌리는 향수: ${_nameOf(id)} · 부위를 탭하면 이 향수로 셉니다',
        'Now spraying ${_nameOf(id)} · taps count for this perfume',
        '今つけている香水：${_nameOf(id)} · 部位をタップするとこの香水で数えます',
      ),
      icon: Icons.layers_rounded,
    );
  }

  /// 조합 이름(비어 있으면 향수 이름을 이어서).
  String _comboLabel(LayeringCombo c) =>
      c.name.isNotEmpty ? c.name : c.perfumeIds.map(_nameOf).join(' × ');

  void _showComboLimitMessage() {
    showAppToast(
      context,
      tr(
        '조합은 ${LayeringCombo.maxCount}개까지 저장할 수 있어요. 하나를 지운 뒤 다시 저장해 주세요',
        'You can save up to ${LayeringCombo.maxCount} combos. Delete one, then save again',
        'レイヤリングは${LayeringCombo.maxCount}件まで保存できます。1件削除してからもう一度保存してください',
      ),
      icon: Icons.info_outline_rounded,
    );
  }

  /// 지금 레이어링 구성을 '내 조합'으로 저장합니다(같은 구성이 있으면 덮어씀).
  Future<void> _saveCombo() async {
    if (!_layering) return;
    final ids = _sprayIds;
    if (!ref.read(layeringCombosProvider.notifier).canSave(ids)) {
      _showComboLimitMessage();
      return;
    }
    final existing = ref.read(layeringCombosProvider).where((c) => c.samePerfumes(ids)).firstOrNull;
    final result = await showDialog<(String, bool)>(
      context: context,
      builder: (_) => _ComboNameDialog(
        title: existing == null
            ? tr('내 레이어링 조합 저장', 'Save my layering combo')
            : tr('저장된 조합 다시 저장', 'Update saved combo'),
        initialName: existing?.name ?? '',
        hint: ids.map(_nameOf).join(' × '),
        sprayTotal: _total,
      ),
    );
    if (result == null || !mounted) return;
    final (name, withPattern) = result;
    final saved = ref
        .read(layeringCombosProvider.notifier)
        .save(
          perfumeIds: ids,
          name: name,
          points: withPattern
              ? {
                  for (final id in ids)
                    if (_totalOf(id) > 0) id: Map.of(_countsBy[id]!),
                }
              : const {},
        );
    if (saved == null) {
      _showComboLimitMessage();
      return;
    }
    HapticFeedback.mediumImpact();
    showAppToast(
      context,
      tr(
        '내 조합에 저장했어요 · ${_comboLabel(saved)}',
        'Saved to my combos · ${_comboLabel(saved)}',
        'マイレイヤリングに保存しました · ${_comboLabel(saved)}',
      ),
      icon: Icons.bookmark_added_rounded,
    );
  }

  /// 저장한 조합을 불러옵니다. 지금까지 누른 횟수는 조합 것으로 바뀌고, 되돌리기로 복구됩니다.
  void _applyCombo(LayeringCombo c) {
    final byId = ref.read(catalogByIdProvider);
    final ids = [
      for (final id in c.perfumeIds)
        if (byId.containsKey(id)) id,
    ];
    if (ids.isEmpty || ids.first != c.mainId) {
      showAppToast(
        context,
        tr('이 조합의 메인 향수를 찾을 수 없어요', "Can't find this combo's main perfume"),
        icon: Icons.info_outline_rounded,
      );
      return;
    }
    HapticFeedback.selectionClick();
    final owned = ref.read(collectionProvider).contains(ids.first);
    setState(() {
      if (_perfumeId != null || _total > 0) _snapshot();
      _perfumeId = ids.first;
      if (!owned) _pinnedId = ids.first;
      _layeredIds
        ..clear()
        ..addAll(ids.skip(1));
      _countsBy.clear();
      for (final id in ids) {
        final parts = c.points[id];
        if (parts != null && parts.isNotEmpty) _countsBy[id] = Map.of(parts);
      }
      _activeId = ids.first;
      _selected = null;
    });
    _precacheSelected();
    showAppToast(
      context,
      c.hasPattern
          ? tr(
              '‘${_comboLabel(c)}’ 조합을 불러왔어요 · 부위·횟수도 채웠어요',
              'Loaded ‘${_comboLabel(c)}’ with its spray spots',
              '「${_comboLabel(c)}」を読み込みました · 部位・回数も入力しました',
            )
          : tr(
              '‘${_comboLabel(c)}’ 조합을 불러왔어요',
              'Loaded ‘${_comboLabel(c)}’',
              '「${_comboLabel(c)}」を読み込みました',
            ),
      icon: Icons.layers_rounded,
    );
  }

  /// 레이어링은 PRO 기능입니다. 무료면 안내 화면을 띄우고, 그 자리에서 풀렸을 때만 true.
  Future<bool> _ensureLayeringUnlocked() async {
    if (ref.read(isProProvider)) return true;
    final unlocked = await showPaywallSheet(context, trigger: PaywallFeature.layering);
    return unlocked && mounted;
  }

  /// 조합을 길게 누르면: 불러오기 · 이름 바꾸기 · 삭제.
  Future<void> _manageCombo(LayeringCombo c) async {
    HapticFeedback.mediumImpact();
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      // 가로로 눕힌 폰처럼 낮은 화면에서도 '조합 삭제'까지 보이고, 그래도 모자라면 스크롤됩니다.
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _comboLabel(c),
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          for (final (i, id) in c.perfumeIds.indexed)
                            '${'①②③'[i]} ${_nameOf(id)}'
                                '${c.points[id] == null ? '' : ' · ${SprayLog.summaryOf(c.points[id]!)}'}',
                        ].join('\n'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.layers_rounded),
                  title: Text(tr('불러오기', 'Load')),
                  onTap: () => Navigator.of(ctx).pop('load'),
                ),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: Text(tr('이름 바꾸기', 'Rename')),
                  onTap: () => Navigator.of(ctx).pop('rename'),
                ),
                ListTile(
                  leading: Icon(Icons.delete_outline_rounded, color: theme.colorScheme.error),
                  title: Text(
                    tr('조합 삭제', 'Delete combo'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  onTap: () => Navigator.of(ctx).pop('delete'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    switch (action) {
      case 'load':
        if (await _ensureLayeringUnlocked()) _applyCombo(c);
      case 'rename':
        final result = await showDialog<(String, bool)>(
          context: context,
          builder: (_) => _ComboNameDialog(
            title: tr('조합 이름 바꾸기', 'Rename combo'),
            initialName: c.name,
            hint: c.perfumeIds.map(_nameOf).join(' × '),
            sprayTotal: 0,
          ),
        );
        if (result != null && mounted) {
          ref.read(layeringCombosProvider.notifier).rename(c.id, result.$1);
        }
      case 'delete':
        // 시트를 닫은 뒤에도 되돌릴 수 있게 ref 대신 컨트롤러를 잡아 둡니다.
        final combos = ref.read(layeringCombosProvider.notifier);
        final index = ref.read(layeringCombosProvider).indexWhere((e) => e.id == c.id);
        if (index < 0) return;
        combos.remove(c.id);
        showAppToast(
          context,
          tr(
            '‘${_comboLabel(c)}’ 조합을 지웠어요',
            'Deleted ‘${_comboLabel(c)}’',
            '「${_comboLabel(c)}」を削除しました',
          ),
          icon: Icons.delete_outline_rounded,
          actionLabel: tr('되돌리기', 'Undo', '元に戻す'),
          onAction: () {
            if (combos.restore(c, index) || !mounted) return;
            showAppToast(
              context,
              tr(
                '같은 조합이 있거나 30개가 차서 되돌리지 못했어요',
                "Couldn't undo: the combo exists or all 30 slots are full",
                '同じ組み合わせがあるか、30個に達しているため戻せません',
              ),
              icon: Icons.info_outline_rounded,
            );
          },
        );
    }
  }

  void _removeLayered(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_totalOf(id) > 0) _snapshot();
      _layeredIds.remove(id);
      _countsBy.remove(id);
      if (_activeId == id) _activeId = _perfumeId;
    });
  }

  void _snapshot() {
    _history.add(
      _SprayState(
        perfumeId: _perfumeId,
        layeredIds: List.of(_layeredIds),
        countsBy: {for (final e in _countsBy.entries) e.key: Map.of(e.value)},
        activeId: _activeId,
      ),
    );
    if (_history.length > 60) _history.removeAt(0);
  }

  void _increment(BodyPart part) {
    if (_total >= SprayLog.maxTotalSprays) {
      HapticFeedback.selectionClick();
      if (_selected != part) setState(() => _selected = part);
      showAppToast(
        context,
        tr(
          '한 번에 최대 ${SprayLog.maxTotalSprays}회까지 기록할 수 있어요',
          'Up to ${SprayLog.maxTotalSprays} sprays per log',
          '1回の記録は最大${SprayLog.maxTotalSprays}回までです',
        ),
        icon: Icons.info_outline_rounded,
      );
      return;
    }
    HapticFeedback.lightImpact();
    setState(() {
      _snapshot();
      final counts = _countsBy.putIfAbsent(_activeKey, () => {});
      counts[part] = (counts[part] ?? 0) + 1;
      _selected = part;
    });
  }

  /// 지금 뿌리는 향수의 그 부위 횟수를 1 줄입니다.
  void _decrement(BodyPart part) {
    final counts = _countsBy[_activeKey];
    final current = counts?[part] ?? 0;
    if (counts == null || current == 0) {
      // 다른 레이어링 향수만 뿌린 부위면, 어느 향수를 빼야 하는지 알려 줍니다.
      if (_layering && (_counts[part] ?? 0) > 0) {
        HapticFeedback.selectionClick();
        setState(() => _selected = part);
        showAppToast(
          context,
          tr(
            '여기엔 ${_nameOf(_activeKey)} 뿌린 횟수가 없어요 · 위에서 향수를 바꿔 빼 주세요',
            'No ${_nameOf(_activeKey)} sprays here · switch the perfume above to remove',
            'ここには${_nameOf(_activeKey)}の回数がありません · 上で香水を切り替えて減らしてください',
          ),
          icon: Icons.info_outline_rounded,
        );
      }
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _snapshot();
      if (current == 1) {
        counts.remove(part);
        if (counts.isEmpty) _countsBy.remove(_activeKey);
      } else {
        counts[part] = current - 1;
      }
      _selected = part;
    });
  }

  void _undo() {
    if (_history.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      final before = _counts;
      final s = _history.removeLast();
      _perfumeId = s.perfumeId;
      _layeredIds
        ..clear()
        ..addAll(s.layeredIds);
      _countsBy
        ..clear()
        ..addAll(s.countsBy);
      _activeId = s.activeId;
      final after = _counts;
      // 되돌린 부위를 골라 둬서 바로 −/+로 고칠 수 있게 합니다.
      for (final p in {...before.keys, ...after.keys}) {
        if (before[p] != after[p]) {
          _selected = p;
          break;
        }
      }
    });
    _precacheSelected();
  }

  void _reset() {
    if (_total == 0) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _snapshot();
      _countsBy.clear();
      _selected = null;
    });
    showAppToast(
      context,
      tr('모두 지웠어요 · 되돌리기로 복구할 수 있어요', 'All cleared · use Undo to bring them back'),
      icon: Icons.restart_alt_rounded,
    );
  }

  void _showTagLimitMessage() {
    showAppToast(
      context,
      tr(
        '태그는 최대 ${SprayLog.maxTags}개까지 추가할 수 있어요',
        'You can add up to ${SprayLog.maxTags} tags',
        'タグは最大${SprayLog.maxTags}個まで追加できます',
      ),
      icon: Icons.tag_rounded,
    );
  }

  void _toggleTag(String raw) {
    final tag = normalizeRecordTag(raw);
    if (tag.isEmpty) return;
    final selected = _tags.contains(tag);
    if (!selected && _tags.length >= SprayLog.maxTags) {
      _showTagLimitMessage();
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      if (selected) {
        _tags.remove(tag);
      } else {
        _tags.add(tag);
      }
    });
  }

  void _addCustomTag(String raw) {
    var added = false;
    var exceededLimit = false;
    setState(() {
      for (final piece in raw.split(RegExp(r'[,，\n]'))) {
        final tag = normalizeRecordTag(piece);
        if (tag.isEmpty || _tags.contains(tag)) continue;
        if (_tags.length >= SprayLog.maxTags) {
          exceededLimit = true;
          continue;
        }
        _tags.add(tag);
        added = true;
      }
    });
    if (added) HapticFeedback.selectionClick();
    if (exceededLimit) _showTagLimitMessage();
    _customTagController.clear();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    final result = await pickSprayPhotoBase64(source);
    if (!mounted) return;
    setState(() {
      _pickingPhoto = false;
      if (result.status == PhotoPickStatus.attached && result.base64 != null) {
        _photoBase64 = result.base64;
        _photoBytes = decodePhotoBase64(result.base64);
      }
    });
    if (result.status == PhotoPickStatus.attached) {
      HapticFeedback.lightImpact();
      showAppToast(context, tr('사진을 첨부했어요', 'Photo attached'), icon: Icons.photo_outlined);
    } else if (photoPickProblem(result.status) case final problem?) {
      showAppToast(context, problem, icon: Icons.error_outline_rounded);
    }
  }

  void _removePhoto() {
    HapticFeedback.selectionClick();
    setState(() {
      _photoBase64 = null;
      _photoBytes = null;
    });
  }

  Future<void> _save() async {
    final id = _perfumeId;
    if (id == null || _total == 0 || _total > SprayLog.maxTotalSprays) return;
    if (_pickingPhoto) {
      // 지금 저장하면 고른 사진이 빠진 채로 남습니다.
      showAppToast(
        context,
        tr(
          '사진을 불러오는 중이에요. 잠시 뒤에 저장해 주세요',
          'Your photo is still loading. Save again in a moment',
          '写真を読み込んでいます。少し待ってから保存してください',
        ),
        icon: Icons.hourglass_top_rounded,
      );
      return;
    }
    // 완료를 누르지 않고 적어 둔 태그도 함께 남깁니다(메모 칸과 같은 방식).
    if (_customTagController.text.trim().isNotEmpty) _addCustomTag(_customTagController.text);
    final memoText = _memoController.text.trim();
    final clippedMemo = memoText.isEmpty
        ? null
        : (memoText.characters.length > SprayLog.memoMaxLength
              ? memoText.characters.take(SprayLog.memoMaxLength).toString()
              : memoText);
    // 레이어링 중 실제 분사 횟수가 0회인 향수는 제외해 통계 왜곡을 막습니다.
    final sprayedIds = [
      for (final pid in _sprayIds)
        if (_totalOf(pid) > 0) pid,
    ];
    // 시트를 연 뒤 PRO가 끝난 경우까지, 저장 직전에 한 번 더 확인합니다.
    for (final pid in sprayedIds) {
      final perfume = ref.read(catalogByIdProvider)[pid];
      if (perfume != null && !await ensureCanRecord(context, perfume)) return;
      if (!mounted) return;
    }
    final effectiveMainId = sprayedIds.isNotEmpty ? sprayedIds.first : id;
    final effectiveLayeredIds = sprayedIds.length > 1 ? sprayedIds.sublist(1) : const <String>[];
    final effectiveLayered = effectiveLayeredIds.isNotEmpty;
    final currentWeather = weatherForRecording(
      snapshot: WeatherController.latest,
      selectedCity: ref.read(weatherCityProvider),
    );
    final log = SprayLog(
      id: 'log-${DateTime.now().microsecondsSinceEpoch}',
      perfumeId: effectiveMainId,
      sprayedAt: DateTime.now(),
      occasion: _occasion,
      points: _counts,
      layeredPerfumeIds: effectiveLayeredIds,
      // 레이어링이면 어떤 향수를 어디에 몇 번 뿌렸는지 향수별로 남깁니다.
      perfumePoints: effectiveLayered
          ? {
              for (final pid in sprayedIds)
                if (_totalOf(pid) > 0) pid: Map.of(_countsBy[pid]!),
            }
          : const {},
      tags: List.of(_tags),
      memo: clippedMemo,
      photoBase64: _photoBase64,
      weatherKind: currentWeather?.kind.name,
      weatherTempC: currentWeather?.tempC,
      weatherPlace: currentWeather?.recordPlace,
      avatar: ref.read(avatarProvider),
    );
    ref.read(logsProvider.notifier).add(log);
    HapticFeedback.mediumImpact();
    final name = _nameOf(effectiveMainId);
    final perPerfume = [
      for (final pid in log.allPerfumeIds)
        if (log.totalFor(pid) > 0) (_nameOf(pid), log.totalFor(pid)),
    ];
    showAppToast(
      context,
      effectiveLayered
          ? tr(
              '기록했어요 · ${perPerfume.map((e) => '${e.$1} ${e.$2}회').join(' · ')}',
              'Logged · ${perPerfume.map((e) => '${e.$1} ×${e.$2}').join(' · ')}',
              '記録しました · ${perPerfume.map((e) => '${e.$1} ${e.$2}回').join(' · ')}',
            )
          : tr(
              '기록했어요 · $name ${log.total}회',
              'Logged · $name ×${log.total}',
              '記録しました · $name ${log.total}回',
            ),
    );
    Navigator.of(context).pop();
  }

  Future<void> _openAddPerfume() async {
    final id = await Navigator.of(context).push(AddPerfumeScreen.route(pickMode: true));
    if (id != null && mounted) {
      setState(() {
        _pinnedId = id;
        _searching = false;
      });
      _selectPerfume(id, allowToggleOff: false);
    }
  }

  void _openAvatarEditor() => Navigator.of(context).push(AvatarEditorScreen.route());

  Future<void> _pickLayeredPerfume(List<Perfume> catalog, Set<String> collection) async {
    final excluded = {?_perfumeId, ..._layeredIds};
    final ownedOnly = catalog
        .where((p) => !excluded.contains(p.id) && collection.contains(p.id))
        .toList();
    final ordered = ownedOnly.isNotEmpty
        ? ownedOnly
        : catalog.where((p) => !excluded.contains(p.id)).toList();
    final picked = await showModalBottomSheet<Perfume>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _LayeringPickerSheet(perfumes: ordered, collection: collection),
    );
    if (picked != null && mounted && !_layeredIds.contains(picked.id)) _addLayered(picked.id);
  }

  // 카탈로그 필터·정렬 결과 캐시(부위 탭·키보드 프레임마다 1,253종 재스캔 방지).
  List<Perfume>? _mCatalog;
  Set<String>? _mCollection;
  String? _mPinnedId;
  bool? _mSearching;
  String? _mQuery;
  CatalogSort? _mSort;
  bool? _mAscending;
  String? _mCategoryFilter;
  AppLang? _mLang;
  List<Perfume> _mOwnedPool = const [];
  List<Perfume> _mSearchedOwned = const [];
  List<CategoryFilterOption> _mCategoryOptions = const [];
  String? _mActiveCategoryFilter;
  List<Perfume> _mPickList = const [];

  void _ensurePickCache(List<Perfume> catalog, Set<String> collection) {
    if (identical(_mCatalog, catalog) &&
        identical(_mCollection, collection) &&
        _mPinnedId == _pinnedId &&
        _mSearching == _searching &&
        _mQuery == _query &&
        _mSort == _sort &&
        _mAscending == _ascending &&
        _mCategoryFilter == _categoryFilter &&
        _mLang == L.current) {
      return;
    }
    _mCatalog = catalog;
    _mCollection = collection;
    _mPinnedId = _pinnedId;
    _mSearching = _searching;
    _mQuery = _query;
    _mSort = _sort;
    _mAscending = _ascending;
    _mCategoryFilter = _categoryFilter;
    _mLang = L.current;
    // 보유 향수만 표시(상세 화면에서 바로 진입하거나 방금 추가한 향수는 함께 유지)
    final pinned = <Perfume>[];
    final rest = <Perfume>[];
    for (final p in catalog) {
      if (p.id == _pinnedId) {
        pinned.add(p);
      } else if (collection.contains(p.id)) {
        rest.add(p);
      }
    }
    _mOwnedPool = [...pinned, ...rest];
    final matchesQuery = Perfume.matcher(_query);
    _mSearchedOwned = _searching && _query.trim().isNotEmpty
        ? [
            for (final p in _mOwnedPool)
              if (matchesQuery(p)) p,
          ]
        : _mOwnedPool;
    _mCategoryOptions = categoryFiltersFor(_mSearchedOwned, _sort, ascending: _ascending);
    _mActiveCategoryFilter = _mCategoryOptions.any((c) => c.key == _categoryFilter)
        ? _categoryFilter
        : null;
    final organizedGroups = organizeCatalog(
      _mSearchedOwned,
      sort: _sort,
      ascending: _ascending,
      categoryFilter: _mActiveCategoryFilter,
    );
    _mPickList = [for (final g in organizedGroups) ...g.items];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final accent = theme.colorScheme.primary;
    final catalog = ref.watch(catalogProvider);
    final byId = ref.watch(catalogByIdProvider);
    final collection = ref.watch(collectionProvider);
    final avatar = ref.watch(avatarProvider);
    final isPro = ref.watch(isProProvider);
    final combos = ref.watch(layeringCombosProvider);
    final savedCombo = _layering
        ? combos.where((c) => c.samePerfumes(_sprayIds)).firstOrNull
        : null;
    _ensurePickCache(catalog, collection);
    final ownedPool = _mOwnedPool;
    final searchedOwned = _mSearchedOwned;
    final categoryOptions = _mCategoryOptions;
    final activeCategoryFilter = _mActiveCategoryFilter;
    final pickList = _mPickList;
    final selected = _perfumeId == null ? null : byId[_perfumeId];
    // 탭할 때 터지는 노트 그림은 지금 뿌리는 향수(레이어링이면 고른 향수)로.
    final effect = SprayEffect.forPerfume(byId[_activeKey] ?? selected, accent);
    // 레이어링 향수마다 구분되는 색(①메인은 테마색, ②③은 색상환에서 떨어진 색)과 부위별 내역.
    final sprayIds = _sprayIds;
    final slotColor = {for (final (i, id) in sprayIds.indexed) id: _slotColor(i, accent)};
    final breakdown = !_layering
        ? null
        : {
            for (final part in BodyPart.values)
              if ((_counts[part] ?? 0) > 0)
                part: [
                  for (final id in sprayIds)
                    if ((_countsBy[id]?[part] ?? 0) > 0) (slotColor[id]!, _countsBy[id]![part]!),
                ],
          };
    final activeColor = _layering ? slotColor[_activeKey] ?? accent : accent;
    // '언제?'에 맞춘 배경: 잠들기 전이면 침실, 샤워 후면 욕실, 운동 후면 헬스장.
    final place = DiaryPlace.forOccasion(_occasion);
    final backdrop = DiarySceneSpec(
      place: place,
      phase: DayPhase.of(_openedAt),
      season: Season.of(_openedAt),
      perfume: (selected?.color ?? accent).toARGB32(),
    );

    final header = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('뿌리기 기록', 'Log a spray'), style: theme.textTheme.titleLarge),
              Text(
                '${formatDateLong(_openedAt)} · ${formatTime(_openedAt)}',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close_rounded),
          tooltip: tr('닫기', 'Close'),
        ),
      ],
    );

    final perfumeStep = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(
          number: 1,
          text: tr('어떤 향수?', 'Which perfume?'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CompactTextButton(
                icon: _searching ? Icons.close_rounded : Icons.search_rounded,
                label: _searching ? tr('닫기', 'Close') : tr('찾기', 'Search'),
                onTap: () => setState(() {
                  _searching = !_searching;
                  _query = '';
                }),
              ),
              _CompactTextButton(
                icon: Icons.add_rounded,
                label: tr('추가', 'Add'),
                onTap: _openAddPerfume,
              ),
            ],
          ),
        ),
        if (_searching)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                isDense: true,
                hintText: tr('브랜드·향수 이름·노트', 'Brand · perfume name · note'),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                filled: true,
                fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        if (ownedPool.isNotEmpty) ...[
          // 보유 향수 카테고리화·정렬 바(기본순 · 브랜드 · 향조 · 부향률 · 이름순)
          SizedBox(
            height: _chipRowHeight(context, 30),
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              children: [
                for (final s in _sortOrder)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _RecordSortChip(
                      label: s.label,
                      icon: s.icon,
                      selected: _sort == s,
                      accent: accent,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          if (_sort == s && s != CatalogSort.defaultOrder) {
                            _ascending = !_ascending;
                          } else {
                            _sort = s;
                            _ascending = true;
                            _categoryFilter = null;
                          }
                        });
                      },
                    ),
                  ),
                if (_sort != CatalogSort.defaultOrder)
                  _RecordSortChip(
                    label: _sort.directionLabel(_ascending),
                    icon: _ascending ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                    selected: false,
                    accent: accent,
                    subtle: true,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _ascending = !_ascending);
                    },
                  ),
              ],
            ),
          ),
          if (categoryOptions.isNotEmpty) ...[
            const SizedBox(height: 6),
            SizedBox(
              height: _chipRowHeight(context, 28),
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _RecordCategoryChip(
                      label: tr(
                        '전체 ${searchedOwned.length}',
                        'All ${searchedOwned.length}',
                        'すべて ${searchedOwned.length}',
                      ),
                      selected: activeCategoryFilter == null,
                      accent: accent,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _categoryFilter = null);
                      },
                    ),
                  ),
                  for (final opt in categoryOptions)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _RecordCategoryChip(
                        label: '${opt.label} ${opt.count}',
                        selected: activeCategoryFilter == opt.key,
                        accent: accent,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(
                            () =>
                                _categoryFilter = activeCategoryFilter == opt.key ? null : opt.key,
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
        ],
        if (pickList.isEmpty)
          Container(
            // 글자가 크거나 폭이 좁아 안내가 길어지면 잘리지 않게 아래로 자랍니다.
            constraints: const BoxConstraints(minHeight: 96),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    ownedPool.isEmpty
                        ? tr(
                            '보유 중인 향수가 없어요.\n향수 탭에서 컬렉션에 담거나 오른쪽에서 직접 추가해 보세요.',
                            'No perfumes in your collection yet.\nBookmark scents in the Perfume tab or add one here.',
                          )
                        : tr('조건에 맞는 보유 향수가 없어요.', 'No owned perfumes match this filter.'),
                    style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.35),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(height: 76, child: _AddPerfumeTile(onTap: _openAddPerfume)),
              ],
            ),
          )
        else
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: pickList.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                if (i == pickList.length) return _AddPerfumeTile(onTap: _openAddPerfume);
                final p = pickList[i];
                return _PerfumePick(
                  perfume: p,
                  selected: p.id == _perfumeId,
                  owned: collection.contains(p.id),
                  onTap: () => _selectPerfume(p.id),
                );
              },
            ),
          ),
        if (combos.isNotEmpty) ...[
          const SizedBox(height: 8),
          _MyCombos(
            combos: combos,
            labelOf: _comboLabel,
            perfumesOf: (c) => [for (final id in c.perfumeIds) ?byId[id]],
            accent: accent,
            onApply: (c) async {
              if (await _ensureLayeringUnlocked()) _applyCombo(c);
            },
            onManage: _manageCombo,
          ),
        ],
        if (selected != null) ...[
          _SelectedSummary(perfume: selected, guide: sprayGuideFor(selected, _openedAt)),
          const SizedBox(height: 8),
          _LayeringBar(
            layeredPerfumes: [
              for (final lid in _layeredIds)
                if (byId[lid] != null) byId[lid]!,
            ],
            canAddMore: _layeredIds.length < SprayLog.maxLayeredCount,
            locked: !isPro,
            onRemove: _removeLayered,
            onAddTap: () async {
              if (await _ensureLayeringUnlocked()) _pickLayeredPerfume(catalog, collection);
            },
            saved: savedCombo != null,
            onSaveCombo: _layering ? _saveCombo : null,
          ),
        ],
      ],
    );

    final occasionStep = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(number: 2, text: tr('언제?', 'When?')),
        SizedBox(
          height: math.max(38, MediaQuery.textScalerOf(context).scale(14) / 14 * 20 + 4),
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            children: [
              // 지금 시각에 맞춘 추천 시점을 맨 앞에 둡니다.
              for (final o in _occasionOrder)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _OccasionChip(
                    occasion: o,
                    selected: o == _occasion,
                    suggested: o == _suggested,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _occasion = o);
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    Widget bodyStep(double mapHeight) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(
          number: 3,
          text: tr('어디에, 몇 번?', 'Where, and how many?'),
          gapAbove: _bodyStepGap,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: _bodyStepGap),
                child: _AvatarChip(avatar: avatar, onTap: _openAvatarEditor),
              ),
              const SizedBox(width: 8),
              PillToggle(
                labels: [tr('앞모습', 'Front'), tr('뒷모습', 'Back')],
                index: _view == BodyView.front ? 0 : 1,
                width: 140,
                height: 32,
                // 보이는 크기는 그대로, 위 간격과 제목 줄의 남는 자리까지 눌립니다.
                tapPadding: const EdgeInsets.only(top: _bodyStepGap + 2, bottom: 2),
                onChanged: (i) {
                  HapticFeedback.selectionClick();
                  setState(() => _view = i == 0 ? BodyView.front : BodyView.back);
                },
              ),
            ],
          ),
        ),
        if (_layering) ...[
          _SprayingNow(
            entries: [
              for (final (i, id) in sprayIds.indexed)
                if (byId[id] case final p?)
                  _SprayingEntry(
                    id: id,
                    ordinal: i + 1,
                    name: p.nameLocal,
                    color: slotColor[id]!,
                    total: _totalOf(id),
                    summary: SprayLog.summaryOf(_countsBy[id] ?? const {}),
                  ),
            ],
            activeId: _activeKey,
            onSelect: _setActive,
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          height: mapHeight,
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  layoutBuilder: newestPerKeyLayout,
                  child: SceneBackdrop(
                    key: ValueKey(
                      '${backdrop.key}-${(avatar ?? const Avatar()).usesWatercolorScene}',
                    ),
                    spec: backdrop,
                    watercolor: (avatar ?? const Avatar()).usesWatercolorScene,
                  ),
                ),
              ),
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 460),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: _flipTransition,
                  child: BodyMap(
                    key: ValueKey(_view),
                    avatar: avatar ?? const Avatar(),
                    view: _view,
                    counts: _counts,
                    breakdown: breakdown,
                    selected: _selected,
                    canIncrement: _total < SprayLog.maxTotalSprays,
                    onTapPart: _increment,
                    onLongPressPart: _decrement,
                    accent: accent,
                    effect: effect,
                  ),
                ),
              ),
              Positioned(
                left: 10,
                top: 10,
                child: IgnorePointer(
                  child: _PlacePill(icon: _occasion.icon, label: place.label),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        _CountControls(
          selected: _selected,
          count: _selected == null ? 0 : (_activeCounts[_selected!] ?? 0),
          tint: activeColor,
          badge: _layering
              ? _OrdinalDot(number: sprayIds.indexOf(_activeKey) + 1, color: activeColor)
              : null,
          canPlus: _total < SprayLog.maxTotalSprays,
          canUndo: _history.isNotEmpty,
          canReset: _total > 0,
          onMinus: () {
            final s = _selected;
            if (s != null) _decrement(s);
          },
          onPlus: () {
            final s = _selected;
            if (s != null) _increment(s);
          },
          onUndo: _undo,
          onReset: _reset,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _ExtraCounter(
                part: BodyPart.clothes,
                icon: Icons.checkroom_rounded,
                count: _counts[BodyPart.clothes] ?? 0,
                segments: breakdown?[BodyPart.clothes],
                selected: _selected == BodyPart.clothes,
                onTap: () => _increment(BodyPart.clothes),
                onLongPress: () => _decrement(BodyPart.clothes),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ExtraCounter(
                part: BodyPart.mist,
                icon: Icons.air_rounded,
                count: _counts[BodyPart.mist] ?? 0,
                segments: breakdown?[BodyPart.mist],
                selected: _selected == BodyPart.mist,
                onTap: () => _increment(BodyPart.mist),
                onLongPress: () => _decrement(BodyPart.mist),
              ),
            ),
          ],
        ),
      ],
    );

    final diaryStep = _DiaryStep(
      category: _tagCategory,
      onCategoryChanged: (c) {
        HapticFeedback.selectionClick();
        setState(() => _tagCategory = c);
      },
      selectedTags: _tags,
      onToggleTag: _toggleTag,
      customTagController: _customTagController,
      customTagFocusNode: _customTagFocus,
      customTagFieldKey: _customTagFieldKey,
      onSubmitCustomTag: _addCustomTag,
      memoController: _memoController,
      memoFocusNode: _memoFocus,
      memoFieldKey: _memoFieldKey,
      photoBytes: _photoBytes,
      pickingPhoto: _pickingPhoto,
      onPickGallery: () => _pickPhoto(ImageSource.gallery),
      onPickCamera: () => _pickPhoto(ImageSource.camera),
      onRemovePhoto: _removePhoto,
    );

    final saveButton = _SaveButton(
      enabled: _perfumeId != null && _total > 0,
      label: _perfumeId == null
          ? tr('향수를 먼저 골라 주세요', 'Pick a perfume first')
          : (_total == 0
                ? tr('부위를 탭해 횟수를 더하세요', 'Tap a spot to add sprays')
                : tr('저장 · 총 $_total회', 'Save · ${enCount(_total, 'spray')}', '保存 · 合計$_total回')),
      onTap: _save,
    );

    List<Widget> content(double mapHeight) => [
      header,
      const SizedBox(height: 6),
      perfumeStep,
      const SizedBox(height: 8),
      occasionStep,
      // 위 간격(_bodyStepGap)은 앞모습·뒷모습을 누르기 쉽게 이 단계의 제목 줄이 품고 있습니다.
      bodyStep(mapHeight),
      const SizedBox(height: 14),
      diaryStep,
    ];

    // 펼친 폴드·태블릿처럼 넓으면 가운데 640 폭으로(부위 그림·칩이 너무 퍼지지 않게).
    return SafeArea(
      key: _rootKey,
      top: false,
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (!constraints.hasBoundedHeight) {
                return ListenableBuilder(
                  listenable: _keyboardTick,
                  builder: (context, child) => _keyboardFrame(context, constraints, child!, null),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...content(340), const SizedBox(height: 12), saveButton],
                  ),
                );
              }
              // 맵에 넉넉한 높이를 주고, 아래 Step 4(해시태그·메모·사진)까지 자연스럽게 스크롤됩니다.
              final fixed =
                  492.0 +
                  (_searching ? 52 : 0) +
                  (selected != null ? 30 : 0) +
                  (_layering ? 96 : 0) +
                  (combos.isNotEmpty ? 64 : 0);
              final mapHeight = math.min(390.0, math.max(270.0, constraints.maxHeight - fixed));
              return ListenableBuilder(
                listenable: _keyboardTick,
                builder: (context, child) =>
                    _keyboardFrame(context, constraints, child!, saveButton),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: content(mapHeight),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 키보드 높이에 따라 바뀌는 바깥 틀: 스크롤 영역과 떠 있는 저장 버튼의 자리.
  /// 키보드가 움직이는 동안에는 이것만 매 프레임 다시 만들고, [content]와 [saveButton]은 그대로 씁니다.
  /// 높이가 정해지지 않은 곳에서는 저장 버튼이 [content] 안에 있어 [saveButton]이 null입니다.
  Widget _keyboardFrame(
    BuildContext context,
    BoxConstraints constraints,
    Widget content,
    Widget? saveButton,
  ) {
    // 글래스 시트는 화면 아래로 (아래 여백 + 모서리 반경)만큼 더 내려가 있고, 안드로이드 내비게이션 바·
    // 키보드도 아래를 가립니다. 그래서 시트 바닥의 정적 여유(_bottomOverhang)와 실시간 키보드 높이를
    // 모두 반영해 저장 버튼과 스크롤 뷰포트를 키보드 위로 올립니다.
    final view = View.of(context);
    final rawKeyboard = view.viewInsets.bottom / view.devicePixelRatio;
    final keyboard = math.max(MediaQuery.viewInsetsOf(context).bottom, rawKeyboard);
    final keyboardInset = keyboard > 0 ? keyboard + _sheetBelowScreen : 0.0;
    final bottomInset = math.max(keyboardInset, _bottomOverhang);
    final keyboardOpen = keyboard > 0;
    // viewInsets가 0으로 보고되는 모바일 웹 브라우저에서만 임시 하단 여유를 둡니다.
    // 네이티브 앱에서는 키보드 닫힘 시 여백 급변/튕김을 막기 위해 사용하지 않습니다.
    final extraFocusSlack = (kIsWeb && !keyboardOpen && _hasDiaryInputFocus) ? 280.0 : 0.0;

    if (saveButton == null) {
      return SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(20, 4, 20, 12 + bottomInset + extraFocusSlack),
        child: content,
      );
    }
    // 저장 버튼은 내용 위에 떠 있고, 그 주변은 따로 칠하지 않아 내용이 그대로 비칩니다.
    // 키보드가 올라오면 스크롤 뷰포트 바닥 자체를 저장 버튼·키보드 위로 줄여 입력창이 가리지 않게 합니다.
    final buttonBottom = 12 + bottomInset;
    final availableAboveKeyboard = constraints.maxHeight - bottomInset;
    final showFloatingSave = !keyboardOpen || availableAboveKeyboard >= 220;
    final rawScrollBottom = keyboardOpen
        ? (showFloatingSave ? buttonBottom + _SaveButton.height + 8 : bottomInset + 4)
        : 0.0;
    final scrollViewportBottom = math.min(
      rawScrollBottom,
      math.max(0.0, constraints.maxHeight - 120),
    );
    final scrollContentBottomPadding = keyboardOpen
        ? 24.0
        : buttonBottom + _SaveButton.height + 16 + extraFocusSlack;
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: scrollViewportBottom,
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: _keyboardClosing
                ? const ClampingScrollPhysics()
                : const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(20, 4, 20, scrollContentBottomPadding),
            child: content,
          ),
        ),
        if (showFloatingSave)
          Positioned(left: 20, right: 20, bottom: buttonBottom, child: saveButton),
      ],
    );
  }

  /// 레이어링 향수 순서별 색. ①메인은 테마색, ②③은 테마색과 색상환에서 멀리 떨어진 색이라
  /// 어떤 프리셋에서도 서로 구분되고, 흰 숫자가 잘 보이는 밝기로 맞춥니다.
  static Color _slotColor(int slot, Color accent) {
    if (slot == 0) return accent;
    final hsl = HSLColor.fromColor(accent);
    return hsl
        .withHue((hsl.hue + (slot == 1 ? 150 : 235)) % 360)
        .withSaturation(math.max(0.5, hsl.saturation))
        .withLightness(hsl.lightness.clamp(0.36, 0.48))
        .toColor();
  }

  /// 앞/뒤 전환 때 카드처럼 뒤집히는 전환.
  static Widget _flipTransition(Widget child, Animation<double> animation) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final angle = (1 - animation.value) * math.pi / 2;
        return Opacity(
          opacity: clamp01(animation.value),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(angle),
            child: child,
          ),
        );
      },
    );
  }
}

/// 정렬·분류 칩 줄의 높이. 기본은 [base], 휴대폰 글자를 크게 쓰면 칩 글자(11px, 줄 높이 16)와
/// 칩 여백(10)이 다 들어가게 자랍니다.
double _chipRowHeight(BuildContext context, double base) =>
    math.max(base, MediaQuery.textScalerOf(context).scale(11) / 11 * 16 + 10);

/// 몸 그림 단계의 위 간격.
const double _bodyStepGap = 8;

class _StepLabel extends StatelessWidget {
  const _StepLabel({required this.number, required this.text, this.trailing, this.gapAbove = 0});

  final int number;
  final String text;
  final Widget? trailing;

  /// 이 줄이 품는 위 간격. [trailing]은 이 간격까지 씁니다(누르는 칸을 넓힐 때).
  final double gapAbove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 36 + gapAbove,
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            margin: EdgeInsets.only(top: gapAbove),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: theme.colorScheme.primary, shape: BoxShape.circle),
            child: Text(
              '$number',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // 오른쪽 버튼(앞모습·뒷모습 등)이 넓어 좁은 폰·영어에서는 제목을 살짝 줄여 한 줄로 둡니다.
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: gapAbove),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  text,
                  maxLines: 1,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
    );
  }
}

class _CompactTextButton extends StatelessWidget {
  const _CompactTextButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    );
  }
}

class _PerfumePick extends StatelessWidget {
  const _PerfumePick({
    required this.perfume,
    required this.selected,
    required this.owned,
    required this.onTap,
  });

  final Perfume perfume;
  final bool selected;
  final bool owned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: 80,
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.16)
              : theme.colorScheme.onSurface.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? accent : Colors.transparent, width: 1.6),
        ),
        child: Column(
          children: [
            Expanded(
              child: Center(child: PerfumeImage(perfume: perfume, size: 46)),
            ),
            const SizedBox(height: 4),
            Text(
              perfume.nameLocal,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              perfume.isCustom
                  ? tr('직접 등록', 'Added by me')
                  : (owned ? tr('보유', 'Owned') : perfume.brandLocal),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10,
                color: owned || perfume.isCustom
                    ? accent
                    : theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddPerfumeTile extends StatelessWidget {
  const _AddPerfumeTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Pressable(
      onTap: onTap,
      child: Container(
        width: 80,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.4),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_circle_outline_rounded, color: accent),
            const SizedBox(height: 6),
            // 칸의 크기가 정해져 있어, 글자를 크게 쓰면 한 줄로 두고 칸에 맞는 만큼만 키웁니다.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  tr('향수 추가', 'Add perfume'),
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 고른 향수의 대표 노트 그림과 권장 횟수.
class _SelectedSummary extends StatelessWidget {
  const _SelectedSummary({required this.perfume, required this.guide});

  final Perfume perfume;
  final SprayGuide guide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notes = perfume.signatureNotes;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            for (final n in notes)
              Padding(padding: const EdgeInsets.only(right: 2), child: NoteImage(n, size: 20)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                notes.isEmpty ? perfume.displayName : notes.map(trData).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ),
            // 권장 횟수가 먼저 자리를 잡고, 글자를 아주 크게 써서 남은 폭보다 길면 줄임표로 받습니다.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(0, constraints.maxWidth - notes.length * 22 - 6),
              ),
              child: Text(
                tr(
                  '권장 ${guide.rangeLabel}',
                  'Suggested ${guide.rangeLabel}',
                  '目安 ${guide.rangeLabel}',
                ),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OccasionChip extends StatelessWidget {
  const _OccasionChip({
    required this.occasion,
    required this.selected,
    required this.suggested,
    required this.onTap,
  });

  final Occasion occasion;
  final bool selected;
  final bool suggested;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = selected ? scheme.onPrimary : scheme.onSurface.withValues(alpha: 0.8);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? scheme.primary : scheme.onSurface.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(AppRadii.chip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(occasion.icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(
                occasion.label,
                style: theme.textTheme.labelLarge?.copyWith(color: fg, fontWeight: FontWeight.w600),
              ),
              if (suggested) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 12,
                  color: selected ? scheme.onPrimary : scheme.primary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 아바타 동그라미 버튼(아직 안 만들었으면 + 배지).
class _AvatarChip extends StatelessWidget {
  const _AvatarChip({required this.avatar, required this.onTap});

  final Avatar? avatar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Tooltip(
      message: avatar == null
          ? tr('나만의 아바타 만들기', 'Make your own avatar')
          : tr('아바타 편집', 'Edit avatar'),
      child: Pressable(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                border: Border.all(color: accent.withValues(alpha: 0.55)),
              ),
              child: ClipOval(
                child: AvatarView(avatar: avatar ?? const Avatar(), viewport: AvatarViewport.head),
              ),
            ),
            if (avatar == null)
              Positioned(
                right: -3,
                bottom: -3,
                child: Container(
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                  child: Icon(Icons.add_rounded, size: 12, color: theme.colorScheme.onPrimary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 되돌리기용으로 저장해 두는 뿌리기 상태 한 장.
class _SprayState {
  const _SprayState({
    required this.perfumeId,
    required this.layeredIds,
    required this.countsBy,
    required this.activeId,
  });

  final String? perfumeId;
  final List<String> layeredIds;
  final Map<String, Map<BodyPart, int>> countsBy;
  final String? activeId;
}

/// 레이어링할 때 '지금 뿌리는 향수' 한 줄에 들어가는 향수 하나.
class _SprayingEntry {
  const _SprayingEntry({
    required this.id,
    required this.ordinal,
    required this.name,
    required this.color,
    required this.total,
    required this.summary,
  });

  final String id;
  final int ordinal;
  final String name;
  final Color color;
  final int total;
  final String summary;
}

/// 레이어링 중: 지금 탭이 들어갈 향수를 고르고, 향수별로 어디에 몇 번 뿌렸는지 보여 줍니다.
class _SprayingNow extends StatelessWidget {
  const _SprayingNow({required this.entries, required this.activeId, required this.onSelect});

  final List<_SprayingEntry> entries;
  final String activeId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('지금 뿌리는 향수 · 눌러서 바꾸기', 'Spraying now · tap to switch'),
          style: theme.textTheme.labelMedium?.copyWith(color: muted, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final e in entries)
              _SprayingChip(entry: e, active: e.id == activeId, onTap: () => onSelect(e.id)),
          ],
        ),
        for (final e in entries)
          if (e.total > 0)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Row(
                children: [
                  _OrdinalDot(number: e.ordinal, color: e.color, size: 14),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${e.name} · ${e.summary}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

class _SprayingChip extends StatelessWidget {
  const _SprayingChip({required this.entry, required this.active, required this.onTap});

  final _SprayingEntry entry;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = entry.color;
    return Semantics(
      button: true,
      selected: active,
      label: tr(
        '${entry.ordinal}번 ${entry.name}, ${entry.total}회',
        'Perfume ${entry.ordinal} ${entry.name}, ${enCount(entry.total, 'spray')}',
        '${entry.ordinal}番 ${entry.name}、${entry.total}回',
      ),
      onTap: onTap,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(maxWidth: 210),
          padding: const EdgeInsets.fromLTRB(6, 5, 10, 5),
          decoration: BoxDecoration(
            color: c.withValues(alpha: active ? 0.18 : 0.05),
            borderRadius: BorderRadius.circular(AppRadii.chip),
            border: Border.all(
              color: active ? c : c.withValues(alpha: 0.35),
              width: active ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _OrdinalDot(number: entry.ordinal, color: c),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                tr('${entry.total}회', '×${entry.total}', '${entry.total}回'),
                style: theme.textTheme.labelMedium?.copyWith(color: c, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 레이어링 순서 번호(①②③)를 향수 색 동그라미로.
class _OrdinalDot extends StatelessWidget {
  const _OrdinalDot({required this.number, required this.color, this.size = 18});

  final int number;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(
        '$number',
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.62,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
    );
  }
}

/// 향수별 횟수를 향수 색 칸으로 나란히(예: [1][2]).
class _CountSegments extends StatelessWidget {
  const _CountSegments({required this.segments});

  final List<(Color, int)> segments;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (color, n)) in segments.indexed) ...[
          if (i > 0) const SizedBox(width: 3),
          Container(
            constraints: const BoxConstraints(minWidth: 20),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
            child: Text(
              '$n',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 선택한 부위의 −/+ 조절, 되돌리기, 전체 초기화.
class _CountControls extends StatelessWidget {
  const _CountControls({
    required this.selected,
    required this.count,
    required this.canPlus,
    required this.canUndo,
    required this.canReset,
    required this.onMinus,
    required this.onPlus,
    required this.onUndo,
    required this.onReset,
    this.tint,
    this.badge,
  });

  final BodyPart? selected;

  /// 지금 뿌리는 향수의 그 부위 횟수(레이어링이면 그 향수 것만).
  final int count;

  /// 레이어링 중 지금 뿌리는 향수의 색과 번호.
  final Color? tint;
  final Widget? badge;
  final bool canPlus;
  final bool canUndo;
  final bool canReset;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback onUndo;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final part = selected;
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.centerLeft,
                children: [...newestPerKey(previous), ?current],
              ),
              child: part == null
                  ? Text(
                      tr('부위를 탭하면 +1 · 길게 누르면 −1', 'Tap a spot for +1 · long-press for −1'),
                      key: const ValueKey('hint'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    )
                  : _PartStepper(
                      key: ValueKey(part),
                      label: part.label,
                      count: count,
                      tint: tint,
                      badge: badge,
                      canPlus: canPlus,
                      onMinus: onMinus,
                      onPlus: onPlus,
                    ),
            ),
          ),
          IconButton(
            onPressed: canUndo ? onUndo : null,
            icon: const Icon(Icons.undo_rounded),
            tooltip: tr('되돌리기', 'Undo'),
            visualDensity: VisualDensity.compact,
          ),
          TextButton.icon(
            onPressed: canReset ? onReset : null,
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: Text(tr('초기화', 'Reset')),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
          ),
        ],
      ),
    );
  }
}

class _PartStepper extends StatelessWidget {
  const _PartStepper({
    super.key,
    required this.label,
    required this.count,
    required this.canPlus,
    required this.onMinus,
    required this.onPlus,
    this.tint,
    this.badge,
  });

  final String label;
  final int count;
  final bool canPlus;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final Color? tint;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = tint ?? theme.colorScheme.primary;
    Widget step(IconData icon, VoidCallback? onTap, String tip) => SizedBox(
      width: 32,
      height: 32,
      child: IconButton(
        onPressed: onTap,
        tooltip: tip,
        padding: EdgeInsets.zero,
        iconSize: 18,
        icon: Icon(icon),
        color: accent,
      ),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: EdgeInsets.only(left: badge == null ? 12 : 6, right: 2),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge case final b?) ...[b, const SizedBox(width: 6)],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 2),
            step(Icons.remove_rounded, count > 0 ? onMinus : null, tr('1회 빼기', 'One less spray')),
            SizedBox(
              width: 26,
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            step(
              Icons.add_rounded,
              canPlus ? onPlus : null,
              canPlus
                  ? tr('1회 더하기', 'One more spray')
                  : tr(
                      '최대 ${SprayLog.maxTotalSprays}회',
                      'Max ${SprayLog.maxTotalSprays} sprays',
                      '最大${SprayLog.maxTotalSprays}回',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExtraCounter extends StatelessWidget {
  const _ExtraCounter({
    required this.part,
    required this.icon,
    required this.count,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    this.segments,
  });

  final BodyPart part;
  final IconData icon;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  /// 레이어링 중이면 향수별 횟수(향수 색, 횟수).
  final List<(Color, int)>? segments;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final on = count > 0;
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: on
              ? accent.withValues(alpha: 0.16)
              : theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accent : (on ? accent.withValues(alpha: 0.6) : Colors.transparent),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: on ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                part.label,
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (on && segments != null && segments!.isNotEmpty)
              _CountSegments(segments: segments!)
            else
              Text(
                on ? tr('$count회', '×$count', '$count回') : '+',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 시트 아래에 떠 있는 리퀴드 글래스 저장 버튼. 뒤의 내용이 비쳐 보이고,
/// 저장할 수 있을 때는 테마색으로 물들어 눌러야 할 버튼임이 드러납니다.
class _SaveButton extends ConsumerWidget {
  const _SaveButton({required this.enabled, required this.label, required this.onTap});

  static const height = 54.0;

  final bool enabled;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    // 글래스 버튼의 '비활성' 상태는 안 글씨를 반투명하게 흐려 읽기 어렵습니다. 그래서 버튼은 늘
    // 활성으로 그리고, 저장할 수 없을 때는 탭만 막아 안내 문구를 진한 회색으로 또렷하게 보여 줍니다.
    return LayoutBuilder(
      builder: (context, constraints) => Semantics(
        enabled: enabled,
        child: IgnorePointer(
          ignoring: !enabled,
          child: GlassButton.custom(
            onTap: onTap,
            width: constraints.maxWidth,
            height: height,
            useOwnLayer: true,
            quality: ref.watch(glassQualityProvider),
            label: label,
            shape: const LiquidRoundedSuperellipse(borderRadius: height / 2),
            // 흐림·물들임을 낮춰 뒤의 그림·글씨가 또렷하게 비치게 합니다.
            settings: const LiquidGlassSettings(blur: 1.5, thickness: 22, lightIntensity: 0.6),
            tintColor: enabled ? accent.withValues(alpha: 0.5) : null,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              layoutBuilder: newestPerKeyLayout,
              child: Text(
                label,
                key: ValueKey(label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: enabled
                      ? Colors.white
                      : theme.colorScheme.onSurface.withValues(alpha: 0.8),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Step 4: 오늘의 기분·목적·장소 해시태그 + 30자 한 줄 메모 + 사진 첨부.
class _DiaryStep extends StatelessWidget {
  const _DiaryStep({
    required this.category,
    required this.onCategoryChanged,
    required this.selectedTags,
    required this.onToggleTag,
    required this.customTagController,
    required this.customTagFocusNode,
    required this.customTagFieldKey,
    required this.onSubmitCustomTag,
    required this.memoController,
    required this.memoFocusNode,
    required this.memoFieldKey,
    required this.photoBytes,
    required this.pickingPhoto,
    required this.onPickGallery,
    required this.onPickCamera,
    required this.onRemovePhoto,
  });

  final RecordTagCategory category;
  final ValueChanged<RecordTagCategory> onCategoryChanged;
  final List<String> selectedTags;
  final ValueChanged<String> onToggleTag;
  final TextEditingController customTagController;
  final FocusNode customTagFocusNode;
  final GlobalKey customTagFieldKey;
  final ValueChanged<String> onSubmitCustomTag;
  final TextEditingController memoController;
  final FocusNode memoFocusNode;
  final GlobalKey memoFieldKey;
  final Uint8List? photoBytes;
  final bool pickingPhoto;
  final VoidCallback onPickGallery;
  final VoidCallback onPickCamera;
  final VoidCallback onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.58);
    final accent = theme.colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(
          number: 4,
          text: tr('오늘의 무드 · 메모 · 사진', "Today's mood · note · photo"),
          trailing: Text(
            tr('선택', 'Optional'),
            style: theme.textTheme.labelMedium?.copyWith(color: muted),
          ),
        ),
        // 선택된 해시태그 요약 바. 줄 사이 간격(6)은 알약이 위아래로 3씩 품어 누르는 칸이 됩니다.
        if (selectedTags.isNotEmpty) ...[
          const SizedBox(height: 6 - _SelectedTagPill.tapGap),
          Wrap(
            spacing: 6,
            children: [
              for (final tag in selectedTags)
                _SelectedTagPill(tag: tag, onRemove: () => onToggleTag(tag)),
            ],
          ),
          const SizedBox(height: 10 - _SelectedTagPill.tapGap),
        ] else
          const SizedBox(height: 6),
        // 기분 / 목적 / 장소 탭
        PillToggle(
          labels: [for (final c in RecordTagCategory.values) c.label],
          index: category.index,
          width: double.infinity,
          height: 36,
          onChanged: (i) => onCategoryChanged(RecordTagCategory.values[i]),
        ),
        const SizedBox(height: 10),
        // 현재 카테고리의 추천 해시태그 칩
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final preset in category.presets)
              _PresetTagChip(
                label: preset,
                color: category.color,
                selected: selectedTags.contains(preset),
                onTap: () => onToggleTag(preset),
              ),
          ],
        ),
        const SizedBox(height: 10),
        // 직접 해시태그 입력
        KeyedSubtree(
          key: customTagFieldKey,
          child: TextField(
            controller: customTagController,
            focusNode: customTagFocusNode,
            textInputAction: TextInputAction.done,
            scrollPadding: const EdgeInsets.only(top: 24, bottom: 120),
            maxLength: 14,
            onChanged: (v) {
              if (v.contains(',') || v.contains('，')) onSubmitCustomTag(v);
            },
            onSubmitted: onSubmitCustomTag,
            decoration: InputDecoration(
              isDense: true,
              counterText: '',
              hintText: tr(
                '태그 직접 입력 (예: 성수동, 비오는날)',
                'Type your own tag (e.g. Seongsu, rainy day)',
              ),
              prefixText: '# ',
              prefixStyle: theme.textTheme.bodyMedium?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
              filled: true,
              fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              suffixIcon: IconButton(
                onPressed: () => onSubmitCustomTag(customTagController.text),
                icon: const Icon(Icons.add_rounded, size: 20),
                tooltip: tr('해시태그 추가', 'Add hashtag'),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const RecordWeatherRow(),
        const SizedBox(height: 14),
        // 한 줄 메모(글자 수 제한은 SprayLog.memoMaxLength)
        Column(
          key: memoFieldKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.edit_note_rounded, size: 18, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tr('한 줄 메모', 'One-line note'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 6),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: memoController,
                  builder: (context, val, _) {
                    final memoLen = val.text.characters.length;
                    return Text(
                      '$memoLen/${SprayLog.memoMaxLength}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: memoLen >= SprayLog.memoMaxLength ? accent : muted,
                        fontWeight: memoLen >= SprayLog.memoMaxLength
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: memoController,
              focusNode: memoFocusNode,
              textInputAction: TextInputAction.done,
              scrollPadding: const EdgeInsets.only(top: 24, bottom: 120),
              // 이모지처럼 넓은 글자도 다 보이게 칸이 아래로 늘어납니다(줄바꿈 글자는 받지 않음).
              keyboardType: TextInputType.text,
              minLines: 1,
              maxLines: 3,
              maxLength: SprayLog.memoMaxLength,
              inputFormatters: [
                FilteringTextInputFormatter.singleLineFormatter,
                LengthLimitingTextInputFormatter(SprayLog.memoMaxLength),
              ],
              decoration: InputDecoration(
                isDense: true,
                counterText: '',
                hintMaxLines: 1,
                hintText: tr(
                  '오늘의 향기 느낌을 ${SprayLog.memoMaxLength}자 이내로 남겨 보세요',
                  "How did today's scent feel? Keep it to ${SprayLog.memoMaxLength} characters",
                  '今日の香りの印象を${SprayLog.memoMaxLength}文字以内で残しましょう',
                ),
                filled: true,
                fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // 사진 첨부
        Row(
          children: [
            Icon(Icons.photo_camera_outlined, size: 18, color: accent),
            const SizedBox(width: 6),
            Text(
              tr('사진 첨부', 'Attach a photo'),
              style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (photoBytes != null)
          _PhotoPreviewCard(bytes: photoBytes!, onChange: onPickGallery, onRemove: onRemovePhoto)
        else
          Row(
            children: [
              Expanded(
                child: _PhotoActionButton(
                  icon: Icons.photo_library_outlined,
                  label: pickingPhoto
                      ? tr('불러오는 중…', 'Loading…')
                      : (kIsWeb
                            ? tr('사진 선택하기', 'Choose a photo')
                            : tr('앨범에서 선택', 'Choose from album')),
                  onTap: pickingPhoto ? null : onPickGallery,
                ),
              ),
              if (!kIsWeb) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _PhotoActionButton(
                    icon: Icons.camera_alt_outlined,
                    label: tr('카메라 촬영', 'Take a photo'),
                    onTap: pickingPhoto ? null : onPickCamera,
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _SelectedTagPill extends StatelessWidget {
  const _SelectedTagPill({required this.tag, required this.onRemove});

  /// 보이는 알약 위아래로 더 눌리는 여백.
  static const double tapGap = 3;

  final String tag;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = categoryOfRecordTag(tag)?.color ?? theme.colorScheme.primary;
    final pill = Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadii.chip),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '#${trData(tag)}',
            style: theme.textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 4),
          Icon(Icons.close_rounded, size: 14, color: color),
        ],
      ),
    );
    // X만 누르기에는 너무 작아 알약 전체를 누르면 빠집니다.
    return Semantics(
      button: true,
      label: tr('${trData(tag)} 태그 빼기', 'Remove tag ${trData(tag)}', '${trData(tag)}タグを外す'),
      onTap: onRemove,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onRemove,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: tapGap),
          child: pill,
        ),
      ),
    );
  }
}

class _PresetTagChip extends StatelessWidget {
  const _PresetTagChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.2)
              : theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(AppRadii.chip),
          border: Border.all(color: selected ? color : Colors.transparent, width: 1.2),
        ),
        child: Text(
          '#${trData(label)}',
          style: theme.textTheme.labelMedium?.copyWith(
            color: selected ? color : theme.colorScheme.onSurface.withValues(alpha: 0.78),
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _PhotoActionButton extends StatelessWidget {
  const _PhotoActionButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.045),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: accent),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoPreviewCard extends StatelessWidget {
  const _PhotoPreviewCard({required this.bytes, required this.onChange, required this.onRemove});

  final Uint8List bytes;
  final VoidCallback onChange;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes,
              width: 68,
              height: 68,
              cacheWidth: 204,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('사진이 첨부되었어요', 'Photo attached'),
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('기록 카드에서 함께 볼 수 있어요', 'You can see it on the log card too'),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onChange,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: Text(tr('변경', 'Change')),
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 18),
            tooltip: tr('사진 지우기', 'Remove photo'),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

/// 메인 향수와 함께 레이어링한 추가 향수(최대 2개) 선택 바.
class _LayeringBar extends StatelessWidget {
  const _LayeringBar({
    required this.layeredPerfumes,
    required this.canAddMore,
    required this.onRemove,
    required this.onAddTap,
    this.locked = false,
    this.saved = false,
    this.onSaveCombo,
  });

  final List<Perfume> layeredPerfumes;
  final bool canAddMore;
  final ValueChanged<String> onRemove;
  final VoidCallback onAddTap;
  final bool locked;

  /// 지금 구성이 이미 '내 조합'에 있는지.
  final bool saved;

  /// 레이어링 중일 때만: 지금 구성을 '내 조합'으로 저장.
  final VoidCallback? onSaveCombo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final lp in layeredPerfumes)
          InputChip(
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            avatar: Icon(Icons.layers_rounded, size: 15, color: accent),
            label: Text(
              '+ ${lp.nameLocal}',
              style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            onDeleted: () => onRemove(lp.id),
            deleteIconColor: theme.colorScheme.onSurface.withValues(alpha: 0.55),
          ),
        if (canAddMore)
          ActionChip(
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            avatar: Icon(
              locked ? Icons.lock_outline_rounded : Icons.layers_outlined,
              size: 15,
              color: accent,
            ),
            label: Text(
              layeredPerfumes.isEmpty
                  ? (locked
                        ? '${tr('레이어링 향수 추가', 'Add layered perfume')} · PRO'
                        : tr('레이어링 향수 추가', 'Add layered perfume'))
                  : tr('레이어링 +1', 'Add another layer'),
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
            side: BorderSide(color: accent.withValues(alpha: 0.35)),
            backgroundColor: accent.withValues(alpha: 0.06),
            onPressed: onAddTap,
          ),
        if (onSaveCombo != null)
          ActionChip(
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            avatar: Icon(
              saved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
              size: 15,
              color: accent,
            ),
            label: Text(
              saved ? tr('저장된 조합', 'Saved combo') : tr('조합 저장', 'Save combo'),
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
            tooltip: saved
                ? tr('다시 저장하면 이름·부위가 바뀌어요', 'Save again to update name and spots')
                : tr('이 레이어링을 내 조합으로 저장', 'Save this layering as a combo'),
            side: BorderSide(color: accent.withValues(alpha: saved ? 0.7 : 0.35)),
            backgroundColor: accent.withValues(alpha: saved ? 0.14 : 0.06),
            onPressed: onSaveCombo,
          ),
      ],
    );
  }
}

/// 저장한 레이어링 조합 칩. 누르면 불러오고, 길게 누르면 이름 바꾸기·삭제.
/// 가로로 길게 밀지 않도록 줄바꿈하고, 6개가 넘으면 '더 보기'로 펼칩니다.
class _MyCombos extends StatefulWidget {
  const _MyCombos({
    required this.combos,
    required this.labelOf,
    required this.perfumesOf,
    required this.accent,
    required this.onApply,
    required this.onManage,
  });

  final List<LayeringCombo> combos;
  final String Function(LayeringCombo) labelOf;
  final List<Perfume> Function(LayeringCombo) perfumesOf;
  final Color accent;
  final ValueChanged<LayeringCombo> onApply;
  final ValueChanged<LayeringCombo> onManage;

  @override
  State<_MyCombos> createState() => _MyCombosState();
}

class _MyCombosState extends State<_MyCombos> {
  static const _collapsedCount = 6;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = widget.accent;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    final shown = _expanded ? widget.combos : widget.combos.take(_collapsedCount).toList();
    final hidden = widget.combos.length - shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 한 줄에 다 들어가면 양 끝에, 글자를 크게 써서 안 들어가면 안내를 아랫줄로 내립니다.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bookmark_rounded, size: 14, color: accent),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      tr('내 레이어링 조합', 'My layering combos'),
                      style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              Text(
                tr('길게 눌러 이름·삭제', 'Long-press to edit'),
                style: theme.textTheme.labelSmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in shown)
              Semantics(
                button: true,
                label: tr(
                  '내 조합 ${widget.labelOf(c)} 불러오기',
                  'Load my combo ${widget.labelOf(c)}',
                  'マイレイヤリング ${widget.labelOf(c)} を読み込む',
                ),
                onLongPressHint: tr('이름 바꾸기·삭제', 'rename or delete', '名前の変更・削除'),
                onTap: () => widget.onApply(c),
                onLongPress: () => widget.onManage(c),
                excludeSemantics: true,
                child: Pressable(
                  onTap: () => widget.onApply(c),
                  onLongPress: () => widget.onManage(c),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 240),
                    padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(AppRadii.chip),
                      border: Border.all(color: accent.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _StackedBottles(perfumes: widget.perfumesOf(c)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            widget.labelOf(c),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (c.hasPattern) ...[
                          const SizedBox(width: 4),
                          Text(
                            tr('${c.total}회', '×${c.total}', '${c.total}回'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            if (hidden > 0)
              ActionChip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(tr('$hidden개 더 보기', '$hidden more', 'あと$hidden件を表示')),
                onPressed: () => setState(() => _expanded = true),
              ),
          ],
        ),
      ],
    );
  }
}

/// 조합 향수 병을 6px씩 겹쳐 놓습니다. 병 수만큼 폭을 정확히 잡아서, 3개여도 칩이 깨지지 않습니다.
class _StackedBottles extends StatelessWidget {
  const _StackedBottles({required this.perfumes});

  static const double _size = 26;
  static const double _step = 20;

  final List<Perfume> perfumes;

  @override
  Widget build(BuildContext context) {
    if (perfumes.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      width: _size + _step * (perfumes.length - 1),
      height: _size,
      child: Stack(
        children: [
          for (final (i, p) in perfumes.indexed)
            Positioned(
              left: _step * i,
              top: 0,
              child: PerfumeImage(perfume: p, size: _size),
            ),
        ],
      ),
    );
  }
}

/// 조합 이름 입력(저장할 때는 부위·횟수 함께 저장 여부도). (이름, 부위 저장) 을 돌려줍니다.
class _ComboNameDialog extends StatefulWidget {
  const _ComboNameDialog({
    required this.title,
    required this.initialName,
    required this.hint,
    required this.sprayTotal,
  });

  final String title;
  final String initialName;
  final String hint;

  /// 지금 누른 횟수. 0이면 '부위·횟수도 저장' 선택지를 숨깁니다.
  final int sprayTotal;

  @override
  State<_ComboNameDialog> createState() => _ComboNameDialogState();
}

class _ComboNameDialogState extends State<_ComboNameDialog> {
  late final _controller = TextEditingController(text: widget.initialName);
  late bool _withPattern = widget.sprayTotal > 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop((_controller.text.trim(), _withPattern));

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: LayeringCombo.nameMaxLength,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: tr('조합 이름(비우면 향수 이름으로)', 'Name (blank = perfume names)'),
              hintText: widget.hint,
            ),
          ),
          if (widget.sprayTotal > 0)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _withPattern,
              onChanged: (v) => setState(() => _withPattern = v ?? false),
              title: Text(
                tr(
                  '뿌린 부위·횟수도 함께 저장 (총 ${widget.sprayTotal}회)',
                  'Also save spray spots (${widget.sprayTotal} total)',
                  'つけた部位・回数も一緒に保存（合計${widget.sprayTotal}回）',
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('취소', 'Cancel'))),
        FilledButton(onPressed: _submit, child: Text(tr('저장', 'Save'))),
      ],
    );
  }
}

/// 인체 맵 배경이 어디인지 알려 주는 작은 꼬리표.
class _PlacePill extends StatelessWidget {
  const _PlacePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      layoutBuilder: newestPerKeyLayout,
      child: Container(
        key: ValueKey(label),
        padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: theme.colorScheme.primary),
            const SizedBox(width: 4),
            Text(label, style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _RecordSortChip extends StatelessWidget {
  const _RecordSortChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
    this.subtle = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = selected
        ? accent
        : (subtle
              ? accent.withValues(alpha: 0.10)
              : theme.colorScheme.onSurface.withValues(alpha: 0.06));
    final fg = selected
        ? theme.colorScheme.onPrimary
        : (subtle ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.78));
    return Semantics(
      container: true,
      button: true,
      // 오름차순·내림차순을 뒤집는 칩(subtle)은 고르는 칩이 아니라 상태가 없습니다.
      selected: subtle ? null : selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadii.chip)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: fg),
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordCategoryChip extends StatelessWidget {
  const _RecordCategoryChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.18)
                : theme.colorScheme.onSurface.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(AppRadii.chip),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.55)
                  : theme.colorScheme.onSurface.withValues(alpha: 0.10),
            ),
          ),
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.72),
            ),
          ),
        ),
      ),
    );
  }
}

/// 레이어링할 향수를 고르는 창. 닫히는 애니메이션 동안에도 검색칸이 다시 그려지므로
/// 컨트롤러는 창이 화면에서 완전히 사라질 때(dispose) 폐기합니다.
class _LayeringPickerSheet extends StatefulWidget {
  const _LayeringPickerSheet({required this.perfumes, required this.collection});

  final List<Perfume> perfumes;
  final Set<String> collection;

  @override
  State<_LayeringPickerSheet> createState() => _LayeringPickerSheetState();
}

class _LayeringPickerSheetState extends State<_LayeringPickerSheet> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _search.text;
    final filtered = q.trim().isEmpty
        ? widget.perfumes.take(60).toList()
        : widget.perfumes.where(Perfume.matcher(q)).take(60).toList();
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: kb),
        child: SizedBox(
          height: math.min(
            MediaQuery.sizeOf(context).height * 0.68,
            math.max(220.0, MediaQuery.sizeOf(context).height - kb - 80),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('레이어링 향수 추가', 'Add layered perfume'),
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: tr('브랜드·향수 이름·노트 검색', 'Search brand, name, or note'),
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        filled: true,
                        fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadii.chip),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final p = filtered[i];
                    final owned = widget.collection.contains(p.id);
                    return ListTile(
                      leading: PerfumeImage(perfume: p, size: 42),
                      title: Text(
                        p.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${p.familyLocal} · ${p.concentration.short}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
                      trailing: owned
                          ? Icon(Icons.bookmark_rounded, size: 16, color: theme.colorScheme.primary)
                          : null,
                      onTap: () => Navigator.of(context).pop(p),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
