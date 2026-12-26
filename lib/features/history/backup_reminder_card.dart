import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/surface_card.dart';

/// 기록 탭 맨 위 백업 권유 카드.
///
/// 기록이 10개 이상이고 최근 30일 안에 백업·미루기를 하지 않았을 때만 보입니다(웹 제외).
class BackupReminderCard extends ConsumerWidget {
  const BackupReminderCard({super.key, required this.onCreate});

  /// 백업이 끝나면 이 카드는 사라지므로, 백업 과정은 화면(기록 탭)이 맡아 끝까지 안내합니다.
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb || !ref.watch(backupReminderProvider)) return const SizedBox.shrink();
    final logs = ref.watch(logsProvider);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final secondaryBg = dark ? accent.withValues(alpha: 0.22) : const Color(0xFFF9DCE5);
    final secondaryFg = dark ? const Color(0xFFFFC1D4) : const Color(0xFF942D56);
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    final rawCreateLabel = tr('백업 파일 만들기', 'Make a backup file', 'バックアップファイルを作る');
    final createBtn = FilledButton(
      key: const Key('backup_reminder_create'),
      onPressed: () {
        HapticFeedback.selectionClick();
        onCreate();
      },
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 44),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      child: Text(
        // 좁은 폭에서 일본어 'ファイル'이 가운데서 끊기지 않게 단어 단위로 나눕니다.
        rawCreateLabel.replaceFirst('ファイル', '\u200Bフ\u2060ァ\u2060イ\u2060ル'),
        semanticsLabel: rawCreateLabel,
        textAlign: TextAlign.center,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final laterBtn = FilledButton(
      key: const Key('backup_reminder_later'),
      onPressed: () {
        HapticFeedback.selectionClick();
        ref.read(backupReminderDismissedAtProvider.notifier).dismiss();
      },
      style: FilledButton.styleFrom(
        backgroundColor: secondaryBg,
        foregroundColor: secondaryFg,
        minimumSize: const Size(0, 44),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      child: Text(
        tr('나중에', 'Later', 'あとで'),
        textAlign: TextAlign.center,
        style: theme.textTheme.labelLarge?.copyWith(
          color: secondaryFg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SurfaceCard(
        key: const Key('backup_reminder_card'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: LayoutBuilder(
          builder: (context, box) {
            // 일본어 단추 글자가 길어 좁은 폭에서는 위아래로 놓습니다.
            final stacked = textScale >= 1.4 || box.maxWidth < (L.isJa ? 330 : 240);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(
                    '기록 ${logs.length}개가 이 폰에만 있어요',
                    '${enCount(logs.length, 'log')} are only on this phone',
                    '記録${logs.length}件はこの端末だけに保存されています',
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    '폰을 잃어버리면 되살릴 수 없어요.\n백업 파일을 하나 만들어 두세요.',
                    'If you lose your phone, they can’t be recovered.\nMake a backup file to keep them safe.',
                    '端末をなくすと元に戻せません。\nバックアップファイルを1つ作っておきましょう。',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.45),
                ),
                const SizedBox(height: AppSpace.sm + 4),
                if (stacked) ...[
                  createBtn,
                  const SizedBox(height: 8),
                  laterBtn,
                ] else
                  Row(
                    children: [
                      Expanded(flex: 20, child: createBtn),
                      const SizedBox(width: 8),
                      Expanded(flex: 10, child: laterBtn),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
