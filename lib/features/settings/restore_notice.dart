import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../data/backup_service.dart';
import '../../data/models.dart';
import '../../widgets/app_text.dart';

/// 복원하기 전에 마지막으로 묻습니다. 파일 복원과 붙여 넣기 복원이 같이 씁니다.
Future<bool> confirmRestore(
  BuildContext context, {
  required DiaryBackupData backup,
  required List<SprayLog> current,
  required String summary,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(tr('일기를 교체할까요?', 'Replace your diary?', '日記を置き換えますか？')),
        content: RestoreNotice(backup: backup, current: current, summary: summary),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('취소', 'Cancel', 'キャンセル')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('복원하기', 'Restore', '復元する')),
          ),
        ],
      ),
    ) ??
    false;

/// 복원하기 전에 보여 주는 안내: 언제 만든 백업인지, 지금 휴대폰에서 무엇이 사라지는지.
///
/// 석 달 전 백업을 최근 것으로 알고 불러와 그동안의 일기를 잃는 일을 막습니다. 작은 화면이나 큰 글자에서는
/// 창 아래쪽이 가려진 채로 단추가 눌리므로, 사라질 기록 수를 맨 위에 둡니다.
class RestoreNotice extends StatelessWidget {
  const RestoreNotice({
    super.key,
    required this.backup,
    required this.current,
    required this.summary,
  });

  final DiaryBackupData backup;

  /// 백업에 든 것(기록·사진 수, 빠지는 항목 등).
  final String summary;

  /// 지금 휴대폰의 기록(최신이 앞).
  final List<SprayLog> current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inBackup = {for (final log in backup.logs) log.id};
    final lost = current.where((log) => !inBackup.contains(log.id)).length;
    final made = backup.exportedAt;
    final lines = [
      summary,
      backup.exportDateKnown
          ? tr(
              '백업한 날: ${formatDateYear(made)} ${formatTime(made)}',
              'Backed up on ${formatDateYear(made)}, ${formatTime(made)}',
              'バックアップ日：${formatDateYear(made)} ${formatTime(made)}',
            )
          : tr('백업한 날: 알 수 없음', 'Backup date: unknown', 'バックアップ日：不明'),
      if (current.isNotEmpty)
        tr(
          '지금 휴대폰: 기록 ${current.length}건(마지막 ${formatDateYear(current.first.sprayedAt)})',
          'On this phone now: ${enCount(current.length, 'log')} (latest ${formatDateYear(current.first.sprayedAt)})',
          '今の端末：記録${current.length}件（最新 ${formatDateYear(current.first.sprayedAt)}）',
        ),
      if (!backup.photosIncluded)
        tr(
          '이 백업에는 사진이 없어요. 같은 기록에 붙은 휴대폰 사진은 그대로 둬요.',
          'This backup has no photos. Photos on this phone stay with the matching logs.',
          'このバックアップに写真はありません。同じ記録に付いた端末の写真はそのまま残ります。',
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (current.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              lost > 0
                  ? tr(
                      '이 휴대폰에만 있는 기록 $lost건이 사라져요.',
                      '${enCount(lost, 'log')} that ${lost == 1 ? 'is' : 'are'} only on this phone will be lost.',
                      'この端末にだけある記録$lost件が消えます。',
                    )
                  : tr(
                      '지금 휴대폰의 기록은 모두 이 백업에 있어요.',
                      'Every log on this phone is in this backup.',
                      '今の端末の記録はすべてこのバックアップにあります。',
                    ),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: lost > 0 ? theme.colorScheme.error : theme.colorScheme.primary,
              ),
            ),
          ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(line, style: theme.textTheme.bodyMedium),
          ),
        const SizedBox(height: 8),
        Text(
          tr(
            '현재 기록·사진·컬렉션·조합·아바타를 이 백업으로 교체합니다. 되돌릴 수 없어요.',
            'This replaces your logs, photos, collection, combinations and avatar. This cannot be undone.',
            '現在の記録・写真・コレクション・組み合わせ・アバターを置き換えます。元に戻せません。',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
