import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_backend.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../state/providers.dart';
import '../../widgets/app_toast.dart';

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
  Future<void> _handleSocialTap(SocialProvider provider) async {
    if (ref.read(authProvider).busyProvider != null) return;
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
    final backend = ref.watch(authBackendProvider);
    final providers = SocialProvider.forLanguage(lang).where(backend.supports);
    final busy = ref.watch(authProvider.select((state) => state.busyProvider));
    final ink = theme.colorScheme.onSurface;
    final muted = ink.withValues(alpha: 0.62);
    final gold = isDark ? const Color(0xFFD8B878) : const Color(0xFF9C7B3E);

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
                padding: const EdgeInsets.fromLTRB(26, 16, 26, 28),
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
                        const Spacer(),
                        _LangQuickSwitch(
                          current: lang,
                          onSelected: (next) {
                            HapticFeedback.selectionClick();
                            ref.read(appLangProvider.notifier).select(next);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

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
                    else
                      for (final provider in providers) ...[
                        _buildProviderButton(provider, busy == provider, isDark: isDark, ink: ink),
                        const SizedBox(height: 11),
                      ],

                    if (providers.isNotEmpty && !kIsWeb) ...[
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
                      onPressed: _handleGuestTap,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        tr('로그인 없이 게스트로 둘러보기', 'Continue as Guest', 'ログインせずにゲストで始める'),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: ink.withValues(alpha: 0.78),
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
    SocialProvider provider,
    bool busy, {
    required bool isDark,
    required Color ink,
  }) {
    return switch (provider) {
      SocialProvider.google => _SocialButton(
        key: const Key('login_btn_google'),
        label: tr('Google로 계속하기', 'Continue with Google', 'Googleで続ける'),
        background: isDark ? const Color(0xFF1F1D22) : Colors.white,
        foreground: isDark ? Colors.white : const Color(0xFF1F1F1F),
        borderColor: ink.withValues(alpha: isDark ? 0.16 : 0.12),
        leading: const _GoogleMark(),
        busy: busy,
        onPressed: () => _handleSocialTap(SocialProvider.google),
      ),
      SocialProvider.apple => _SocialButton(
        key: const Key('login_btn_apple'),
        label: tr('Apple로 계속하기', 'Continue with Apple', 'Appleで続ける'),
        background: isDark ? Colors.white : const Color(0xFF111111),
        foreground: isDark ? const Color(0xFF111111) : Colors.white,
        leading: Icon(
          Icons.apple_rounded,
          size: 22,
          color: isDark ? const Color(0xFF111111) : Colors.white,
        ),
        busy: busy,
        onPressed: () => _handleSocialTap(SocialProvider.apple),
      ),
      SocialProvider.naver => _SocialButton(
        key: const Key('login_btn_naver'),
        label: tr('네이버로 계속하기', 'Continue with Naver', 'Naverで続ける'),
        background: const Color(0xFF03C75A),
        foreground: Colors.white,
        leading: const Text(
          'N',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            height: 1.0,
          ),
        ),
        busy: busy,
        onPressed: () => _handleSocialTap(SocialProvider.naver),
      ),
      SocialProvider.kakao => _SocialButton(
        key: const Key('login_btn_kakao'),
        label: tr('카카오로 계속하기', 'Continue with Kakao', 'Kakaoで続ける'),
        background: const Color(0xFFFEE500),
        foreground: const Color(0xFF191919),
        leading: const Icon(Icons.chat_bubble_rounded, size: 18, color: Color(0xFF191919)),
        busy: busy,
        onPressed: () => _handleSocialTap(SocialProvider.kakao),
      ),
      SocialProvider.line => _SocialButton(
        key: const Key('login_btn_line'),
        label: tr('LINE으로 계속하기', 'Continue with LINE', 'LINEで続ける'),
        background: const Color(0xFF06C755),
        foreground: Colors.white,
        leading: const Icon(Icons.chat_rounded, size: 19, color: Colors.white),
        busy: busy,
        onPressed: () => _handleSocialTap(SocialProvider.line),
      ),
    };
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
    this.busy = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? borderColor;
  final Widget leading;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: busy ? null : onPressed,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: borderColor != null ? Border.all(color: borderColor!) : null,
          ),
          child: Row(
            children: [
              SizedBox(width: 24, child: Center(child: leading)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              SizedBox(
                width: 34,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: busy
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LangQuickSwitch extends StatelessWidget {
  const _LangQuickSwitch({required this.current, required this.onSelected});

  final AppLang current;
  final ValueChanged<AppLang> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final ink = theme.colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final l in AppLang.values)
            GestureDetector(
              onTap: () => onSelected(l),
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
        ],
      ),
    );
  }
}

/// Google 4색 G 마크(외부 이미지 없이 벡터로 선명하게 렌더링).
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: const Size(18, 18), painter: _GoogleMarkPainter());
  }
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.42;
    final stroke = size.width * 0.19;
    final rect = Rect.fromCircle(center: c, radius: r);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top-left
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.85, false, paint);
    // Yellow left
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.45, false, paint);
    // Green bottom
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.72, false, paint);
    // Blue right
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.05, 0.85, false, paint);

    // Blue horizontal bar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(Offset(c.dx + stroke * 0.1, c.dy), Offset(c.dx + r, c.dy), barPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
