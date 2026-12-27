import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../core/usage/usage.dart';
import '../../data/bottle_supply.dart';
import '../../data/models.dart';
import '../../data/weather_service.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/bottle_badges.dart';
import '../../widgets/perfume_image.dart';
import '../history/diary_open.dart';
import '../record/ask_time_sheet.dart';
import '../record/record_sheet.dart';

/// 시작 화면에서 고른 향수로 첫 기록을 한 번에 남기는 창.
///
/// '직접 고르기'를 누르면 고른 향수로 기존 기록 창([showRecordSheet])을 엽니다.
Future<void> showFirstRecordSheet(BuildContext context, {required List<String> perfumeIds}) async {
  if (perfumeIds.isEmpty) return;
  final theme = Theme.of(context);
  final palette = AppPalette.of(context);
  final dark = theme.brightness == Brightness.dark;
  final hold = ProviderScope.containerOf(context).read(weatherHoldProvider.notifier);
  Future<void>? saving;
  final openFull = await showModalBottomSheet<Perfume>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: dark ? palette.paper : Color.lerp(palette.bgTop, Colors.white, 0.45),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => FirstRecordSheet(perfumeIds: perfumeIds, onSaving: (future) => saving = future),
  );
  // 저장 안내가 나온 뒤에 끝나야, 다음 창(동의·위치 허용)이 안내를 가리지 않습니다.
  await saving;
  if (openFull != null && context.mounted) {
    hold.release(); // 기록 창에는 날씨 줄이 있어 여기서 위치를 물어도 됩니다.
    await showRecordSheet(context, initial: openFull);
  }
}

enum _FirstPreset {
  wrists,
  neck,
  clothes;

  Map<BodyPart, int> get points => switch (this) {
    wrists => const {BodyPart.wristL: 1, BodyPart.wristR: 1},
    neck => const {BodyPart.neckL: 1, BodyPart.neckR: 1},
    clothes => const {BodyPart.clothes: 1},
  };

  String get label => switch (this) {
    wrists => tr('손목 2번', 'Wrists ×2', '手首 2回'),
    neck => tr('목 2번', 'Neck ×2', '首 2回'),
    clothes => tr('옷 1번', 'Clothes ×1', '服 1回'),
  };
}

class FirstRecordSheet extends ConsumerStatefulWidget {
  const FirstRecordSheet({super.key, required this.perfumeIds, this.onSaving});

  final List<String> perfumeIds;

  /// 기록하기를 누르면 저장과 안내까지 끝나는 때를 알려 줍니다.
  final ValueChanged<Future<void>>? onSaving;

  @override
  ConsumerState<FirstRecordSheet> createState() => _FirstRecordSheetState();
}

class _FirstRecordSheetState extends ConsumerState<FirstRecordSheet> {
  late String _selectedId = widget.perfumeIds.first;
  _FirstPreset _preset = _FirstPreset.wrists;
  bool _saving = false;

  Future<void> _save(Perfume perfume) async {
    if (_saving) return;
    _saving = true;
    final now = ref.read(diaryClockProvider)();
    final currentWeather = weatherForRecording(
      snapshot: WeatherController.latest,
      selectedCity: ref.read(weatherCityProvider),
    );
    final log = SprayLog(
      id: 'log-${now.microsecondsSinceEpoch}',
      perfumeId: perfume.id,
      sprayedAt: now,
      occasion: Occasion.suggestFor(now),
      points: _preset.points,
      weatherKind: currentWeather?.kind.name,
      weatherTempC: currentWeather?.tempC,
      weatherPlace: currentWeather?.recordPlace,
      avatar: ref.read(avatarProvider),
    );
    final diary = ref.read(diaryOpenProvider.notifier);
    final overlay = Overlay.of(context, rootOverlay: true);
    final saved = ref.read(logsProvider.notifier).addAndWait(log);
    unawaited(ref.read(usageProvider.notifier).afterLogWrite(saved));
    final sprays = tr(
      '${perfume.nameLocal} ${log.total}회',
      '${perfume.nameLocal} ×${log.total}',
      '${perfume.nameLocal} ${log.total}回',
    );
    final navigator = Navigator.of(context)..pop();
    await pickAskTime(navigator.context, log.id);
    if (!await saved || !overlay.mounted) return;
    HapticFeedback.mediumImpact();
    showLoggedToast(overlay, sprays, onOpen: () => diary.open(log.id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final byId = ref.watch(catalogByIdProvider);
    final settings = ref.watch(bottleSettingsProvider);
    final bottles = [for (final id in widget.perfumeIds) ?byId[id]];
    if (bottles.isEmpty) return const SizedBox.shrink();
    final active = byId[_selectedId] ?? bottles.first;
    final now = ref.watch(diaryClockProvider)();
    final scaler = MediaQuery.textScalerOf(context);
    final bottleHeight = math.max(114.0, 84.0 + scaler.scale(12) * 2.8);

    Widget bottleCard(Perfume perfume) {
      final selected = perfume.id == active.id;
      final isSample = settings[perfume.id]?.kind == BottleKind.sample;
      return Semantics(
        container: true,
        button: true,
        selected: selected,
        label: isSample
            ? '${perfume.displayName}, ${bottleKindLabel(BottleKind.sample)}'
            : perfume.displayName,
        excludeSemantics: true,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _selectedId = perfume.id);
        },
        child: GestureDetector(
          key: Key('first_record_bottle_${perfume.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _selectedId = perfume.id);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
            decoration: BoxDecoration(
              color: selected
                  ? (dark ? accent.withValues(alpha: 0.22) : const Color(0xFFFFF0F4))
                  : (dark ? Colors.white.withValues(alpha: 0.08) : Colors.white),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected
                    ? accent
                    : (dark ? Colors.white.withValues(alpha: 0.14) : palette.paperLine),
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Stack(
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: PerfumeImage(perfume: perfume, size: 68),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      perfume.nameLocal,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                if (isSample)
                  Positioned(
                    top: 0,
                    left: 0,
                    child: BottleMiniBadge(
                      label: bottleKindLabel(BottleKind.sample),
                      compact: true,
                    ),
                  ),
                if (selected)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: 19,
                      height: 19,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: accent),
                      child: Icon(
                        Icons.check_rounded,
                        size: 12,
                        color: theme.colorScheme.onPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    Widget pill({
      required Key key,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Semantics(
        container: true,
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: selected ? accent : (dark ? Colors.white.withValues(alpha: 0.08) : Colors.white),
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: key,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: selected
                      ? accent
                      : (dark ? Colors.white.withValues(alpha: 0.16) : palette.paperLine),
                ),
              ),
              child: Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: selected ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      key: const Key('first_record_sheet'),
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          tr('첫 기록을 남겨 볼까요?', 'Log your first scent?', '最初の記録を残しませんか？'),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatDateLong(now)} · ${formatTime(now)}',
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('first_record_close'),
                  tooltip: tr('닫기', 'Close', '閉じる'),
                  constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              tr('오늘 뿌린 향', 'Scent worn today', '今日つけた香り'),
              style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: bottleHeight,
              child: bottles.length <= 3 && scaler.scale(1) < 1.5
                  ? Row(
                      children: [
                        for (var i = 0; i < bottles.length; i++) ...[
                          if (i > 0) const SizedBox(width: 9),
                          Expanded(child: bottleCard(bottles[i])),
                        ],
                      ],
                    )
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: bottles.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 9),
                      itemBuilder: (_, i) => SizedBox(
                        width: math.max(96.0, scaler.scale(80)),
                        child: bottleCard(bottles[i]),
                      ),
                    ),
            ),
            const SizedBox(height: 16),
            Text(
              tr('어디에 몇 번', 'Where and how many', 'どこに何回'),
              style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final preset in _FirstPreset.values)
                  pill(
                    key: Key('first_record_preset_${preset.name}'),
                    label: preset.label,
                    selected: _preset == preset,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _preset = preset);
                    },
                  ),
                pill(
                  key: const Key('first_record_preset_custom'),
                  label: tr('직접 고르기', 'Choose myself', '自分で選ぶ'),
                  selected: false,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).pop(active);
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('first_record_submit'),
              onPressed: _saving
                  ? null
                  : () {
                      final saving = _save(active);
                      widget.onSaving?.call(saving);
                    },
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              icon: const Icon(Icons.water_drop_rounded, size: 18),
              label: Text(
                tr('기록하기', 'Log it', '記録する'),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr(
                '사진과 한 줄은 나중에 더해도 돼요.',
                'You can add a photo and a line later.',
                '写真やひとことは後から足せます。',
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
