import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../data/weather_service.dart';
import '../../widgets/app_text.dart';
import '../../widgets/openweather_attribution.dart';
import '../../widgets/weather_location_sheet.dart';

/// 기록 화면의 날씨 줄: 이번 기록에 어떤 날씨가 함께 저장되는지 미리 보여 주고,
/// 저장할 날씨가 없으면 이유와 해결 버튼(도시 고르기·다시 시도)을 보여 줍니다.
class RecordWeatherRow extends ConsumerStatefulWidget {
  const RecordWeatherRow({super.key, this.tooOld = false});

  /// 뿌린 때가 지금 날씨를 붙이기에는 너무 지났는지.
  final bool tooOld;

  @override
  ConsumerState<RecordWeatherRow> createState() => _RecordWeatherRowState();
}

class _RecordWeatherRowState extends ConsumerState<RecordWeatherRow> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(weatherProvider.notifier).ensureFresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    ref.watch(weatherProvider); // 새 날씨를 받으면 다시 그립니다.
    final status = ref.watch(weatherStatusProvider);
    final city = ref.watch(weatherCityProvider);
    final latest = WeatherController.latest;
    // 지난 시각의 기록에는 날씨를 받아 두었어도 남기지 않습니다.
    final weather = widget.tooOld
        ? null
        : weatherForRecording(snapshot: latest, selectedCity: city);

    final String text;
    (String, VoidCallback)? action;
    if (widget.tooOld) {
      text = tr('지난 시각이라 날씨 없이 저장돼요', 'Past time, so no weather is saved', '過去の時刻なので、天気なしで保存されます');
    } else if (weather != null) {
      text =
          '${weather.kind.emoji} ${weather.tempC.round()}° ${weather.kind.label} · ${trData(weather.locationName)}';
      action = (tr('변경', 'Change', '変更'), () => showWeatherLocationSheet(context, ref));
    } else if (status == WeatherFetchStatus.loading) {
      text = tr('날씨 확인 중…', 'Checking weather…', '天気を確認中…');
    } else if (status == WeatherFetchStatus.needsLocation) {
      text = tr(
        '위치를 정하면 날씨도 함께 저장돼요',
        'Set a location to save the weather too',
        '場所を設定すると、天気も一緒に保存されます',
      );
      action = (tr('위치 정하기', 'Set', '設定'), () => showWeatherLocationSheet(context, ref));
    } else if (status == WeatherFetchStatus.ready && city == null) {
      text = tr(
        '위치를 찾지 못해 날씨 없이 저장돼요',
        "Location not found, so weather won't be saved",
        '位置が分からないため天気なしで保存されます',
      );
      action = (tr('도시 고르기', 'Pick a city', '都市を選ぶ'), () => showWeatherLocationSheet(context, ref));
    } else {
      text = tr(
        '날씨를 받지 못해 날씨 없이 저장돼요',
        "Couldn't get the weather, so it won't be saved",
        '天気を取得できず、天気なしで保存されます',
      );
      action = (tr('다시 시도', 'Retry', '再試行'), () => ref.read(weatherProvider.notifier).refresh());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (weather == null) ...[
              Icon(Icons.thermostat_rounded, size: 18, color: accent),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    text,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: weather == null ? muted : null,
                      fontWeight: weather == null ? FontWeight.w500 : FontWeight.w700,
                    ),
                  ),
                  if (weather != null)
                    Text(
                      tr('함께 저장돼요', 'saved with this log', '一緒に保存されます'),
                      style: theme.textTheme.labelMedium?.copyWith(color: muted),
                    ),
                ],
              ),
            ),
            if (action case (final label, final onTap))
              TextButton(
                onPressed: onTap,
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                child: Text(label),
              ),
          ],
        ),
        const SizedBox(height: 2),
        const OpenWeatherAttribution(),
      ],
    );
  }
}
