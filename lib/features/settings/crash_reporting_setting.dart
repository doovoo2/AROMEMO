import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/crash_reporting.dart';
import '../../core/i18n.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';

class CrashReportingSetting extends StatelessWidget {
  const CrashReportingSetting({super.key, required this.reporting});

  final CrashReporting reporting;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: reporting,
      builder: (context, _) => Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                tr('오류 보고 보내기', 'Send error reports', 'エラー報告を送信'),
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              value: reporting.enabled,
              onChanged: !reporting.available || reporting.changing
                  ? null
                  : (value) async {
                      final saved = await reporting.setEnabled(value);
                      if (!context.mounted) return;
                      if (!saved) {
                        showAppToast(
                          context,
                          tr('설정을 저장하지 못했어요', 'Could not save the setting', '設定を保存できませんでした'),
                          icon: Icons.error_outline_rounded,
                        );
                      }
                    },
            ),
            Text(
              reporting.available
                  ? tr(
                      '오류를 고치기 위해 기기·앱 정보, 설치 식별자와 오류 기록을 Firebase Crashlytics에 보내요. '
                          '끄면 앱을 다시 시작한 뒤 전송이 중단돼요.',
                      'Share device and app details, installation IDs and error reports with '
                          'Firebase Crashlytics to help fix bugs. After turning this off, restart the app to stop sending reports.',
                      '不具合の修正のため、端末・アプリ情報、インストール識別子、エラー記録をFirebase Crashlyticsに送信します。'
                          'オフにしてアプリを再起動すると送信が止まります。',
                    )
                  : tr(
                      '지금은 오류 보고 설정을 불러올 수 없어요.',
                      'Error reporting settings are unavailable.',
                      '現在、エラー報告の設定を読み込めません。',
                    ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (CrashReporting.testReportEnabled && reporting.enabled)
              TextButton(
                onPressed: reporting.changing
                    ? null
                    : () async {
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
                      },
                child: Text(tr('테스트 오류 기록', 'Record test error', 'テストエラーを記録')),
              ),
          ],
        ),
      ),
    );
  }
}
