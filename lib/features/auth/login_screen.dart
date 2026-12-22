import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/auth/auth_backend.dart';
import '../../core/i18n.dart';
import '../../core/legal_links.dart';
import '../../core/theme/app_palette.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import 'social_brand_logo.dart';

String get loginInAppMessage => tr('로그인은 앱에서 할 수 있어요', 'Sign in using the app', 'ログインはアプリでできます');

/// 앱 최초 실행 시 또는 설정의 계정 카드에서 열립니다.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.popOnComplete = false});

  /// true이면 로그인/게스트 선택 후 Navigator.pop()으로 돌아갑니다(설정 시트에서 진입 시).
  final bool popOnComplete;

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const LoginScreen(popOnComplete: true));

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  static const _buttonHeight = 52.0;
  static const _buttonGap = 11.0;

  Future<bool?> _confirmAge14() {
    final theme = Theme.of(context);
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('age14_dialog'),
        title: Text(tr('만 14세 이상 확인', 'Age confirmation', '年齢の確認')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(
                  'Aromemo는 만 14세 이상을 위한 앱이에요. 만 14세 이상인가요?',
                  'Aromemo is for people aged 14 and older. Are you 14 or older?',
                  'Aromemoは14歳以上の方を対象としたアプリです。14歳以上ですか？',
                ),
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
            ],
          ),
        ),
        // 나이 확인은 어느 한쪽 답을 유도하지 않도록 두 버튼을 같은 모양·크기로 둡니다.
        actions: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton(
                key: const Key('age14_btn_yes'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(
                  tr('네, 만 14세 이상이에요', "Yes, I'm 14 or older", 'はい、14歳以上です'),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('age14_btn_no'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(
                  tr('아니요, 만 14세 미만이에요', "No, I'm under 14", 'いいえ、14歳未満です'),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _handleSocialTap(SocialProvider provider) async {
    if (ref.read(authProvider).busyProvider != null) return;
    if (!ref.read(age14ConfirmedProvider)) {
      final confirmed = await _confirmAge14();
      // 창 밖을 눌러 닫은 것은 답변이 아니므로 저장하지도, 이용할 수 없다고 알리지도 않습니다.
      if (!mounted || confirmed == null) return;
      unawaited(ref.read(under14Provider.notifier).set(!confirmed));
      if (!confirmed) {
        showAppToast(
          context,
          tr(
            'Aromemo는 만 14세 이상만 이용할 수 있어요',
            'Aromemo is only for people aged 14 and older',
            'Aromemoは14歳以上の方のみご利用いただけます',
          ),
          icon: Icons.info_outline_rounded,
        );
        return;
      }
      await ref.read(age14ConfirmedProvider.notifier).confirm();
      if (!mounted) return;
    }
    HapticFeedback.lightImpact();
    final outcome = await ref.read(authProvider.notifier).signIn(provider);
    if (!mounted) return;
    final message = switch (outcome) {
      AuthOutcome.success => tr(
        '${provider.labelKo} 계정으로 연결했어요',
        'Signed in with ${provider.labelEn}',
        '${provider.labelJa}でサインインしました',
      ),
      AuthOutcome.network => tr(
        '인터넷 연결을 확인하고 다시 시도해 주세요',
        'Check your internet connection and try again',
        'インターネット接続を確認して、もう一度お試しください',
      ),
      AuthOutcome.differentCredential => tr(
        '이미 다른 방법으로 가입한 이메일이에요. 처음 사용한 방법으로 로그인해 주세요',
        'This email is already in use. Sign in with your original sign-in method.',
        'このメールアドレスは登録済みです。最初に使った方法でログインしてください',
      ),
      AuthOutcome.accountMismatch => tr(
        '지금 로그인한 계정과 같은 계정을 선택해 주세요',
        'Please select the same account you are currently signed in with',
        '現在ログイン中のアカウントと同じアカウントを選択してください',
      ),
      AuthOutcome.unavailable => tr(
        '이 기기에서는 이 로그인 방법을 사용할 수 없어요',
        'This sign-in method is unavailable on this device',
        'この端末ではこのログイン方法を利用できません',
      ),
      AuthOutcome.unknown => tr(
        '로그인하지 못했어요. 잠시 후 다시 시도해 주세요',
        'Could not sign in. Please try again later.',
        'ログインできませんでした。しばらくしてからもう一度お試しください',
      ),
      AuthOutcome.canceled => null,
    };
    if (message == null) return;
    final success = outcome == AuthOutcome.success;
    showAppToast(
      context,
      message,
      icon: success ? Icons.verified_user_rounded : Icons.error_outline_rounded,
    );
    if (success && widget.popOnComplete && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
    }
  }

  void _handleGuestTap() {
    if (ref.read(authProvider).busyProvider != null) return;
    HapticFeedback.selectionClick();
    ref.read(authProvider.notifier).continueAsGuest();
    if (widget.popOnComplete && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final isDark = theme.brightness == Brightness.dark;
    final lang = ref.watch(appLangProvider);
    final authReady = ref.watch(authReadyProvider);
    final backend = ref.watch(authBackendProvider);
    final providers = authReady
        ? SocialProvider.forLanguage(lang).where(backend.supports).toList(growable: false)
        : const <SocialProvider>[];
    final busy = ref.watch(authProvider.select((state) => state.busyProvider));
    final ink = theme.colorScheme.onSurface;
    final muted = ink.withValues(alpha: 0.62);
    final gold = isDark ? const Color(0xFFD8B878) : const Color(0xFF9C7B3E);
    final showDivider = !kIsWeb && (!authReady || providers.isNotEmpty);
    // 언어 단추의 누르는 영역이 위아래로 8씩 넓으므로, 닫기 단추가 없을 때는 그만큼 여백을 줄여
    // 보이는 자리를 지킵니다(닫기 단추가 있으면 줄 높이가 이미 48).
    final barInset = widget.popOnComplete ? 0.0 : _LangQuickSwitch.tapInset;

    return Scaffold(
      backgroundColor: palette.bgTop,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.bgTop, palette.bgBottom],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(26, 16 - barInset, 26, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 상단 바: 뒤로가기(설정에서 진입 시) + 언어 빠른 전환
                    Row(
                      children: [
                        if (widget.popOnComplete)
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close_rounded),
                            tooltip: tr('닫기', 'Close', '閉じる'),
                          )
                        else
                          const SizedBox(width: 8),
                        // 좁은 폰에서 글자를 크게 쓰면 줄여서 한 줄에 다 보여 줍니다.
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _LangQuickSwitch(
                                current: lang,
                                onSelected: (next) {
                                  HapticFeedback.selectionClick();
                                  ref.read(appLangProvider.notifier).select(next);
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 22 - barInset),

                    // 브랜드 아이콘 (B2) + Style 06 워드마크
                    Center(
                      child: Container(
                        width: 78,
                        height: 78,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: gold.withValues(alpha: isDark ? 0.28 : 0.22),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Image.asset(
                            'assets/app_icon.webp',
                            fit: BoxFit.cover,
                            cacheWidth: 234,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'AROMEMO',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 26,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 7,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(width: 24, height: 1, color: gold.withValues(alpha: 0.65)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'My Fragrance Diary',
                              style: TextStyle(
                                fontFamily: 'Allura',
                                fontSize: 27,
                                height: 1.0,
                                color: gold,
                              ),
                            ),
                          ),
                          Container(width: 24, height: 1, color: gold.withValues(alpha: 0.65)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr(
                        // 한국어·일본어는 글자 단위로 줄이 바뀌어 한 글자만 다음 줄에 남기 쉬워,
                        // 쉼표 뒤에서 줄을 나눕니다.
                        '오늘의 향기를 기록하고,\n나만의 아카이브를 지켜보세요',
                        'Capture today’s scent and safeguard your personal archive',
                        '今日の香りを記録し、\nあなただけのアーカイブを守りましょう',
                      ),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted, height: 1.45),
                    ),
                    const SizedBox(height: 30),

                    if (kIsWeb)
                      Text(loginInAppMessage, textAlign: TextAlign.center)
                    else if (!authReady) ...[
                      _AuthLoadingPlaceholder(
                        key: const Key('login_auth_loading'),
                        slotCount: switch (lang) {
                          AppLang.ko => 3,
                          AppLang.ja => 2,
                          AppLang.en => 1,
                        },
                        buttonHeight: _buttonHeight,
                        buttonGap: _buttonGap,
                        muted: muted,
                        borderColor: ink.withValues(alpha: isDark ? 0.14 : 0.10),
                      ),
                      const SizedBox(height: _buttonGap),
                    ] else
                      for (final provider in providers) ...[
                        _buildProviderButton(provider, busyProvider: busy, isDark: isDark),
                        const SizedBox(height: _buttonGap),
                      ],

                    if (showDivider) ...[
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(child: Divider(color: ink.withValues(alpha: 0.12))),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              tr('또는', 'or', 'または'),
                              style: theme.textTheme.bodySmall?.copyWith(color: muted),
                            ),
                          ),
                          Expanded(child: Divider(color: ink.withValues(alpha: 0.12))),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                    // 게스트 둘러보기
                    TextButton(
                      key: const Key('login_btn_guest'),
                      onPressed: busy != null ? null : _handleGuestTap,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        tr('로그인 없이 게스트로 둘러보기', 'Continue as Guest', 'ログインせずにゲストで始める'),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: ink.withValues(alpha: busy != null ? 0.36 : 0.78),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 기기 보관 안내
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_outline_rounded, size: 14, color: muted),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            tr(
                              '로그인해도 일기와 사진은 이 기기에만 저장돼요.',
                              'Your diary and photos stay on this device when you sign in.',
                              'ログインしても日記と写真はこの端末にのみ保存されます。',
                            ),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(color: muted, fontSize: 11),
                          ),
                        ),
                      ],
                    ),

                    // 개인정보처리방침 · 이용약관 링크(위아래 여백은 단추의 누르는 영역에 들어 있음)
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 2,
                      children: [
                        _LegalLinkButton(
                          key: const Key('login_link_privacy'),
                          label: tr('개인정보처리방침', 'Privacy Policy', 'プライバシーポリシー'),
                          color: muted,
                          onPressed: () => openLegalLink(context, ref, LegalLinks.privacy(lang)),
                        ),
                        Padding(
                          padding: _LegalLinkButton.offCenter,
                          child: Text(
                            '·',
                            style: theme.textTheme.bodySmall?.copyWith(color: muted, fontSize: 11),
                          ),
                        ),
                        _LegalLinkButton(
                          key: const Key('login_link_terms'),
                          label: tr('이용약관', 'Terms of Service', '利用規約'),
                          color: muted,
                          onPressed: () => openLegalLink(context, ref, LegalLinks.terms(lang)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProviderButton(
    SocialProvider provider, {
    required SocialProvider? busyProvider,
    required bool isDark,
  }) {
    final isBusy = busyProvider == provider;
    final isOtherBusy = busyProvider != null && !isBusy;
    final disabled = busyProvider != null;

    return switch (provider) {
      // Google 브랜드 가이드: Light(#FFFFFF / #747775 / #1F1F1F), Dark(#131314 / #8E918F / #E3E3E3)
      SocialProvider.google => _SocialButton(
        key: const Key('login_btn_google'),
        label: tr('Google로 계속하기', 'Continue with Google', 'Googleで続ける'),
        background: isDark ? const Color(0xFF131314) : Colors.white,
        foreground: isDark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F),
        borderColor: isDark ? const Color(0xFF8E918F) : const Color(0xFF747775),
        leading: SocialBrandLogo(provider: SocialProvider.google, isDark: isDark),
        busy: isBusy,
        disabled: disabled,
        dimWhenDisabled: isOtherBusy,
        onPressed: () => _handleSocialTap(SocialProvider.google),
      ),
      SocialProvider.apple => _SocialButton(
        key: const Key('login_btn_apple'),
        label: tr('Apple로 계속하기', 'Continue with Apple', 'Appleで続ける'),
        background: isDark ? Colors.white : const Color(0xFF111111),
        foreground: isDark ? const Color(0xFF111111) : Colors.white,
        leading: SocialBrandLogo(provider: SocialProvider.apple, isDark: isDark),
        busy: isBusy,
        disabled: disabled,
        dimWhenDisabled: isOtherBusy,
        onPressed: () => _handleSocialTap(SocialProvider.apple),
      ),
      // 네이버 로그인 버튼 사용 가이드: 지정 녹색 #03A94D, 로고·레이블 #FFFFFF,
      // 완성형 N 로고 16px 이상(텍스트보다 크게), 좌측 여백 20px(아이콘 내부 여백 15.4px + 5px)
      SocialProvider.naver => _SocialButton(
        key: const Key('login_btn_naver'),
        label: tr('네이버로 계속하기', 'Continue with Naver', 'Naverで続ける'),
        background: const Color(0xFF03A94D),
        foreground: Colors.white,
        leading: SocialBrandLogo(provider: SocialProvider.naver, isDark: isDark),
        leadingBoxWidth: 48,
        horizontalPadding: 5,
        busy: isBusy,
        disabled: disabled,
        dimWhenDisabled: isOtherBusy,
        onPressed: () => _handleSocialTap(SocialProvider.naver),
      ),
      // 카카오 로그인 디자인 가이드: 컨테이너 #FEE500, 레이블 #000000 85%, radius 12px, "카카오 로그인"
      SocialProvider.kakao => _SocialButton(
        key: const Key('login_btn_kakao'),
        label: tr('카카오 로그인', 'Login with Kakao', 'Kakaoでログイン'),
        background: const Color(0xFFFEE500),
        foreground: const Color(0xD9000000),
        leading: SocialBrandLogo(provider: SocialProvider.kakao, isDark: isDark),
        leadingBoxWidth: 38,
        busy: isBusy,
        disabled: disabled,
        dimWhenDisabled: isOtherBusy,
        onPressed: () => _handleSocialTap(SocialProvider.kakao),
      ),
      // LINE Login 가이드: 기본 #06C755, hover #000 10%, press #000 30%, 세로 구분선 #000 8%,
      // 비활성(다른 버튼 진행 중) #FFFFFF / #1E1E1E 20% / 테두리·구분선 #E5E5E5 60%
      SocialProvider.line => _SocialButton(
        key: const Key('login_btn_line'),
        label: tr('LINE으로 로그인', 'Log in with LINE', 'LINEでログイン'),
        background: isOtherBusy ? Colors.white : const Color(0xFF06C755),
        foreground: isOtherBusy ? const Color(0x331E1E1E) : Colors.white,
        borderColor: isOtherBusy ? const Color(0x99E5E5E5) : null,
        hoverColor: const Color(0x1A000000),
        highlightColor: const Color(0x4D000000),
        splashColor: const Color(0x4D000000),
        verticalDividerColor: isOtherBusy ? const Color(0x99E5E5E5) : const Color(0x14000000),
        leading: SocialBrandLogo(
          provider: SocialProvider.line,
          isDark: isDark,
          disabled: isOtherBusy,
        ),
        leadingBoxWidth: 36,
        busy: isBusy,
        disabled: disabled,
        dimWhenDisabled: false,
        onPressed: () => _handleSocialTap(SocialProvider.line),
      ),
    };
  }
}

class _AuthLoadingPlaceholder extends StatelessWidget {
  const _AuthLoadingPlaceholder({
    super.key,
    required this.slotCount,
    required this.buttonHeight,
    required this.buttonGap,
    required this.muted,
    required this.borderColor,
  });

  final int slotCount;
  final double buttonHeight;
  final double buttonGap;
  final Color muted;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final totalHeight = slotCount * buttonHeight + (slotCount - 1) * buttonGap;
    return SizedBox(
      height: totalHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: muted),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  tr('로그인 수단을 확인하고 있어요…', 'Checking sign-in options…', 'ログイン方法を確認しています…'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegalLinkButton extends StatelessWidget {
  const _LegalLinkButton({
    super.key,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  /// 누르는 높이는 48이지만 위쪽에는 여백이 8뿐이라, 글자를 가운데보다 6만큼 위에 둡니다(보이는 자리는 그대로).
  static const offCenter = EdgeInsets.only(bottom: 12);

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: offCenter + const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        minimumSize: const Size(0, 48),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        foregroundColor: color,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: color,
          fontSize: 11,
          decoration: TextDecoration.underline,
          decorationColor: color,
        ),
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.leading,
    required this.onPressed,
    this.borderColor,
    this.hoverColor,
    this.highlightColor,
    this.splashColor,
    this.verticalDividerColor,
    this.leadingBoxWidth = 28,
    this.horizontalPadding = 14,
    this.busy = false,
    this.disabled = false,
    this.dimWhenDisabled = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? borderColor;
  final Color? hoverColor;
  final Color? highlightColor;
  final Color? splashColor;
  final Color? verticalDividerColor;
  final double leadingBoxWidth;
  final double horizontalPadding;
  final Widget leading;
  final bool busy;
  final bool disabled;
  final bool dimWhenDisabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    final hasDivider = verticalDividerColor != null;
    final button = Material(
      color: background,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: disabled ? null : onPressed,
        borderRadius: radius,
        hoverColor: hoverColor,
        highlightColor: highlightColor,
        splashColor: splashColor,
        child: Container(
          height: 52,
          padding: hasDivider
              ? EdgeInsets.zero
              : EdgeInsets.symmetric(horizontal: horizontalPadding),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: borderColor != null ? Border.all(color: borderColor!) : null,
          ),
          child: hasDivider
              ? Row(
                  children: [
                    SizedBox(
                      width: 52,
                      height: double.infinity,
                      child: Center(child: leading),
                    ),
                    Container(width: 1, height: double.infinity, color: verticalDividerColor),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: foreground,
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ),
                            if (busy)
                              Align(
                                alignment: Alignment.centerRight,
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: foreground,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    SizedBox(
                      width: leadingBoxWidth,
                      child: Center(child: leading),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: foreground,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: leadingBoxWidth,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: busy
                            ? Padding(
                                padding: EdgeInsets.only(
                                  right: horizontalPadding < 14 ? 14 - horizontalPadding : 0,
                                ),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: foreground,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );

    return Semantics(
      container: true,
      button: true,
      enabled: !disabled,
      label: label,
      excludeSemantics: true,
      onTap: disabled ? null : onPressed,
      child: dimWhenDisabled ? Opacity(opacity: 0.48, child: button) : button,
    );
  }
}

class _LangQuickSwitch extends StatelessWidget {
  const _LangQuickSwitch({required this.current, required this.onSelected});

  final AppLang current;
  final ValueChanged<AppLang> onSelected;

  /// 보이는 알약 위아래로 더 눌리는 높이.
  static const tapInset = 8.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final ink = theme.colorScheme.onSurface;
    return Stack(
      children: [
        Positioned.fill(
          top: tapInset,
          bottom: tapInset,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: ink.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final l in AppLang.values)
                Semantics(
                  container: true,
                  button: true,
                  selected: current == l,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(l),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: tapInset + 3),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: current == l ? accent : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          switch (l) {
                            AppLang.ko => '한국어',
                            AppLang.en => 'EN',
                            AppLang.ja => '日本語',
                          },
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: current == l ? Colors.white : ink.withValues(alpha: 0.68),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
