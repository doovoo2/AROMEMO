import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/surface_card.dart';
import '../catalog/sample_end_sheet.dart';
import 'wear_check_card.dart';

/// 홈 '오늘' 카드 아래에서 다 쓴 샘플을 본품으로 들일지 보내 줄지 묻는 카드.
///
/// 닫으면 그 향수를 또 뿌릴 때까지 나오지 않고, 향수 상세에서는 언제든 정할 수 있습니다.
class SampleEndCard extends ConsumerWidget {
  const SampleEndCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ended = ref.watch(endedSampleProvider);
    if (ended == null) return const SizedBox.shrink();
    // 다시 묻기 카드가 있으면 하나씩 차례로 보여 줍니다.
    if (ref.watch(pendingWearCheckProvider) != null) return const SizedBox.shrink();
    if (ref.watch(wearCheckAnsweredProvider) != null) return const SizedBox.shrink();
    final perfume = ref.watch(catalogByIdProvider)[ended.perfumeId];
    if (perfume == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.md, AppSpace.screen, 0),
      child: SurfaceCard(
        key: const Key('sample_end_card'),
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PerfumeImage(perfume: perfume, size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('샘플을 다 썼어요', 'You’ve finished this sample', 'サンプルを使い切りました'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        perfume.displayName,
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          '본품으로 들일까요, 보내 줄까요?',
                          'Get a full bottle, or let it go?',
                          keepJapanesePhrases('フルボトルを迎える？\u200Bお別れする？'),
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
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
                  key: const Key('sample_end_close'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    ref.read(sampleEndDismissedProvider.notifier).dismiss(ended);
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    foregroundColor: muted,
                  ),
                  child: Text(tr('나중에', 'Later', 'あとで')),
                ),
                FilledButton.tonal(
                  key: const Key('sample_end_decide'),
                  onPressed: () => showSampleEndSheet(context, perfume),
                  style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
                  child: Text(tr('정하기', 'Decide', '決める')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
