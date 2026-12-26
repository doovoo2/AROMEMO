import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/usage/usage.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import 'settings_rows.dart';

/// 첫 동의 창에서 통계 항목에 쓰는 요약. 오류 보고는 별도로 설명한다.
String usageSummary() => tr(
  '앱 개선을 위해 첫 기록이나 백업 같은 단계와 처음 연 주, 플랫폼, 앱 언어와 주 버전을 Google에 보내요. '
      '거절해도 되고, 언제든 설정에서 끌 수 있어요.',
  'To improve the app, we send Google milestones like a first log or backup, the week you started, '
      'platform, app language and major version. You can decline or turn this off anytime in Settings.',
  'アプリの改善のため、初記録やバックアップなどの項目と、初めて開いた週、OSの種類、アプリの言語とメジャーバージョンをGoogleに送ります。'
      'お断りいただけます。設定でいつでもオフにできます。',
);

/// 첫 동의 창의 '자세히'와 설정에서 함께 쓴다.
String usageDetails() => tr(
  '어디에서 앱 사용이 어려운지 알아보려고 다음 단계에 도달했는지 한 번씩만 세요. '
      '동의 전에 이 기기에서 지난 단계도 포함해요.\n\n'
      '동의, 첫날 기록, 60초 안에 첫 기록, 30~36일째 기록, 샘플에 다시 답하기, '
      '결과 보기, 백업 저장, PRO 화면 보기, 35일 안에 구매, 첫 검색 결과 없음.\n\n'
      '각 단계와 처음 연 주, Android 또는 iOS, 앱 언어, 앱 주 버전을 Google에 보내요. '
      '접속 IP는 연결할 때 잠시 처리돼요. 일기, 사진, 위치, 향수 이름, 검색어, 계정·기기 식별자는 보내지 않아요.\n\n'
      '합계만 13개월간 보관해요. 거절해도 모든 기능을 쓸 수 있고 언제든 설정에서 끌 수 있어요.',
  'To find where the app is hard to use, we count each of the following once, '
      'including steps reached on this device before you agree.\n\n'
      'Consent, logging on the first day, a first log within 60 seconds, logging on days 30–36, '
      'a sample follow-up, viewing a result, saving a backup, viewing PRO, buying within 35 days '
      'and no matches on the first search.\n\n'
      'We send each step, the week you first opened the app, Android or iOS, app language and major '
      'version to Google. Google briefly processes your IP to connect. We never include diary entries, '
      'photos, location, perfume names, search terms, account or device IDs.\n\n'
      'We keep totals for 13 months. You can decline without losing features or turn this off in Settings.',
  'アプリの使いにくい点を見つけるため、同意前にこの端末で行った分も含め、次の項目を各1回だけ集計します。\n\n'
      '同意、初日の記録、60秒以内の初記録、30〜36日後の記録、サンプルへの再回答、結果の表示、'
      'バックアップの保存、PRO画面の表示、35日以内の購入、初回検索で該当なし。\n\n'
      '各項目と初めて開いた週、AndroidまたはiOS、アプリの言語とメジャーバージョンをGoogleに送ります。'
      '接続時にIPアドレスが一時的に処理されます。日記、写真、位置情報、香水名、検索語、アカウントや端末の識別子は送りません。\n\n'
      '合計のみ13か月間保管します。同意しなくてもすべての機能を利用でき、設定でいつでもオフにできます。',
);

class UsageSetting extends ConsumerWidget {
  const UsageSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usage = ref.watch(usageProvider);
    if (!usage.available) return const SizedBox.shrink();
    final title = tr('사용 숫자 보내기', 'Send usage counts', '利用状況の集計データを送信');
    return Material(
      type: MaterialType.transparency,
      child: SettingsSwitchRow(
        icon: Icons.bar_chart_rounded,
        title: title,
        subtitle: tr('앱을 개선하는 데만 써요', 'Only to improve the app', 'アプリの改善だけに使います'),
        value: usage.enabled,
        onChanged: (on) async {
          if (on) {
            final agreed = await showDialog<bool>(
              context: context,
              builder: (dialog) => AlertDialog(
                scrollable: true,
                title: Text(title),
                content: Text(usageDetails()),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: Text(tr('취소', 'Cancel', 'キャンセル')),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: Text(tr('켜기', 'Turn on', 'オンにする')),
                  ),
                ],
              ),
            );
            if (agreed != true || !context.mounted) return;
          }
          final saved = await ref.read(usageProvider.notifier).setEnabled(on);
          if (!saved && context.mounted) {
            showAppToast(
              context,
              tr('설정을 저장하지 못했어요', 'Could not save the setting', '設定を保存できませんでした'),
              icon: Icons.error_outline_rounded,
            );
          }
        },
      ),
    );
  }
}
