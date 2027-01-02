import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/i18n.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/character_report_text.dart';
import '../../../widgets/app_text.dart';
import '../../../widgets/pro_tag.dart';
import '../../../widgets/surface_card.dart';
import 'reveal.dart';

/// 11번 칸(무료 전용): 잠긴 칸.
///
/// PRO 내용은 위젯 트리에 넣지 않고, 무엇을 더 볼 수 있는지 6줄로만 안내합니다.
class LockedSection extends StatelessWidget {
  const LockedSection({super.key, required this.onUpgrade});

  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final rows = ReportText.locked;
    return RevealOnShow(
      child: SurfaceCard(
        key: const Key('character_locked'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      tr('나를 더 깊이 만나 볼까요?', 'Want to see more of yourself?', 'わたしをもっと見てみませんか？'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const ProTag(),
              ],
            ),
            const SizedBox(height: 10),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(Icons.lock_outline_rounded, size: 16, color: palette.inkSoft),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        row,
                        style: theme.textTheme.bodyMedium?.copyWith(color: palette.ink),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('character_unlock'),
              onPressed: onUpgrade,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                shape: const StadiumBorder(),
              ),
              child: Text(tr('PRO로 모두 보기', 'See it all with PRO', 'PROですべて見る')),
            ),
          ],
        ),
      ),
    );
  }
}
