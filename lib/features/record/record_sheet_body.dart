part of 'record_sheet.dart';

// '어디에, 몇 번?' 단계: 지금 뿌리는 향수와 몸 그림 위의 단추들.

/// 레이어링할 때 '지금 뿌리는 향수' 한 줄에 들어가는 향수 하나.
typedef _SprayingEntry = ({
  String id,
  int ordinal,
  String name,
  Color color,
  int total,
  String summary,
});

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

/// 몸 그림 위의 빠른 단추: 지난번 그대로 채우기와, 누를 때마다 더해지는 많이 뿌리는 곳.
class _PresetRow extends StatelessWidget {
  const _PresetRow({required this.onTap, this.onRepeat});

  final ValueChanged<SprayPreset> onTap;

  /// 고른 향수가 지난번 향수일 때만: 지난번 부위·횟수로 채웁니다.
  final VoidCallback? onRepeat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    Widget chip(String name, IconData icon, String label, VoidCallback onTap, {String? reading}) =>
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Semantics(
            container: true,
            button: true,
            label: reading ?? label,
            onTap: onTap,
            excludeSemantics: true,
            child: PressableButton(
              key: Key('spray_preset_$name'),
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.fromLTRB(8, 6, 13, 6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 17, color: accent),
                    const SizedBox(width: 3),
                    Text(
                      label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          if (onRepeat case final onRepeat?)
            chip(
              'repeat',
              Icons.replay_rounded,
              tr('지난번과 똑같이', 'Same as last time', '前回と同じ'),
              onRepeat,
            ),
          for (final preset in SprayPreset.values)
            chip(
              preset.name,
              Icons.add_rounded,
              preset.label,
              () => onTap(preset),
              reading: '${preset.label} ${tr('더하기', 'add', '追加')}',
            ),
        ],
      ),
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
