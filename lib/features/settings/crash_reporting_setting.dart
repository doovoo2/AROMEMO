import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/crash_reporting.dart';
import '../../core/i18n.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import 'settings_rows.dart';

/// 오류 보고 스위치. 처음에는 꺼져 있고, 켤 때는 무엇을 보내는지 먼저 보여 준 뒤 동의를 받습니다.
class CrashReportingSetting extends StatelessWidget {
  const CrashReportingSetting({super.key, required this.reporting});

  final CrashReporting reporting;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: reporting,
    builder: (context, _) => Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsSwitchRow(
            icon: Icons.bug_report_outlined,
            title: tr('오류 보고 보내기', 'Send error reports', 'エラー報告を送信'),
            subtitle: reporting.available
                ? tr('오류를 고치는 데만 써요', 'Used only to fix bugs', '不具合の修正だけに使います')
                : tr('지금은 쓸 수 없어요', 'Unavailable right now', '今は使えません'),
            value: reporting.enabled,
            onChanged: !reporting.available || reporting.changing
                ? null
                : (value) => _change(context, value),
          ),
          if (reporting.available)
            _link(
              tr('보내는 내용 보기', 'See what is sent', '送信する内容を見る'),
              () => _showDetails(context, ask: false),
            ),
          if (CrashReporting.testReportEnabled && reporting.enabled)
            _link(
              tr('테스트 오류 기록', 'Record test error', 'テストエラーを記録'),
              reporting.changing ? null : () => _sendTest(context),
            ),
        ],
      ),
    ),
  );

  /// 줄 글자에 맞춰 들여 쓴 글자 단추.
  static Widget _link(String label, VoidCallback? onPressed) => Padding(
    padding: const EdgeInsets.only(left: 44, right: 12, bottom: 2),
    child: TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(48, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onPressed,
      child: Text(label),
    ),
  );

  Future<void> _change(BuildContext context, bool value) async {
    if (value && !await _showDetails(context, ask: true)) return;
    final saved = await reporting.setEnabled(value);
    if (saved || !context.mounted) return;
    showAppToast(
      context,
      tr('설정을 저장하지 못했어요', 'Could not save the setting', '設定を保存できませんでした'),
      icon: Icons.error_outline_rounded,
    );
  }

  /// 보내는 내용. [ask]면 켤지 묻고, 켜겠다고 하면 true를 돌려줍니다.
  static Future<bool> _showDetails(BuildContext context, {required bool ask}) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(
            ask
                ? tr('오류 보고를 켤까요?', 'Turn on error reports?', 'エラー報告をオンにしますか？')
                : tr('보내는 내용', 'What is sent', '送信する内容'),
          ),
          content: Text(
            tr(
              '오류를 고치기 위해 기기·앱 정보, 설치 식별자와 오류 기록을 Firebase Crashlytics에 보내요. '
                  '일기 내용·사진·위치는 보내지 않아요.\n\n'
                  '끄면 앱을 다시 시작한 뒤 전송이 중단돼요.',
              'Shares device and app details, installation IDs and error reports with '
                  'Firebase Crashlytics to help fix bugs. Your diary, photos and location are never sent.\n\n'
                  'After turning this off, restart the app to stop sending reports.',
              '不具合の修正のため、端末・アプリ情報、インストール識別子、エラー記録をFirebase Crashlyticsに送信します。'
                  '日記の内容・写真・位置情報は送信しません。\n\n'
                  'オフにしてアプリを再起動すると送信が止まります。',
            ),
          ),
          actions: ask
              ? [
                  TextButton(
                    onPressed: () => Navigator.of(dialog).pop(false),
                    child: Text(tr('취소', 'Cancel', 'キャンセル')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(dialog).pop(true),
                    child: Text(tr('켜기', 'Turn on', 'オンにする')),
                  ),
                ]
              : [
                  TextButton(
                    onPressed: () => Navigator.of(dialog).pop(false),
                    child: Text(tr('확인', 'OK', 'OK')),
                  ),
                ],
        ),
      ) ??
      false;

  Future<void> _sendTest(BuildContext context) async {
    final queued = await reporting.sendTestReport();
    if (!context.mounted) return;
    showAppToast(
      context,
      queued
          ? tr(
              '테스트 오류를 기록했어요. 앱을 종료하고 다시 열어 주세요.',
              'Test report recorded. Close and reopen the app.',
              'テストエラーを記録しました。アプリを終了して再起動してください。',
            )
          : tr('테스트 오류를 기록하지 못했어요', 'Test report failed', 'テストエラーを記録できませんでした'),
      icon: queued ? Icons.check_circle_rounded : Icons.error_outline_rounded,
    );
  }
}
