import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/avatar.dart';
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
import '../../widgets/perfume_image.dart';
import '../../widgets/diary_scene_view.dart';
import '../../widgets/note_tile.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/pill_toggle.dart';
import '../../widgets/record_gate.dart';
import '../../widgets/surface_card.dart';
import '../catalog/add_perfume_screen.dart';
import '../../pixel/diary_scene.dart';
import 'body_map.dart';
import 'spray_effect.dart';
import 'newest_per_key.dart';
import 'record_sheet_route.dart';
import 'record_weather_row.dart';

/// '뿌리기' 글래스 시트: 향수 → 시점 → 내 아바타 위 부위·횟수 → 한 줄·무드 → 저장.
/// 제목과 저장 줄은 위아래에 붙어 있고, 그 사이만 스크롤됩니다.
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

  final DateTime _openedAt = DateTime.now();

  /// 시트를 연 순간의 지난 기록. 저장한 뒤 닫히는 동안 목록 순서가 바뀌지 않게 붙잡아 둡니다.
  late final List<SprayLog> _pastLogs = ref.read(logsProvider);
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
  final Set<String> _precached = {};

  // 4·5단계: 한 줄 메모 · 사진 · 해시태그
  RecordTagCategory _tagCategory = RecordTagCategory.mood;

  /// '직접 쓰기'를 눌러 태그 입력칸을 폈는지.
  bool _writingTag = false;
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
    _load(ids, c.points);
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

  /// 향수(메인 → 레이어링 순)와 부위·횟수를 한꺼번에 채웁니다. 되돌리기로 채우기 전으로 돌아갑니다.
  void _load(List<String> ids, Map<String, Map<BodyPart, int>> points) {
    HapticFeedback.selectionClick();
    final owned = ref.read(collectionProvider).contains(ids.first);
    setState(() {
      _snapshot();
      _perfumeId = ids.first;
      if (!owned) _pinnedId = ids.first;
      _layeredIds
        ..clear()
        ..addAll(ids.skip(1));
      _countsBy.clear();
      for (final id in ids) {
        final parts = points[id];
        if (parts != null && parts.isNotEmpty) _countsBy[id] = Map.of(parts);
      }
      _activeId = ids.first;
      _selected = null;
      // 등 쪽에만 뿌린 조합이면 채운 것이 보이게 뒷모습부터 보여 줍니다.
      final views = {for (final part in _counts.keys) part.view};
      if (views.contains(BodyView.front)) {
        _view = BodyView.front;
      } else if (views.contains(BodyView.back)) {
        _view = BodyView.back;
      }
    });
    _precacheSelected();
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
      // 되돌린 부위를 골라 둬서 몸 그림에서 어디가 바뀌었는지 보이게 합니다.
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

  /// 사진 칸을 누르면: 앨범에서 고를지 찍을지 묻습니다(웹은 앨범만).
  Future<void> _choosePhoto() async {
    if (_pickingPhoto) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (kIsWeb) return _pickPhoto(ImageSource.gallery);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(tr('앨범에서 선택', 'Choose from album')),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: Text(tr('카메라 촬영', 'Take a photo')),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );
    if (source != null && mounted) await _pickPhoto(source);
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

  // 고를 향수 목록과 '지난번' 캐시(부위를 탭할 때마다 전체 향수와 지난 기록을 다시 훑지 않게).
  Object? _pickKey;
  bool _ownsAny = false;
  List<Perfume> _pickList = const [];
  _LastTime? _lastTime;

  void _ensurePickCache(List<Perfume> catalog, Set<String> collection, bool isPro) {
    final key = (catalog, collection, isPro, _pinnedId, _searching, _query, L.current);
    if (_pickKey == key) return;
    _pickKey = key;
    // 최근에 뿌린 순 → 아직 안 뿌린 향수는 최근에 담은 순.
    // 상세 화면에서 바로 열었거나 방금 추가한 향수(_pinnedId)는 맨 앞에 함께 둡니다.
    final rank = <String, int>{?_pinnedId: -1};
    for (final log in _pastLogs) {
      for (final id in log.allPerfumeIds) {
        rank.putIfAbsent(id, () => rank.length);
      }
    }
    for (final id in collection.toList().reversed) {
      rank.putIfAbsent(id, () => rank.length);
    }
    final pool = [
      for (final p in catalog)
        if (p.id == _pinnedId || collection.contains(p.id)) p,
    ]..sort((a, b) => rank[a.id]!.compareTo(rank[b.id]!));
    final matches = Perfume.matcher(_searching ? _query : '');
    _ownsAny = pool.isNotEmpty;
    _pickList = [
      for (final p in pool)
        if (matches(p)) p,
    ];
    _lastTime = _findLastTime(collection, isPro);
  }

  /// '지난번과 똑같이'로 채울 내용: 지금 기록할 수 있는 향수로 남긴 가장 최근 기록.
  /// 무료는 컬렉션에 있는 향수만, 레이어링 기록이면 메인 향수만 채웁니다.
  _LastTime? _findLastTime(Set<String> collection, bool isPro) {
    final byId = ref.read(catalogByIdProvider);
    final archived = {for (final p in ref.read(archivedPerfumesProvider)) p.id};
    for (final log in _pastLogs) {
      final ids = [
        for (final id in isPro ? log.allPerfumeIds : [log.perfumeId])
          if (byId.containsKey(id) && !archived.contains(id) && (isPro || collection.contains(id)))
            id,
      ];
      if (ids.isEmpty || ids.first != log.perfumeId) continue;
      final points = {
        for (final id in ids)
          if (log.totalFor(id) > 0) id: log.pointsFor(id),
      };
      if (points.isNotEmpty) return _LastTime(ids, points);
    }
    return null;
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
    _ensurePickCache(catalog, collection, isPro);
    final pickList = _pickList;
    final lastTime = _lastTime;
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
    // '언제?'에 맞춘 배경: 잠들기 전이면 침실, 샤워 후면 욕실, 운동 후면 헬스장.
    final place = DiaryPlace.forOccasion(_occasion);
    final backdrop = DiarySceneSpec(
      place: place,
      phase: DayPhase.of(_openedAt),
      season: Season.of(_openedAt),
      perfume: (selected?.color ?? accent).toARGB32(),
    );

    final optional = tr('선택', 'optional', '任意');
    final header = _SheetHeader(openedAt: _openedAt, scroll: _scrollController);

    // 향수를 고르거나 채우고 나면 접혀, 몸 그림이 더 많이 보입니다.
    final repeatCard = AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: lastTime == null || _perfumeId != null || _searching
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _RepeatCard(
                perfume: byId[lastTime.ids.first]!,
                detail: [
                  lastTime.ids.map(_nameOf).join(' + '),
                  SprayLog.summaryOf(SprayLog.mergePerfumePoints(lastTime.points)),
                ].join(' · '),
                onTap: () => _load(lastTime.ids, lastTime.points),
              ),
            ),
    );

    Future<void> addLayer() async {
      if (await _ensureLayeringUnlocked()) _pickLayeredPerfume(catalog, collection);
    }

    final perfumeStep = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(
          number: 1,
          text: tr('어떤 향수?', 'Which perfume?'),
          hint: pickList.length > 1 ? tr('최근 쓴 순', 'recent first', '最近使った順') : null,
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
                    !_ownsAny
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
            height: _PerfumePick.heightOf(context),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: pickList.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final p = pickList[i];
                return _PerfumePick(
                  perfume: p,
                  selected: p.id == _perfumeId,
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
          _SelectedSummary(
            perfume: selected,
            guide: sprayGuideFor(selected, _openedAt),
            // 레이어링을 시작하면 아래 줄에서 향수를 더하고 뺍니다.
            trailing: _layeredIds.isNotEmpty
                ? null
                : _CompactTextButton(
                    icon: isPro ? Icons.layers_outlined : Icons.lock_outline_rounded,
                    label: tr('레이어링', 'Layering', 'レイヤリング'),
                    onTap: addLayer,
                  ),
          ),
          if (_layeredIds.isNotEmpty) ...[
            const SizedBox(height: 4),
            _LayeringBar(
              layeredPerfumes: [
                for (final lid in _layeredIds)
                  if (byId[lid] != null) byId[lid]!,
              ],
              canAddMore: _layeredIds.length < SprayLog.maxLayeredCount,
              onRemove: _removeLayered,
              onAddTap: addLayer,
              saved: savedCombo != null,
              onSaveCombo: _layering ? _saveCombo : null,
            ),
          ],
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
          trailing: Text(
            tr('탭 +1 · 길게 누르면 -1', 'Tap +1 · hold -1', 'タップ +1 · 長押し -1'),
            maxLines: 1,
            style: theme.textTheme.labelMedium?.copyWith(color: muted),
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
              Positioned.fill(
                child: _BodyMapControls(
                  front: _view == BodyView.front,
                  onFlip: () {
                    HapticFeedback.selectionClick();
                    setState(
                      () => _view = _view == BodyView.front ? BodyView.back : BodyView.front,
                    );
                  },
                  onUndo: _history.isEmpty ? null : _undo,
                  onReset: _total == 0 ? null : _reset,
                  extras: [
                    for (final (part, icon) in const [
                      (BodyPart.clothes, Icons.checkroom_rounded),
                      (BodyPart.mist, Icons.air_rounded),
                    ])
                      _ExtraCounter(
                        part: part,
                        icon: icon,
                        count: _counts[part] ?? 0,
                        segments: breakdown?[part],
                        selected: _selected == part,
                        onTap: () => _increment(part),
                        onLongPress: () => _decrement(part),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final memoStep = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(number: 4, text: tr('오늘의 한 줄', "Today's line", '今日のひとこと'), hint: optional),
        _MemoCard(
          key: _memoFieldKey,
          controller: _memoController,
          focusNode: _memoFocus,
          photoBytes: _photoBytes,
          pickingPhoto: _pickingPhoto,
          onChoosePhoto: _choosePhoto,
          onRemovePhoto: _removePhoto,
        ),
      ],
    );

    final moodStep = _MoodStep(
      category: _tagCategory,
      onCategoryChanged: (c) {
        HapticFeedback.selectionClick();
        setState(() => _tagCategory = c);
      },
      hint: optional,
      selectedTags: _tags,
      onToggleTag: _toggleTag,
      writing: _writingTag,
      onWrite: () {
        HapticFeedback.selectionClick();
        setState(() => _writingTag = true);
        _customTagFocus.requestFocus();
      },
      customTagController: _customTagController,
      customTagFocusNode: _customTagFocus,
      customTagFieldKey: _customTagFieldKey,
      onSubmitCustomTag: _addCustomTag,
    );

    final canSave = _perfumeId != null && _total > 0;
    final saveBar = _SaveBar(
      perfume: selected,
      title: selected == null
          ? tr('향수를 먼저 골라 주세요', 'Pick a perfume first')
          : sprayIds.map(_nameOf).join(' + '),
      detail: selected == null
          ? null
          : _total == 0
          ? tr('부위를 탭해 횟수를 더하세요', 'Tap a spot to add sprays')
          : '${_occasion.label} · ${SprayLog.summaryOf(_counts)}',
      guiding: _total == 0,
      button: _SaveButton(
        enabled: canSave,
        label: canSave ? tr('저장 · $_total회', 'Save · ×$_total', '保存 · $_total回') : tr('저장', 'Save'),
        onTap: _save,
      ),
    );

    Widget content(double mapHeight) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        repeatCard,
        perfumeStep,
        const SizedBox(height: 10),
        occasionStep,
        const SizedBox(height: 10),
        bodyStep(mapHeight),
        const SizedBox(height: 10),
        memoStep,
        const SizedBox(height: 10),
        moodStep,
        const SizedBox(height: 14),
        const RecordWeatherRow(),
      ],
    );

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
              final bounded = constraints.hasBoundedHeight;
              final mapHeight = bounded
                  ? (constraints.maxHeight * 0.44).clamp(290.0, 390.0)
                  : 340.0;
              return ListenableBuilder(
                listenable: _keyboardTick,
                builder: (context, child) => bounded
                    ? _keyboardFrame(context, constraints.maxHeight, header, child!, saveBar)
                    : SingleChildScrollView(
                        padding: EdgeInsets.only(bottom: _bottomInset(context)),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            header,
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              child: child,
                            ),
                            saveBar,
                          ],
                        ),
                      ),
                child: content(mapHeight),
              );
            },
          ),
        ),
      ),
    );
  }

  double _keyboardHeight(BuildContext context) {
    final view = View.of(context);
    return math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      view.viewInsets.bottom / view.devicePixelRatio,
    );
  }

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
    final keyboardOpen = _keyboardHeight(context) > 0;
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

/// '지난번과 똑같이'로 채울 향수들(메인 → 레이어링 순)과 향수별 부위·횟수.
class _LastTime {
  const _LastTime(this.ids, this.points);

  final List<String> ids;
  final Map<String, Map<BodyPart, int>> points;
}

/// 시트 맨 위에 붙어 있는 제목·날짜·닫기. 내용을 내리면 아래에 가는 선이 생깁니다.
class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.openedAt, required this.scroll});

  final DateTime openedAt;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 늘 자리를 차지하는 줄이라, 글자를 아주 크게 써도 화면을 다 덮지 않을 만큼만 키웁니다.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: Padding(
            // 위쪽은 시트 손잡이와 겹치지 않게 비웁니다.
            padding: const EdgeInsets.fromLTRB(20, 18, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('뿌리기 기록', 'Log a spray'),
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${formatDateLong(openedAt)} · ${formatTime(openedAt)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: ink.withValues(alpha: 0.6),
                        ),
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
            ),
          ),
        ),
        ListenableBuilder(
          listenable: scroll,
          builder: (context, _) => Container(
            height: 1,
            color: ink.withValues(alpha: scroll.hasClients && scroll.offset > 1 ? 0.1 : 0),
          ),
        ),
      ],
    );
  }
}

/// 맨 위 카드: 마지막으로 남긴 기록의 향수와 부위·횟수를 한 번에 채웁니다.
class _RepeatCard extends StatelessWidget {
  const _RepeatCard({required this.perfume, required this.detail, required this.onTap});

  final Perfume perfume;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final fill = tr('채우기', 'Fill in', '入力');
    return Semantics(
      container: true,
      button: true,
      label: '${tr('지난번과 똑같이', 'Same as last time', '前回と同じ')} $fill, $detail',
      onTap: onTap,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              PerfumeImage(perfume: perfume, size: 44),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('지난번과 똑같이', 'Same as last time', '前回と同じ'),
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(minHeight: 36, maxWidth: 120),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      fill,
                      maxLines: 1,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepLabel extends StatelessWidget {
  const _StepLabel({required this.number, required this.text, this.hint, this.trailing});

  static const double _height = 40;

  final int number;
  final String text;

  /// 제목 옆의 흐린 설명. 자리가 모자라면 보이지 않습니다.
  final String? hint;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget line(Widget child) => SizedBox(
      height: _height,
      child: Center(
        widthFactor: 1,
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Container(
              width: 22,
              height: 22,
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
            Expanded(
              // 설명이 제목 옆에 다 들어가지 않으면 다음 줄로 밀려 잘려 나갑니다.
              child: Wrap(
                spacing: 6,
                clipBehavior: Clip.hardEdge,
                children: [
                  line(
                    Text(
                      text,
                      maxLines: 1,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (hint case final hint?)
                    line(
                      Text(
                        hint,
                        maxLines: 1,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 6),
              // 글자를 크게 써도 제목 자리를 남깁니다.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(0, constraints.maxWidth * 0.6)),
                child: FittedBox(fit: BoxFit.scaleDown, child: trailing),
              ),
            ],
          ],
        ),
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
  const _PerfumePick({required this.perfume, required this.selected, required this.onTap});

  final Perfume perfume;
  final bool selected;
  final VoidCallback onTap;

  /// 병 그림 높이는 그대로 두고, 글자를 크게 쓰면 이름 줄만큼 자랍니다.
  static double heightOf(BuildContext context) =>
      90 + MediaQuery.textScalerOf(context).scale(12) * 1.5;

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
        width: 82,
        padding: const EdgeInsets.fromLTRB(5, 7, 5, 7),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.14)
              : theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? accent : Colors.transparent, width: 1.6),
        ),
        child: Column(
          children: [
            Expanded(
              child: Center(child: PerfumeImage(perfume: perfume, size: 66)),
            ),
            const SizedBox(height: 4),
            Text(
              perfume.nameLocal,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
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

/// 고른 향수의 대표 노트 그림과 알맞은 횟수, 오른쪽에 레이어링 단추.
class _SelectedSummary extends StatelessWidget {
  const _SelectedSummary({required this.perfume, required this.guide, this.trailing});

  final Perfume perfume;
  final SprayGuide guide;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final range = guide.rangeLabel;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          for (final n in perfume.signatureNotes)
            Padding(padding: const EdgeInsets.only(right: 3), child: NoteImage(n, size: 20)),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              tr('이 향수는 $range가 알맞아요', 'Best with $range', 'この香水は$rangeが目安です'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ),
          if (trailing != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: FittedBox(fit: BoxFit.scaleDown, child: trailing),
            ),
        ],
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

/// 몸 그림 위의 조작 단추: 앞/뒤 돌려 보기, 되돌리기·초기화, 옷·공중 분사.
/// 부위 동그라미를 가리지 않게 네 귀퉁이와 가슴 높이의 양옆에만 둡니다.
class _BodyMapControls extends StatelessWidget {
  const _BodyMapControls({
    required this.front,
    required this.onFlip,
    required this.onUndo,
    required this.onReset,
    required this.extras,
  });

  final bool front;
  final VoidCallback onFlip;
  final VoidCallback? onUndo;
  final VoidCallback? onReset;

  /// 왼쪽(옷), 오른쪽(공중 분사).
  final List<Widget> extras;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    Widget tool(
      IconData icon,
      String tip,
      VoidCallback? onTap, {
      required Color color,
      required double width,
    }) => IconButton(
      onPressed: onTap,
      tooltip: tip,
      constraints: BoxConstraints.tightFor(width: width, height: 40),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      iconSize: 20,
      color: color,
      disabledColor: theme.colorScheme.onSurface.withValues(alpha: 0.25),
      icon: Icon(icon),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 접은 폴더블처럼 좁은 화면에서는 귀 뒤 동그라미에서 조금 더 떨어지게 줄입니다.
          final narrow = constraints.maxWidth < 280;
          final toolWidth = narrow ? 40.0 : 48.0;
          return Stack(
            children: [
              Positioned(
                left: 8 - _FloatingPill.tapGap,
                top: 8 - _FloatingPill.tapGap,
                child: PressableButton(
                  onTap: onFlip,
                  child: Padding(
                    padding: const EdgeInsets.all(_FloatingPill.tapGap),
                    child: _FloatingPill(
                      padding: EdgeInsets.symmetric(horizontal: narrow ? 8 : 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.flip_camera_android_rounded, size: 17, color: accent),
                          const SizedBox(width: 5),
                          Text(
                            front ? tr('뒷모습', 'Back') : tr('앞모습', 'Front'),
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: 8,
                child: _FloatingPill(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      tool(
                        Icons.undo_rounded,
                        tr('되돌리기', 'Undo'),
                        onUndo,
                        color: accent,
                        width: toolWidth,
                      ),
                      tool(
                        Icons.restart_alt_rounded,
                        tr('초기화', 'Reset'),
                        onReset,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                        width: toolWidth,
                      ),
                    ],
                  ),
                ),
              ),
              for (final (i, extra) in extras.indexed)
                Positioned(
                  left: i == 0 ? 8 - _FloatingPill.tapGap : null,
                  right: i == 0 ? null : 8 - _FloatingPill.tapGap,
                  top: 0,
                  bottom: 0,
                  child: Align(
                    alignment: const Alignment(0, -0.12),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * (narrow ? 0.25 : 0.3),
                      ),
                      child: FittedBox(fit: BoxFit.scaleDown, child: extra),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 그림 위에 떠 있는 흰 알약 바탕.
class _FloatingPill extends StatelessWidget {
  const _FloatingPill({required this.child, this.padding = EdgeInsets.zero, this.tint, this.ring});

  /// 보이는 알약 둘레로 더 눌리는 여백(누르는 높이 48).
  static const double tapGap = 4;

  final Widget child;
  final EdgeInsets padding;
  final Color? tint;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    final tint = this.tint;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 40,
      padding: padding,
      decoration: BoxDecoration(
        color: tint == null
            ? surface.withValues(alpha: 0.9)
            : Color.alphaBlend(tint.withValues(alpha: 0.18), surface),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ring ?? Colors.transparent, width: 1.6),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 6)],
      ),
      child: child,
    );
  }
}

/// 몸 밖의 부위(옷·공중 분사). 탭하면 +1, 길게 누르면 −1.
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
    final segments = this.segments ?? const [];
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: part.label,
      value: tr('$count회', enCount(count, 'spray'), '$count回'),
      onTapHint: tr('1회 더하기', 'add one spray', '1回追加'),
      onLongPressHint: tr('1회 빼기', 'remove one spray', '1回減らす'),
      onTap: onTap,
      onLongPress: on ? onLongPress : null,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(_FloatingPill.tapGap),
          child: _FloatingPill(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            tint: on ? accent : null,
            ring: selected || on ? accent.withValues(alpha: selected ? 1 : 0.5) : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: accent),
                const SizedBox(width: 5),
                Text(
                  part == BodyPart.mist ? tr('공중', 'Air', '空中') : part.label,
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 5),
                if (on && segments.isNotEmpty)
                  _CountSegments(segments: segments)
                else
                  Text(
                    on ? '$count' : '+',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 시트 맨 아래에 붙어 있는 저장 줄: 무엇을 저장하는지 왼쪽에, 단추는 오른쪽에.
class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.perfume,
    required this.title,
    required this.detail,
    required this.guiding,
    required this.button,
  });

  final Perfume? perfume;
  final String title;
  final String? detail;

  /// 다음에 할 일을 알려 주는 중인지. 안내는 좁은 폰에서도 잘리지 않게 두 줄까지 씁니다.
  final bool guiding;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final perfume = this.perfume;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: ink.withValues(alpha: 0.1))),
      ),
      // 늘 자리를 차지하는 줄이라, 글자를 아주 크게 써도 화면을 다 덮지 않을 만큼만 키웁니다.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: Row(
            children: [
              if (perfume != null)
                PerfumeImage(perfume: perfume, size: 40)
              else
                Icon(Icons.local_florist_outlined, size: 28, color: ink.withValues(alpha: 0.35)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: perfume == null ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (detail case final detail?)
                      Text(
                        detail,
                        maxLines: guiding ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: ink.withValues(alpha: 0.65),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              button,
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.enabled, required this.label, required this.onTap});

  final bool enabled;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: enabled ? onTap : null,
      style: FilledButton.styleFrom(
        minimumSize: const Size(88, 50),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: const StadiumBorder(),
        textStyle: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
      ),
      child: Text(label, maxLines: 1),
    );
  }
}

/// 4단계: 일기장 종이 위에 사진과 손글씨 한 줄. 일기장에 남는 모습 그대로 적습니다.
class _MemoCard extends StatelessWidget {
  const _MemoCard({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.photoBytes,
    required this.pickingPhoto,
    required this.onChoosePhoto,
    required this.onRemovePhoto,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Uint8List? photoBytes;
  final bool pickingPhoto;
  final VoidCallback onChoosePhoto;
  final VoidCallback onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final hand = TextStyle(
      fontFamily: 'NanumPen',
      fontSize: 21,
      height: 1.25,
      letterSpacing: 0,
      color: palette.ink,
    );
    final small = theme.textTheme.labelMedium?.copyWith(color: palette.inkSoft);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.paperLine),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PhotoSlot(
              // 좁은 폰에서는 사진 칸을 줄여 글씨 자리를 남깁니다.
              size: (constraints.maxWidth * 0.3).clamp(72.0, 92.0),
              bytes: photoBytes,
              loading: pickingPhoto,
              onTap: onChoosePhoto,
              onRemove: onRemovePhoto,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: controller,
                    focusNode: focusNode,
                    style: hand,
                    textInputAction: TextInputAction.done,
                    scrollPadding: const EdgeInsets.only(top: 24, bottom: 120),
                    // 이모지처럼 넓은 글자도 다 보이게 칸이 아래로 늘어납니다(줄바꿈 글자는 받지 않음).
                    keyboardType: TextInputType.text,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: SprayLog.memoMaxLength,
                    inputFormatters: [
                      FilteringTextInputFormatter.singleLineFormatter,
                      LengthLimitingTextInputFormatter(SprayLog.memoMaxLength),
                    ],
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      counterText: '',
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      hintMaxLines: 2,
                      hintText: tr('오늘 향은 어땠나요?', 'How did it smell today?', '今日の香りは？'),
                      hintStyle: hand.copyWith(color: palette.inkSoft.withValues(alpha: 0.75)),
                    ),
                  ),
                  Container(height: 1, color: palette.paperLine),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            tr('일기장에 이렇게 남아요', 'How it looks in your diary', '日記帳にこう残ります'),
                            maxLines: 1,
                            style: small,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: controller,
                        builder: (context, value, _) {
                          final length = value.text.characters.length;
                          final full = length >= SprayLog.memoMaxLength;
                          return Text(
                            '$length/${SprayLog.memoMaxLength}',
                            style: small?.copyWith(
                              color: full ? theme.colorScheme.primary : null,
                              fontWeight: full ? FontWeight.w700 : null,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 한 줄 옆의 사진 칸. 비어 있으면 눌러서 붙이고, 붙인 뒤에는 눌러서 바꾸거나 ×로 뺍니다.
class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({
    required this.size,
    required this.bytes,
    required this.loading,
    required this.onTap,
    required this.onRemove,
  });

  final double size;
  final Uint8List? bytes;
  final bool loading;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final accent = theme.colorScheme.primary;
    final bytes = this.bytes;
    final radius = BorderRadius.circular(12);
    if (bytes != null && !loading) {
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: true,
              image: true,
              label: tr('붙인 사진 바꾸기', 'Change the photo', '写真を変更'),
              child: Pressable(
                onTap: onTap,
                child: ClipRRect(
                  borderRadius: radius,
                  child: Image.memory(
                    bytes,
                    cacheWidth: 276,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                onPressed: onRemove,
                tooltip: tr('사진 지우기', 'Remove photo'),
                constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                padding: EdgeInsets.zero,
                icon: const DecoratedBox(
                  decoration: BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                  child: Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close_rounded, size: 15, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return PressableButton(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.06),
          borderRadius: radius,
          border: Border.all(color: palette.paperLine),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                loading ? Icons.hourglass_top_rounded : Icons.add_a_photo_outlined,
                size: 24,
                color: accent,
              ),
              const SizedBox(height: 5),
              Text(
                loading ? tr('불러오는 중…', 'Loading…') : tr('사진 붙이기', 'Add photo', '写真を貼る'),
                maxLines: 1,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 5단계: 오늘의 기분·목적·장소 해시태그.
class _MoodStep extends StatelessWidget {
  const _MoodStep({
    required this.category,
    required this.onCategoryChanged,
    required this.hint,
    required this.selectedTags,
    required this.onToggleTag,
    required this.writing,
    required this.onWrite,
    required this.customTagController,
    required this.customTagFocusNode,
    required this.customTagFieldKey,
    required this.onSubmitCustomTag,
  });

  final RecordTagCategory category;
  final ValueChanged<RecordTagCategory> onCategoryChanged;
  final String hint;
  final List<String> selectedTags;
  final ValueChanged<String> onToggleTag;

  /// '직접 쓰기'를 눌러 입력칸이 펴져 있는지.
  final bool writing;
  final VoidCallback onWrite;
  final TextEditingController customTagController;
  final FocusNode customTagFocusNode;
  final GlobalKey customTagFieldKey;
  final ValueChanged<String> onSubmitCustomTag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    // 지금 보이는 추천 칩에 없는 태그(다른 분류에서 골랐거나 직접 쓴 것)만 위에 따로 보여 줍니다.
    final elsewhere = [
      for (final tag in selectedTags)
        if (!category.presets.contains(tag)) tag,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(
          number: 5,
          text: tr('무드', 'Mood', 'ムード'),
          hint: hint,
          trailing: PillToggle(
            labels: [for (final c in RecordTagCategory.values) c.label],
            index: category.index,
            width: 174,
            height: 32,
            // 보이는 크기는 그대로, 제목 줄 높이까지 눌립니다.
            tapPadding: const EdgeInsets.symmetric(vertical: 4),
            onChanged: (i) => onCategoryChanged(RecordTagCategory.values[i]),
          ),
        ),
        // 줄 사이 간격(6)은 알약이 위아래로 3씩 품어 누르는 칸이 됩니다.
        if (elsewhere.isNotEmpty) ...[
          const SizedBox(height: 4 - _SelectedTagPill.tapGap + 2),
          Wrap(
            spacing: 6,
            children: [
              for (final tag in elsewhere)
                _SelectedTagPill(tag: tag, onRemove: () => onToggleTag(tag)),
            ],
          ),
          const SizedBox(height: 8 - _SelectedTagPill.tapGap),
        ] else
          const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final preset in category.presets)
              _PresetTagChip(
                label: '#${trData(preset)}',
                color: category.color,
                selected: selectedTags.contains(preset),
                onTap: () => onToggleTag(preset),
              ),
            if (!writing)
              _PresetTagChip(
                label: tr('+ 직접 쓰기', '+ Write my own', '＋ 自分で書く'),
                color: accent,
                onTap: onWrite,
              ),
          ],
        ),
        if (writing) ...[
          const SizedBox(height: 10),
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
        ],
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

/// 태그 칩. [selected]가 없으면 고르는 칩이 아니라 누르는 단추입니다('+ 직접 쓰기').
class _PresetTagChip extends StatelessWidget {
  const _PresetTagChip({
    required this.label,
    required this.color,
    required this.onTap,
    this.selected,
  });

  final String label;
  final Color color;
  final bool? selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final on = selected ?? false;
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on
              ? color.withValues(alpha: 0.2)
              : theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(AppRadii.chip),
          border: Border.all(color: on ? color : Colors.transparent, width: 1.2),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: on || selected == null
                ? color
                : theme.colorScheme.onSurface.withValues(alpha: 0.78),
            fontWeight: on || selected == null ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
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
    this.saved = false,
    this.onSaveCombo,
  });

  final List<Perfume> layeredPerfumes;
  final bool canAddMore;
  final ValueChanged<String> onRemove;
  final VoidCallback onAddTap;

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
            avatar: Icon(Icons.layers_outlined, size: 15, color: accent),
            label: Text(
              tr('레이어링 +1', 'Add another layer'),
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
