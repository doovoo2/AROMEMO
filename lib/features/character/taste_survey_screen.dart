import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/i18n_data_en.dart';
import '../../core/i18n_data_ja.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/avatar.dart';
import '../../data/avatar_looks.dart';
import '../../data/brand_names_ja.dart';
import '../../data/character_report_text.dart';
import '../../data/models.dart';
import '../../data/scent_character_text.dart' show trOf;
import '../../data/taste_card.dart';
import '../../state/providers.dart';
import '../../state/taste_card_providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/discard_guard.dart';
import '../../widgets/note_tile.dart';
import '../../widgets/search_clear_button.dart';
import '../../widgets/sub_page.dart';
import '../../widgets/surface_card.dart';

/// 취향 카드(선택 설문): 5단계를 한 화면에 하나씩 묻고, 모두 건너뛸 수 있습니다.
///
/// 답은 캐릭터 계산에 쓰지 않으며, 기기와 사용자의 백업 파일에만 저장됩니다.
class TasteSurveyScreen extends ConsumerStatefulWidget {
  const TasteSurveyScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(builder: (_) => const TasteSurveyScreen());

  @override
  ConsumerState<TasteSurveyScreen> createState() => _TasteSurveyScreenState();
}

class _TasteSurveyScreenState extends ConsumerState<TasteSurveyScreen> {
  static const _totalSteps = 5;

  late TasteCard _initial;
  late List<String> _wish;
  late List<Occasion> _when;
  late List<LookCategory> _looks;
  late List<String> _groups;
  late List<String> _notes;
  late List<String> _brands;

  int _step = 0;
  final _noteSearch = TextEditingController();
  final _brandSearch = TextEditingController();
  String _noteQuery = '';
  String _brandQuery = '';
  bool _showAllNotes = false;

  /// 목록 앞에 세울 답. 누르는 순간 칩이 자리를 옮기지 않게, 단계를 옮기거나 찾는 말이 바뀔 때만 새로 정합니다.
  Set<String> _front = const {};

  @override
  void initState() {
    super.initState();
    _initial = ref.read(tasteCardProvider);
    _wish = [..._initial.wish];
    _when = [..._initial.when];
    _looks = [..._initial.looks];
    _groups = [..._initial.groups];
    _notes = [..._initial.notes];
    _brands = [..._initial.brands];
  }

  @override
  void dispose() {
    _noteSearch.dispose();
    _brandSearch.dispose();
    super.dispose();
  }

  TasteCard get _draft => TasteCard(
    wish: _wish,
    when: _when,
    looks: _looks,
    groups: _groups,
    notes: _notes,
    brands: _brands,
  );

  bool get _dirty {
    bool diff<T>(List<T> a, List<T> b) =>
        a.length != b.length || [for (var i = 0; i < a.length; i++) a[i] != b[i]].contains(true);
    return diff(_wish, _initial.wish) ||
        diff(_when, _initial.when) ||
        diff(_looks, _initial.looks) ||
        diff(_groups, _initial.groups) ||
        diff(_notes, _initial.notes) ||
        diff(_brands, _initial.brands);
  }

  void _goTo(int step) => setState(() {
    _step = step;
    _front = {..._notes, ..._brands};
  });

  void _toggle<T>(List<T> list, T item, int limit) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!list.remove(item) && list.length < limit) list.add(item);
    });
  }

  Future<void> _save() async {
    HapticFeedback.selectionClick();
    // 모두 건너뛴 새 카드는 저장할 것이 없습니다.
    if (_draft.isEmpty && _initial.isEmpty) return Navigator.of(context).pop();
    final saved = await ref.read(tasteCardProvider.notifier).save(_draft);
    if (!mounted) return;
    if (!saved) {
      showAppToast(
        context,
        tr('저장하지 못했어요. 다시 시도해 주세요', "Couldn't save. Please try again.", '保存できませんでした。もう一度お試しください。'),
        icon: Icons.error_outline_rounded,
      );
      return;
    }
    showAppToast(context, TasteText.saved, icon: Icons.check_circle_outline_rounded);
    Navigator.of(context).pop();
  }

  void _next() {
    HapticFeedback.selectionClick();
    _step < _totalSteps - 1 ? _goTo(_step + 1) : _save();
  }

  void _backStep() {
    if (_step <= 0) return;
    HapticFeedback.selectionClick();
    _goTo(_step - 1);
  }

  /// 컬렉션과 기록에 등장하는 노트·브랜드를 먼저 띄워 고르기 쉽게 합니다.
  ({Set<String> notes, Set<String> brands}) _personalItems() {
    final byId = ref.read(catalogByIdProvider);
    final ids = <String>{
      ...ref.read(collectionProvider),
      for (final log in ref.read(logsProvider)) ...log.allPerfumeIds,
    };
    final notes = <String>{};
    final brands = <String>{};
    for (final id in ids) {
      final p = byId[id];
      if (p == null) continue;
      if (tasteBrands.contains(p.brand)) brands.add(p.brand);
      for (final n in [...p.signature, ...p.top, ...p.middle, ...p.base]) {
        if (tasteNotes.contains(n)) notes.add(n);
      }
    }
    return (notes: notes, brands: brands);
  }

  static bool _noteMatches(String note, String q) =>
      q.isEmpty ||
      [note, trData(note), ?kDataEn[note], ?kDataJa[note]].any((c) => searchKey(c).contains(q));

  static bool _brandMatches(String brand, String q) {
    if (q.isEmpty) return true;
    final p = kTasteBrandNames[brand];
    return [
      brand,
      if (p != null) ...[p.brandKo, p.brandLocal],
      ...?kBrandNamesJa[brand],
    ].any((c) => searchKey(c).contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final avatar = ref.watch(avatarProvider) ?? const Avatar();
    final personal = _personalItems();

    final (question, limit) = switch (_step) {
      0 => (TasteText.wishQ, 2),
      1 => (TasteText.whenQ, 3),
      2 => (TasteText.looksQ, 3),
      3 => (TasteText.notesQ, null), // 계열과 노트를 따로 묻습니다.
      _ => (TasteText.brandsQ, 5),
    };

    return DiscardGuard(
      dirty: _dirty,
      title: tr('고른 답을 버릴까요?', 'Discard your answers?', '選んだ答えを破棄しますか？'),
      message: tr(
        '지금 나가면 방금 바꾼 취향 카드 답이 저장되지 않아요.',
        'If you leave now, your changes to the taste card won’t be saved.',
        '今戻ると、変更した好みカードの答えは保存されません。',
      ),
      child: SubPage(
        title: TasteText.title,
        trailing: TextButton(
          key: const Key('taste_skip'),
          onPressed: _next,
          child: Text(TasteText.skip),
        ),
        bottom: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Row(
              children: [
                if (_step > 0) ...[
                  OutlinedButton(
                    key: const Key('taste_prev'),
                    onPressed: _backStep,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: palette.paper, // 아래로 지나가는 칩이 비치지 않게
                      minimumSize: const Size(76, 50),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(tr('이전', 'Back', '戻る')),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    key: Key(_step == _totalSteps - 1 ? 'taste_save' : 'taste_next'),
                    onPressed: _next,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(_step == _totalSteps - 1 ? TasteText.save : TasteText.next),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: SingleChildScrollView(
          key: ValueKey(_step), // 단계마다 맨 위에서 시작
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < _totalSteps; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            height: 4,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: i <= _step
                                  ? palette.accent
                                  : palette.inkSoft.withValues(alpha: 0.2),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    question,
                    phrases: true,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: palette.ink,
                      height: 1.3,
                    ),
                  ),
                  if (limit != null) ...[const SizedBox(height: 4), _UpTo(limit)],
                  if (_step == 0) ...[
                    const SizedBox(height: 10),
                    SurfaceCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      child: Text(
                        TasteText.privacy,
                        key: const Key('taste_privacy'),
                        phrases: true,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.inkSoft,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  switch (_step) {
                    0 => _buildWishStep(),
                    1 => _buildWhenStep(),
                    2 => _buildLooksStep(avatar.male),
                    3 => _buildNotesStep(personal.notes),
                    _ => _buildBrandsStep(personal.brands),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWishStep() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final key in kTasteWishes)
        _ChoiceChip(
          chipKey: Key('taste_wish_$key'),
          label: trOf(TasteText.wishes[key]!),
          selected: _wish.contains(key),
          full: _wish.length >= 2,
          onTap: () => _toggle(_wish, key, 2),
        ),
    ],
  );

  Widget _buildWhenStep() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final occ in Occasion.values)
        if (occ != Occasion.custom)
          _ChoiceChip(
            chipKey: Key('taste_when_${occ.code}'),
            icon: occ.icon,
            label: occ.label,
            selected: _when.contains(occ),
            full: _when.length >= 3,
            onTap: () => _toggle(_when, occ, 3),
          ),
    ],
  );

  Widget _buildLooksStep(bool male) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final cat in LookCategory.forGender(male: male))
        _ChoiceChip(
          chipKey: Key('taste_look_${cat.name}'),
          label: '${cat.emoji} ${cat.label}',
          selected: _looks.contains(cat),
          full: _looks.length >= 3,
          onTap: () => _toggle(_looks, cat, 3),
        ),
    ],
  );

  List<T> _sortPreferred<T>(
    Iterable<T> items,
    Set<T> front,
    Set<T> personal,
    String Function(T) labelOf,
  ) => items.toList()
    ..sort((a, b) {
      final sel = (front.contains(a) ? 0 : 1).compareTo(front.contains(b) ? 0 : 1);
      if (sel != 0) return sel;
      final mine = (personal.contains(a) ? 0 : 1).compareTo(personal.contains(b) ? 0 : 1);
      if (mine != 0) return mine;
      return labelOf(a).toLowerCase().compareTo(labelOf(b).toLowerCase());
    });

  /// 계열마다 칩에 붙일 노트 그림.
  static const _groupNotes = {
    '플로럴': '피오니',
    '우디': '샌달우드',
    '앰버': '앰버',
    '시트러스': '레몬',
    '프루티': '복숭아',
    '구르망': '바닐라',
    '아로마틱': '라벤더',
    '머스크': '화이트 머스크',
    '스파이시': '핑크 페퍼',
    '그린': '그린티',
    '레더': '레더',
    '아쿠아': '바다 소금',
  };

  Widget _buildNotesStep(Set<String> personal) {
    final qKey = searchKey(_noteQuery);
    final ordered = _sortPreferred(
      tasteNotes.where((n) => _noteMatches(n, qKey)),
      _front,
      personal,
      trData,
    );
    final shown = ordered.take(qKey.isNotEmpty || _showAllNotes ? ordered.length : 40).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _UpTo(3, label: TasteText.groupsLabel),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: group, value: note) in _groupNotes.entries)
              _ChoiceChip(
                chipKey: Key('taste_group_$group'),
                leading: NoteImage(note, size: 18),
                label: ReportText.cap(trFamily(group)),
                selected: _groups.contains(group),
                full: _groups.length >= 3,
                onTap: () => _toggle(_groups, group, 3),
              ),
          ],
        ),
        const SizedBox(height: 24),
        _UpTo(5, label: TasteText.notesLabel),
        const SizedBox(height: 10),
        _buildSearchField(
          fieldKey: const Key('taste_note_search'),
          controller: _noteSearch,
          // 글자를 크게 쓰면 예시가 중간에서 잘리므로 뺍니다.
          hint: MediaQuery.textScalerOf(context).scale(1) > 1.15
              ? tr('노트 찾기', 'Search notes', 'ノートを探す')
              : tr('노트 찾기 (예: 바닐라)', 'Search notes (e.g. rose)', 'ノートを探す（例：バニラ）'),
          onChanged: (v) => setState(() {
            _noteQuery = v;
            _front = {..._notes};
          }),
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          _buildEmptySearch()
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final note in shown)
                _ChoiceChip(
                  chipKey: Key('taste_note_$note'),
                  leading: NoteImage(note, size: 18),
                  label: ReportText.cap(trData(note)),
                  selected: _notes.contains(note),
                  full: _notes.length >= 5,
                  onTap: () => _toggle(_notes, note, 5),
                ),
            ],
          ),
        if (ordered.length > shown.length) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => setState(() => _showAllNotes = true),
            child: Text(tr('노트 더 보기', 'Show more notes', 'もっと見る')),
          ),
        ],
      ],
    );
  }

  Widget _buildBrandsStep(Set<String> personal) {
    final qKey = searchKey(_brandQuery);
    final ordered = _sortPreferred(
      tasteBrands.where((b) => _brandMatches(b, qKey)),
      _front,
      personal,
      (b) => kTasteBrandNames[b]?.brandLocal ?? b,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSearchField(
          fieldKey: const Key('taste_brand_search'),
          controller: _brandSearch,
          hint: tr('브랜드 찾기', 'Search brands', 'ブランドを探す'),
          onChanged: (v) => setState(() {
            _brandQuery = v;
            _front = {..._brands};
          }),
        ),
        const SizedBox(height: 12),
        if (ordered.isEmpty)
          _buildEmptySearch()
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final brand in ordered)
                _ChoiceChip(
                  chipKey: Key('taste_brand_$brand'),
                  label: kTasteBrandNames[brand]?.brandLocal ?? brand,
                  selected: _brands.contains(brand),
                  full: _brands.length >= 5,
                  onTap: () => _toggle(_brands, brand, 5),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildSearchField({
    required Key fieldKey,
    required TextEditingController controller,
    required String hint,
    required ValueChanged<String> onChanged,
  }) {
    final p = AppPalette.of(context);
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    return TextField(
      key: fieldKey,
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: p.paper,
        prefixIcon: Icon(Icons.search_rounded, size: 20, color: p.inkSoft),
        suffixIcon: searchClearButton(controller, onChanged),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: softInputBorder(14),
        enabledBorder: border(p.paperLine),
        focusedBorder: border(p.accent, 1.5),
      ),
    );
  }

  Widget _buildEmptySearch() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Text(
      tr('찾는 항목이 없어요', 'No matching items', '見つかりませんでした'),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppPalette.of(context).inkSoft),
    ),
  );
}

/// '3개까지' 또는 '계열 · 3개까지'.
class _UpTo extends StatelessWidget {
  const _UpTo(this.limit, {this.label});

  final int limit;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final style = Theme.of(context).textTheme.bodySmall;
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (label case final label?)
          Text(
            label,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: palette.ink, fontWeight: FontWeight.w800),
          ),
        Text(
          TasteText.upTo(limit),
          style: style?.copyWith(color: palette.accent, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.full,
    required this.onTap,
    this.icon,
    this.leading,
  });

  final Key chipKey;
  final String label;
  final bool selected;

  /// 고를 수 있는 수를 다 채웠는지. 남은 칩은 흐리게 해, 눌러도 안 되는 까닭이 보이게 합니다.
  final bool full;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final onAccent = theme.colorScheme.onPrimary;
    final closed = full && !selected;
    return Semantics(
      button: true,
      selected: selected,
      enabled: !closed,
      child: Pressable(
        key: chipKey,
        onTap: closed ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.accent : p.paper.withValues(alpha: closed ? 0.4 : 1),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? p.accent : p.paperLine, width: 1.4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading case final leading?) ...[leading, const SizedBox(width: 6)],
              if (icon case final icon?) ...[
                Icon(icon, size: 16, color: selected ? onAccent : p.accent),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? onAccent
                        : closed
                        ? p.inkSoft.withValues(alpha: 0.6)
                        : p.ink,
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
