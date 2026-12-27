import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../data/backup_service.dart';
import '../../data/models.dart';
import '../../widgets/app_text.dart';
import '../../widgets/confirm_dialog.dart';

/// 복원하기 전에 마지막으로 묻습니다. 파일 복원과 붙여 넣기 복원이 같이 씁니다.
Future<bool> confirmRestore(
  BuildContext context, {
  required DiaryBackupData backup,
  required List<SprayLog> current,
  required String summary,
}) => confirmDialog(
  context,
  title: tr('일기를 교체할까요?', 'Replace your diary?', '日記を置き換えますか？'),
  content: RestoreNotice(backup: backup, current: current, summary: summary),
  action: tr('복원하기', 'Restore', '復元する'),
);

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
    final inBackup = {for (final log in backup.logs) log.id: log};
    final lost = current.where((log) => !inBackup.containsKey(log.id)).length;
    final changed = current.where((log) {
      final saved = inBackup[log.id];
      return saved != null && _differs(log, saved);
    }).length;
    // 사진은 같은 것인지 비교하지 않으므로, 둘 다 사진이 있으면 바뀐다고 알립니다.
    final photosChange =
        backup.photosIncluded &&
        current.any((log) {
          final saved = inBackup[log.id];
          return saved != null && _hasPhoto(log) && _hasPhoto(saved);
        });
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
      if (photosChange)
        tr(
          '기록에 붙은 사진은 백업한 날의 사진으로 바뀌어요.',
          'Photos on your logs will change to the ones from the backup.',
          '記録に付いた写真は、バックアップした日の写真に変わります。',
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
        if (lost > 0)
          _headline(
            theme,
            tr(
              '이 휴대폰에만 있는 기록 $lost건이 사라져요.',
              '${enCount(lost, 'log')} that ${lost == 1 ? 'is' : 'are'} only on this phone will be lost.',
              'この端末にだけある記録$lost件が消えます。',
            ),
          ),
        if (changed > 0)
          _headline(
            theme,
            tr(
              '내용이 다른 기록 $changed건은 백업에 있는 내용으로 바뀌어요.',
              '${enCount(changed, 'log')} that ${changed == 1 ? 'differs' : 'differ'} will change to what is in the backup.',
              '内容が違う記録$changed件はバックアップの内容に変わります。',
            ),
          ),
        if (current.isNotEmpty && lost == 0 && changed == 0)
          _headline(
            theme,
            tr(
              '지금 휴대폰의 기록은 모두 이 백업에 있어요.',
              'Every log on this phone is in this backup.',
              '今の端末の記録はすべてこのバックアップにあります。',
            ),
            warning: false,
          ),
        if (current.isNotEmpty) const SizedBox(height: 6),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(line, style: theme.textTheme.bodyMedium),
          ),
        const SizedBox(height: 8),
        Text(
          tr(
            '현재 기록·사진·컬렉션·조합·아바타·스티커·타이틀을 이 백업으로 교체합니다. 되돌릴 수 없어요.',
            'This replaces your logs, photos, collection, combinations, avatar, stickers and title. This cannot be undone.',
            '現在の記録・写真・コレクション・組み合わせ・アバター・ステッカー・称号を置き換えます。元に戻せません。',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _headline(ThemeData theme, String text, {bool warning = true}) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: warning ? theme.colorScheme.error : theme.colorScheme.primary,
      ),
    ),
  );

  /// 같은 기록인데 고쳐서 백업과 달라졌는지. 사진은 있고 없음만 봅니다(다른 사진으로 바꾼 것은 따로 알림).
  /// 아바타는 고치는 것이 아니라 나중에 굳는 값이라 보지 않습니다.
  bool _differs(SprayLog now, SprayLog saved) =>
      now.sprayedAt != saved.sprayedAt ||
      now.occasion != saved.occasion ||
      now.check != saved.check ||
      now.askAfterMinutes != saved.askAfterMinutes ||
      (now.memo ?? '').trim() != (saved.memo ?? '').trim() ||
      !listEquals(now.tags, saved.tags) ||
      !listEquals(now.allPerfumeIds, saved.allPerfumeIds) ||
      !mapEquals(now.points, saved.points) ||
      now.allPerfumeIds.any((id) => !mapEquals(now.pointsFor(id), saved.pointsFor(id))) ||
      (backup.photosIncluded && _hasPhoto(now) != _hasPhoto(saved));

  static bool _hasPhoto(SprayLog log) =>
      log.photoFile != null || log.photoBase64 != null || log.photoAsset != null;
}
