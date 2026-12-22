import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:path_provider/path_provider.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../data/backup_service.dart';
import '../../data/diary_archive.dart';
import '../../data/models.dart';
import '../../data/store/diary_store.dart';
import '../../data/store/drift_diary_store.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import 'restore_notice.dart';

const _channel = MethodChannel('com.fragrancediary/native');

Widget diaryFileButtons(Future<void> Function(DiaryBackupData) restore) {
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return const SizedBox.shrink();
  }
  return Consumer(
    builder: (context, ref, _) => switch (ref.watch(diaryStoreProvider)) {
      final DriftDiaryStore store => _FileButtons(store: store, restore: restore),
      _ => Text(
        tr(
          '파일 백업은 일기 저장소를 다시 연 뒤 사용할 수 있어요.',
          'Reopen the diary database to use file backup.',
          'ファイルのバックアップには日記のデータベースを開き直してください。',
        ),
      ),
    },
  );
}

class _FileButtons extends ConsumerStatefulWidget {
  const _FileButtons({required this.store, required this.restore});

  final DriftDiaryStore store;
  final Future<void> Function(DiaryBackupData) restore;

  @override
  ConsumerState<_FileButtons> createState() => _FileButtonsState();
}

class _FileButtonsState extends ConsumerState<_FileButtons> {
  /// 파일 하나에 담을 수 있는 크기의 80%를 넘기면 미리 알립니다.
  static const _warnBytes = DiaryArchive.maxBytes * 4 ~/ 5;

  late final Future<int> _photoBytes = widget.store.photoBytes();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(
            '사진까지 옮기려면 암호화 파일을 사용하세요. 클립보드 JSON은 암호화되지 않으며 사진이 빠질 수 있어요.',
            'Use an encrypted file to move photos. Clipboard JSON is unencrypted and may omit photos.',
            '写真も移すには暗号化ファイルを使ってください。クリップボードのJSONは暗号化されず、写真が含まれない場合があります。',
          ),
          style: theme.textTheme.bodySmall,
        ),
        FutureBuilder(
          future: _photoBytes,
          builder: (context, snapshot) {
            final bytes = snapshot.data ?? 0;
            if (bytes < _warnBytes) return const SizedBox.shrink();
            final size = _mib(bytes);
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                bytes <= DiaryArchive.maxBytes
                    ? tr(
                        '사진이 $size예요. 파일 하나에는 64 MiB까지 담을 수 있으니 지금 한 번 저장해 두세요.',
                        'Your photos take up $size. One file holds up to 64 MiB, so save a backup now.',
                        '写真は$sizeです。ファイル1つの上限は64 MiBなので、今のうちに保存してください。',
                      )
                    : tr(
                        '사진이 $size라 파일 하나(64 MiB)에 담을 수 없어요. 사진 없이 저장할 수 있어요.',
                        'Your photos take up $size, more than one file can hold (64 MiB). You can save without photos.',
                        '写真が$sizeあり、ファイル1つ（64 MiB）に入りません。写真なしで保存できます。',
                      ),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.error,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => _start(save: true),
              icon: const Icon(Icons.lock_outline_rounded, size: 18),
              label: Text(tr('사진 포함 파일 저장', 'Save with photos', '写真付きで保存')),
            ),
            OutlinedButton.icon(
              onPressed: () => _start(save: false),
              icon: const Icon(Icons.folder_open_rounded, size: 18),
              label: Text(tr('파일에서 복원', 'Restore from file', 'ファイルから復元')),
            ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Future<void> _start({required bool save}) async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(save),
    );
    if (password == null || !mounted) return;
    await (save ? _save(password) : _open(password));
  }

  /// 저장합니다. 그대로 담을 수 없으면 무엇이 빠지는지 보여 주고, 사용자가 고른 경우에만 빼고 저장합니다.
  Future<void> _save(String password) async {
    final store = widget.store;
    final prefs = ref.read(sharedPreferencesProvider);
    var skipGaps = false;
    var photos = true;
    while (mounted) {
      final ArchiveSummary? saved;
      try {
        saved = await _withTempFile(
          tr('사진과 기록을 암호화하고 있어요…', 'Encrypting your diary and photos…', '日記と写真を暗号化しています…'),
          (file, name) async {
            await store.flush();
            final data = DiaryBackupData.fileSnapshot(
              store,
              prefs,
              store.verifiedFileBackupLogs(skipGaps: skipGaps || !photos),
            );
            final info = await DiaryArchive.write(file, data, password, photos: photos);
            return await pickDiaryFile(name, save: true) ? info : null;
          },
        );
      } catch (e) {
        if (!mounted) return;
        if (e case BackupPhotosUnavailable(:final gaps?) when !skipGaps) {
          if (!await _askSkipGaps(gaps)) return;
          skipGaps = true;
          continue;
        }
        if (photos && _isTooLarge(e)) {
          if (!await _askWithoutPhotos()) return;
          photos = false;
          continue;
        }
        await _showMessage(_failedTitle, _saveError(e));
        return;
      }
      if (saved == null || !mounted) return;
      await _showMessage(
        tr('파일 저장 및 확인 완료', 'File saved and verified', '保存と確認が完了しました'),
        _summary(saved),
      );
      return;
    }
  }

  Future<void> _open(String password) async {
    final (DiaryBackupData, ArchiveSummary)? opened;
    try {
      opened = await _withTempFile(
        tr('백업 파일을 확인하고 있어요…', 'Checking your backup…', 'バックアップを確認しています…'),
        (file, name) async {
          if (!await pickDiaryFile(name, save: false)) return null;
          final data = await DiaryArchive.read(file, password);
          return (
            data,
            (
              logs: data.logs.length,
              photos:
                  data.perfumePhotos.length + data.logs.where((l) => l.photoBase64 != null).length,
              bytes: await file.length(),
            ),
          );
        },
      );
    } catch (e) {
      if (mounted) await _showMessage(_failedTitle, _openError(e));
      return;
    }
    if (opened == null || !mounted) return;
    final (data, info) = opened;
    final confirmed = await confirmRestore(
      context,
      backup: data,
      current: ref.read(logsProvider),
      summary: [
        _summary(info),
        if (data.skippedItemCount > 0)
          tr(
            '파일에서 읽지 못한 항목 ${data.skippedItemCount}개는 빠져요.',
            '${enCount(data.skippedItemCount, 'item')} in the file could not be read and will be left out.',
            'ファイル内の読み取れない項目${data.skippedItemCount}件は除かれます。',
          ),
      ].join('\n'),
    );
    if (confirmed && mounted) await widget.restore(data);
  }

  /// 진행 창을 띄운 채 앱 전용 임시 파일로 [work]를 하고, 끝나면 파일과 창을 치웁니다.
  Future<T> _withTempFile<T>(String label, Future<T> Function(File file, String name) work) async {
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
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    );
    nav.push(progress);
    File? temp;
    try {
      final rng = Random.secure();
      final name =
          'aromemo-${List.generate(16, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}.tmp';
      temp = File('${(await getTemporaryDirectory()).path}/$name');
      return await work(temp, name);
    } finally {
      try {
        if (temp != null && await temp.exists()) await temp.delete();
      } on FileSystemException {
        // 앱 전용 캐시에 있는 암호화 파일만 남습니다.
      }
      if (nav.mounted && progress.isActive) nav.removeRoute(progress);
    }
  }

  Future<bool> _askSkipGaps(BackupGaps gaps) {
    final byId = ref.read(catalogByIdProvider);
    String describe(SprayLog log) =>
        [formatDateYear(log.sprayedAt), ?byId[log.perfumeId]?.nameLocal].join(' ');
    final shown = gaps.photoLogs.take(3).map(describe).join(', ');
    final rest = gaps.photoLogs.length - 3;
    final lines = [
      if (gaps.photoLogs.isNotEmpty)
        tr(
          '사진을 찾을 수 없는 기록 ${gaps.photoLogs.length}건: $shown${rest > 0 ? ' 외 $rest건' : ''} (글은 저장돼요)',
          '${enCount(gaps.photoLogs.length, 'log')} with a missing photo: $shown${rest > 0 ? ' and $rest more' : ''} (the text is saved)',
          '写真が見つからない記録${gaps.photoLogs.length}件：$shown${rest > 0 ? ' ほか$rest件' : ''}（文章は保存されます）',
        ),
      if (gaps.bottlePhotos > 0)
        tr(
          '열 수 없는 내 병 사진 ${gaps.bottlePhotos}장',
          '${enCount(gaps.bottlePhotos, 'bottle photo')} that can’t be opened',
          '開けないボトル写真${gaps.bottlePhotos}枚',
        ),
      if (gaps.logs > 0)
        tr(
          '읽을 수 없는 기록 ${gaps.logs}건',
          '${enCount(gaps.logs, 'log')} that can’t be read',
          '読み取れない記録${gaps.logs}件',
        ),
      if (gaps.others > 0)
        tr(
          '읽을 수 없는 향수·조합·병 설정 ${gaps.others}개',
          '${enCount(gaps.others, 'perfume, combination or bottle setting', 'perfumes, combinations or bottle settings')} that can’t be read',
          '読み取れない香水・組み合わせ・ボトル設定${gaps.others}件',
        ),
    ];
    return _confirm(
      tr('빠지는 것이 있어요', 'Some items can’t be included', '含められない項目があります'),
      '${lines.map((line) => '• $line').join('\n')}\n\n'
      '${tr('이것만 빼고 저장할까요? 휴대폰의 일기는 그대로예요.', 'Save without them? Your diary on this phone stays as it is.', 'これらを除いて保存しますか？端末の日記はそのままです。')}',
      tr('빼고 저장', 'Save without them', '除いて保存'),
    );
  }

  Future<bool> _askWithoutPhotos() => _confirm(
    tr('사진이 너무 커요', 'Your photos are too large', '写真の容量が大きすぎます'),
    tr(
      '파일 하나에는 64 MiB까지 담을 수 있어요. 사진 없이 기록·컬렉션·조합·아바타만 저장할까요? 휴대폰의 사진은 그대로 남아요.',
      'One file holds up to 64 MiB. Save only your logs, collection, combinations and avatar, without photos? Photos stay on this phone.',
      'ファイル1つの上限は64 MiBです。写真を除いて記録・コレクション・組み合わせ・アバターだけを保存しますか？端末の写真はそのまま残ります。',
    ),
    tr('사진 없이 저장', 'Save without photos', '写真なしで保存'),
  );

  Future<bool> _confirm(String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('취소', 'Cancel', 'キャンセル')),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  Future<void> _showMessage(String title, String message) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Text(message),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('확인', 'OK', 'OK')))],
    ),
  );
}

String get _failedTitle => tr('백업 파일 오류', 'Backup file error', 'バックアップエラー');

String _mib(int bytes) => '${(bytes / (1024 * 1024)).ceil()} MiB';

String _summary(ArchiveSummary info) {
  final size = '${(info.bytes / 1024).ceil()} KiB';
  return tr(
    '기록 ${info.logs}건 · 사진 ${info.photos}장 · $size',
    '${enCount(info.logs, 'log')} · ${enCount(info.photos, 'photo')} · $size',
    '記録${info.logs}件 · 写真${info.photos}枚 · $size',
  );
}

String get _sizeError => tr(
  '백업 용량 한도를 넘었어요. 파일은 최대 64 MiB예요.',
  'Backup size limit exceeded. Files are limited to 64 MiB.',
  'バックアップの容量制限を超えました。ファイルの上限は64 MiBです。',
);

String get _storageError => tr(
  '파일을 저장하거나 확인할 수 없어요. 저장 공간과 접근 권한을 확인해 주세요.',
  'Could not save or verify the file. Check storage space and permissions.',
  '保存または確認できませんでした。空き容量とアクセス権を確認してください。',
);

bool _isTooLarge(Object e) => e is ArchiveTooLarge || (e is PlatformException && e.code == 'size');

String _saveError(Object e) => switch (e) {
  _ when _isTooLarge(e) => _sizeError,
  BackupPhotosUnavailable() => tr(
    '아직 저장되지 않은 변경이 있어요. 휴대폰 저장 공간을 확인하고 잠시 뒤 다시 시도해 주세요. 기존 앱은 삭제하지 마세요.',
    'Some changes aren’t saved yet. Check your storage space and try again shortly. Keep the original app installed.',
    'まだ保存されていない変更があります。空き容量を確認し、少ししてからもう一度お試しください。元のアプリは削除しないでください。',
  ),
  FormatException() => tr(
    '일기를 파일로 만들지 못했어요. 앱을 완전히 닫았다가 다시 연 뒤 시도해 주세요. 휴대폰의 일기는 그대로예요.',
    'Couldn’t turn your diary into a file. Close the app fully, open it again and retry. Your diary on this phone is unchanged.',
    '日記をファイルにできませんでした。アプリを完全に閉じて開き直してから、もう一度お試しください。端末の日記はそのままです。',
  ),
  _ => _storageError,
};

String _openError(Object e) => switch (e) {
  _ when _isTooLarge(e) => _sizeError,
  PlatformException() || FileSystemException() => _storageError,
  BackupFromNewerApp() => tr(
    '더 새로운 버전의 앱에서 만든 백업이에요. Aromemo를 업데이트한 뒤 다시 열어 주세요. 현재 일기는 변경되지 않았어요.',
    'This backup was made by a newer version of the app. Update Aromemo and open it again. Your diary is unchanged.',
    '新しいバージョンのアプリで作られたバックアップです。Aromemoを更新してから、もう一度開いてください。現在の日記は変更されていません。',
  ),
  _ => tr(
    '비밀번호 또는 파일을 확인해 주세요. 현재 일기는 변경되지 않았어요.',
    'Check the password and backup file. Your diary is unchanged.',
    'パスワードとファイルを確認してください。現在の日記は変更されていません。',
  ),
};

/// 저장 위치를 고르는 동안 시스템이 앱을 꺼서 백업이 끝나지 않았는지(Android만). 한 번 물으면 지워집니다.
Future<bool> takeInterruptedBackup() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await _channel.invokeMethod<bool>('takeInterruptedBackup') == true;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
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
