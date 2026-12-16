import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../core/open_link.dart';
import 'app_text.dart';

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

  // 공식 로고 PNG(600×340)의 투명 아닌 실제 영역:
  // light x=[85..514] y=[75..258] (430×184), dark x=[84..514] y=[75..258] (431×184).
  // 파일 바이트는 그대로 두고, 사방 2px 투명 여백만 남긴 435×188 영역(x=[82..517), y=[73..261))을
  // 원본 비율 그대로 0.1배(전체 60×34, 보이는 로고 43.1×18.4 논리 픽셀)로 잘라 표시합니다.
  static const double logoSourceWidth = 600;
  static const double logoSourceHeight = 340;
  static const double logoVisibleHeightPx = 184;
  static const double logoFullWidth = 60;
  static const double logoFullHeight = 34;
  static const double _cropWidthFactor = 435 / logoSourceWidth;
  static const double _cropHeightFactor = 188 / logoSourceHeight;
  static const Alignment _cropAlignment = Alignment(-1 / 165, -6 / 152);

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
                  ClipRect(
                    child: Align(
                      alignment: _cropAlignment,
                      widthFactor: _cropWidthFactor,
                      heightFactor: _cropHeightFactor,
                      child: Image.asset(
                        isDark ? darkLogoAsset : lightLogoAsset,
                        width: logoFullWidth,
                        height: logoFullHeight,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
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
