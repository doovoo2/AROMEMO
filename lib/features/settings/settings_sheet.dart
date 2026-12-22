import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/auth/auth_backend.dart';
import '../../core/billing/subscription_links.dart';
import '../../core/crash_reporting.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../data/avatar.dart';
import '../../data/backup_service.dart';
import '../../data/pro_membership.dart';
import '../../state/ads_controller.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/avatar_painter.dart';
import '../../widgets/brand_disclaimer.dart';
import '../../widgets/glass_sheet_style.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/pill_toggle.dart';
import '../../widgets/surface_card.dart';
import '../auth/login_screen.dart';
import '../auth/social_brand_logo.dart';
import '../avatar/avatar_editor_screen.dart';
import 'crash_reporting_setting.dart';
import 'diary_file_buttons_stub.dart' if (dart.library.io) 'diary_file_buttons.dart';
import 'restore_notice.dart';

/// 설정 시트: 글래스 품질 비교(Phase 0 성능 검증용)와 테스트 데이터.
Future<void> showSettingsSheet(BuildContext context) {
  return GlassModalSheet.show<void>(
    context: context,
    initialState: GlassSheetState.half,
    detents: const {GlassSheetDetent.medium, GlassSheetDetent.large},
    barrierColor: appSheetBarrier(context),
    settings: appSheetGlass(context),
    quality: appSheetQuality(context),
    // 시트가 움직이는 동안 안의 글자·그림자를 다시 그리지 않게 따로 떼어 둡니다.
    builder: (_) => const RepaintBoundary(child: _SettingsBody()),
  );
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
  final theme = Theme.of(context);
  final disconnectLine = switch (account.provider) {
    SocialProvider.kakao => tr(
      '· 카카오 계정과 Aromemo의 연결도 함께 끊어요.\n',
      '· Your Kakao account will also be disconnected from Aromemo.\n',
      '· KakaoアカウントとAromemoの連携もあわせて解除されます。\n',
    ),
    SocialProvider.line => tr(
      '· LINE 계정과 Aromemo의 연결(권한)도 함께 해제해요.\n',
      '· Your LINE account connection (permissions) with Aromemo will also be revoked.\n',
      '· LINEアカウントとAromemoの連携（権限）もあわせて解除されます。\n',
    ),
    SocialProvider.google => tr(
      '· Google 계정과 Aromemo의 연결도 함께 끊어요.\n',
      '· Your Google account will also be disconnected from Aromemo.\n',
      '· GoogleアカウントとAromemoの連携もあわせて解除されます。\n',
    ),
    SocialProvider.apple => tr(
      '· Apple 계정과 Aromemo의 연결도 함께 끊어요.\n',
      '· Your Apple account will also be disconnected from Aromemo.\n',
      '· AppleアカウントとAromemoの連携もあわせて解除されます。\n',
    ),
    SocialProvider.naver => tr(
      '· 네이버 계정과 Aromemo의 연결도 함께 끊어요.\n',
      '· Your Naver account will also be disconnected from Aromemo.\n',
      '· NaverアカウントとAromemoの連携もあわせて解除されます。\n',
    ),
  };
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('계정을 삭제할까요?', 'Delete your account?', 'アカウントを削除しますか？')),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr(
              'Aromemo 계정을 삭제하려면 같은 계정으로 다시 로그인해 주세요.\n\n'
                  '$disconnectLine'
                  '· 이 기기의 기록·사진·컬렉션은 그대로 남아요.\n'
                  '· 구독 중이라면 계정을 삭제해도 결제는 멈추지 않아요. '
                  'Google Play·App Store의 구독 관리에서 따로 해지해 주세요.\n\n'
                  '삭제한 계정은 되돌릴 수 없어요.',
              'Sign in again with the same account to delete your Aromemo account.\n\n'
                  '$disconnectLine'
                  '· Your logs, photos and collection will stay on this device.\n'
                  '· An active subscription keeps billing after the account is deleted. '
                  'Cancel it in Google Play or App Store subscriptions.\n\n'
                  'A deleted account cannot be restored.',
              'Aromemoアカウントを削除するには、同じアカウントでもう一度ログインしてください。\n\n'
                  '$disconnectLine'
                  '· この端末の記録・写真・コレクションは残ります。\n'
                  '· 定期購入中の場合、アカウントを削除しても請求は止まりません。'
                  'Google Play・App Storeの定期購入の管理から別途解約してください。\n\n'
                  '削除したアカウントは元に戻せません。',
            ),
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
          const _ManageSubscription(),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(tr('취소', 'Cancel', 'キャンセル')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(tr('계정 삭제', 'Delete account', 'アカウントを削除')),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted || ref.read(authProvider).account != account) return;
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(tr('로그아웃할까요?', 'Sign out?', 'ログアウトしますか？')),
        content: Text(
          tr(
            'PRO는 지금 계정에서만 쓸 수 있어요. 로그아웃하면 컬렉션에는 최근에 담은 $kFreeCollectionLimit개만 남고, '
                '같은 계정으로 다시 로그인하면 돌아와요. 일기는 휴대폰에 그대로 있어요.',
            'PRO works only with this account. If you sign out, your collection keeps the $kFreeCollectionLimit '
                'perfumes you added last. The rest come back when you sign in to the same account. '
                'Your diary stays on this phone.',
            'PROはこのアカウントでのみ使えます。ログアウトするとコレクションは最後に追加した$kFreeCollectionLimit本だけになり、'
                '同じアカウントで再ログインすると元に戻ります。日記は端末に残ります。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('취소', 'Cancel', 'キャンセル')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('로그아웃', 'Sign out', 'ログアウト')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
  }
  final result = await ref.read(authProvider.notifier).signOut();
  if (!context.mounted || result == AuthOutcome.canceled) return;
  final success = result == AuthOutcome.success;
  showAppToast(
    context,
    success
        ? tr('로그아웃했어요', 'Signed out', 'サインアウトしました')
        : tr(
            '로그아웃하지 못했어요. 다시 시도해 주세요',
            'Could not sign out. Please try again.',
            'ログアウトできませんでした。もう一度お試しください',
          ),
    icon: success ? Icons.logout_rounded : Icons.error_outline_rounded,
  );
}

class _SettingsBody extends ConsumerWidget {
  const _SettingsBody();

  /// 전환 버튼의 보이는 크기(40)는 그대로 두고 위아래로 더 눌리는 여백.
  static const _toggleTap = EdgeInsets.symmetric(vertical: 4);

  static const _options = <GlassQuality>[GlassQuality.standard, GlassQuality.minimal];
  static List<String> get _labels => [tr('표준', 'Standard', '標準'), tr('최소', 'Minimal', '最小')];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final quality = ref.watch(glassQualityProvider);
    final avatar = ref.watch(avatarProvider);
    final lang = ref.watch(appLangProvider);
    final pro = ref.watch(proProvider);
    final ads = ref.watch(adsProvider);
    final auth = ref.watch(authProvider);
    final authReady = ref.watch(authReadyProvider);
    final provider = authReady ? auth.account?.provider : null;
    final backend = ref.watch(authBackendProvider);
    final canSignIn =
        authReady && !kIsWeb && SocialProvider.forLanguage(lang).any(backend.supports);
    final busy = auth.busyProvider != null;
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.72);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('설정', 'Settings', '設定'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 14),
          // 계정 & 소셜 로그인 카드
          SurfaceCard(
            key: const Key('settings_account_card'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                if (!authReady)
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: accent.withValues(alpha: 0.14),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                    ),
                  )
                else if (provider != null)
                  SocialProviderBadge(provider: provider)
                else
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: accent.withValues(alpha: 0.14),
                    child: Icon(Icons.person_outline_rounded, color: accent, size: 20),
                  ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        !authReady
                            ? tr('확인 중…', 'Checking…', '確認中…')
                            : provider == null
                            ? tr('게스트 모드', 'Guest Mode', 'ゲストモード')
                            : tr(
                                '${provider.label} 계정으로 로그인됨',
                                'Signed in with ${provider.label}',
                                '${provider.label}でログイン中',
                              ),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (authReady && kIsWeb)
                        Text(
                          loginInAppMessage,
                          style: theme.textTheme.bodySmall?.copyWith(color: muted, fontSize: 11.5),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (authReady && auth.isSignedIn)
                  TextButton(
                    onPressed: busy ? null : () => _signOut(context, ref),
                    child: Text(tr('로그아웃', 'Sign out', 'ログアウト')),
                  )
                else if (canSignIn)
                  FilledButton.tonal(
                    onPressed: () {
                      final nav = Navigator.of(context);
                      nav.pop();
                      nav.push(LoginScreen.route());
                    },
                    child: Text(tr('로그인', 'Sign in', 'ログイン')),
                  ),
              ],
            ),
          ),
          // 계정 삭제(양쪽 스토어 필수). 인증 연결이 끝나고 로그인한 계정이 있을 때만 보입니다.
          if (authReady && auth.isSignedIn)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: busy ? null : () => _confirmDeleteAccount(context, ref),
                child: Text(tr('계정 삭제', 'Delete account', 'アカウントを削除')),
              ),
            ),
          const SizedBox(height: 12),
          // Aromemo PRO 멤버십 카드
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: theme.brightness == Brightness.dark ? 0.24 : 0.12),
                  const Color(0xFFD4A34A)
                      .withValues(alpha: theme.brightness == Brightness.dark ? 0.16 : 0.08),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.26)),
            ),
            child: Row(
              children: [
                Icon(
                  pro.isPro ? Icons.workspace_premium_rounded : Icons.auto_awesome_rounded,
                  color: accent,
                  size: 24,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pro.isPro && pro.plan != null
                            ? 'AROMEMO PRO · ${pro.plan!.label}'
                            : 'AROMEMO PRO',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        pro.isPro
                            ? tr(
                                '광고 제거 · 무제한 컬렉션 · 레이어링 · 전체 통계 이용 중',
                                'All PRO features unlocked',
                                '広告非表示・無制限コレクション・レイヤリング・全期間統計を利用中',
                              )
                            : tr(
                                '광고 없이 모든 기능을 이용해 보세요.',
                                'Unlock all features without ads.',
                                '広告なしですべての機能を使えます。',
                              ),
                        style: theme.textTheme.bodySmall?.copyWith(color: muted, fontSize: 11.5),
                      ),
                      if (pro.isSubscription) ...[
                        Text(_subscriptionDate(pro), style: theme.textTheme.bodySmall),
                        const _ManageSubscription(),
                      ],
                    ],
                  ),
                ),
                if (!pro.isPro) ...[
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: () => showPaywallSheet(context),
                    child: Text(tr('업그레이드', 'Upgrade', 'アップグレード')),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: AvatarView(avatar: avatar ?? const Avatar(), viewport: AvatarViewport.head),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      avatar == null
                          ? tr(
                              '아바타를 아직 만들지 않았어요',
                              "You haven't made an avatar yet",
                              'まだアバターを作成していません',
                            )
                          : tr(
                              '${trData(avatar.nickname)}의 아바타',
                              '${enOwner(avatar.nickname)} avatar',
                              '${trData(avatar.nickname)}のアバター',
                            ),
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      tr(
                        '뿌리기 기록의 인체 맵에 쓰여요',
                        'Used on the body map when you log sprays',
                        'スプレー記録のボディマップに使われます',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
              FilledButton.tonal(
                onPressed: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  nav.push(AvatarEditorScreen.route());
                },
                child: Text(avatar == null ? tr('만들기', 'Create', '作成') : tr('편집', 'Edit', '編集')),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // 잘못 고른 언어에서도 찾을 수 있게 세 언어로 씁니다.
          const Text(
            '언어 · Language · 言語',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          PillToggle(
            labels: [for (final l in AppLang.values) l.label],
            index: AppLang.values.indexOf(lang),
            width: double.infinity,
            tapPadding: _toggleTap,
            onChanged: (i) {
              HapticFeedback.selectionClick();
              ref.read(appLangProvider.notifier).select(AppLang.values[i]);
            },
          ),
          const SizedBox(height: 20),
          Text(
            tr('앱 컬러', 'App color', 'アプリカラー'),
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            tr(
              '향조에서 이름을 딴 4가지 분위기예요.',
              'Four moods named after scent families.',
              '香調から名付けた4つのテーマカラーです。',
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 12),
          const _PresetPicker(),
          const SizedBox(height: 24),
          Text(
            tr('글래스 효과 품질', 'Glass effect quality', 'グラス効果の品質'),
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            tr(
              '폰이 따뜻해지거나 끊기면 최소로 바꿔 보세요. 열린 창은 다시 열면 바뀌어요.',
              'If your phone gets warm or stutters, try Minimal. Reopen a sheet to see the change.',
              '本体が温かくなったりカクついたりするときは「最小」をお試しください。シートは開き直すと変わります。',
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 8),
          PillToggle(
            labels: _labels,
            index: _options.indexOf(quality),
            width: double.infinity,
            tapPadding: _toggleTap,
            onChanged: (i) {
              HapticFeedback.selectionClick();
              ref.read(glassQualityProvider.notifier).select(_options[i]);
            },
          ),
          const SizedBox(height: 20),
          Text(
            tr('다이어리 백업 · 복원', 'Diary backup · Restore', 'ダイアリーのバックアップ・復元'),
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
                ? tr(
                    '개인정보 보호를 위해 기록과 사진은 iCloud 자동 백업에서 제외돼 있어요'
                        '(기본 앱 설정은 iOS 기기 백업에 포함될 수 있어요). '
                        '휴대폰을 바꿀 때는 아래에서 파일로 저장해 옮겨 주세요.',
                    'Your logs and photos are excluded from automatic iCloud backup to protect your privacy '
                        '(basic app settings may still be included in iOS device backups). '
                        'When you change phones, save a file below to move everything over.',
                    'プライバシー保護のため、記録と写真はiCloudの自動バックアップから除外されています'
                        '（基本のアプリ設定はiOS端末バックアップに含まれる場合があります）。'
                        '機種変更時は、下からファイルに保存して移行してください。',
                  )
                : tr(
                    '개인정보 보호를 위해 기록과 사진의 자동 클라우드 백업은 꺼져 있어요. '
                        '기기 변경 시 기록·컬렉션·아바타를 백업해 옮길 수 있어요.',
                    'Automatic cloud backup of your logs and photos is off to protect your privacy. '
                        'When you change phones, back up your logs, collection, and avatar to move them over.',
                    'プライバシー保護のため、記録と写真の自動クラウドバックアップはオフです。'
                        '機種変更時は記録・コレクション・アバターをバックアップして移行できます。',
                  ),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 10),
          diaryFileButtons(
            (data) =>
                _restoreConfirmed(context, ProviderScope.containerOf(context, listen: false), data),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () async {
                  HapticFeedback.selectionClick();
                  final store = ref.read(diaryStoreProvider);
                  final copied = await copyBackupToClipboard(
                    ref.read(sharedPreferencesProvider),
                    store: store,
                  );
                  if (!context.mounted) return;
                  if (copied == null) {
                    showAppToast(
                      context,
                      tr(
                        '백업을 복사하지 못했어요. 잠시 후 다시 시도해 주세요',
                        "Couldn't copy the backup. Please try again in a moment",
                        'バックアップをコピーできませんでした。少ししてからもう一度お試しください',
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
                        ? tr(
                            '$summary 백업을 복사했어요',
                            'Copied the backup ($summary)',
                            'バックアップをコピーしました（$summary）',
                          )
                        : tr(
                            '사진을 제외하고 백업을 복사했어요 ($summary)',
                            'Copied the backup without photos ($summary)',
                            '写真を除いてバックアップをコピーしました（$summary）',
                          ),
                    icon: Icons.copy_all_rounded,
                  );
                },
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: Text(tr('백업 JSON 복사', 'Copy backup JSON', 'バックアップJSONをコピー')),
              ),
              OutlinedButton.icon(
                onPressed: () => _showRestoreDialog(context, ref),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(tr('백업 불러오기', 'Load a backup', 'バックアップを復元')),
              ),
            ],
          ),
          if (CrashReporting.supported) ...[
            const SizedBox(height: 20),
            CrashReportingSetting(reporting: CrashReporting.instance),
          ],
          if (showSampleTools) ...[
            const SizedBox(height: 24),
            Text(
              tr('테스트 데이터', 'Test data', 'テストデータ'),
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () {
                    ref.read(logsProvider.notifier).addDemoData();
                    showAppToast(context, tr('샘플 기록을 넣었어요', 'Added sample logs', 'サンプル記録を追加しました'));
                  },
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(tr('샘플 기록 넣기', 'Add sample logs', 'サンプル記録を追加')),
                ),
                OutlinedButton.icon(
                  onPressed: () => _confirmClearAllLogs(context, ref),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: Text(tr('모든 기록 지우기', 'Delete all logs', 'すべての記録を削除')),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (!pro.isPro && ads.privacyOptionsRequired)
            TextButton.icon(
              key: const ValueKey('settings_ad_privacy_options'),
              onPressed: () => ref.read(adsProvider.notifier).showPrivacyOptionsForm(),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              icon: const Icon(Icons.privacy_tip_outlined, size: 18),
              label: Text(tr('광고 개인정보 설정', 'Ad privacy settings', '広告のプライバシー設定')),
            ),
          TextButton.icon(
            onPressed: () => showLicensePage(context: context, applicationName: 'AROMEMO'),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            icon: const Icon(Icons.description_outlined, size: 18),
            label: Text(tr('오픈소스 라이선스', 'Open-source licenses', 'オープンソースライセンス')),
          ),
          const SizedBox(height: 6),
          const BrandDisclaimer(padding: EdgeInsets.zero),
          const SizedBox(height: 8),
          Text(
            tr(
              'AROMEMO · 모든 향수병·노트·아바타 일러스트는 자체 제작 스튜디오 에셋을 사용합니다.',
              'AROMEMO · All bottle, note, and avatar illustrations are original in-house studio assets.',
              'AROMEMO · 香水ボトル・ノート・アバターのイラストはすべて自社制作のアセットを使用しています。',
            ),
            style: theme.textTheme.labelSmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClearAllLogs(BuildContext context, WidgetRef ref) async {
    final theme = Theme.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('모든 기록을 지울까요?', 'Delete all logs?', 'すべての記録を削除しますか？')),
        content: Text(
          tr(
            '이 기기의 모든 분사 기록과 첨부 사진이 지워져요. 되돌릴 수 없어요.',
            'All spray logs and attached photos on this device will be permanently deleted.',
            'この端末のすべての噴射記録と添付写真が削除されます。元に戻せません。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('취소', 'Cancel', 'キャンセル')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('지우기', 'Delete', '削除')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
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
                title: Text(tr('백업 데이터 불러오기', 'Load backup data', 'バックアップデータを復元')),
                content: SizedBox(
                  width: 340,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(
                          '복사해 둔 백업 JSON을 붙여넣으면 현재 기기의 기록·컬렉션·아바타가 복원돼요. '
                              '지금 이 기기에 있는 기록·컬렉션은 백업 내용으로 바뀌어요.',
                          "Paste a backup JSON you copied to restore this phone's logs, collection and avatar. "
                              "The logs and collection on this phone now will be replaced by the backup.",
                          'コピーしたバックアップJSONを貼り付けると、この端末の記録・コレクション・アバターが復元されます。'
                              '現在の記録とコレクションはバックアップの内容に置き換わります。',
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
                          hintText: '{"schema":"fragrance_diary_backup", ...}',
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
                                  '클립보드를 읽지 못했어요.',
                                  'Could not read the clipboard.',
                                  'クリップボードを読み取れませんでした。',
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
                          label: Text(tr('클립보드 붙여넣기', 'Paste from clipboard', 'クリップボードから貼り付け')),
                        ),
                      ),
                      if (pastedChars > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            tr(
                              '클립보드의 백업(${(pastedChars / 1024).ceil()}KB)을 불러왔어요.',
                              'Loaded the backup from the clipboard (${(pastedChars / 1024).ceil()}KB).',
                              'クリップボードのバックアップ（${(pastedChars / 1024).ceil()}KB）を読み込みました。',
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
      await confirmed.restoreTo(
        container.read(diaryStoreProvider),
        container.read(sharedPreferencesProvider),
        onPreferenceSaveError: preferenceErrors.add,
      );
    } catch (_) {
      if (navigator.canPop()) navigator.pop();
      invalidateBackupProviders(container);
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
    invalidateBackupProviders(container);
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

/// 앱 컬러 프리셋 4종을 2×2로 보여 주고, 누르면 바로 바뀝니다.
class _PresetPicker extends ConsumerWidget {
  const _PresetPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appPresetProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final preset in AppPreset.values)
              SizedBox(
                width: w,
                child: _PresetCard(
                  preset: preset,
                  selected: preset == current,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(appPresetProvider.notifier).select(preset);
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({required this.preset, required this.selected, required this.onTap});

  final AppPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = preset.palette(theme.brightness);
    final light = preset.palette(Brightness.light);
    return Semantics(
      button: true,
      selected: selected,
      label: tr('${preset.label} 컬러', '${preset.label} color', '${preset.label} カラー'),
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.bgTop, Color.lerp(p.bgBottom, p.blobs[0], 0.35)!],
            ),
            border: Border.all(
              color: selected ? p.accent : theme.colorScheme.onSurface.withValues(alpha: 0.08),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // 아주 좁은 폰(320)에서는 색 점 네 개와 체크 표시가 카드 폭을 1px 넘어, 점을 살짝 줄입니다.
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final c in [
                              light.blobs[0],
                              light.blobs[1],
                              light.blobs[2],
                              p.accent,
                            ])
                              Container(
                                width: 16,
                                height: 16,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (selected) Icon(Icons.check_circle_rounded, size: 18, color: p.accent),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                preset.label,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              Text(
                preset.mood,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(color: p.inkSoft),
              ),
            ],
          ),
        ),
      ),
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
