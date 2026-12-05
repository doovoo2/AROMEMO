import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/notes.dart';
import '../../state/providers.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/bottle_art.dart';
import '../../widgets/note_tile.dart';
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
    _name.dispose();
    _brand.dispose();
    _year.dispose();
    _memo.dispose();
    super.dispose();
  }

  Perfume _buildPerfume(String id) {
    final name = _name.text.trim();
    final brand = _brand.text.trim();
    final memo = _memo.text.trim();
    return Perfume(
      id: id,
      brand: brand,
      brandKo: brand,
      name: name.isEmpty ? '이름 없는 향수' : name,
      nameKo: name.isEmpty ? '이름 없는 향수' : name,
      concentration: _concentration,
      year: int.tryParse(_year.text.trim()) ?? 0,
      family: _family ?? '직접 등록',
      top: _top,
      middle: _middle,
      base: _base,
      description: memo.isEmpty ? '직접 등록한 향수예요.' : memo,
      color: _bottleColors[_color],
      shape: _shape,
      isCustom: true,
    );
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      showAppToast(context, '향수 이름을 적어 주세요', icon: Icons.error_outline_rounded);
      return;
    }
    final perfume = _buildPerfume('custom-${DateTime.now().microsecondsSinceEpoch}');
    ref.read(customPerfumesProvider.notifier).add(perfume);
    ref.read(collectionProvider.notifier).add(perfume.id);
    HapticFeedback.mediumImpact();
    showAppToast(context, '직접 등록했어요 · ${perfume.nameKo}');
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

    return SubPage(
      title: '직접 등록',
      tint: _bottleColors[_color],
      bottom: SizedBox(
        height: 54,
        child: FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            shape: const StadiumBorder(),
            textStyle: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          child: const Text('내 향수로 등록하기'),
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
                        preview.brandKo.isEmpty ? '브랜드' : preview.brandKo,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(preview.nameKo, style: theme.textTheme.titleMedium),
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
            title: '향수 이름 *',
            child: TextField(
              controller: _name,
              inputFormatters: [LengthLimitingTextInputFormatter(40)],
              decoration: field('예: 레어 앰버 오 드 퍼퓸'),
            ),
          ),
          FormSection(
            title: '브랜드',
            child: TextField(
              controller: _brand,
              inputFormatters: [LengthLimitingTextInputFormatter(30)],
              decoration: field('예: 작은 니치 하우스'),
            ),
          ),
          FormSection(
            title: '농도',
            child: PillToggle(
              labels: [for (final c in Concentration.values) c.short],
              index: _concentration.index,
              width: double.infinity,
              onChanged: (i) => setState(() => _concentration = Concentration.values[i]),
            ),
          ),
          FormSection(
            title: '계열',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _families)
                  ChoiceChip(
                    label: Text(f),
                    selected: _family == f,
                    showCheckmark: false,
                    onSelected: (on) => setState(() => _family = on ? f : null),
                  ),
              ],
            ),
          ),
          FormSection(
            title: '노트',
            caption: '쉼표나 엔터로 여러 개를 넣을 수 있어요. 아는 노트는 그림이 붙어요.',
            child: Column(
              children: [
                _NoteInput(
                  label: 'TOP · 첫 향',
                  notes: _top,
                  onChanged: (v) => setState(() => _top = v),
                ),
                _NoteInput(
                  label: 'MIDDLE · 중간 향',
                  notes: _middle,
                  onChanged: (v) => setState(() => _middle = v),
                ),
                _NoteInput(
                  label: 'BASE · 잔향',
                  notes: _base,
                  onChanged: (v) => setState(() => _base = v),
                ),
              ],
            ),
          ),
          FormSection(
            title: '병 색',
            child: SwatchPicker(
              colors: _bottleColors,
              index: _color,
              onChanged: (i) => setState(() => _color = i),
            ),
          ),
          FormSection(
            title: '병 모양',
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
            title: '출시 연도',
            child: TextField(
              controller: _year,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: field('모르면 비워 두세요'),
            ),
          ),
          FormSection(
            title: '메모',
            child: TextField(
              controller: _memo,
              inputFormatters: [LengthLimitingTextInputFormatter(200)],
              minLines: 2,
              maxLines: 4,
              decoration: field('어디서 샀는지, 어떤 느낌인지 등'),
            ),
          ),
        ],
      ),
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

/// 노트 칩 입력: 사전에 있는 노트를 추천하고, 그림을 붙여 보여 줍니다.
class _NoteInput extends StatefulWidget {
  const _NoteInput({required this.label, required this.notes, required this.onChanged});

  final String label;
  final List<String> notes;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_NoteInput> createState() => _NoteInputState();
}

class _NoteInputState extends State<_NoteInput> {
  final TextEditingController _controller = TextEditingController();
  String _text = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add(String raw) {
    final next = [...widget.notes];
    for (final s in raw.split(RegExp(r'[,，、/\n]'))) {
      final note = s.trim();
      if (note.isNotEmpty && !next.contains(note)) next.add(note);
    }
    widget.onChanged(next);
    _controller.clear();
    setState(() => _text = '');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _text.trim();
    final suggestions = q.isEmpty
        ? const <String>[]
        : [
            for (final k in noteDictionary.keys)
              if (k.contains(q) && !widget.notes.contains(k)) k,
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
                      label: Text(n),
                      onDeleted: () => widget.onChanged([...widget.notes]..remove(n)),
                    ),
                ],
              ),
            ),
          TextField(
            controller: _controller,
            onChanged: (v) {
              if (v.contains(',') || v.contains('，')) {
                _add(v);
              } else {
                setState(() => _text = v);
              }
            },
            onSubmitted: _add,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              isDense: true,
              hintText: '예: 레몬, 장미, 바닐라',
              filled: true,
              fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.tile),
                borderSide: BorderSide.none,
              ),
              suffixIcon: IconButton(
                icon: const Icon(Icons.add_rounded),
                tooltip: '노트 추가',
                onPressed: () => _add(_controller.text),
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
                      label: Text(s),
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
