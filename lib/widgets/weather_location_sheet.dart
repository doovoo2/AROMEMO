import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../data/weather_cities.dart';
import '../data/weather_service.dart';
import 'app_text.dart';
import 'openweather_attribution.dart';

/// GPS 자동 위치 조회 또는 국내·해외 주요 도시 선택 시트.
Future<void> showWeatherLocationSheet(BuildContext context, WidgetRef ref) {
  final current = ref.read(weatherCityProvider);
  final krCities = WeatherCity.all.where((c) => c.isKorea).toList();
  final globalCities = WeatherCity.all.where((c) => !c.isKorea).toList();

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final accent = theme.colorScheme.primary;
      final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

      void pick(WeatherCity? city) {
        // 같은 선택은 provider를 재빌드하지 않으므로 직접 다시 조회합니다.
        if (city?.id == ref.read(weatherCityProvider)?.id) {
          ref.read(weatherProvider.notifier).refresh();
        } else {
          ref.read(weatherCityProvider.notifier).select(city);
        }
        Navigator.of(sheetCtx).pop();
      }

      Widget cityChip(WeatherCity c) {
        final selected = current?.id == c.id;
        return ChoiceChip(selected: selected, label: Text(c.label), onSelected: (_) => pick(c));
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('날씨 위치 선택', 'Weather location'),
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    '국내·해외 어디서나 GPS 자동 조회를 기본으로 쓰며, 원하면 도시를 직접 고를 수 있어요.',
                    'Your location is found by GPS anywhere in the world, or you can pick a city.',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: current == null
                          ? accent
                          : theme.colorScheme.onSurface.withValues(alpha: 0.12),
                      width: current == null ? 1.5 : 1,
                    ),
                  ),
                  tileColor: current == null ? accent.withValues(alpha: 0.08) : null,
                  leading: Icon(Icons.my_location_rounded, color: accent),
                  title: Text(
                    tr('현재 위치 자동 (GPS)', 'Use my current location (GPS)'),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    tr(
                      '권한 허용 시 실시간 내 위치 날씨 적용',
                      'Shows the weather where you are, if you allow location access',
                    ),
                    style: theme.textTheme.labelSmall?.copyWith(color: muted),
                  ),
                  trailing: current == null
                      ? Icon(Icons.check_circle_rounded, color: accent)
                      : null,
                  onTap: () => pick(null),
                ),
                const SizedBox(height: 16),
                Text(
                  tr('국내 주요 도시', 'South Korea'),
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [for (final c in krCities) cityChip(c)]),
                const SizedBox(height: 16),
                Text(
                  tr('해외 주요 도시', 'Global cities'),
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final c in globalCities) cityChip(c)],
                ),
                const SizedBox(height: 16),
                const OpenWeatherAttribution(),
              ],
            ),
          ),
        ),
      );
    },
  );
}
