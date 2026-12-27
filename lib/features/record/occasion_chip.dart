import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../widgets/app_text.dart';
import '../../widgets/surface_card.dart';

/// '언제?' 칩 순서(하루 흐름대로).
const occasionOrder = [
  Occasion.afterShower,
  Occasion.beforeWork,
  Occasion.goingOut,
  Occasion.beforeDate,
  Occasion.afterWorkout,
  Occasion.bedtime,
  Occasion.custom,
];

/// 뿌린 시점 한 칸. [suggested]면 지금 시각에 맞춘 추천이라는 별을 붙입니다.
class OccasionChip extends StatelessWidget {
  const OccasionChip({
    super.key,
    required this.occasion,
    required this.selected,
    required this.onTap,
    this.suggested = false,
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
    return PressableButton(
      selected: selected,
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

/// 가로로 넘기는 시점 줄. 순서는 늘 같게 두고, 고른 시점이 화면 밖에 숨지 않게 그 자리로 넘겨 둡니다.
class OccasionRow extends StatefulWidget {
  const OccasionRow({
    super.key,
    required this.value,
    required this.suggested,
    required this.onChanged,
  });

  final Occasion value;
  final Occasion suggested;
  final ValueChanged<Occasion> onChanged;

  @override
  State<OccasionRow> createState() => _OccasionRowState();
}

class _OccasionRowState extends State<OccasionRow> {
  final _scroll = ScrollController();
  final _chips = {for (final o in occasionOrder) o: GlobalKey()};

  @override
  void initState() {
    super.initState();
    _reveal(Duration.zero);
  }

  @override
  void didUpdateWidget(OccasionRow old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _reveal(const Duration(milliseconds: 240));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// 이 줄만 넘깁니다(시트까지 위아래로 움직이지 않게 [Scrollable.ensureVisible]은 쓰지 않음).
  void _reveal(Duration duration) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final chip = _chips[widget.value]?.currentContext?.findRenderObject();
    if (!mounted || chip == null || !_scroll.hasClients) return;
    _scroll.position.ensureVisible(
      chip,
      alignment: 0.5,
      duration: duration,
      curve: Curves.easeOutCubic,
    );
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    physics: const BouncingScrollPhysics(),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final o in occasionOrder)
          Padding(
            key: _chips[o],
            padding: const EdgeInsets.only(right: 8),
            child: OccasionChip(
              occasion: o,
              selected: o == widget.value,
              suggested: o == widget.suggested,
              onTap: () => widget.onChanged(o),
            ),
          ),
      ],
    ),
  );
}
