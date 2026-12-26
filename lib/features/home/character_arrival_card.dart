import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/character_card.dart';
import '../../widgets/surface_card.dart';
import '../character/scent_character_screen.dart';

/// 홈 '오늘' 카드 아래: 새 향기 캐릭터가 도착했다는 작은 카드. 열어 보거나 닫으면 다음 캐릭터까지 나오지 않습니다.
class CharacterArrivalCard extends ConsumerWidget {
  const CharacterArrivalCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final arrived = ref.watch(arrivedCharacterProvider);
    if (arrived == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.md, AppSpace.screen, 0),
      child: SurfaceCard(
        key: const Key('character_arrival_card'),
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CharacterBadge(null, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(
                          '${arrived.title}가 도착했어요',
                          'Your new Scent Character is here',
                          '${arrived.title}が届きました',
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tr(
                          '기록 ${arrived.logs.length}개가 고른 캐릭터예요. 누구일까요?',
                          'Chosen by ${enCount(arrived.logs.length, 'log')}. Who could it be?',
                          '記録${arrived.logs.length}件が選んだキャラです。\nだれでしょう？',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 6,
              children: [
                TextButton(
                  key: const Key('character_arrival_close'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    ref.read(seenCharacterProvider.notifier).mark(arrived);
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    foregroundColor: muted,
                  ),
                  child: Text(tr('닫기', 'Close', '閉じる')),
                ),
                FilledButton.tonal(
                  key: const Key('character_arrival_open'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).push(ScentCharacterScreen.route());
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 44),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(tr('열어 보기', 'Meet them', '会ってみる')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
