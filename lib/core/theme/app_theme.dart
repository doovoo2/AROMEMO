import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';

/// 앱 테마. 컬러 프리셋(플로럴·시트러스·우디·머스크)에 따라 강조색·배경·카드·다이어리 색이 바뀝니다.
abstract final class AppTheme {
  static ThemeData light([AppPreset preset = AppPreset.floral]) => _build(Brightness.light, preset);
  static ThemeData dark([AppPreset preset = AppPreset.floral]) => _build(Brightness.dark, preset);

  static ThemeData _build(Brightness brightness, AppPreset preset) {
    final palette = preset.palette(brightness);
    final accent = palette.accent;
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    ).copyWith(primary: accent);
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final text = base.textTheme.apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
    return base.copyWith(
      scaffoldBackgroundColor: palette.bgTop,
      extensions: [palette],
      textTheme: text.copyWith(
        headlineLarge: text.headlineLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
        ),
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
        ),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}
