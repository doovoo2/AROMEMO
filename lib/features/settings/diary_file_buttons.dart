import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:path_provider/path_provider.dart';

import '../../core/i18n.dart';
import '../../data/backup_service.dart';
import '../../data/diary_archive.dart';
import '../../data/store/diary_store.dart';
import '../../data/store/drift_diary_store.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';

const _channel = MethodChannel('com.fragrancediary/native');

Widget diaryFileButtons(Future<void> Function(DiaryBackupData) restore) {
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return const SizedBox.shrink();
  }
  return Consumer(
    builder: (context, ref, _) {
      final store = ref.watch(diaryStoreProvider);
      if (store is! DriftDiaryStore) {
        return Text(
          tr(
            '파일 백업은 일기 저장소를 다시 연 뒤 사용할 수 있어요.',
            'Reopen the diary database to use file backup.',
            'ファイルのバックアップには日記のデータベースを開き直してください。',
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(
              '사진까지 옮기려면 암호화 파일을 사용하세요. 클립보드 JSON은 암호화되지 않으며 사진이 빠질 수 있어요.',
              'Use an encrypted file to move photos. Clipboard JSON is unencrypted and may omit photos.',
              '写真も移すには暗号化ファイルを使ってください。クリップボードのJSONは暗号化されず、写真が含まれない場合があります。',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => _transfer(context, ref, store, restore, save: true),
                icon: const Icon(Icons.lock_outline_rounded, size: 18),
                label: Text(tr('사진 포함 파일 저장', 'Save with photos', '写真付きで保存')),
              ),
              OutlinedButton.icon(
                onPressed: () => _transfer(context, ref, store, restore, save: false),
                icon: const Icon(Icons.folder_open_rounded, size: 18),
                label: Text(tr('파일에서 복원', 'Restore from file', 'ファイルから復元')),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      );
    },
  );
}

@visibleForTesting
Future<bool> pickDiaryFile(String name, {required bool save}) async {
  try {
    return await _channel.invokeMethod<bool>(save ? 'saveDiaryFile' : 'openDiaryFile', {
          'name': name,
        }) ==
        true;
  } on PlatformException catch (error) {
    // iOS는 일반 파일을 캐시에 쓰기 전에 거릅니다. DiaryArchive.read와 같은 안내를 보여 줍니다.
    if (!save && defaultTargetPlatform == TargetPlatform.iOS && error.code == 'invalid') {
      throw const FormatException();
    }
    rethrow;
  }
}

Future<void> _transfer(
  BuildContext context,
  WidgetRef ref,
  DriftDiaryStore store,
  Future<void> Function(DiaryBackupData) restore, {
  required bool save,
}) async {
  final password = await showDialog<String>(
    context: context,
    builder: (_) => _PasswordDialog(save),
  );
  if (password == null || !context.mounted) return;
  final prefs = ref.read(sharedPreferencesProvider);
  final nav = Navigator.of(context, rootNavigator: true);
  final progress = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                save
                    ? tr(
                        '사진과 기록을 암호화하고 있어요…',
                        'Encrypting your diary and photos…',
                        '日記と写真を暗号化しています…',
                      )
                    : tr('백업 파일을 확인하고 있어요…', 'Checking your backup…', 'バックアップを確認しています…'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  nav.push(progress);
  File? temp;
  DiaryBackupData? data;
  String? message;
  var failed = false;
  try {
    final rng = Random.secure();
    final name =
        'aromemo-${List.generate(16, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}.tmp';
    final dir = await getTemporaryDirectory();
    final file = temp = File('${dir.path}/$name');
    ArchiveSummary info;
    if (save) {
      await store.flush();
      final snapshot = DiaryBackupData.fileSnapshot(store, prefs, store.verifiedFileBackupLogs());
      info = await DiaryArchive.write(file, snapshot, password);
      if (!await pickDiaryFile(name, save: save)) return;
    } else {
      if (!await pickDiaryFile(name, save: save)) return;
      data = await DiaryArchive.read(file, password);
      info = (
        logs: data.logs.length,
        photos: data.perfumePhotos.length + data.logs.where((l) => l.photoBase64 != null).length,
        bytes: await file.length(),
      );
    }
    final size = '${(info.bytes / 1024).ceil()} KiB';
    message = tr(
      '기록 ${info.logs}건 · 사진 ${info.photos}장 · $size',
      '${enCount(info.logs, 'log')} · ${enCount(info.photos, 'photo')} · $size',
      '記録${info.logs}件 · 写真${info.photos}枚 · $size',
    );
    if (!save) {
      message +=
          '\n\n${tr('현재 기록·사진·컬렉션·조합·아바타를 이 백업으로 교체합니다. 되돌릴 수 없어요.', 'This replaces your logs, photos, collection, combinations and avatar. This cannot be undone.', '現在の記録・写真・コレクション・組み合わせ・アバターを置き換えます。元に戻せません。')}';
    }
  } catch (e) {
    failed = true;
    data = null;
    if (e is ArchiveTooLarge || e is PlatformException && e.code == 'size') {
      message = tr(
        '백업 용량 한도를 넘었어요. 파일은 최대 64 MiB예요.',
        'Backup size limit exceeded. Files are limited to 64 MiB.',
        'バックアップの容量制限を超えました。ファイルの上限は64 MiBです。',
      );
    } else if (e is BackupPhotosUnavailable) {
      message = tr(
        '저장되지 않은 변경이나 읽을 수 없는 항목이 있어요. 기존 앱을 삭제하지 마세요.',
        'Some items are unsaved or unreadable. Keep the original app installed.',
        '未保存または読み込めない項目があります。元のアプリは削除しないでください。',
      );
    } else if (save || e is PlatformException || e is FileSystemException) {
      message = tr(
        '파일을 저장하거나 확인할 수 없어요. 저장 공간과 접근 권한을 확인해 주세요.',
        'Could not save or verify the file. Check storage space and permissions.',
        '保存または確認できませんでした。空き容量とアクセス権を確認してください。',
      );
    } else {
      message = tr(
        '비밀번호 또는 파일을 확인해 주세요. 현재 일기는 변경되지 않았어요.',
        'Check the password and backup file. Your diary is unchanged.',
        'パスワードとファイルを確認してください。現在の日記は変更されていません。',
      );
    }
  } finally {
    try {
      if (temp != null && await temp.exists()) await temp.delete();
    } on FileSystemException {
      // 앱 전용 캐시에 있는 암호화 파일만 남습니다.
    }
    if (nav.mounted && progress.isActive) nav.removeRoute(progress);
  }
  if (!context.mounted) return;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(
        failed
            ? tr('백업 파일 오류', 'Backup file error', 'バックアップエラー')
            : save
            ? tr('파일 저장 및 확인 완료', 'File saved and verified', '保存と確認が完了しました')
            : tr('일기를 교체할까요?', 'Replace your diary?', '日記を置き換えますか？'),
      ),
      content: Text(message!),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(data == null ? tr('확인', 'OK', 'OK') : tr('취소', 'Cancel', 'キャンセル')),
        ),
        if (data != null)
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('복원하기', 'Restore', '復元する')),
          ),
      ],
    ),
  );
  if (confirmed == true && data != null && context.mounted) await restore(data);
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog(this.save);
  final bool save;
  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  String password = '';
  String repeat = '';
  @override
  Widget build(BuildContext context) {
    final save = widget.save;
    final matches = !save || password == repeat;
    final valid = password.trim().runes.length >= 12 && password.length <= 256 && matches;
    Widget field(bool confirm) => TextField(
      autofocus: !confirm,
      obscureText: true,
      enableSuggestions: false,
      autocorrect: false,
      onChanged: (v) => setState(() {
        if (confirm) {
          repeat = v;
        } else {
          password = v;
        }
      }),
      decoration: InputDecoration(
        labelText: confirm
            ? tr('비밀번호 확인', 'Confirm password', 'パスワードの確認')
            : tr('백업 비밀번호', 'Backup password', 'バックアップのパスワード'),
        errorText: confirm && repeat.isNotEmpty && !matches
            ? tr('비밀번호가 달라요', 'Passwords do not match', 'パスワードが一致しません')
            : null,
      ),
    );
    return AlertDialog(
      scrollable: true,
      title: Text(
        save
            ? tr('백업 파일 만들기', 'Create a backup', 'バックアップを作成')
            : tr('백업 파일 열기', 'Open a backup', 'バックアップを開く'),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            save
                ? tr(
                    '12자 이상의 비밀번호를 정해 따로 보관하세요. 잊으면 복원할 수 없어요. 파일은 최대 64 MiB예요.',
                    'Use at least 12 characters. Keep this password separately. Without it, recovery is impossible. File limit 64 MiB.',
                    '12文字以上のパスワードを設定し、別に保管してください。忘れると復元できません。上限は64 MiBです。',
                  )
                : tr(
                    '파일을 만들 때 정한 비밀번호를 입력한 뒤 .aromemo 파일을 선택하세요.',
                    'Enter the password you chose, then select the .aromemo file.',
                    '作成時のパスワードを入力し、.aromemo ファイルを選んでください。',
                  ),
          ),
          field(false),
          if (save) field(true),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('취소', 'Cancel', 'キャンセル')),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.pop(context, password) : null,
          child: Text(
            save
                ? tr('저장 위치 선택', 'Choose location', '保存先を選ぶ')
                : tr('파일 선택', 'Choose file', 'ファイル選択'),
          ),
        ),
      ],
    );
  }
}
