import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb, listEquals, mapEquals, setEquals;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/local_file_image.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../core/usage/usage.dart';
import '../../data/avatar.dart';
import '../../data/bottle_supply.dart';
import '../../data/diary_place.dart';
import '../../data/layering_combo.dart';
import '../../data/models.dart';
import '../../data/pro_membership.dart';
import '../../data/record_tags.dart';
import '../../data/spray_guide.dart';
import '../../data/weather_service.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/bottle_badges.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/diary_scene_view.dart';
import '../../widgets/note_tile.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/pill_toggle.dart';
import '../../widgets/record_gate.dart';
import '../../widgets/search_clear_button.dart';
import '../../widgets/surface_card.dart';
import '../catalog/add_perfume_screen.dart';
import '../history/diary_open.dart';
import 'ask_time_sheet.dart';
import 'body_map.dart';
import 'lost_record.dart';
import 'spray_effect.dart';
import 'spray_preset.dart';
import 'newest_per_key.dart';
import 'occasion_chip.dart';
import 'record_sheet_route.dart';
import 'record_weather_row.dart';
import 'sample_pro_offer.dart';
import 'when_sheet.dart';

part 'record_sheet_body.dart';
part 'record_sheet_chrome.dart';
part 'record_sheet_diary.dart';
part 'record_sheet_keyboard.dart';
part 'record_sheet_perfume.dart';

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
    builder: (hasDraft) => RecordSheet(initial: initial, hasDraft: hasDraft),
  );
}

/// 남긴 기록 [log]를 고치는 시트를 띄웁니다. 한 줄·사진·무드는 바로 고치고, 향수와 시각은 줄을 눌러 고칩니다.
/// [focusMemo]면 한 줄 칸에 바로 적을 수 있게 키보드까지 올립니다.
Future<void> showEditLogSheet(
  BuildContext context,
  SprayLog log, {
  bool focusMemo = false,
  LostRecord? lost,
}) {
  HapticFeedback.selectionClick();
  return pushRecordSheet<void>(
    context,
    discardTitle: _discardEditTitle,
    discardMessage: tr(
      '저장하지 않으면 원래 기록 그대로 남아요.',
      "If you don't save, the log stays as it was.",
      '保存しなければ、元の記録のまま残ります。',
    ),
    startsDirty: lost != null,
    builder: (hasDraft) =>
        RecordSheet._edit(log: log, focusMemo: focusMemo, lost: lost, hasDraft: hasDraft),
  );
}

/// 사진을 고르다 앱이 꺼져 저장하지 못한 기록을 이어서 엽니다. 고치던 기록이 그사이 지워졌으면 열지 않습니다.
Future<void> resumeLostRecord(BuildContext context, LostRecord lost) async {
  final id = lost.draft.log.id;
  if (id.isEmpty) {
    return pushRecordSheet(
      context,
      startsDirty: true,
      builder: (hasDraft) => RecordSheet(lost: lost, hasDraft: hasDraft),
    );
  }
  final log = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(logsProvider).where((log) => log.id == id).firstOrNull;
  if (log != null) return showEditLogSheet(context, log, lost: lost);
}

String get _discardEditTitle => tr('고친 내용을 버릴까요?', 'Discard your changes?', '変更を破棄しますか？');

/// 기록 시트의 쓰임: 새로 남기기, 남긴 기록 고치기, 고치는 중에 향수와 뿌린 곳만 다시 고르기.
enum _SheetMode { add, edit, spots }

/// 뿌린 향수들(메인 → 레이어링 순)과 향수별 부위·횟수.
typedef _Sprays = ({List<String> ids, Map<String, Map<BodyPart, int>> points});

class RecordSheet extends ConsumerStatefulWidget {
  const RecordSheet({super.key, this.initial, this.lost, this.hasDraft})
    : _mode = _SheetMode.add,
      log = null,
      keepIds = const [],
      focusMemo = false;

  const RecordSheet._edit({
    required SprayLog this.log,
    required this.focusMemo,
    this.lost,
    this.hasDraft,
  }) : _mode = _SheetMode.edit,
       initial = null,
       keepIds = const [];

  /// 지금까지 고친 [log]의 향수와 뿌린 곳에서 시작해, 확인을 누르면 고른 [_Sprays]를 돌려줍니다.
  const RecordSheet._spots({required SprayLog this.log, required this.keepIds, this.hasDraft})
    : _mode = _SheetMode.spots,
      initial = null,
      lost = null,
      focusMemo = false;

  final _SheetMode _mode;

  final Perfume? initial;

  /// 고치는 기록. 새로 남길 때는 null.
  final SprayLog? log;

  /// 고치기 전 기록의 향수들. 컬렉션에서 뺐거나 지운 향수라도 다시 고를 수 있습니다.
  final List<String> keepIds;

  /// 열자마자 한 줄 칸에 키보드를 올릴지.
  final bool focusMemo;

  /// 사진을 고르다 앱이 꺼졌으면, 이어서 쓸 내용.
  final LostRecord? lost;

  /// 닫을 때 물어볼 만한 적던 내용이 있는지 알려 줄 곳.
  final ValueNotifier<bool>? hasDraft;

  @override
  ConsumerState<RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends ConsumerState<RecordSheet>
    with WidgetsBindingObserver, _SheetKeyboard {
  @override
  void initState() {
    super.initState();
    // 여는 중에 알림이 가지 않도록 입력칸을 듣기 전에 채웁니다.
    if (widget.log case final log?) _fill(log);
    if (widget.lost case final lost?) _resume(lost);
    _customTagController.addListener(_syncDraft);
    _memoController.addListener(_syncDraft);
  }

  /// 남긴 기록의 내용으로 시트를 채웁니다.
  void _fill(SprayLog log) {
    final ids = log.allPerfumeIds;
    _setSprays((ids: ids, points: {for (final id in ids) id: log.pointsFor(id)}));
    _activeId = log.perfumeId;
    _view = _viewShowing(_counts) ?? _view;
    _occasion = log.occasion;
    _tags
      ..clear()
      ..addAll(log.tags);
    _memoController.text = log.memo ?? '';
  }

  /// 사진을 고르러 나가기 전의 모습으로 되돌리고, 그때 고른 사진을 기다려 붙입니다.
  void _resume(LostRecord lost) {
    final draft = lost.draft;
    final log = draft.log;
    // 나간 지 오래됐으면 지금 뿌린 것으로 남지 않게 그때 시각을 씁니다.
    if (widget.log != null ||
        draft.timePicked ||
        _openedAt.difference(log.sprayedAt) > const Duration(hours: 1)) {
      _at = log.sprayedAt;
    }
    _fill(log);
    if (log.perfumeId.isEmpty) {
      // 향수를 고르기 전이었습니다. 누른 횟수는 처음 고르는 향수의 것이 됩니다.
      _perfumeId = null;
      _activeId = null;
    }
    _pinnedId = _perfumeId;
    _customTagController.text = draft.tagText;
    _writingTag = draft.tagText.isNotEmpty;
    _photoRemoved = draft.photoRemoved;
    if (decodePhotoBase64(log.photoBase64) case final bytes?) {
      _photoBase64 = log.photoBase64;
      _newPhoto = MemoryImage(bytes);
    }
    _pickingPhoto = true;
    unawaited(_attachPhoto(lost.photo, resumed: true));
  }

  /// 사진을 고르러 나가기 전에 적어 둘 내용.
  RecordDraft get _draft => RecordDraft(
    log: SprayLog(
      id: widget.log?.id ?? '',
      perfumeId: _perfumeId ?? '',
      sprayedAt: _at,
      occasion: _occasion,
      points: _counts,
      layeredPerfumeIds: List.of(_layeredIds),
      perfumePoints: _layeredIds.isEmpty ? const {} : _sprayedPoints,
      tags: List.of(_tags),
      memo: _memoController.text,
      photoBase64: _photoBase64,
    ),
    timePicked: _timePicked,
    photoRemoved: _photoRemoved,
    tagText: _customTagController.text,
  );

  /// 닫기 전에 물어볼 것이 있는지. 새로 남길 때는 다시 적어야 하는 것만 셉니다
  /// (향수만 고른 것은 다시 고르면 되므로 묻지 않습니다). 고칠 때는 바뀐 것이 있을 때만 묻습니다.
  bool get _hasDraft => switch (widget._mode) {
    _SheetMode.add =>
      _total > 0 ||
          _layeredIds.isNotEmpty ||
          _tags.isNotEmpty ||
          _photoBase64 != null ||
          _pickingPhoto ||
          _customTagController.text.trim().isNotEmpty ||
          _memoController.text.trim().isNotEmpty,
    _SheetMode.edit => _pickingPhoto || _changesFrom(widget.log!).isNotEmpty,
    _SheetMode.spots => !_sameSpraysAs(widget.log!),
  };

  /// 향수(순서까지)와 향수별 부위·횟수가 [log]와 모두 같은지.
  bool _sameSpraysAs(SprayLog log) =>
      listEquals(_sprayIds, log.allPerfumeIds) &&
      _sprayIds.every((id) => mapEquals(_countsBy[id] ?? const {}, log.pointsFor(id)));

  /// 고친 것들의 이름(저장 줄에 보여 줌). 되돌려 놓으면 빠집니다.
  List<String> _changesFrom(SprayLog log) {
    final samePerfumes = listEquals(_sprayIds, log.allPerfumeIds);
    return [
      if (_memoController.text.trim() != (log.memo ?? '').trim()) tr('한 줄', 'Line', 'ひとこと'),
      if (_photoChanged(log)) tr('사진', 'Photo', '写真'),
      if (!setEquals(_tagsWith(_customTagController.text).$1.toSet(), log.tags.toSet()))
        tr('무드', 'Mood', 'ムード'),
      if (!samePerfumes) tr('향수', 'Perfume', '香水'),
      if (samePerfumes ? !_sameSpraysAs(log) : !mapEquals(_counts, log.points))
        tr('뿌린 곳', 'Spots', 'つけた場所'),
      if (_at != log.sprayedAt || _occasion != log.occasion) tr('언제', 'When', 'いつ'),
    ];
  }

  bool _photoChanged(SprayLog log) =>
      _photoBase64 != null || (_photoRemoved && sprayPhotoImage(log) != null);

  void _syncDraft() => widget.hasDraft?.value = _hasDraft;

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _syncDraft();
  }

  /// 이 기록의 시각: 새로 남길 때는 시트를 연 순간(또는 새로 고른 지난 시각), 고칠 때는 기록에 남은(또는 새로 고른) 시각.
  late DateTime _at = _openedAt;

  /// 처음 시각. 새로 남길 때 이것을 바꾸지 않았으면 저장하는 순간의 시각을 남깁니다.
  late final DateTime _openedAt = widget.log?.sprayedAt ?? DateTime.now();
  bool get _timePicked => _at != _openedAt;

  /// 지금 날씨를 붙이기에는 너무 지난 때를 골랐는지.
  bool get _tooOldForWeather =>
      _timePicked && DateTime.now().difference(_at) > const Duration(hours: 1);

  /// 시트를 연 순간의 지난 기록. 저장한 뒤 닫히는 동안 목록 순서가 바뀌지 않게 붙잡아 둡니다.
  late final List<SprayLog> _pastLogs = ref.read(logsProvider);
  late String? _perfumeId = widget.initial?.id;
  late String? _pinnedId = widget.initial?.id;
  final List<String> _layeredIds = [];

  /// 지금 시각에 맞춘 추천 시점. 처음부터 골라 둡니다.
  late Occasion _suggested = Occasion.suggestFor(_at);
  late Occasion _occasion = _suggested;
  BodyView _view = BodyView.front;

  /// 향수별 부위·횟수(향수 ID → 부위 → 횟수). 향수를 고르기 전에 누른 횟수는 '' 아래에 둡니다.
  final Map<String, Map<BodyPart, int>> _countsBy = {};

  /// 지금 부위를 탭하면 횟수가 더해지는 향수(메인 또는 레이어링 향수).
  String? _activeId;

  /// 되돌리기용 이전 상태들(최근 60개). 향수를 바꾸거나 레이어링을 뺀 것도 되돌립니다.
  final List<(_Sprays, String? activeId)> _history = [];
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
  final TextEditingController _searchText = TextEditingController();

  /// 새로 붙인 사진과, 화면에 그릴 그림.
  String? _photoBase64;
  ImageProvider? _newPhoto;

  /// 고치는 기록에 붙어 있던 사진을 떼었는지.
  bool _photoRemoved = false;
  bool _pickingPhoto = false;
  bool _saving = false;

  /// 사진 칸에 보일 그림: 새로 붙인 사진, 없으면 기록에 붙어 있던 사진.
  ImageProvider? get _photo =>
      _newPhoto ??
      switch (widget.log) {
        final log? when !_photoRemoved => sprayPhotoImage(log),
        _ => null,
      };

  /// 지금 탭이 들어가는 향수의 키.
  String get _activeKey => _activeId ?? _perfumeId ?? '';

  /// 이번 기록에 뿌리는 향수들(메인 → 레이어링 순).
  List<String> get _sprayIds => [?_perfumeId, ..._layeredIds];

  /// 레이어링 중인지(향수가 둘 이상).
  bool get _layering => _perfumeId != null && _layeredIds.isNotEmpty;

  /// 향수와 향수별 부위·횟수를 통째로 바꿉니다(횟수가 없는 향수는 칸을 만들지 않음).
  void _setSprays(_Sprays sprays) {
    _perfumeId = sprays.ids.firstOrNull;
    _layeredIds
      ..clear()
      ..addAll(sprays.ids.skip(1));
    _countsBy
      ..clear()
      ..addAll({
        for (final MapEntry(key: id, value: parts) in sprays.points.entries)
          if (parts.isNotEmpty) id: Map.of(parts),
      });
  }

  /// 모든 향수를 합친 부위별 횟수.
  Map<BodyPart, int> get _counts => SprayLog.mergePerfumePoints(_countsBy);

  /// 한 번이라도 뿌린 향수들(메인 → 레이어링 순).
  List<String> get _sprayedIds => [
    for (final id in _sprayIds)
      if (_totalOf(id) > 0) id,
  ];

  /// 한 번이라도 뿌린 향수별 부위·횟수.
  Map<String, Map<BodyPart, int>> get _sprayedPoints => {
    for (final id in _sprayedIds) id: Map.of(_countsBy[id]!),
  };

  int _totalOf(String id) => (_countsBy[id] ?? const {}).values.fold(0, (sum, v) => sum + v);

  int get _total => _countsBy.keys.fold(0, (sum, id) => sum + _totalOf(id));

  @override
  void dispose() {
    _customTagController.dispose();
    _memoController.dispose();
    _searchText.dispose();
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

  /// 고치는 기록의 향수들 이름. 목록에서 지워진 향수도 빈칸으로 두지 않습니다.
  String get _sprayNames => [
    for (final id in _sprayIds)
      ref.read(catalogByIdProvider)[id]?.nameLocal ?? tr('알 수 없는 향수', 'Unknown perfume', '不明な香水'),
  ].join(' + ');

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
    final hadCounts = prev != null && _totalOf(prev) > 0;
    // 남긴 기록을 고칠 때는 향수만 잘못 고른 경우가 많아, 뿌린 곳은 새 향수의 것으로 옮깁니다.
    final carried = widget._mode == _SheetMode.spots && !_layeredIds.contains(id)
        ? _countsBy[prev]
        : null;
    final cleared = hadCounts && carried == null;
    setState(() {
      if (hadCounts) _snapshot();
      if (prev == null) {
        // 향수를 고르기 전에 누른 횟수는 처음 고른 향수의 것으로 옮깁니다.
        final pending = _countsBy.remove('');
        if (pending != null && pending.isNotEmpty) _countsBy[id] = pending;
      } else {
        _countsBy.remove(prev);
        if (carried != null) _countsBy[id] = carried;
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
        .save(perfumeIds: ids, name: name, points: withPattern ? _sprayedPoints : const {});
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
    _load((ids: ids, points: {for (final id in ids) id: ?c.points[id]}));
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
  void _load(_Sprays sprays) {
    HapticFeedback.selectionClick();
    final main = sprays.ids.first;
    final owned = ref.read(collectionProvider).contains(main);
    setState(() {
      _snapshot();
      _setSprays(sprays);
      if (!owned) _pinnedId = main;
      _activeId = main;
      _selected = null;
      _view = _viewShowing(_counts) ?? _view;
    });
    _precacheSelected();
  }

  /// 뿌린 곳이 보이는 쪽. 등 쪽에만 뿌렸으면 뒷모습, 옷·공중에만 뿌렸으면 null.
  static BodyView? _viewShowing(Map<BodyPart, int> counts) {
    final views = {for (final part in counts.keys) part.view};
    if (views.contains(BodyView.front)) return BodyView.front;
    return views.contains(BodyView.back) ? BodyView.back : null;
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
    final points = {for (final e in _countsBy.entries) e.key: Map.of(e.value)};
    _history.add(((ids: _sprayIds, points: points), _activeId));
    if (_history.length > 60) _history.removeAt(0);
  }

  void _increment(BodyPart part) {
    if (_total >= SprayLog.maxTotalSprays) {
      HapticFeedback.selectionClick();
      if (_selected != part) setState(() => _selected = part);
      _showSprayLimit();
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

  /// 많이 뿌리는 곳을 한 번에 더합니다. 되돌리기 한 번이면 누르기 전으로 돌아갑니다.
  void _addPreset(SprayPreset preset) {
    if (_total + preset.total > SprayLog.maxTotalSprays) return _showSprayLimit();
    HapticFeedback.lightImpact();
    setState(() {
      _snapshot();
      final counts = _countsBy.putIfAbsent(_activeKey, () => {});
      for (final MapEntry(key: part, value: n) in preset.points.entries) {
        counts[part] = (counts[part] ?? 0) + n;
      }
      _selected = null;
      _view = _viewShowing(preset.points) ?? _view;
    });
  }

  void _showSprayLimit() => showAppToast(
    context,
    tr(
      '한 번에 최대 ${SprayLog.maxTotalSprays}회까지 기록할 수 있어요',
      'Up to ${SprayLog.maxTotalSprays} sprays per log',
      '1回の記録は最大${SprayLog.maxTotalSprays}回までです',
    ),
    icon: Icons.info_outline_rounded,
  );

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
      final (sprays, activeId) = _history.removeLast();
      _setSprays(sprays);
      _activeId = activeId;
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

  /// 고른 태그에 [raw]의 태그(쉼표로 나눔)를 더한 목록과, 한도를 넘어 빠진 것이 있는지.
  (List<String>, bool) _tagsWith(String raw) {
    final tags = List.of(_tags);
    var exceededLimit = false;
    for (final piece in raw.split(RegExp(r'[,，\n]'))) {
      final tag = normalizeRecordTag(piece);
      if (tag.isEmpty || tags.contains(tag)) continue;
      if (tags.length >= SprayLog.maxTags) {
        exceededLimit = true;
        continue;
      }
      tags.add(tag);
    }
    return (tags, exceededLimit);
  }

  void _addCustomTag(String raw) {
    final (tags, exceededLimit) = _tagsWith(raw);
    final added = tags.length > _tags.length;
    setState(() {
      _tags
        ..clear()
        ..addAll(tags);
    });
    if (added) HapticFeedback.selectionClick();
    if (exceededLimit) _showTagLimitMessage();
    _customTagController.clear();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    // 카메라나 앨범이 열린 동안 휴대폰이 앱을 끄면 이 창이 통째로 사라집니다.
    final prefs = ref.read(sharedPreferencesProvider);
    await _draft.save(prefs);
    await _attachPhoto(
      pickSprayPhotoBase64(source).whenComplete(() => unawaited(RecordDraft.clear(prefs))),
    );
  }

  /// [resumed]면 앱이 꺼졌다가 이어서 연 것이라, 사진이 없어도 쓰던 기록을 불러왔다고 알립니다.
  Future<void> _attachPhoto(Future<PhotoPickResult> picked, {bool resumed = false}) async {
    final result = await picked;
    if (!mounted) return;
    setState(() {
      _pickingPhoto = false;
      if (result.status == PhotoPickStatus.attached && result.base64 != null) {
        final bytes = decodePhotoBase64(result.base64);
        _photoBase64 = result.base64;
        _newPhoto = bytes == null ? null : MemoryImage(bytes);
      }
    });
    if (result.status == PhotoPickStatus.attached) {
      HapticFeedback.lightImpact();
      showAppToast(
        context,
        resumed
            ? tr('쓰던 기록과 사진을 다시 불러왔어요', 'Your unsaved log and photo are back', '入力中だった記録と写真を復元しました')
            : tr('사진을 첨부했어요', 'Photo attached'),
        icon: Icons.photo_outlined,
      );
    } else if (photoPickProblem(result.status) case final problem?) {
      showAppToast(context, problem, icon: Icons.error_outline_rounded);
    } else if (resumed) {
      showAppToast(
        context,
        tr('쓰던 기록을 다시 불러왔어요', 'Your unsaved log is back', '入力中だった記録を復元しました'),
        icon: Icons.edit_note_rounded,
      );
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
      _newPhoto = null;
      _photoRemoved = true;
    });
  }

  /// 고른 사진을 아직 읽는 중이면 알리고 true. 지금 저장하면 그 사진이 빠진 채로 남습니다.
  bool _waitForPhoto() {
    if (!_pickingPhoto) return false;
    showAppToast(
      context,
      tr(
        '사진을 불러오는 중이에요. 잠시 뒤에 저장해 주세요',
        'Your photo is still loading. Save again in a moment',
        '写真を読み込んでいます。少し待ってから保存してください',
      ),
      icon: Icons.hourglass_top_rounded,
    );
    return true;
  }

  /// 저장할 한 줄(비었으면 null).
  String? get _memo {
    final text = _memoController.text.trim();
    return text.isEmpty ? null : text.characters.take(SprayLog.memoMaxLength).toString();
  }

  /// [ids]의 향수를 지금 모두 기록할 수 있는지. 담지 않은 향수면 담을지 묻습니다.
  Future<bool> _canRecordAll(Iterable<String> ids) async {
    for (final id in ids) {
      final perfume = ref.read(catalogByIdProvider)[id];
      if (perfume != null && !await ensureCanRecord(context, perfume)) return false;
      if (!mounted) return false;
    }
    return true;
  }

  /// 부위 확인 중이거나 확인하고 닫히는 중. 엔터를 잇따라 누르면 고치기 시트까지 닫혀 한 번만 받습니다.
  bool _confirming = false;

  /// 고르는 중인 향수·부위를 확인하고 고치기 시트로 돌아갑니다.
  Future<void> _confirmSpots() async {
    if (_confirming) return;
    _confirming = true;
    var closing = false;
    try {
      closing = await _returnSpots();
    } finally {
      _confirming = closing;
    }
  }

  /// 고른 것을 들고 시트를 닫았으면 true.
  Future<bool> _returnSpots() async {
    final log = widget.log!;
    if (_perfumeId == null || _total == 0) return false;
    if (_sameSpraysAs(log)) {
      Navigator.of(context).pop();
      return true;
    }
    final sprayed = _sprayedIds;
    // 향수별 횟수를 따로 남기지 않던 때의 레이어링 기록은, 횟수가 없어도 함께 뿌린 향수를 지우지 않습니다.
    final oldLayering =
        log.isLayered &&
        !log.hasPerfumeBreakdown &&
        listEquals(_layeredIds, log.layeredPerfumeIds) &&
        listEquals(sprayed, [_perfumeId]);
    final ids = oldLayering ? _sprayIds : sprayed;
    // 지난 기록에 이미 있던 향수는 컬렉션에서 뺐어도 그대로 둘 수 있습니다.
    if (!await _canRecordAll(ids.where((id) => !widget.keepIds.contains(id))) || !mounted) {
      return false;
    }
    Navigator.of(context).pop<_Sprays>((ids: ids, points: _sprayedPoints));
    return true;
  }

  /// 고치기 시트의 '향수와 뿌린 곳' 줄.
  Future<void> _editSpots() async {
    final log = widget.log!;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    final picked = await pushRecordSheet<_Sprays>(
      context,
      discardTitle: _discardEditTitle,
      discardMessage: tr(
        '확인을 누르지 않으면 바꾸기 전 그대로 남아요.',
        'Without tapping Done, everything stays as it was.',
        '「確認」を押さなければ、変更前のまま残ります。',
      ),
      builder: (hasDraft) =>
          RecordSheet._spots(log: _edited(log), keepIds: log.allPerfumeIds, hasDraft: hasDraft),
    );
    if (picked == null || !mounted) return;
    setState(() => _setSprays(picked));
  }

  /// 새로 남길 때 제목의 시각을 누르면: 이미 지난 때로 바꿉니다.
  Future<void> _pickTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    final picked = await showWhenSheet(
      context,
      value: (at: _at, occasion: _occasion),
      original: _openedAt,
      hasWeather: true,
      isNew: true,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _at = picked.at;
      // 시점을 손으로 바꾸지 않았으면 새 시각에 맞는 것으로 다시 골라 둡니다.
      final untouched = _occasion == _suggested;
      _suggested = Occasion.suggestFor(_at);
      if (untouched) _occasion = _suggested;
    });
  }

  /// 고치기 시트의 '언제' 줄.
  Future<void> _editWhen() async {
    final log = widget.log!;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    final picked = await showWhenSheet(
      context,
      value: (at: _at, occasion: _occasion),
      original: log.sprayedAt,
      hasWeather: log.weatherKind != null,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _at = picked.at;
      _occasion = picked.occasion;
    });
  }

  /// 지금까지 고친 내용을 담은 기록. 고치지 않은 것은 [log]에 남은 그대로 둡니다.
  SprayLog _edited(SprayLog log) {
    final sameSprays = _sameSpraysAs(log);
    final layered = _layeredIds.any((id) => _totalOf(id) > 0);
    return log.edited(
      perfumeId: _perfumeId!,
      layeredPerfumeIds: List.of(_layeredIds),
      points: sameSprays ? log.points : _counts,
      perfumePoints: sameSprays
          ? log.perfumePoints
          : layered
          ? _sprayedPoints
          : const {},
      sprayedAt: _at,
      occasion: _occasion,
      // 같은 태그를 뺐다가 다시 고른 것뿐이면 처음 순서를 지킵니다.
      tags: setEquals(_tags.toSet(), log.tags.toSet()) ? log.tags : List.of(_tags),
      memo: _memo,
      keepPhoto: !_photoChanged(log),
      photoBase64: _photoBase64,
    );
  }

  Future<void> _saveEdit() async {
    final original = widget.log!;
    if (_saving || _changesFrom(original).isEmpty || _waitForPhoto()) return;
    if (_customTagController.text.trim().isNotEmpty) _addCustomTag(_customTagController.text);
    _saving = true;
    // 시트를 연 뒤 PRO가 끝난 경우까지, 새로 바꾼 향수만 저장 직전에 한 번 더 확인합니다.
    final added = _sprayIds.where((id) => !original.allPerfumeIds.contains(id));
    if (!await _canRecordAll(added) || !mounted) {
      _saving = false;
      return;
    }
    // 사진을 바꾸거나 떼면 저장소가 전 사진 파일을 지웁니다. 되돌릴 수 있게 미리 읽어 둡니다.
    SprayLog? before = original;
    if (original.photoFile case final path?
        when original.photoBase64 == null && _photoChanged(original)) {
      final bytes = await readLocalFile(path);
      if (!mounted) return;
      before = bytes == null ? null : original.withPhoto(base64Encode(bytes));
    }
    // 시트가 닫힌 뒤에도 되돌릴 수 있게 ref 대신 컨트롤러를 잡아 둡니다.
    final logs = ref.read(logsProvider.notifier);
    final overlay = Overlay.of(context, rootOverlay: true);
    final edited = _edited(original);
    final saved = logs.updateAndWait(edited);
    Navigator.of(context).pop();
    if (!await saved || !overlay.mounted) return;
    HapticFeedback.mediumImpact();
    showOverlayToast(
      overlay,
      tr('기록을 고쳤어요', 'Log updated', '記録を更新しました'),
      actionLabel: tr('되돌리기', 'Undo', '元に戻す'),
      onAction: before == null ? null : () => logs.undoEdit(before!, edited),
    );
  }

  Future<void> _save() async {
    // 레이어링 중 실제 분사 횟수가 0회인 향수는 제외해 통계 왜곡을 막습니다.
    final ids = _sprayedIds;
    if (_saving || ids.isEmpty || _total > SprayLog.maxTotalSprays || _waitForPhoto()) return;
    _saving = true;
    // 완료를 누르지 않고 적어 둔 태그도 함께 남깁니다(메모 칸과 같은 방식).
    if (_customTagController.text.trim().isNotEmpty) _addCustomTag(_customTagController.text);
    // 시트를 연 뒤 PRO가 끝난 경우까지, 저장 직전에 한 번 더 확인합니다.
    if (!await _canRecordAll(ids) || !mounted) {
      _saving = false;
      return;
    }
    final currentWeather = _tooOldForWeather
        ? null
        : weatherForRecording(
            snapshot: WeatherController.latest,
            selectedCity: ref.read(weatherCityProvider),
          );
    final log = SprayLog(
      id: 'log-${DateTime.now().microsecondsSinceEpoch}',
      perfumeId: ids.first,
      sprayedAt: _timePicked ? _at : DateTime.now(),
      occasion: _occasion,
      points: _counts,
      layeredPerfumeIds: ids.sublist(1),
      // 레이어링이면 어떤 향수를 어디에 몇 번 뿌렸는지 향수별로 남깁니다.
      perfumePoints: ids.length > 1 ? _sprayedPoints : const {},
      tags: List.of(_tags),
      memo: _memo,
      photoBase64: _photoBase64,
      weatherKind: currentWeather?.kind.name,
      weatherTempC: currentWeather?.tempC,
      weatherPlace: currentWeather?.recordPlace,
      avatar: ref.read(avatarProvider),
    );
    // 시트가 닫힌 뒤에 누르므로 ref 대신 컨트롤러를 잡아 둡니다.
    final diary = ref.read(diaryOpenProvider.notifier);
    final overlay = Overlay.of(context, rootOverlay: true);
    final saved = ref.read(logsProvider.notifier).addAndWait(log);
    unawaited(ref.read(usageProvider.notifier).afterLogWrite(saved));
    final sprays = [
      for (final id in ids)
        tr(
          '${_nameOf(id)} ${_totalOf(id)}회',
          '${_nameOf(id)} ×${_totalOf(id)}',
          '${_nameOf(id)} ${_totalOf(id)}回',
        ),
    ].join(' · ');
    final navigator = Navigator.of(context)..pop();
    // 샘플이면 언제 다시 물을지 먼저 정합니다. 다른 창이 먼저 뜨지 않게 닫자마자 엽니다.
    await pickAskTime(navigator.context, log.id);
    if (navigator.mounted) await offerProAfterSample(navigator.context, log);
    if (!await saved || !overlay.mounted) return;
    HapticFeedback.mediumImpact();
    showLoggedToast(overlay, sprays, onOpen: () => diary.open(log.id));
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

  Future<void> _pickLayeredPerfume() async {
    final catalog = ref.read(catalogProvider);
    final collection = ref.read(collectionProvider);
    final excluded = {?_perfumeId, ..._layeredIds};
    final ownedOnly = catalog
        .where((p) => !excluded.contains(p.id) && collection.contains(p.id))
        .toList();
    final ordered = ownedOnly.isNotEmpty
        ? ownedOnly
        : catalog.where((p) => !excluded.contains(p.id)).toList();
    final settings = ref.read(bottleSettingsProvider);
    final picked = await showModalBottomSheet<Perfume>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) =>
          _LayeringPickerSheet(perfumes: ordered, collection: collection, settings: settings),
    );
    if (picked != null && mounted) _addLayered(picked.id);
  }

  // 고를 향수 목록과 '지난번' 캐시(부위를 탭할 때마다 전체 향수와 지난 기록을 다시 훑지 않게).
  Object? _pickKey;
  bool _ownsAny = false;
  List<Perfume> _pickList = const [];
  _Sprays? _lastTime;

  void _ensurePickCache(List<Perfume> catalog, Set<String> collection, bool isPro) {
    final key = (catalog, collection, isPro, _pinnedId, _searching, _query, L.current);
    if (_pickKey == key) return;
    _pickKey = key;
    // 최근에 뿌린 순 → 아직 안 뿌린 향수는 최근에 담은 순.
    // 상세 화면에서 바로 열었거나 방금 추가한 향수(_pinnedId)와 고치기 전 기록의 향수는 맨 앞에 함께 둡니다.
    final rank = <String, int>{?_pinnedId: -1};
    for (final id in widget.keepIds) {
      rank.putIfAbsent(id, () => rank.length);
    }
    for (final log in _pastLogs) {
      for (final id in log.allPerfumeIds) {
        rank.putIfAbsent(id, () => rank.length);
      }
    }
    for (final id in collection.toList().reversed) {
      rank.putIfAbsent(id, () => rank.length);
    }
    final byId = ref.read(catalogByIdProvider);
    final pool = [
      for (final p in catalog)
        if (p.id == _pinnedId || collection.contains(p.id) || widget.keepIds.contains(p.id)) p,
      // 목록에서 지운(보관한) 향수라도 고치기 전 기록에 있었으면 다시 고를 수 있습니다.
      for (final id in widget.keepIds)
        if (byId[id] case final p? when !catalog.contains(p)) p,
    ]..sort((a, b) => rank[a.id]!.compareTo(rank[b.id]!));
    final query = _searching ? _query : '';
    final matches = Perfume.matcher(query);
    _ownsAny = pool.isNotEmpty;
    _pickList = Perfume.rankByQuery([
      for (final p in pool)
        if (matches(p)) p,
    ], query);
    _lastTime = _findLastTime(collection, isPro);
  }

  /// '지난번과 똑같이'로 채울 내용: 지금 기록할 수 있는 향수로 남긴 가장 최근 기록.
  /// 무료는 컬렉션에 있는 향수만, 레이어링 기록이면 메인 향수만 채웁니다.
  _Sprays? _findLastTime(Set<String> collection, bool isPro) {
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
      if (points.isNotEmpty) return (ids: ids, points: points);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) =>
      widget._mode == _SheetMode.edit ? _editLayout(context, widget.log!) : _sprayLayout(context);

  /// 남긴 기록 고치기: 자주 고치는 한 줄·사진·무드를 앞에 두고, 향수·부위와 시각은 줄을 눌러 따로 고칩니다.
  Widget _editLayout(BuildContext context, SprayLog log) {
    final theme = Theme.of(context);
    final perfume = ref.watch(catalogByIdProvider)[_perfumeId];
    return _frame(
      header: _SheetHeader(
        title: tr('기록 고치기', 'Edit log', '記録を編集'),
        at: _at,
        scroll: _scrollController,
      ),
      // 글자를 적는 동안에는 이 줄만 다시 그립니다.
      saveBar: ListenableBuilder(
        listenable: Listenable.merge([_memoController, _customTagController]),
        builder: (context, _) {
          final changes = _changesFrom(log);
          return _ChangesBar(
            changes: changes,
            button: _SaveButton(
              enabled: changes.isNotEmpty,
              label: tr('저장', 'Save'),
              onTap: _saveEdit,
            ),
          );
        },
      ),
      content: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          _memoCard(),
          const SizedBox(height: 10),
          _moodStep(),
          const SizedBox(height: 10),
          _StepLabel(text: tr('뿌린 내용', 'What you sprayed', 'つけた内容')),
          Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Column(
              children: [
                _EditRow(
                  leading: perfume == null
                      ? Icon(
                          Icons.local_florist_outlined,
                          size: 24,
                          color: theme.colorScheme.primary,
                        )
                      : PerfumeImage(perfume: perfume, size: 40),
                  label: tr('향수와 뿌린 곳', 'Perfume & spots', '香水とつけた場所'),
                  title: _sprayNames,
                  detail: SprayLog.summaryOf(_counts),
                  onTap: _editSpots,
                ),
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 62,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                ),
                _EditRow(
                  leading: Icon(Icons.schedule_rounded, size: 22, color: theme.colorScheme.primary),
                  label: tr('언제', 'When', 'いつ'),
                  title: '${formatDateFull(_at, DateTime.now())} · ${formatTime(_at)}',
                  detail: _occasion.label,
                  onTap: _editWhen,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 고치는 중에 향수와 뿌린 곳만 다시 고르는 시트인지.
  bool get _spotsOnly => widget._mode == _SheetMode.spots;

  /// 새로 남기기의 모든 단계. 고치는 중([_SheetMode.spots])이면 향수와 뿌린 곳만 보입니다.
  Widget _sprayLayout(BuildContext context) {
    final byId = ref.watch(catalogByIdProvider);
    // 지난 기록을 고칠 때는 그날의 모습 위에 보여 줍니다.
    final avatar = widget.log?.avatar ?? ref.watch(avatarProvider) ?? const Avatar();
    _ensurePickCache(
      ref.watch(catalogProvider),
      ref.watch(collectionProvider),
      ref.watch(isProProvider),
    );
    final selected = byId[_perfumeId];
    final repeat = _repeatStep(byId);
    final perfume = _perfumeStep(context, byId);
    final occasion = _occasionStep(context);
    final canSave = _perfumeId != null && _total > 0;
    final saveBar = _SaveBar(
      perfume: selected,
      title: _perfumeId == null ? tr('향수를 먼저 골라 주세요', 'Pick a perfume first') : _sprayNames,
      detail: _perfumeId == null
          ? null
          : _total == 0
          ? tr('부위를 탭해 횟수를 더하세요', 'Tap a spot to add sprays')
          : [if (!_spotsOnly) _occasion.label, SprayLog.summaryOf(_counts)].join(' · '),
      guiding: _total == 0,
      button: _SaveButton(
        enabled: canSave,
        label: _spotsOnly
            ? tr('확인', 'Done', '確認')
            : canSave
            ? tr('저장 · $_total회', 'Save · ×$_total', '保存 · $_total回')
            : tr('저장', 'Save'),
        onTap: _spotsOnly ? _confirmSpots : _save,
      ),
    );

    return _frame(
      header: _SheetHeader(
        title: _spotsOnly
            ? tr('향수와 뿌린 곳', 'Perfume & spots', '香水とつけた場所')
            : tr('뿌리기 기록', 'Log a spray'),
        at: _at,
        scroll: _scrollController,
        onChangeTime: _spotsOnly ? null : _pickTime,
      ),
      saveBar: saveBar,
      content: (mapHeight) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          repeat,
          perfume,
          const SizedBox(height: 10),
          if (!_spotsOnly) ...[occasion, const SizedBox(height: 10)],
          _bodyStep(context, mapHeight, byId, avatar),
          if (!_spotsOnly) ...[
            const SizedBox(height: 10),
            _StepLabel(
              number: 4,
              text: tr('오늘의 한 줄', "Today's line", '今日のひとこと'),
              hint: tr('선택', 'optional', '任意'),
            ),
            _memoCard(),
            const SizedBox(height: 10),
            _moodStep(number: 5, hint: tr('선택', 'optional', '任意')),
            const SizedBox(height: 14),
            RecordWeatherRow(tooOld: _tooOldForWeather),
          ],
        ],
      ),
    );
  }

  /// 맨 위의 '지난번과 똑같이'. 향수를 고르거나 채우고 나면 접혀, 몸 그림이 더 많이 보입니다.
  /// 고른 향수가 지난번 향수면 몸 그림 위의 빠른 단추([_PresetRow])로 옮겨 갑니다.
  Widget _repeatStep(Map<String, Perfume> byId) {
    final lastTime = _lastTime;
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _spotsOnly || lastTime == null || _perfumeId != null || _searching
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _RepeatCard(
                perfume: byId[lastTime.ids.first]!,
                detail: [
                  lastTime.ids.map(_nameOf).join(' + '),
                  SprayLog.summaryOf(SprayLog.mergePerfumePoints(lastTime.points)),
                ].join(' · '),
                onTap: () => _load(lastTime),
              ),
            ),
    );
  }

  Widget _perfumeStep(BuildContext context, Map<String, Perfume> byId) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final accent = theme.colorScheme.primary;
    final isPro = ref.watch(isProProvider);
    final combos = ref.watch(layeringCombosProvider);
    final collection = ref.watch(collectionProvider);
    final settings = ref.watch(bottleSettingsProvider);
    final pickList = _pickList;
    final selected = byId[_perfumeId];
    Future<void> addLayer() async {
      if (await _ensureLayeringUnlocked()) _pickLayeredPerfume();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(
          number: _spotsOnly ? null : 1,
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
                  _searchText.clear();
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
              controller: _searchText,
              onChanged: (v) => setState(() => _query = v),
              decoration: _searchBox(
                context,
                tr('브랜드·향수 이름·노트', 'Brand · perfume name · note'),
                clear: searchClearButton(_searchText, (v) => setState(() => _query = v)),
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
                            'No perfumes in your collection yet.\nAdd scents to your collection in the Perfumes tab, or add one here.',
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
                  setting: collection.contains(p.id) ? settings[p.id] : null,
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
            guide: sprayGuideFor(selected, _at),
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
              layeredPerfumes: [for (final id in _layeredIds) ?byId[id]],
              canAddMore: _layeredIds.length < SprayLog.maxLayeredCount,
              onRemove: _removeLayered,
              onAddTap: addLayer,
              saved: combos.any((c) => c.samePerfumes(_sprayIds)),
              onSaveCombo: _saveCombo,
            ),
          ],
        ],
      ],
    );
  }

  Widget _occasionStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(number: 2, text: tr('언제?', 'When?')),
        SizedBox(
          height: math.max(38, MediaQuery.textScalerOf(context).scale(14) / 14 * 20 + 4),
          child: OccasionRow(
            value: _occasion,
            suggested: _suggested,
            onChanged: (o) {
              HapticFeedback.selectionClick();
              setState(() => _occasion = o);
            },
          ),
        ),
      ],
    );
  }

  Widget _bodyStep(
    BuildContext context,
    double mapHeight,
    Map<String, Perfume> byId,
    Avatar avatar,
  ) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final accent = theme.colorScheme.primary;
    // 탭할 때 터지는 노트 그림은 지금 뿌리는 향수(레이어링이면 고른 향수)로.
    final effect = SprayEffect.forPerfume(byId[_activeKey] ?? byId[_perfumeId], accent);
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
    final backdrop = (place: DiaryPlace.forOccasion(_occasion), phase: DayPhase.of(_at));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(
          number: _spotsOnly ? null : 3,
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
                  (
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
        // 몸 그림의 손목은 흔한 폰에서 저장 줄 아래로 내려가, 많이 뿌리는 곳은 여기서 한 번에 더합니다.
        _PresetRow(
          onRepeat: switch (_lastTime) {
            final last? when !_spotsOnly && _layeredIds.isEmpty && last.ids.first == _perfumeId =>
              () => _load(last),
            _ => null,
          },
          onTap: _addPreset,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: mapHeight,
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  layoutBuilder: newestPerKeyLayout,
                  child: SceneBackdrop(key: ValueKey(backdrop), spec: backdrop),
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
                    avatar: avatar,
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
  }

  Widget _memoCard() => _MemoCard(
    key: _memoFieldKey,
    controller: _memoController,
    focusNode: _memoFocus,
    photo: _photo,
    pickingPhoto: _pickingPhoto,
    onChoosePhoto: _choosePhoto,
    onRemovePhoto: _removePhoto,
  );

  Widget _moodStep({int? number, String? hint}) => _MoodStep(
    number: number,
    hint: hint,
    category: _tagCategory,
    onCategoryChanged: (c) {
      HapticFeedback.selectionClick();
      setState(() => _tagCategory = c);
    },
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
