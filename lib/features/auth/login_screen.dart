import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../data/auth_user.dart';
import '../../state/providers.dart';
import '../../widgets/app_toast.dart';

/// 소셜 로그인 화면 (Google · Apple · 네이버 · 카카오 · 게스트).
///
/// - 앱 최초 실행 시(게스트/로그인 선택 전) 또는 설정 시트의 계정 카드에서 열립니다.
/// - Apple Sign-In은 macOS/Xcode + Apple Developer Service ID 설정이 필요하므로,
///   iOS/macOS 외 플랫폼에서는 안내 다이얼로그(미리보기 로그인 선택 가능)를 띄웁니다.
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
  SocialProvider? _busyProvider;

  bool get _isAppleNativePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  Future<void> _handleSocialTap(SocialProvider provider) async {
    if (_busyProvider != null) return;
    HapticFeedback.lightImpact();

    if (provider == SocialProvider.apple && !_isAppleNativePlatform) {
      final proceedPreview = await _showApplePlatformNotice();
      if (proceedPreview != true || !mounted) return;
    }

    setState(() => _busyProvider = provider);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (!mounted) return;
      ref.read(authProvider.notifier).signInWith(provider, isPreviewSession: true);
      showAppToast(
        context,
        tr(
          '${provider.labelKo} 계정으로 연결했어요',
          'Signed in with ${provider.labelEn}',
          '${provider.labelJa}でサインインしました',
        ),
        icon: Icons.verified_user_rounded,
      );
      if (widget.popOnComplete && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _busyProvider = null);
    }
  }

  void _handleGuestTap() {
    if (_busyProvider != null) return;
    HapticFeedback.selectionClick();
    ref.read(authProvider.notifier).continueAsGuest();
    if (widget.popOnComplete && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<bool?> _showApplePlatformNotice() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.apple_rounded, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text(tr('Apple 로그인 안내', 'Sign in with Apple', 'Appleでサインインのご案内'))),
          ],
        ),
        content: Text(
          tr(
            '실제 Apple 네이티브 로그인은 iOS/macOS(Xcode) 및 Apple Developer Service ID 등록 후 활성화됩니다.\n\n현재 환경에서는 미리보기 세션으로 UI와 흐름을 먼저 체험할 수 있어요.',
            'Native Sign in with Apple requires iOS/macOS (Xcode) and an Apple Developer Service ID.\n\nYou can still preview the signed-in flow on this device.',
            'ネイティブのAppleサインインはiOS/macOS（Xcode）およびApple Developer Service IDの登録後に有効になります。\n\n現在の環境ではプレビューセッションとして体験できます。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('닫기', 'Close', '閉じる')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('미리보기로 계속', 'Continue Preview', 'プレビューで続行')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.extension<AppPalette>()!;
    final isDark = theme.brightness == Brightness.dark;
    final lang = ref.watch(appLangProvider);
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
                          child: Image.asset('assets/app_icon.webp', fit: BoxFit.cover, cacheWidth: 234),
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

                    // 언어·지역별 주요 로그인 버튼 (한: Google·Apple·네이버·카카오 / 일: Google·Apple·LINE·메일 / 미·유럽: Google·Apple·Facebook·Email)
                    for (final provider in SocialProvider.forLanguage(lang)) ...[
                      _buildProviderButton(provider, isDark: isDark, ink: ink),
                      const SizedBox(height: 11),
                    ],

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

                    // 암호화 보안 안내 문구
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_outline_rounded, size: 14, color: muted),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            tr(
                              '계정 및 로컬 캐시는 기기 내 암호화되어 안전하게 보호됩니다.',
                              'Account sessions and local cache are encrypted on-device.',
                              'アカウントとローカルキャッシュは端末内で暗号化され安全に保護されます。',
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

  Widget _buildProviderButton(SocialProvider provider, {required bool isDark, required Color ink}) {
    return switch (provider) {
      SocialProvider.google => _SocialButton(
        key: const Key('login_btn_google'),
        label: tr('Google로 계속하기', 'Continue with Google', 'Googleで続ける'),
        background: isDark ? const Color(0xFF1F1D22) : Colors.white,
        foreground: isDark ? Colors.white : const Color(0xFF1F1F1F),
        borderColor: ink.withValues(alpha: isDark ? 0.16 : 0.12),
        leading: const _GoogleMark(),
        busy: _busyProvider == SocialProvider.google,
        onPressed: () => _handleSocialTap(SocialProvider.google),
      ),
      SocialProvider.apple => _SocialButton(
        key: const Key('login_btn_apple'),
        label: tr('Apple로 계속하기', 'Continue with Apple', 'Appleで続ける'),
        trailingBadge: _isAppleNativePlatform ? null : 'iOS',
        background: isDark ? Colors.white : const Color(0xFF111111),
        foreground: isDark ? const Color(0xFF111111) : Colors.white,
        leading: Icon(
          Icons.apple_rounded,
          size: 22,
          color: isDark ? const Color(0xFF111111) : Colors.white,
        ),
        busy: _busyProvider == SocialProvider.apple,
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
        busy: _busyProvider == SocialProvider.naver,
        onPressed: () => _handleSocialTap(SocialProvider.naver),
      ),
      SocialProvider.kakao => _SocialButton(
        key: const Key('login_btn_kakao'),
        label: tr('카카오로 계속하기', 'Continue with Kakao', 'Kakaoで続ける'),
        background: const Color(0xFFFEE500),
        foreground: const Color(0xFF191919),
        leading: const Icon(Icons.chat_bubble_rounded, size: 18, color: Color(0xFF191919)),
        busy: _busyProvider == SocialProvider.kakao,
        onPressed: () => _handleSocialTap(SocialProvider.kakao),
      ),
      SocialProvider.line => _SocialButton(
        key: const Key('login_btn_line'),
        label: tr('LINE으로 계속하기', 'Continue with LINE', 'LINEで続ける'),
        background: const Color(0xFF06C755),
        foreground: Colors.white,
        leading: const Icon(Icons.chat_rounded, size: 19, color: Colors.white),
        busy: _busyProvider == SocialProvider.line,
        onPressed: () => _handleSocialTap(SocialProvider.line),
      ),
      SocialProvider.facebook => _SocialButton(
        key: const Key('login_btn_facebook'),
        label: tr('Facebook으로 계속하기', 'Continue with Facebook', 'Facebookで続ける'),
        background: const Color(0xFF1877F2),
        foreground: Colors.white,
        leading: const Text(
          'f',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            height: 1.0,
          ),
        ),
        busy: _busyProvider == SocialProvider.facebook,
        onPressed: () => _handleSocialTap(SocialProvider.facebook),
      ),
      SocialProvider.x => _SocialButton(
        key: const Key('login_btn_x'),
        label: tr('X로 계속하기', 'Continue with X', 'Xで続ける'),
        background: isDark ? const Color(0xFF23272F) : const Color(0xFF0F1419),
        foreground: Colors.white,
        borderColor: isDark ? ink.withValues(alpha: 0.18) : null,
        leading: const Text(
          '𝕏',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1.0,
          ),
        ),
        busy: _busyProvider == SocialProvider.x,
        onPressed: () => _handleSocialTap(SocialProvider.x),
      ),
      SocialProvider.guest => const SizedBox.shrink(),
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
    this.trailingBadge,
    this.busy = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? borderColor;
  final Widget leading;
  final String? trailingBadge;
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
                      : trailingBadge != null
                      ? Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: foreground.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            trailingBadge!,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: foreground.withValues(alpha: 0.85),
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
