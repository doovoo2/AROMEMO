import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_palette.dart';
import '../state/providers.dart';

/// 앱 공통 리퀴드 글래스 시트 모양(설정·PRO 안내 등). 뒤 화면이 살짝 비치면서도 글자가 잘 읽히는 중간 불투명도입니다.
LiquidGlassSettings appSheetGlass(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final palette = AppPalette.of(context);
  final tint = dark
      ? palette.paper.withValues(alpha: 0.54)
      : Color.lerp(palette.paper, palette.ink, 0.04)!.withValues(alpha: 0.46);
  return LiquidGlassSettings(
    glassColor: tint,
    thickness: 10.0,
    blur: 13.5,
    lightIntensity: 0.65,
    lightAngle: 2.356194,
    chromaticAberration: 0.0,
    refractiveIndex: 0.18,
    saturation: 1.15,
    ambientStrength: 0.3,
  );
}

/// 설정의 '화면 효과 줄이기'를 켜면 최소, 아니면 표준. 시트는 열릴 때의 값을 씁니다.
GlassQuality appSheetQuality(BuildContext context) {
  try {
    return ProviderScope.containerOf(context, listen: false).read(glassQualityProvider);
  } catch (_) {
    return GlassQuality.standard;
  }
}

/// 글래스 시트 뒤 화면을 살짝 어둡게 하는 색.
Color appSheetBarrier(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return Colors.black.withValues(alpha: dark ? 0.44 : 0.28);
}
