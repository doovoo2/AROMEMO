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
