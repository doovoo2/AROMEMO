import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/app_version.dart';
import '../../core/auth/auth_backend.dart';
import '../../core/billing/subscription_links.dart';
import '../../core/crash_reporting.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/legal_links.dart';
import '../../core/theme/app_palette.dart';
import '../../data/avatar.dart';
import '../../data/backup_service.dart';
import '../../data/character_report_text.dart';
import '../../data/pro_membership.dart';
import '../../state/providers.dart';
import '../../state/taste_card_providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/avatar_painter.dart';
import '../../widgets/brand_disclaimer.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/glass_sheet_route.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/surface_card.dart';
import '../auth/login_screen.dart';
import '../auth/social_brand_logo.dart';
import '../avatar/avatar_editor_screen.dart';
import '../character/taste_survey_screen.dart';
import 'crash_reporting_setting.dart';
import 'diary_file_buttons_stub.dart' if (dart.library.io) 'diary_file_buttons.dart';
import 'notification_settings_group.dart';
import 'restore_notice.dart';
import 'settings_rows.dart';
import 'usage_setting.dart';

/// 설정 창. 찾는 것이 화면 아래에 숨지 않게 처음부터 다 펼쳐서 엽니다.
/// [scrollToBackup]이 true면 '내 일기 지키기' 자리로 바로 내립니다.
Future<void> showSettingsSheet(BuildContext context, {bool scrollToBackup = false}) {
  return showGlassSheet<void>(context, child: _SettingsBody(scrollToBackup: scrollToBackup));
}

/// 이보다 긴 백업(사진이 든 백업)은 붙여넣기 칸에 그대로 넣지 않습니다(그리기만 몇 초 걸림).
const _inlinePasteLimit = 20000;

String _subscriptionDate(ProState pro) {
  final value = formatDateYear(pro.expiresAt!.toLocal());
  return switch (pro.willRenew) {
    true => tr('다음 갱신일 $value', 'Renews $value', '次回更新日 $value'),
    false => tr('만료일 $value', 'Expires $value', '有効期限 $value'),
    null => tr('$value까지 이용 가능', 'Active through $value', '$value まで利用可能'),
  };
}

class _ManageSubscription extends ConsumerWidget {
  const _ManageSubscription();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pro = ref.watch(proProvider);
    if (!pro.isSubscription) return const SizedBox.shrink();
    return TextButton(
      onPressed: () => openSubscriptionManagement(context, pro),
      child: Text(tr('구독 관리', 'Manage subscription', '定期購入を管理')),
    );
  }
}

/// 계정 삭제 확인 창. 무엇이 지워지고 무엇이 남는지, 수단별 연결 해제와 구독 별도 해지를 알립니다.
Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
  final account = ref.read(authProvider).account;
  if (account == null) return;
  final label = account.provider.label;
  final store = subscriptionStoreName(ref.read(proProvider));
  final disconnectLine = account.provider == SocialProvider.line
      ? tr(
          '· LINE 계정과 Aromemo의 연결(권한)도 함께 해제해요.\n',
          '· Your LINE account connection (permissions) with Aromemo will also be revoked.\n',
          '· LINEアカウントとAromemoの連携（権限）もあわせて解除されます。\n',
        )
      : tr(
          '· $label 계정과 Aromemo의 연결도 함께 끊어요.\n',
          '· Your $label account will also be disconnected from Aromemo.\n',
          '· $labelアカウントとAromemoの連携もあわせて解除されます。\n',
        );
  final ok = await confirmDialog(
    context,
    title: tr('계정을 삭제할까요?', 'Delete your account?', 'アカウントを削除しますか？'),
    action: tr('계정 삭제', 'Delete account', 'アカウントを削除'),
    danger: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr(
            'Aromemo 계정을 삭제하려면 같은 계정으로 다시 로그인해 주세요.\n\n'
                '$disconnectLine'
                '· 이 기기의 기록·사진·컬렉션은 그대로 남아요.\n'
                '· 구독 중이라면 계정을 삭제해도 결제는 멈추지 않아요. '
                '$store의 구독 관리에서 따로 해지해 주세요.\n\n'
                '삭제한 계정은 되돌릴 수 없어요.',
            'Sign in again with the same account to delete your Aromemo account.\n\n'
                '$disconnectLine'
                '· Your logs, photos and collection will stay on this device.\n'
                '· An active subscription keeps billing after the account is deleted. '
                'Cancel it in your $store subscriptions.\n\n'
                'A deleted account cannot be restored.',
            'Aromemoアカウントを削除するには、同じアカウントでもう一度ログインしてください。\n\n'
                '$disconnectLine'
                '· この端末の記録・写真・コレクションは残ります。\n'
                '· 定期購入中の場合、アカウントを削除しても請求は止まりません。'
                '$storeの定期購入の管理から別途解約してください。\n\n'
                '削除したアカウントは元に戻せません。',
          ),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5),
        ),
        const _ManageSubscription(),
      ],
    ),
  );
  if (!ok || !context.mounted || ref.read(authProvider).account != account) return;
  final outcome = await ref.read(authProvider.notifier).deleteAccount();
  if (!context.mounted) return;
  final message = switch (outcome) {
    AuthOutcome.success => tr('계정을 삭제했어요', 'Account deleted', 'アカウントを削除しました'),
    AuthOutcome.network => tr(
      '인터넷 연결을 확인하고 다시 시도해 주세요',
      'Check your internet connection and try again',
      'インターネット接続を確認して、もう一度お試しください',
    ),
    AuthOutcome.accountMismatch => tr(
      '지금 로그인한 계정과 같은 계정을 선택해 주세요',
      'Please select the same account you are currently signed in with',
      '現在ログイン中のアカウントと同じアカウントを選択してください',
    ),
    AuthOutcome.canceled => null,
    AuthOutcome.differentCredential || AuthOutcome.unavailable || AuthOutcome.unknown => tr(
      '계정을 삭제하지 못했어요. 잠시 후 다시 시도해 주세요',
      'Could not delete the account. Please try again',
      'アカウントを削除できませんでした。少ししてからもう一度お試しください',
    ),
  };
  if (message == null) return;
  final deleted = outcome == AuthOutcome.success;
  showAppToast(
    context,
    message,
    icon: deleted ? Icons.person_remove_rounded : Icons.error_outline_rounded,
  );
}

Future<void> _signOut(BuildContext context, WidgetRef ref) async {
  // PRO는 계정에 묶여 있어, 로그아웃하면 컬렉션이 무료 한도로 줄어듭니다. 그때만 먼저 묻습니다.
  if (ref.read(proProvider).isPro) {
    final ok = await confirmDialog(
      context,
      title: tr('로그아웃할까요?', 'Sign out?', 'ログアウトしますか？'),
      action: tr('로그아웃', 'Sign out', 'ログアウト'),
      content: Text(
        tr(
          'PRO는 지금 계정에서만 쓸 수 있어요. 로그아웃하면 최근에 담은 본품 $kFreeCollectionLimit병과 샘플 $kFreeSampleLimit개까지 남고, '
              '같은 계정으로 다시 로그인하면 돌아와요. 일기는 휴대폰에 그대로 있어요.',
          'PRO works only with this account. If you sign out, your collection keeps up to $kFreeCollectionLimit '
              'full bottles and $kFreeSampleLimit samples you added last. The rest come back when you sign in to the same account. '
              'Your diary stays on this phone.',
          'PROはこのアカウントでのみ使えます。ログアウトすると最近追加したフルボトル$kFreeCollectionLimit本とサンプル$kFreeSampleLimit本までが残り、'
              '同じアカウントで再ログインすると元に戻ります。日記は端末に残ります。',
        ),
      ),
    );
    if (!ok || !context.mounted) return;
  }
  final result = await ref.read(authProvider.notifier).signOut();
  if (!context.mounted || result == AuthOutcome.canceled) return;
  final success = result == AuthOutcome.success;
  showAppToast(
    context,
    success
        ? tr('로그아웃했어요', 'Signed out', 'ログアウトしました')
        : tr(
            '로그아웃하지 못했어요. 다시 시도해 주세요',
            'Could not sign out. Please try again.',
            'ログアウトできませんでした。もう一度お試しください',
          ),
    icon: success ? Icons.logout_rounded : Icons.error_outline_rounded,
  );
}

/// 계정 카드. 로그인한 뒤에는 누르면 로그아웃·계정 삭제(양쪽 스토어 필수)를 고르는 창이 올라옵니다.
class _AccountCard extends ConsumerWidget {
  const _AccountCard();

  static String _signedInLabel(SocialProvider provider) => tr(
    '${provider.label} 계정으로 로그인했어요',
    'Signed in with ${provider.label}',
    '${provider.label}でログイン中',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final auth = ref.watch(authProvider);
    final ready = ref.watch(authReadyProvider);
    final provider = ready ? auth.account?.provider : null;
    final backend = ref.watch(authBackendProvider);
    final canSignIn =
        ready &&
        provider == null &&
        !kIsWeb &&
        SocialProvider.forLanguage(ref.watch(appLangProvider)).any(backend.supports);
    final subtitle = switch ((ready, provider)) {
      (false, _) => null,
      _ when kIsWeb => loginInAppMessage,
      (true, null) => tr(
        '일기는 로그인 없이도 저장돼요',
        'Your diary is saved without signing in',
        '日記はログインしなくても保存されます',
      ),
      _ => '${tr('로그아웃', 'Sign out', 'ログアウト')} · ${tr('계정 삭제', 'Delete account', 'アカウントを削除')}',
    };
    final busy = auth.busyProvider != null;
    final row = SettingsCardRow(
      leading: provider != null
          ? SocialProviderBadge(provider: provider)
          : CircleAvatar(
              radius: 20,
              backgroundColor: accent.withValues(alpha: 0.14),
              child: ready
                  ? Icon(Icons.person_outline_rounded, color: accent, size: 21)
                  : SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                    ),
            ),
      title: !ready
          ? tr('확인 중…', 'Checking…', '確認中…')
          : provider == null
          ? tr('로그인하지 않았어요', 'Not signed in', 'ログインしていません')
          : _signedInLabel(provider),
      details: [
        if (subtitle != null)
          Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: settingsMuted(theme))),
      ],
      chevron: provider != null,
      button: canSignIn
          ? FilledButton.tonal(
              onPressed: () {
                final nav = Navigator.of(context);
                nav.pop();
                nav.push(LoginScreen.route());
              },
              child: Text(tr('로그인', 'Sign in', 'ログイン')),
            )
          : null,
    );
    return SettingsCard(
      key: const Key('settings_account_card'),
      child: provider == null
          ? row
          : MergeSemantics(
              child: Semantics(
                button: true,
                child: InkWell(
                  onTap: busy ? null : () => _manage(context, ref, provider),
                  child: row,
                ),
              ),
            ),
    );
  }

  Future<void> _manage(BuildContext context, WidgetRef ref, SocialProvider provider) async {
    final delete = await showSettingsChoices<bool>(
      context,
      leading: SocialProviderBadge(provider: provider),
      title: _signedInLabel(provider),
      choices: [
        SettingsChoice(
          value: false,
          icon: Icons.logout_rounded,
          title: tr('로그아웃', 'Sign out', 'ログアウト'),
          subtitle: tr('일기는 이 휴대폰에 그대로 남아요', 'Your diary stays on this phone', '日記はこの端末に残ります'),
        ),
        SettingsChoice(
          value: true,
          icon: Icons.person_remove_outlined,
          title: tr('계정 삭제', 'Delete account', 'アカウントを削除'),
          subtitle: tr('되돌릴 수 없어요', 'This can’t be undone', '元に戻せません'),
          danger: true,
        ),
      ],
    );
    if (delete == null || !context.mounted) return;
    await (delete ? _confirmDeleteAccount(context, ref) : _signOut(context, ref));
  }
}

/// PRO 카드. 구독 중이면 다음 결제일과 구독 관리도 여기서 봅니다.
class _ProCard extends ConsumerWidget {
  const _ProCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final dark = theme.brightness == Brightness.dark;
    final pro = ref.watch(proProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: dark ? 0.24 : 0.14),
            const Color(0xFFD4A34A).withValues(alpha: dark ? 0.16 : 0.12),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.26)),
      ),
      child: SettingsCardRow(
        leading: Icon(
          pro.isPro ? Icons.workspace_premium_rounded : Icons.auto_awesome_rounded,
          color: accent,
          size: 24,
        ),
        title: pro.isPro && pro.plan != null ? 'AROMEMO PRO · ${pro.plan!.label}' : 'AROMEMO PRO',
        details: [
          Text(
            pro.isPro
                ? tr(
                    '무제한 컬렉션 · 전체 통계 · 레이어링 · 모든 결과 이용 중',
                    'All PRO features unlocked',
                    '無制限コレクション・全期間統計・レイヤリング・すべての結果を利用中',
                  )
                : tr('컬렉션과 통계를 제한 없이', 'Collection & stats without limits', 'コレクションも統計も制限なし'),
            style: theme.textTheme.bodySmall?.copyWith(color: settingsMuted(theme)),
          ),
          if (pro.isSubscription) ...[
            Text(_subscriptionDate(pro), style: theme.textTheme.bodySmall),
            const _ManageSubscription(),
          ],
        ],
        button: pro.isPro
            ? null
            : FilledButton.tonal(
                onPressed: () => showPaywallSheet(context),
                child: Text(tr('업그레이드', 'Upgrade', 'アップグレード')),
              ),
      ),
    );
  }
}

/// 마지막 파일 백업 날짜 표시 줄(설정의 '내 일기 지키기' 맨 위).
class _LastBackupRow extends ConsumerWidget {
  const _LastBackupRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(lastBackupAtProvider);
    final now = ref.watch(diaryClockProvider)();
    final value = last == null
        ? tr('아직 없어요', 'None yet', 'まだありません')
        : last.year == now.year
        ? formatMonthDay(last)
        : formatDateYear(last);
    return SettingsRow(
      key: const Key('settings_last_backup_row'),
      icon: Icons.history_rounded,
      title: tr('마지막 백업', 'Last backup', '最後のバックアップ'),
      value: value,
    );
  }
}

/// 앱 색 4가지를 한 줄에 보여 주고, 누르면 바로 바뀝니다.
class _PresetRow extends ConsumerWidget {
  const _PresetRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appPresetProvider);
    return SettingsRow(
      icon: Icons.palette_outlined,
      title: tr('앱 색', 'App color', 'アプリの色'),
      subtitle: current.mood,
      below: Padding(
        padding: const EdgeInsets.fromLTRB(14, 1, 14, 10),
        child: Row(
          children: [
            for (final (i, preset) in AppPreset.values.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _PresetSwatch(
                  preset: preset,
                  selected: preset == current,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(appPresetProvider.notifier).select(preset);
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PresetSwatch extends StatelessWidget {
  const _PresetSwatch({required this.preset, required this.selected, required this.onTap});

  final AppPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final palette = preset.palette(Brightness.light);
    return Semantics(
      button: true,
      selected: selected,
      label: tr('${preset.label} 컬러', '${preset.label} color', '${preset.label} カラー'),
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [palette.blobs[0], palette.blobs[1], palette.bgBottom],
                ),
                border: Border.all(
                  color: selected ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.12),
                  width: selected ? 2.4 : 1,
                ),
              ),
              // 네 색 모두 밝은 바탕이라, 어두운 화면에서도 밝은 화면의 강조색으로 표시합니다.
              child: selected
                  ? Icon(Icons.check_circle_rounded, size: 20, color: palette.accent)
                  : null,
            ),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                preset.label,
                maxLines: 1,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  color: selected ? accent : settingsMuted(theme),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsBody extends ConsumerStatefulWidget {
  const _SettingsBody({this.scrollToBackup = false});

  final bool scrollToBackup;

  @override
  ConsumerState<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends ConsumerState<_SettingsBody> {
  final _backupKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.scrollToBackup) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _backupKey.currentContext;
        if (!mounted || ctx == null) return;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.1,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avatar = ref.watch(avatarProvider);
    final lang = ref.watch(appLangProvider);
    final fileRows = diaryFileButtons(
      (data) => _restoreConfirmed(context, ProviderScope.containerOf(context, listen: false), data),
    );
    return SettingsFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _AccountCard(),
          const SizedBox(height: 10),
          const _ProCard(),
          const SizedBox(height: 20),
          SettingsGroup(
            title: tr('꾸미기', 'Personalize', 'カスタマイズ'),
            children: [
              SettingsRow(
                leading: SizedBox(
                  height: 34,
                  child: OverflowBox(
                    minWidth: 38,
                    maxWidth: 38,
                    minHeight: 38,
                    maxHeight: 38,
                    child: AvatarView(
                      avatar: avatar ?? const Avatar(),
                      viewport: AvatarViewport.head,
                    ),
                  ),
                ),
                title: tr('내 아바타', 'My avatar', 'マイアバター'),
                value: avatar == null ? tr('만들기', 'Create', '作成') : trData(avatar.nickname),
                onTap: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  nav.push(AvatarEditorScreen.route());
                },
              ),
              SettingsRow(
                key: const Key('settings_taste_card'),
                icon: Icons.style_outlined,
                title: TasteText.title,
                value: ref.watch(tasteCardProvider).isEmpty
                    ? tr('만들기', 'Create', '作成')
                    : tr('작성함', 'Saved', '入力済み'),
                onTap: () => _openTasteCard(context, ref),
              ),
              const _PresetRow(),
              SettingsRow(
                icon: Icons.translate_rounded,
                // 잘못 고른 언어에서도 찾을 수 있게 세 언어로 씁니다.
                title: _languageTitle,
                value: lang.label,
                onTap: () => _pickLanguage(context, ref),
              ),
            ],
          ),
          const NotificationSettingsGroup(),
          SettingsGroup(
            key: _backupKey,
            title: tr('내 일기 지키기', 'Keep your diary safe', '日記を守る'),
            note: !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
                ? tr(
                    '일기와 사진은 이 휴대폰에만 있고, iCloud 자동 백업에서 제외돼 있어요'
                        '(기본 앱 설정은 iOS 기기 백업에 포함될 수 있어요). '
                        '휴대폰을 바꾸기 전에 백업 파일을 꼭 만들어 주세요.',
                    'Your diary and photos stay only on this phone and are excluded from automatic iCloud '
                        'backup (basic app settings may still be included in iOS device backups). '
                        'Make a backup file before you change phones.',
                    '日記と写真はこの端末だけにあり、iCloudの自動バックアップから除外されています'
                        '（基本のアプリ設定はiOS端末バックアップに含まれる場合があります）。'
                        '機種変更の前に必ずバックアップファイルを作ってください。',
                  )
                : tr(
                    '일기와 사진은 이 휴대폰에만 있고, 자동 클라우드 백업은 꺼져 있어요. '
                        '휴대폰을 바꾸기 전에 백업 파일을 꼭 만들어 주세요.',
                    'Your diary and photos stay only on this phone, and automatic cloud backup is off. '
                        'Make a backup file before you change phones.',
                    '日記と写真はこの端末だけにあり、自動クラウドバックアップはオフです。'
                        '機種変更の前に必ずバックアップファイルを作ってください。',
                  ),
            children: [
              const _LastBackupRow(),
              ?fileRows,
              SettingsRow(
                icon: Icons.content_copy_rounded,
                title: _textBackupTitle,
                subtitle: tr('파일을 쓸 수 없을 때만 써요', 'Only when you can’t use a file', 'ファイルが使えないときだけ'),
                onTap: () => _textBackup(context, ref),
              ),
            ],
          ),
          SettingsGroup(
            title: tr('문제가 있을 때', 'If something’s wrong', '困ったとき'),
            children: [
              SettingsSwitchRow(
                icon: Icons.bolt_rounded,
                title: tr('화면 효과 줄이기', 'Reduce visual effects', '画面効果を減らす'),
                subtitle: tr(
                  '폰이 뜨겁거나 화면이 끊길 때 켜 보세요',
                  'Try this if your phone gets warm or stutters',
                  '本体が熱いときやカクつくときにお試しください',
                ),
                value: ref.watch(glassQualityProvider) == GlassQuality.minimal,
                onChanged: (on) => ref
                    .read(glassQualityProvider.notifier)
                    .select(on ? GlassQuality.minimal : GlassQuality.standard),
              ),
              const UsageSetting(),
              if (CrashReporting.supported && !ref.watch(under14Provider))
                CrashReportingSetting(reporting: CrashReporting.instance),
            ],
          ),
          SettingsGroup(
            title: tr('앱 정보', 'About', 'アプリ情報'),
            children: [
              SettingsRow(
                icon: Icons.article_outlined,
                title: tr('이용약관', 'Terms of Service', '利用規約'),
                onTap: () => openLegalLink(context, ref, LegalLinks.terms(lang)),
              ),
              SettingsRow(
                icon: Icons.shield_outlined,
                title: tr('개인정보처리방침', 'Privacy Policy', 'プライバシーポリシー'),
                onTap: () => openLegalLink(context, ref, LegalLinks.privacy(lang)),
              ),
              SettingsRow(
                icon: Icons.code_rounded,
                title: tr('오픈소스 라이선스', 'Open-source licenses', 'オープンソースライセンス'),
                onTap: () => showLicensePage(context: context, applicationName: 'AROMEMO'),
              ),
              SettingsRow(
                icon: Icons.info_outline_rounded,
                title: tr('버전', 'Version', 'バージョン'),
                value: appVersion,
              ),
            ],
          ),
          if (showSampleTools)
            SettingsGroup(
              title: tr('테스트 데이터', 'Test data', 'テストデータ'),
              children: [
                SettingsRow(
                  icon: Icons.auto_awesome_rounded,
                  title: tr('샘플 기록 넣기', 'Add sample logs', 'サンプル記録を追加'),
                  onTap: () {
                    ref.read(logsProvider.notifier).addDemoData();
                    showAppToast(context, tr('샘플 기록을 넣었어요', 'Added sample logs', 'サンプル記録を追加しました'));
                  },
                ),
                SettingsRow(
                  icon: Icons.delete_outline_rounded,
                  title: tr('모든 기록 지우기', 'Delete all logs', 'すべての記録を削除'),
                  color: theme.colorScheme.error,
                  onTap: () => _confirmClearAllLogs(context, ref),
                ),
              ],
            ),
          const BrandDisclaimer(padding: EdgeInsets.symmetric(horizontal: 6), compact: true),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              tr(
                'AROMEMO · 모든 향수병·노트·아바타 일러스트는 자체 제작 스튜디오 에셋을 사용합니다.',
                'AROMEMO · All bottle, note, and avatar illustrations are original in-house studio assets.',
                'AROMEMO · 香水ボトル・ノート・アバターのイラストはすべて自社制作のアセットを使用しています。',
              ),
              style: theme.textTheme.labelSmall?.copyWith(
                color: settingsMuted(theme),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _languageTitle = '언어 · Language · 言語';

  static String get _textBackupTitle => tr('글자로 옮기기', 'Move as text', '文字で移す');

  static Future<void> _openTasteCard(BuildContext context, WidgetRef ref) async {
    if (ref.read(tasteCardProvider).isEmpty) {
      final nav = Navigator.of(context);
      nav.pop();
      nav.push(TasteSurveyScreen.route());
      return;
    }
    final clear = await showSettingsChoices<bool>(
      context,
      title: TasteText.title,
      choices: [
        SettingsChoice(value: false, icon: Icons.edit_outlined, title: TasteText.edit),
        SettingsChoice(
          value: true,
          icon: Icons.delete_outline_rounded,
          title: TasteText.clear,
          danger: true,
        ),
      ],
    );
    if (clear == null || !context.mounted) return;
    if (!clear) {
      final nav = Navigator.of(context);
      nav.pop();
      nav.push(TasteSurveyScreen.route());
      return;
    }
    final ok = await confirmDialog(
      context,
      title: tr('취향 카드 답을 모두 지울까요?', 'Clear all taste card answers?', '好みカードの答えをすべて消しますか？'),
      action: tr('지우기', 'Clear', '消す'),
      danger: true,
      content: Text(
        tr(
          '취향 카드에 적어 둔 답만 지워져요. 일기 기록과 캐릭터는 그대로 남아요.',
          'Only your taste card answers will be cleared. Your diary logs and characters stay.',
          '好みカードの答えだけが消えます。日記の記録やキャラはそのまま残ります。',
        ),
      ),
    );
    if (!ok || !context.mounted) return;
    final cleared = await ref.read(tasteCardProvider.notifier).clear();
    if (!context.mounted) return;
    showAppToast(
      context,
      cleared
          ? tr('취향 카드 답을 지웠어요', 'Taste card cleared', '好みカードの答えを消しました')
          : tr(
              '지우지 못했어요. 다시 시도해 주세요',
              "Couldn't clear. Please try again.",
              '消せませんでした。もう一度お試しください。',
            ),
      icon: cleared ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
    );
  }

  static Future<void> _pickLanguage(BuildContext context, WidgetRef ref) async {
    final current = ref.read(appLangProvider);
    final picked = await showSettingsChoices<AppLang>(
      context,
      title: _languageTitle,
      choices: [
        for (final lang in AppLang.values)
          SettingsChoice(
            value: lang,
            icon: Icons.translate_rounded,
            title: lang.label,
            selected: lang == current,
          ),
      ],
    );
    if (picked == null || picked == current || !context.mounted) return;
    HapticFeedback.selectionClick();
    ref.read(appLangProvider.notifier).select(picked);
  }

  /// 파일을 쓸 수 없을 때의 다른 길: 일기를 글자로 복사하거나, 복사해 온 글자로 되돌립니다.
  Future<void> _textBackup(BuildContext context, WidgetRef ref) async {
    final copy = await showSettingsChoices<bool>(
      context,
      title: _textBackupTitle,
      note: tr(
        '일기를 글자로 복사해 새 휴대폰에 붙여 넣는 방법이에요. 비밀번호로 잠기지 않고 사진이 빠질 수 있으니, '
            '되도록 백업 파일을 써 주세요.',
        'Copy your diary as text and paste it on your new phone. It isn’t locked with a password and '
            'photos may be left out, so use a backup file whenever you can.',
        '日記を文字でコピーして新しい端末に貼り付ける方法です。パスワードで保護されず、写真が含まれない場合があるので、'
            'できるだけバックアップファイルを使ってください。',
      ),
      choices: [
        SettingsChoice(
          value: true,
          icon: Icons.content_copy_rounded,
          title: tr('일기를 글자로 복사하기', 'Copy the diary as text', '日記を文字でコピー'),
          subtitle: tr('지금 쓰는 휴대폰에서', 'On the phone you use now', '今の端末で'),
        ),
        SettingsChoice(
          value: false,
          icon: Icons.content_paste_rounded,
          title: _pasteTitle,
          subtitle: tr('새 휴대폰에서', 'On your new phone', '新しい端末で'),
        ),
      ],
    );
    if (copy == null || !context.mounted) return;
    if (!copy && ref.read(diaryStoreProvider).isFallback) {
      showAppToast(
        context,
        tr(
          '앱을 완전히 닫았다가 다시 연 뒤 불러올 수 있어요',
          'Close the app fully and open it again to restore',
          'アプリを完全に閉じて開き直すと復元できます',
        ),
        icon: Icons.info_outline_rounded,
      );
      return;
    }
    await (copy ? _copyAsText(context, ref) : _showRestoreDialog(context, ref));
  }

  static String get _pasteTitle => tr('복사한 글자 붙여 넣기', 'Paste the copied text', 'コピーした文字を貼り付け');

  Future<void> _copyAsText(BuildContext context, WidgetRef ref) async {
    final store = ref.read(diaryStoreProvider);
    final copied = await copyBackupToClipboard(ref.read(sharedPreferencesProvider), store: store);
    if (!context.mounted) return;
    if (copied == null) {
      showAppToast(
        context,
        tr(
          '일기를 복사하지 못했어요. 잠시 후 다시 시도해 주세요',
          "Couldn't copy the diary. Please try again in a moment",
          '日記をコピーできませんでした。少ししてからもう一度お試しください',
        ),
        icon: Icons.error_outline_rounded,
      );
      return;
    }
    final b = copied.data;
    final unread = store.unreadableLogCount;
    final summary = [
      tr(
        '기록 ${b.logs.length}건 · 컬렉션 ${b.collection.length}종',
        '${enCount(b.logs.length, 'log')} · ${enCount(b.collection.length, 'perfume')}',
        '記録${b.logs.length}件 · コレクション${b.collection.length}種',
      ),
      if (unread > 0)
        tr(
          '읽지 못한 기록 $unread건 제외',
          '${enCount(unread, 'unreadable log')} left out',
          '読み取れない記録$unread件を除外',
        ),
    ].join(' · ');
    showAppToast(
      context,
      copied.photosIncluded
          ? tr('일기를 복사했어요 ($summary)', 'Copied the diary ($summary)', '日記をコピーしました（$summary）')
          : tr(
              '사진을 빼고 일기를 복사했어요 ($summary)',
              'Copied the diary without photos ($summary)',
              '写真を除いて日記をコピーしました（$summary）',
            ),
      icon: Icons.copy_all_rounded,
    );
  }

  Future<void> _confirmClearAllLogs(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDialog(
      context,
      title: tr('모든 기록을 지울까요?', 'Delete all logs?', 'すべての記録を削除しますか？'),
      action: tr('지우기', 'Delete', '削除'),
      danger: true,
      content: Text(
        tr(
          '이 기기의 모든 분사 기록과 첨부 사진이 지워져요. 되돌릴 수 없어요.',
          'All spray logs and attached photos on this device will be permanently deleted.',
          'この端末のすべてのスプレー記録と添付写真が削除されます。元に戻せません。',
        ),
      ),
    );
    if (!ok || !context.mounted) return;
    ref.read(logsProvider.notifier).clear();
    showAppToast(
      context,
      tr('모든 기록을 지웠어요', 'Deleted all logs', 'すべての記録を削除しました'),
      icon: Icons.delete_outline_rounded,
    );
  }

  Future<void> _showRestoreDialog(BuildContext context, WidgetRef ref) async {
    // 복원(비동기) 중에 시트가 닫혀도 화면 상태를 새로 읽을 수 있게 미리 잡아 둡니다.
    final container = ProviderScope.containerOf(context, listen: false);
    String? errorText;
    DiaryBackupData? parsed;
    var pastedChars = 0;

    final pasted = await showDialog<DiaryBackupData>(
      context: context,
      builder: (dialogContext) {
        // 입력 컨트롤러는 대화상자가 가지고 있다가 화면에서 사라질 때 정리합니다
        // (닫힌 직후 정리하면 닫히는 동안 키보드가 내려가며 다시 그려질 때 오류가 납니다).
        return _OwnedTextController(
          builder: (controller) => StatefulBuilder(
            builder: (context, setState) {
              final theme = Theme.of(context);
              void validate(String value) {
                if (value.trim().isEmpty) {
                  setState(() {
                    parsed = null;
                    errorText = null;
                  });
                  return;
                }
                try {
                  final data = DiaryBackupData.parse(value);
                  setState(() {
                    parsed = data;
                    errorText = null;
                  });
                } on FormatException catch (e) {
                  setState(() {
                    parsed = null;
                    errorText = e.message;
                  });
                }
              }

              return AlertDialog(
                scrollable: true,
                title: Text(_pasteTitle),
                content: SizedBox(
                  width: 340,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(
                          '전에 쓰던 휴대폰에서 복사한 글자를 붙여 넣으면 일기·컬렉션·아바타가 돌아와요. '
                              '지금 이 휴대폰에 있는 기록과 컬렉션은 그 내용으로 바뀌어요.',
                          'Paste the text you copied on your old phone to bring back your diary, collection and avatar. '
                              'The logs and collection on this phone now will be replaced.',
                          '前の端末でコピーした文字を貼り付けると、日記・コレクション・アバターが戻ります。'
                              'この端末の今の記録とコレクションはその内容に置き換わります。',
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: controller,
                        maxLines: 5,
                        onChanged: (value) {
                          pastedChars = 0;
                          validate(value);
                        },
                        decoration: InputDecoration(
                          hintText: tr('복사한 글자', 'Copied text', 'コピーした文字'),
                          border: const OutlineInputBorder(),
                          errorText: errorText,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () async {
                            final ClipboardData? clip;
                            try {
                              clip = await Clipboard.getData(Clipboard.kTextPlain);
                            } catch (_) {
                              if (!context.mounted) return;
                              controller.clear();
                              setState(() {
                                parsed = null;
                                pastedChars = 0;
                                errorText = tr(
                                  '복사한 글자를 읽지 못했어요.',
                                  'Could not read the copied text.',
                                  'コピーした文字を読み取れませんでした。',
                                );
                              });
                              return;
                            }
                            if (!context.mounted) return;
                            final text = clip?.text ?? '';
                            // 사진이 든 백업은 수십만 자라, 입력칸에 그대로 넣으면 그리는 데만
                            // 몇 초씩 멈춥니다. 큰 백업은 칸에 넣지 않고 바로 확인만 합니다.
                            final large = text.length > _inlinePasteLimit;
                            controller.text = large ? '' : text;
                            pastedChars = large ? text.length : 0;
                            validate(text);
                          },
                          icon: const Icon(Icons.content_paste_rounded, size: 16),
                          label: Text(tr('붙여 넣기', 'Paste', '貼り付け')),
                        ),
                      ),
                      if (pastedChars > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            tr(
                              '복사한 글자(${(pastedChars / 1024).ceil()}KB)를 불러왔어요.',
                              'Loaded the copied text (${(pastedChars / 1024).ceil()}KB).',
                              'コピーした文字（${(pastedChars / 1024).ceil()}KB）を読み込みました。',
                            ),
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      if (parsed != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _pastedSummary(parsed!),
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: Text(tr('취소', 'Cancel', 'キャンセル')),
                  ),
                  FilledButton(
                    onPressed: parsed == null
                        ? null
                        : () => Navigator.of(dialogContext).pop(parsed),
                    child: Text(tr('다음', 'Next', '次へ')),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
    if (pasted == null || !context.mounted) return;
    final confirmed = await confirmRestore(
      context,
      backup: pasted,
      current: container.read(logsProvider),
      summary: _pastedSummary(pasted),
    );
    if (!confirmed || !context.mounted) return;
    await _restoreConfirmed(context, container, pasted);
  }

  static String _pastedSummary(DiaryBackupData backup) => tr(
    '복원 예정: 기록 ${backup.logs.length}건 · '
        '컬렉션 ${backup.collection.length}종'
        '${backup.avatar != null ? ' · 아바타 포함' : ''}'
        '${backup.excludedPhotoCount > 0 ? ' · 사진 ${backup.excludedPhotoCount}장 제외' : ''}'
        '${backup.skippedItemCount > 0 ? ' · 항목 ${backup.skippedItemCount}건 제외' : ''}',
    'Will restore: ${enCount(backup.logs.length, 'log')} · '
        '${enCount(backup.collection.length, 'perfume')}'
        '${backup.avatar != null ? ' · avatar included' : ''}'
        '${backup.excludedPhotoCount > 0 ? ' · ${enCount(backup.excludedPhotoCount, 'photo')} excluded' : ''}'
        '${backup.skippedItemCount > 0 ? ' · ${enCount(backup.skippedItemCount, 'malformed item')} skipped' : ''}',
    '復元予定：記録${backup.logs.length}件 · '
        'コレクション${backup.collection.length}種'
        '${backup.avatar != null ? ' · アバターを含む' : ''}'
        '${backup.excludedPhotoCount > 0 ? ' · 写真${backup.excludedPhotoCount}枚を除外' : ''}'
        '${backup.skippedItemCount > 0 ? ' · 不正な項目${backup.skippedItemCount}件を除外' : ''}',
  );

  Future<void> _restoreConfirmed(
    BuildContext context,
    ProviderContainer container,
    DiaryBackupData confirmed,
  ) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final preferenceErrors = <String>{};
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (progressContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 18),
              Expanded(child: Text(tr('백업을 복원하고 있어요…', 'Restoring backup…', 'バックアップを復元しています…'))),
            ],
          ),
        ),
      ),
    );
    try {
      await restoreDiary(container, confirmed, onPreferenceSaveError: preferenceErrors.add);
    } catch (_) {
      if (navigator.canPop()) navigator.pop();
      if (!context.mounted) return;
      showAppToast(
        context,
        tr(
          '백업을 저장하지 못했어요. 저장 공간을 확인한 뒤 다시 시도해 주세요',
          "Couldn't save the restored backup. Check storage space and try again",
          'バックアップを保存できませんでした。空き容量を確認してもう一度お試しください',
        ),
        icon: Icons.error_outline_rounded,
      );
      return;
    }
    if (navigator.canPop()) navigator.pop();
    if (!context.mounted) return;
    HapticFeedback.mediumImpact();
    final failedSettings = [
      if (preferenceErrors.contains('avatar')) tr('아바타', 'avatar', 'アバター'),
      if (preferenceErrors.contains('theme')) tr('컬러 테마', 'color theme', 'テーマ'),
    ].join(', ');
    showAppToast(
      context,
      preferenceErrors.isEmpty
          ? tr(
              '기록 ${confirmed.logs.length}건 · 컬렉션 ${confirmed.collection.length}종을 복원했어요',
              'Restored ${enCount(confirmed.logs.length, 'log')} · ${enCount(confirmed.collection.length, 'perfume')}',
              '記録${confirmed.logs.length}件 · コレクション${confirmed.collection.length}種を復元しました',
            )
          : tr(
              '다이어리는 복원했지만 $failedSettings 설정을 저장하지 못했어요.',
              'The diary was restored, but the $failedSettings setting could not be saved.',
              '日記は復元しましたが、$failedSettingsの設定を保存できませんでした。',
            ),
      icon: preferenceErrors.isEmpty ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
    );
  }
}

/// 대화상자 안에서 쓰는 입력 컨트롤러를 만들고, 대화상자가 화면에서 완전히 사라질 때 정리합니다.
class _OwnedTextController extends StatefulWidget {
  const _OwnedTextController({required this.builder});

  final Widget Function(TextEditingController controller) builder;

  @override
  State<_OwnedTextController> createState() => _OwnedTextControllerState();
}

class _OwnedTextControllerState extends State<_OwnedTextController> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_controller);
}
