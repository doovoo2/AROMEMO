part of 'record_sheet.dart';

// '어떤 향수?' 단계: 지난번과 똑같이, 향수 고르기, 레이어링과 내 조합.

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

class _PerfumePick extends StatelessWidget {
  const _PerfumePick({
    required this.perfume,
    required this.selected,
    required this.onTap,
    this.setting,
  });

  final Perfume perfume;
  final bool selected;
  final VoidCallback onTap;
  final BottleSetting? setting;

  static const _width = 82.0;
  static const _side = 5.0;
  static const _border = 1.6;

  /// 병 그림 높이는 그대로 두고, 글자를 크게 쓰면 이름 두 줄만큼 자랍니다.
  static double heightOf(BuildContext context) =>
      92 + MediaQuery.textScalerOf(context).scale(12) * 2.8;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final badges = bottleStatusBadges(setting, compact: true);
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: _width,
        padding: const EdgeInsets.fromLTRB(_side, 7, _side, 7),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.14)
              : theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? accent : Colors.transparent, width: _border),
        ),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: PerfumeImage(perfume: perfume, size: 66),
                    ),
                  ),
                  if (badges.isNotEmpty)
                    Align(
                      alignment: Alignment.topLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (i, b) in badges.indexed) ...[
                              if (i > 0) const SizedBox(height: 2),
                              b,
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              perfume.nameLocal,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: fitWords(
                context,
                perfume.nameLocal,
                theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.2),
                _width - (_side + _border) * 2,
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
    return LayoutBuilder(
      builder: (context, constraints) {
        // 좁은 분할 화면에서는 단추를 아래로 내려 글을 다 보입니다.
        if (trailing == null || constraints.maxWidth >= 260) return _line(theme, range, trailing);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [_line(theme, range, null, lines: 3), trailing!],
        );
      },
    );
  }

  Widget _line(ThemeData theme, String range, Widget? trailing, {int lines = 2}) {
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
              maxLines: lines,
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

/// 메인 향수와 함께 레이어링한 추가 향수(최대 2개) 선택 바.
class _LayeringBar extends StatelessWidget {
  const _LayeringBar({
    required this.layeredPerfumes,
    required this.canAddMore,
    required this.onRemove,
    required this.onAddTap,
    required this.saved,
    required this.onSaveCombo,
  });

  final List<Perfume> layeredPerfumes;
  final bool canAddMore;
  final ValueChanged<String> onRemove;
  final VoidCallback onAddTap;

  /// 지금 구성이 이미 '내 조합'에 있는지.
  final bool saved;

  /// 지금 구성을 '내 조합'으로 저장.
  final VoidCallback onSaveCombo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    Widget action(
      IconData icon,
      String label,
      VoidCallback onTap, {
      String? tip,
      bool on = false,
    }) => ActionChip(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      avatar: Icon(icon, size: 15, color: accent),
      label: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700, color: accent),
      ),
      tooltip: tip,
      side: BorderSide(color: accent.withValues(alpha: on ? 0.7 : 0.35)),
      backgroundColor: accent.withValues(alpha: on ? 0.14 : 0.06),
      onPressed: onTap,
    );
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
        if (canAddMore) action(Icons.layers_outlined, tr('레이어링 +1', 'Add another layer'), onAddTap),
        action(
          saved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
          saved ? tr('저장된 조합', 'Saved combo') : tr('조합 저장', 'Save combo'),
          onSaveCombo,
          on: saved,
          tip: saved
              ? tr('다시 저장하면 이름·부위가 바뀌어요', 'Save again to update name and spots')
              : tr('이 레이어링을 내 조합으로 저장', 'Save this layering as a combo'),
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

/// 향수 찾기 칸의 모양.
InputDecoration _searchBox(BuildContext context, String hint, {Widget? clear}) => InputDecoration(
  isDense: true,
  hintText: hint,
  prefixIcon: const Icon(Icons.search_rounded, size: 20),
  suffixIcon: clear,
  filled: true,
  fillColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06),
  border: softInputBorder(AppRadii.chip),
);

/// 레이어링할 향수를 고르는 창. 닫히는 애니메이션 동안에도 검색칸이 다시 그려지므로
/// 컨트롤러는 창이 화면에서 완전히 사라질 때(dispose) 폐기합니다.
class _LayeringPickerSheet extends StatefulWidget {
  const _LayeringPickerSheet({
    required this.perfumes,
    required this.collection,
    this.settings = const {},
  });

  final List<Perfume> perfumes;
  final Set<String> collection;
  final Map<String, BottleSetting> settings;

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
    final filtered = Perfume.search(widget.perfumes, _search.text).take(60).toList();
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
                      decoration: _searchBox(
                        context,
                        tr('브랜드·향수 이름·노트 검색', 'Search brand, name, or note'),
                        clear: searchClearButton(_search, (_) => setState(() {})),
                      ),
                    ),
                  ],
                ),
              ),
              if (filtered.isEmpty)
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                    child: Text(
                      tr('찾는 향수가 없어요', 'No perfumes found', '見つかりませんでした'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final p = filtered[i];
                      final owned = widget.collection.contains(p.id);
                      final badges = owned
                          ? bottleStatusBadges(widget.settings[p.id], compact: true)
                          : const <Widget>[];
                      return ListTile(
                        leading: PerfumeImage(perfume: p, size: 42),
                        title: Text(
                          p.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${p.familyLocal} · ${p.concentration.short}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall,
                            ),
                            if (badges.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Wrap(spacing: 4, runSpacing: 4, children: badges),
                            ],
                          ],
                        ),
                        trailing: owned
                            ? Icon(
                                Icons.bookmark_rounded,
                                size: 16,
                                color: theme.colorScheme.primary,
                              )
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
