import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/notes.dart';
import '../../data/pro_membership.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/bottle_art.dart';
import '../../widgets/discard_guard.dart';
import '../../widgets/note_tile.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/pill_toggle.dart';
import '../../widgets/sub_page.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/swatch_picker.dart';

/// 검색되지 않는 향수를 직접 등록합니다. 저장하면 새 향수 id를 돌려줍니다.
class CustomPerfumeScreen extends ConsumerStatefulWidget {
  const CustomPerfumeScreen({super.key, this.initialName = ''});

  final String initialName;

  static Route<String?> route({String initialName = ''}) =>
      MaterialPageRoute<String?>(builder: (_) => CustomPerfumeScreen(initialName: initialName));

  @override
  ConsumerState<CustomPerfumeScreen> createState() => _CustomPerfumeScreenState();
}

class _CustomPerfumeScreenState extends ConsumerState<CustomPerfumeScreen> {
  static const _families = [
    '시트러스',
    '프루티',
    '플로럴',
    '그린',
    '아로마틱',
    '스파이시',
    '우디',
    '앰버',
    '구르망',
    '머스크',
    '아쿠아',
    '레더',
  ];
  static const _bottleColors = <Color>[
    Color(0xFFC9A27E),
    Color(0xFF7E8F5C),
    Color(0xFF6E4429),
    Color(0xFF9FB6C3),
    Color(0xFFE5C46E),
    Color(0xFFB79AD8),
    Color(0xFF9E1B32),
    Color(0xFF2F4F86),
    Color(0xFFE9DCCB),
    Color(0xFF3A3A3A),
  ];

  late final TextEditingController _name = TextEditingController(text: widget.initialName);
  final TextEditingController _brand = TextEditingController();
  final TextEditingController _year = TextEditingController();
  final TextEditingController _memo = TextEditingController();
  // 노트 칸(TOP·MIDDLE·BASE). 추가를 누르지 않은 글자도 등록할 때 봐야 해서 화면이 가지고 있습니다.
  final _noteInputs = [for (var i = 0; i < 3; i++) TextEditingController()];
  Concentration _concentration = Concentration.edp;
  String? _family;
  List<String> _top = [];
  List<String> _middle = [];
  List<String> _base = [];
  int _color = 0;
  BottleShape _shape = BottleShape.classic;

  @override
  void initState() {
    super.initState();
    _name.addListener(_refresh);
    _brand.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final c in _inputs) {
      c.dispose();
    }
    super.dispose();
  }

  List<TextEditingController> get _inputs => [_name, _brand, _year, _memo, ..._noteInputs];

  /// 열었을 때와 달라진 것이 있는지(검색어로 미리 채운 이름은 바뀐 것으로 보지 않음).
  bool get _dirty =>
      _name.text != widget.initialName ||
      _inputs.any((c) => c != _name && c.text.trim().isNotEmpty) ||
      _concentration != Concentration.edp ||
      _family != null ||
      _top.isNotEmpty ||
      _middle.isNotEmpty ||
      _base.isNotEmpty ||
      _color != 0 ||
      _shape != BottleShape.classic;

  static bool _validYear(int year) => year >= 1700 && year <= 2100;

  /// 노트 칸에 적고 추가를 누르지 않은 글자도 노트로 넣습니다(개수·중복 규칙은 추가할 때와 같음).
  void _commitNotes() {
    if (_noteInputs.every((c) => c.text.trim().isEmpty)) return;
    setState(() {
      _top = _withNotes(_top, _noteInputs[0].text);
      _middle = _withNotes(_middle, _noteInputs[1].text);
      _base = _withNotes(_base, _noteInputs[2].text);
    });
    for (final c in _noteInputs) {
      c.clear();
    }
  }

  Perfume _buildPerfume(String id) {
    final name = _name.text.trim();
    final brand = _brand.text.trim();
    final memo = _memo.text.trim();
    return Perfume(
      id: id,
      brand: brand,
      brandKo: brand,
      name: name.isEmpty ? tr('이름 없는 향수', 'Unnamed perfume') : name,
      nameKo: name.isEmpty ? tr('이름 없는 향수', 'Unnamed perfume') : name,
      concentration: _concentration,
      year: () {
        final y = int.tryParse(_year.text.trim()) ?? 0;
        return _validYear(y) ? y : 0;
      }(),
      family: _family ?? '직접 등록',
      top: _top,
      middle: _middle,
      base: _base,
      description: memo.isEmpty ? Perfume.customDefaultDescription : memo,
      color: _bottleColors[_color],
      shape: _shape,
      isCustom: true,
    );
  }

  /// 등록하기 전에 고쳐야 할 것(없으면 null).
  String? _inputProblem() {
    if (_name.text.trim().isEmpty) {
      return tr('향수 이름을 적어 주세요', 'Please enter the perfume name');
    }
    final year = _year.text.trim();
    if (year.isNotEmpty && !_validYear(int.tryParse(year) ?? 0)) {
      return tr(
        '출시 연도를 확인해 주세요. 모르면 비워 두세요',
        "Check the release year. Leave it blank if you don't know",
        '発売年を確認してください。わからなければ空欄にしてください',
      );
    }
    return null;
  }

  Future<void> _save() async {
    final problem = _inputProblem();
    if (problem != null) {
      showAppToast(context, problem, icon: Icons.error_outline_rounded);
      return;
    }
    _commitNotes();
    final perfume = _buildPerfume('custom-${DateTime.now().microsecondsSinceEpoch}');
    final pro = ref.read(proProvider);
    final current = ref.read(collectionProvider);
    if (!pro.canAddToCollection(current, perfume.id)) {
      final unlocked = await showPaywallSheet(context, trigger: PaywallFeature.unlimitedCollection);
      if (!unlocked || !mounted) return;
    }
    ref.read(customPerfumesProvider.notifier).add(perfume);
    ref.read(collectionProvider.notifier).add(perfume.id);
    HapticFeedback.mediumImpact();
    showAppToast(
      context,
      tr(
        '직접 등록했어요 · ${perfume.nameLocal}',
        'Added · ${perfume.nameLocal}',
        '登録しました · ${perfume.nameLocal}',
      ),
    );
    Navigator.of(context).pop(perfume.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pad = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final preview = _buildPerfume('preview');

    InputDecoration field(String hint) => InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.tile),
        borderSide: BorderSide.none,
      ),
    );

    final page = SubPage(
      title: tr('직접 등록', 'Add it myself'),
      tint: _bottleColors[_color],
      bottom: SizedBox(
        height: 54,
        child: FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            shape: const StadiumBorder(),
            textStyle: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          child: Text(tr('내 향수로 등록하기', 'Add to my perfumes')),
        ),
      ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(20, 12, 20, pad.bottom + keyboard + 96),
        children: [
          SurfaceCard(
            child: Row(
              children: [
                BottleArt(perfume: preview, size: 92),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        preview.brandLocal.isEmpty ? tr('브랜드', 'Brand') : preview.brandLocal,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(preview.nameLocal, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 2,
                        children: [for (final n in preview.signatureNotes) NoteImage(n, size: 22)],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          FormSection(
            title: tr('향수 이름 *', 'Perfume name *'),
            child: TextField(
              controller: _name,
              inputFormatters: [LengthLimitingTextInputFormatter(40)],
              decoration: field(tr('예: 레어 앰버 오 드 퍼퓸', 'e.g. Rare Amber Eau de Parfum')),
            ),
          ),
          FormSection(
            title: tr('브랜드', 'Brand'),
            child: TextField(
              controller: _brand,
              inputFormatters: [LengthLimitingTextInputFormatter(30)],
              decoration: field(tr('예: 작은 니치 하우스', 'e.g. a small niche house')),
            ),
          ),
          FormSection(
            title: tr('농도', 'Concentration'),
            child: PillToggle(
              labels: [for (final c in Concentration.values) c.short],
              index: _concentration.index,
              width: double.infinity,
              onChanged: (i) => setState(() => _concentration = Concentration.values[i]),
            ),
          ),
          FormSection(
            title: tr('계열', 'Scent family'),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _families)
                  ChoiceChip(
                    label: Text(trFamily(f)),
                    selected: _family == f,
                    showCheckmark: false,
                    onSelected: (on) => setState(() => _family = on ? f : null),
                  ),
              ],
            ),
          ),
          FormSection(
            title: tr('노트', 'Notes'),
            caption: tr(
              '쉼표나 엔터로 여러 개를 넣을 수 있어요. 아는 노트는 그림이 붙어요.',
              'Separate several with commas or Enter. Known notes get a picture.',
            ),
            child: Column(
              children: [
                _NoteInput(
                  label: tr('TOP · 첫 향', 'TOP · first scent'),
                  controller: _noteInputs[0],
                  notes: _top,
                  onChanged: (v) => setState(() => _top = v),
                ),
                _NoteInput(
                  label: tr('MIDDLE · 중간 향', 'MIDDLE · heart'),
                  controller: _noteInputs[1],
                  notes: _middle,
                  onChanged: (v) => setState(() => _middle = v),
                ),
                _NoteInput(
                  label: tr('BASE · 잔향', 'BASE · dry-down'),
                  controller: _noteInputs[2],
                  notes: _base,
                  onChanged: (v) => setState(() => _base = v),
                ),
              ],
            ),
          ),
          FormSection(
            title: tr('병 색', 'Bottle color'),
            child: SwatchPicker(
              colors: _bottleColors,
              index: _color,
              onChanged: (i) => setState(() => _color = i),
            ),
          ),
          FormSection(
            title: tr('병 모양', 'Bottle shape'),
            child: Row(
              children: [
                for (final s in BottleShape.values)
                  Expanded(
                    child: Pressable(
                      onTap: () => setState(() => _shape = s),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadii.tile),
                          color: _shape == s
                              ? theme.colorScheme.primary.withValues(alpha: 0.14)
                              : theme.colorScheme.onSurface.withValues(alpha: 0.04),
                          border: Border.all(
                            color: _shape == s ? theme.colorScheme.primary : Colors.transparent,
                            width: 1.6,
                          ),
                        ),
                        child: Center(
                          child: BottleArt(perfume: _buildPerfumeWithShape(s), size: 52),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          FormSection(
            title: tr('출시 연도', 'Release year'),
            child: TextField(
              controller: _year,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: field(tr('모르면 비워 두세요', "Leave blank if you don't know")),
            ),
          ),
          FormSection(
            title: tr('메모', 'Memo'),
            child: TextField(
              controller: _memo,
              inputFormatters: [LengthLimitingTextInputFormatter(200)],
              minLines: 2,
              maxLines: 4,
              decoration: field(
                tr('어디서 샀는지, 어떤 느낌인지 등', 'Where you bought it, how it feels, etc.'),
              ),
            ),
          ),
        ],
      ),
    );
    return ListenableBuilder(
      listenable: Listenable.merge(_inputs),
      builder: (_, child) => DiscardGuard(
        dirty: _dirty,
        title: tr('적던 내용을 버릴까요?', 'Discard this perfume?', '入力した内容を破棄しますか？'),
        message: tr('아직 등록하지 않은 향수예요.', "This perfume hasn't been added yet.", 'この香水はまだ登録されていません。'),
        child: child!,
      ),
      child: page,
    );
  }

  Perfume _buildPerfumeWithShape(BottleShape shape) {
    final p = _buildPerfume('shape-${shape.name}');
    return Perfume(
      id: p.id,
      brand: p.brand,
      brandKo: p.brandKo,
      name: p.name,
      nameKo: p.nameKo,
      concentration: p.concentration,
      year: p.year,
      family: p.family,
      top: p.top,
      middle: p.middle,
      base: p.base,
      description: p.description,
      color: p.color,
      shape: shape,
      isCustom: true,
    );
  }
}

const _maxNotesPerTier = 20;
const _maxNoteChars = 30;

/// [notes] 뒤에 [raw]의 노트를 쉼표 등으로 나눠 더한 목록. 이미 있는 노트와 개수 한도를 넘는 노트는 뺍니다.
List<String> _withNotes(List<String> notes, String raw) {
  final next = [...notes];
  for (final s in raw.split(RegExp(r'[,，、/\n]'))) {
    if (next.length >= _maxNotesPerTier) break;
    final trimmed = s.trim();
    final note = trimmed.characters.length > _maxNoteChars
        ? trimmed.characters.take(_maxNoteChars).toString()
        : trimmed;
    if (note.isNotEmpty && !next.contains(note)) next.add(note);
  }
  return next;
}

/// 노트 칩 입력: 사전에 있는 노트를 추천하고, 그림을 붙여 보여 줍니다.
class _NoteInput extends StatefulWidget {
  const _NoteInput({
    required this.label,
    required this.controller,
    required this.notes,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final List<String> notes;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_NoteInput> createState() => _NoteInputState();
}

class _NoteInputState extends State<_NoteInput> {
  void _add(String raw) {
    widget.onChanged(_withNotes(widget.notes, raw));
    widget.controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = searchKey(widget.controller.text);
    final suggestions = q.isEmpty
        ? const <String>[]
        : [
            for (final k in noteDictionary.keys)
              if (!widget.notes.contains(k) &&
                  (searchKey(k).contains(q) || searchKey(trData(k)).contains(q)))
                k,
          ].take(8).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 6),
          if (widget.notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final n in widget.notes)
                    InputChip(
                      avatar: NoteImage(n, size: 20),
                      label: Text(trData(n)),
                      onDeleted: () => widget.onChanged([...widget.notes]..remove(n)),
                    ),
                ],
              ),
            ),
          TextField(
            controller: widget.controller,
            inputFormatters: [LengthLimitingTextInputFormatter(_maxNoteChars)],
            onChanged: (v) {
              if (v.contains(',') || v.contains('，')) {
                _add(v);
              } else {
                setState(() {});
              }
            },
            onSubmitted: _add,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              isDense: true,
              hintText: tr('예: 레몬, 장미, 바닐라', 'e.g. lemon, rose, vanilla'),
              filled: true,
              fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.tile),
                borderSide: BorderSide.none,
              ),
              suffixIcon: IconButton(
                icon: const Icon(Icons.add_rounded),
                tooltip: tr('노트 추가', 'Add note'),
                onPressed: () => _add(widget.controller.text),
              ),
            ),
          ),
          if (suggestions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in suggestions)
                    ActionChip(
                      avatar: NoteImage(s, size: 18),
                      label: Text(trData(s)),
                      onPressed: () => _add(s),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
