import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/tokens.dart';
import '../../data/avatar.dart';
import '../../data/diary_place.dart';
import '../../data/models.dart';
import '../../data/record_tags.dart';
import '../../data/spray_guide.dart';
import '../../state/providers.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/avatar_painter.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/diary_scene_view.dart';
import '../../widgets/note_tile.dart';
import '../../widgets/pill_toggle.dart';
import '../../widgets/surface_card.dart';
import '../avatar/avatar_editor_screen.dart';
import '../catalog/add_perfume_screen.dart';
import '../../pixel/diary_scene.dart';
import 'body_map.dart';
import 'spray_effect.dart';

/// '뿌리기' 글래스 시트: 향수 → 시점 → 내 아바타 위 부위·횟수 → 저장.
Future<void> showRecordSheet(BuildContext context, {Perfume? initial}) {
  HapticFeedback.mediumImpact();
  return GlassModalSheet.show<void>(
    context: context,
    initialState: GlassSheetState.full,
    detents: const {GlassSheetDetent.large},
    builder: (_) => RecordSheet(initial: initial),
  );
}

class RecordSheet extends ConsumerStatefulWidget {
  const RecordSheet({super.key, this.initial});

  final Perfume? initial;

  @override
  ConsumerState<RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends ConsumerState<RecordSheet> {
  final DateTime _openedAt = DateTime.now();
  late String? _perfumeId = widget.initial?.id;
  late String? _pinnedId = widget.initial?.id;
  late final Occasion _suggested = Occasion.suggestFor(_openedAt);
  late Occasion _occasion = _suggested;
  BodyView _view = BodyView.front;
  final Map<BodyPart, int> _counts = {};

  /// 되돌리기용 이전 상태들(최근 60개).
  final List<Map<BodyPart, int>> _history = [];
  BodyPart? _selected;
  bool _searching = false;
  String _query = '';
  String? _precachedFor;

  // Step 4: 해시태그 · 한 줄 메모(30자) · 사진 첨부
  RecordTagCategory _tagCategory = RecordTagCategory.mood;
  final List<String> _tags = [];
  final TextEditingController _customTagController = TextEditingController();
  final TextEditingController _memoController = TextEditingController();
  String? _photoBase64;
  Uint8List? _photoBytes;
  bool _pickingPhoto = false;

  int get _total => _counts.values.fold(0, (sum, v) => sum + v);

  @override
  void dispose() {
    _customTagController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheSelected();
  }

  /// 분사 이펙트의 노트 그림을 미리 읽어 첫 탭에서 깜빡이지 않게 합니다.
  void _precacheSelected() {
    final id = _perfumeId;
    if (id == null || id == _precachedFor) return;
    final p = ref.read(catalogByIdProvider)[id];
    if (p == null) return;
    _precachedFor = id;
    for (final s in SprayEffect.forPerfume(p, Colors.transparent).sprites) {
      precacheImage(AssetImage(s), context);
    }
  }

  void _selectPerfume(String id) {
    HapticFeedback.selectionClick();
    setState(() => _perfumeId = id);
    _precacheSelected();
  }

  void _snapshot() {
    _history.add(Map.of(_counts));
    if (_history.length > 60) _history.removeAt(0);
  }

  void _increment(BodyPart part) {
    HapticFeedback.lightImpact();
    setState(() {
      _snapshot();
      _counts[part] = (_counts[part] ?? 0) + 1;
      _selected = part;
    });
  }

  void _decrement(BodyPart part) {
    final current = _counts[part] ?? 0;
    if (current == 0) return;
    HapticFeedback.selectionClick();
    setState(() {
      _snapshot();
      if (current == 1) {
        _counts.remove(part);
      } else {
        _counts[part] = current - 1;
      }
      _selected = part;
    });
  }

  void _undo() {
    if (_history.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      final before = Map.of(_counts);
      _counts
        ..clear()
        ..addAll(_history.removeLast());
      // 되돌린 부위를 골라 둬서 바로 −/+로 고칠 수 있게 합니다.
      for (final p in {...before.keys, ..._counts.keys}) {
        if (before[p] != _counts[p]) {
          _selected = p;
          break;
        }
      }
    });
  }

  void _reset() {
    if (_total == 0) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _snapshot();
      _counts.clear();
      _selected = null;
    });
    showAppToast(
      context,
      tr('모두 지웠어요 · 되돌리기로 복구할 수 있어요', 'All cleared · use Undo to bring them back'),
      icon: Icons.restart_alt_rounded,
    );
  }

  void _toggleTag(String raw) {
    final tag = normalizeRecordTag(raw);
    if (tag.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (_tags.contains(tag)) {
        _tags.remove(tag);
      } else {
        _tags.add(tag);
      }
    });
  }

  void _addCustomTag(String raw) {
    var added = false;
    setState(() {
      for (final piece in raw.split(RegExp(r'[,，\n]'))) {
        final tag = normalizeRecordTag(piece);
        if (tag.isNotEmpty && !_tags.contains(tag)) {
          _tags.add(tag);
          added = true;
        }
      }
    });
    if (added) HapticFeedback.selectionClick();
    _customTagController.clear();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    final encoded = await pickSprayPhotoBase64(source);
    if (!mounted) return;
    setState(() {
      _pickingPhoto = false;
      if (encoded != null) {
        _photoBase64 = encoded;
        _photoBytes = decodePhotoBase64(encoded);
      }
    });
    if (encoded != null) {
      HapticFeedback.lightImpact();
      showAppToast(context, tr('사진을 첨부했어요', 'Photo attached'), icon: Icons.photo_outlined);
    }
  }

  void _removePhoto() {
    HapticFeedback.selectionClick();
    setState(() {
      _photoBase64 = null;
      _photoBytes = null;
    });
  }

  void _save() {
    final id = _perfumeId;
    if (id == null || _total == 0) return;
    final memoText = _memoController.text.trim();
    final clippedMemo = memoText.isEmpty
        ? null
        : (memoText.length > SprayLog.memoMaxLength
              ? memoText.substring(0, SprayLog.memoMaxLength)
              : memoText);
    final log = SprayLog(
      id: 'log-${DateTime.now().microsecondsSinceEpoch}',
      perfumeId: id,
      sprayedAt: DateTime.now(),
      occasion: _occasion,
      points: Map.of(_counts),
      tags: List.of(_tags),
      memo: clippedMemo,
      photoBase64: _photoBase64,
    );
    ref.read(logsProvider.notifier).add(log);
    HapticFeedback.mediumImpact();
    final name = ref.read(catalogByIdProvider)[id]?.nameLocal ?? '';
    showAppToast(context, tr('기록했어요 · $name ${log.total}회', 'Logged · $name ×${log.total}'));
    Navigator.of(context).pop();
  }

  Future<void> _openAddPerfume() async {
    final id = await Navigator.of(context).push(AddPerfumeScreen.route(pickMode: true));
    if (id != null && mounted) {
      setState(() {
        _pinnedId = id;
        _searching = false;
      });
      _selectPerfume(id);
    }
  }

  void _openAvatarEditor() => Navigator.of(context).push(AvatarEditorScreen.route());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final accent = theme.colorScheme.primary;
    final catalog = ref.watch(catalogProvider);
    final byId = ref.watch(catalogByIdProvider);
    final collection = ref.watch(collectionProvider);
    final avatar = ref.watch(avatarProvider);
    final pickList = _searching
        ? [
            for (final p in catalog)
              if (p.matches(_query)) p,
          ]
        : [
            // 상세 화면에서 열었거나 방금 추가한 향수는 맨 앞에 둬서 바로 보이게 합니다.
            ...catalog.where((p) => p.id == _pinnedId),
            ...catalog.where((p) => p.id != _pinnedId && collection.contains(p.id)),
            ...catalog.where((p) => p.id != _pinnedId && !collection.contains(p.id)),
          ];
    final selected = _perfumeId == null ? null : byId[_perfumeId];
    final effect = SprayEffect.forPerfume(selected, accent);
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
          onPressed: () => Navigator.of(context).pop(),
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
        if (selected != null)
          _SelectedSummary(perfume: selected, guide: sprayGuideFor(selected, _openedAt)),
      ],
    );

    final occasionStep = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(number: 2, text: tr('언제?', 'When?')),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            children: [
              // 지금 시각에 맞춘 추천 시점을 맨 앞에 둡니다.
              for (final o in [_suggested, ...Occasion.values.where((o) => o != _suggested)])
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
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _AvatarChip(avatar: avatar, onTap: _openAvatarEditor),
              const SizedBox(width: 8),
              PillToggle(
                labels: [tr('앞모습', 'Front'), tr('뒷모습', 'Back')],
                index: _view == BodyView.front ? 0 : 1,
                width: 140,
                height: 32,
                onChanged: (i) {
                  HapticFeedback.selectionClick();
                  setState(() => _view = i == 0 ? BodyView.front : BodyView.back);
                },
              ),
            ],
          ),
        ),
        SizedBox(
          height: mapHeight,
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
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
                    counts: Map.of(_counts),
                    selected: _selected,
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
          count: _selected == null ? 0 : (_counts[_selected!] ?? 0),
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
      onSubmitCustomTag: _addCustomTag,
      memoController: _memoController,
      onMemoChanged: () => setState(() {}),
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
                : tr('저장 · 총 $_total회', 'Save · $_total sprays')),
      onTap: _save,
    );

    List<Widget> content(double mapHeight) => [
      header,
      const SizedBox(height: 6),
      perfumeStep,
      const SizedBox(height: 8),
      occasionStep,
      const SizedBox(height: 8),
      bodyStep(mapHeight),
      const SizedBox(height: 14),
      diaryStep,
    ];

    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (!constraints.hasBoundedHeight) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(20, 4, 20, 12 + keyboard),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [...content(340), const SizedBox(height: 12), saveButton],
              ),
            );
          }
          // 맵에 넉넉한 높이를 주고, 아래 Step 4(해시태그·메모·사진)까지 자연스럽게 스크롤됩니다.
          final fixed = 492.0 + (_searching ? 52 : 0) + (selected != null ? 30 : 0);
          final mapHeight = math.min(390.0, math.max(270.0, constraints.maxHeight - fixed));
          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: content(mapHeight),
                  ),
                ),
              ),
              Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, 12 + keyboard), child: saveButton),
            ],
          );
        },
      ),
    );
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

class _StepLabel extends StatelessWidget {
  const _StepLabel({required this.number, required this.text, this.trailing});

  final int number;
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 36,
      child: Row(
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
          Text(text, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const Spacer(),
          ?trailing,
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
    return Pressable(
      onTap: onTap,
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
            Text(
              tr('향수 추가', 'Add perfume'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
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
      child: Row(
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
          Text(
            tr('권장 ${guide.rangeLabel}', 'Suggested ${guide.rangeLabel}'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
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
    return Pressable(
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

/// 선택한 부위의 −/+ 조절, 되돌리기, 전체 초기화.
class _CountControls extends StatelessWidget {
  const _CountControls({
    required this.selected,
    required this.count,
    required this.canUndo,
    required this.canReset,
    required this.onMinus,
    required this.onPlus,
    required this.onUndo,
    required this.onReset,
  });

  final BodyPart? selected;
  final int count;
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
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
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
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final int count;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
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
        padding: const EdgeInsets.only(left: 12, right: 2),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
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
              width: 20,
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            step(Icons.add_rounded, onPlus, tr('1회 더하기', 'One more spray')),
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
  });

  final BodyPart part;
  final IconData icon;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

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
            Text(
              on ? tr('$count회', '×$count') : '+',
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

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.enabled, required this.label, required this.onTap});

  final bool enabled;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 54,
      child: FilledButton(
        onPressed: enabled ? onTap : null,
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          textStyle: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(label, key: ValueKey(label)),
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
    required this.onSubmitCustomTag,
    required this.memoController,
    required this.onMemoChanged,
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
  final ValueChanged<String> onSubmitCustomTag;
  final TextEditingController memoController;
  final VoidCallback onMemoChanged;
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
    final memoLen = memoController.text.length;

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
        const SizedBox(height: 6),
        // 선택된 해시태그 요약 바
        if (selectedTags.isNotEmpty) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in selectedTags)
                _SelectedTagPill(tag: tag, onRemove: () => onToggleTag(tag)),
            ],
          ),
          const SizedBox(height: 10),
        ],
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
        TextField(
          controller: customTagController,
          textInputAction: TextInputAction.done,
          maxLength: 14,
          onChanged: (v) {
            if (v.contains(',') || v.contains('，')) onSubmitCustomTag(v);
          },
          onSubmitted: onSubmitCustomTag,
          decoration: InputDecoration(
            isDense: true,
            counterText: '',
            hintText: tr('태그 직접 입력 (예: 성수동, 비오는날)', 'Type your own tag (e.g. Seongsu, rainy day)'),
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
        const SizedBox(height: 14),
        // 한 줄 메모 (30자 제한)
        Row(
          children: [
            Icon(Icons.edit_note_rounded, size: 18, color: accent),
            const SizedBox(width: 6),
            Text(
              tr('한 줄 메모', 'One-line note'),
              style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            Text(
              '$memoLen/${SprayLog.memoMaxLength}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: memoLen >= SprayLog.memoMaxLength ? accent : muted,
                fontWeight: memoLen >= SprayLog.memoMaxLength ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: memoController,
          maxLines: 1,
          maxLength: SprayLog.memoMaxLength,
          inputFormatters: [LengthLimitingTextInputFormatter(SprayLog.memoMaxLength)],
          onChanged: (_) => onMemoChanged(),
          decoration: InputDecoration(
            isDense: true,
            counterText: '',
            hintText: tr(
              '오늘의 향기 느낌을 30자 이내로 남겨 보세요',
              "How did today's scent feel? Keep it to 30 characters",
            ),
            filled: true,
            fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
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

  final String tag;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = categoryOfRecordTag(tag)?.color ?? theme.colorScheme.primary;
    return Container(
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
          GestureDetector(
            onTap: onRemove,
            child: Icon(Icons.close_rounded, size: 14, color: color),
          ),
        ],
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
    return Pressable(
      onTap: onTap,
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
