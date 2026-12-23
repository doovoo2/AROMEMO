import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_backend.dart';
import '../../core/i18n.dart';

/// 공식 소셜 로그인 브랜드 로고 경로 및 화면 읽기용 이름.
String socialLogoSemanticLabel(SocialProvider provider) =>
    tr('${provider.labelKo} 로고', '${provider.labelEn} logo', '${provider.labelJa}ロゴ');

Widget _symbol(String file, double size, String semantic, {Color? tint}) => Image.asset(
  'assets/brand/$file.png',
  width: size,
  height: size,
  fit: BoxFit.contain,
  color: tint,
  colorBlendMode: tint == null ? null : BlendMode.srcIn,
  semanticLabel: semantic,
);

/// 로그인 버튼 안에 들어가는 공식 브랜드 심볼(원본 비율 유지).
class SocialBrandLogo extends StatelessWidget {
  const SocialBrandLogo({
    super.key,
    required this.provider,
    required this.isDark,
    this.disabled = false,
  });

  final SocialProvider provider;
  final bool isDark;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final semantic = socialLogoSemanticLabel(provider);
    return switch (provider) {
      SocialProvider.google => _symbol('google_g', 20, semantic),
      SocialProvider.kakao => _symbol('kakao_symbol', 38, semantic),
      SocialProvider.line => _symbol(
        'line_symbol',
        30,
        semantic,
        tint: disabled ? const Color(0x331E1E1E) : null,
      ),
      SocialProvider.apple => Icon(
        Icons.apple_rounded,
        size: 22,
        color: isDark ? const Color(0xFF111111) : Colors.white,
        semanticLabel: semantic,
      ),
      SocialProvider.naver => _symbol('naver_symbol', 48, semantic),
    };
  }
}

/// 설정 계정 카드에 표시하는 소셜 수단 원형 축소판 배지(40×40).
class SocialProviderBadge extends StatelessWidget {
  const SocialProviderBadge({super.key, required this.provider});

  final SocialProvider provider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final semantic = socialLogoSemanticLabel(provider);
    return switch (provider) {
      SocialProvider.google => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? const Color(0xFF131314) : Colors.white,
          border: Border.all(
            color: (isDark ? const Color(0xFF8E918F) : const Color(0xFF747775)).withValues(
              alpha: 0.45,
            ),
          ),
        ),
        child: Center(child: _symbol('google_g', 20, semantic)),
      ),
      SocialProvider.kakao => ClipOval(child: _symbol('kakao_symbol', 40, semantic)),
      SocialProvider.line => Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF06C755)),
        child: Center(child: _symbol('line_symbol', 28, semantic)),
      ),
      SocialProvider.apple => CircleAvatar(
        radius: 20,
        backgroundColor: isDark ? Colors.white : const Color(0xFF111111),
        child: Icon(
          Icons.apple_rounded,
          size: 22,
          color: isDark ? const Color(0xFF111111) : Colors.white,
          semanticLabel: semantic,
        ),
      ),
      SocialProvider.naver => ClipOval(child: _symbol('naver_symbol', 40, semantic)),
    };
  }
}
