import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/open_link.dart';

/// OpenWeather 공식 출처 표기(ODbL 무료 요금제 필수 항목: 원문 문구 + 공식 로고 + 링크).
///
/// OpenWeather FAQ에 따라 3개 언어 모두 영어 원문("Weather data provided by OpenWeather")을
/// 유지하며, 탭하면 `openExternal`로 `https://openweathermap.org/`을 엽니다.
class OpenWeatherAttribution extends StatelessWidget {
  const OpenWeatherAttribution({super.key});

  static const label = 'Weather data provided by OpenWeather';
  static final uri = Uri.https('openweathermap.org', '/');
  static const lightLogoAsset = 'assets/brand/openweather_logo_light.png';
  static const darkLogoAsset = 'assets/brand/openweather_logo_dark.png';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.58);

    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        link: true,
        label: '$label (${tr('웹사이트 열기', 'Open website', 'ウェブサイトを開く')})',
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => openExternal(context, uri),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    isDark ? darkLogoAsset : lightLogoAsset,
                    height: 24,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: muted,
                        decoration: TextDecoration.underline,
                        decorationColor: muted.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(Icons.open_in_new_rounded, size: 11, color: muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
