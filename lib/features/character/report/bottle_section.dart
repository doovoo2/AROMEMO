import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/format.dart';
import '../../../core/i18n.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/avatar.dart';
import '../../../data/character_report.dart';
import '../../../data/character_report_text.dart';
import '../../../data/models.dart';
import '../../../data/record_tags.dart';
import '../../../data/scent_character.dart';
import '../../../widgets/app_text.dart';
import '../../../widgets/diary_scene_view.dart';
import '../../../widgets/scent_globe.dart';
import '../../../widgets/scent_globe_art.dart';
import '../../../widgets/surface_card.dart';
import '../../history/diary_open.dart';
import '../scent_character_screen.dart';
import 'day_strip.dart';
import 'reveal.dart';

part 'bottle_shelf.dart';

/// 10번 칸(PRO): 나를 한 병에 담으면 + 아침·낮·밤 기분 + 달마다 모이는 선반.
class BottleSection extends ConsumerStatefulWidget {
  const BottleSection({
    super.key,
    required this.report,
    required this.timeline,
    required this.avatar,
  });

  final CharacterReport report;
  final CharacterTimeline timeline;
  final Avatar avatar;

  @override
  ConsumerState<BottleSection> createState() => _BottleSectionState();
}

class _BottleSectionState extends ConsumerState<BottleSection> {
  ReportDay? _selectedDay;
  String? _selectedMood;
  int? _shelfNumber;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _shelfNumber = widget.report.result.number;
  }

  @override
  void didUpdateWidget(BottleSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report != widget.report) {
      _selectedDay = null;
      _selectedMood = null;
      _shelfNumber = widget.report.result.number;
    }
  }

  static String? _monthLabel(CharacterResult result) {
    if (result.isFirst) return null;
    final last = DateTime(result.end.year, result.end.month, result.end.day - 1);
    final (a, b) = (result.start.month, last.month);
    if (a == b) return tr('$a월', monthLongEn(a), '$a月');
    return tr('$a월~$b월', '${monthShortEn(a)}–${monthShortEn(b)}', '$a月〜$b月');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final report = widget.report;
    final result = report.result;

    final morning = report.moodsAt(ReportTime.morning);
    final day = report.moodsAt(ReportTime.day);
    final night = report.moodsAt(ReportTime.night);
    final hasSlots = morning.isNotEmpty || day.isNotEmpty || night.isNotEmpty;

    final topMoods = report.moods.isEmpty
        ? const <String>[]
        : [
            for (final (m, logs) in report.moods)
              if (logs.length == report.moods.first.$2.length) m,
          ];

    // 선반: 최근 3개(또는 지금 보는 달 포함 3개) + 모으는 중 1칸 = 4칸.
    final all = widget.timeline.results;
    final shelfItems = all.length <= 3 ? all : all.sublist(all.length - 3);
    final shelfPicked = shelfItems.where((r) => r.number == _shelfNumber).firstOrNull ?? result;

    return RevealOnShow(
      onReveal: () {
        if (!_revealed && mounted) setState(() => _revealed = true);
      },
      child: Column(
        key: const Key('character_bottle'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportSectionHeader(
            title: ReportText.bottleTitle(_monthLabel(result)),
            subtitle: ReportText.bottleHint,
          ),
          const SizedBox(height: 12),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(23),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-0.08, -0.16),
                        radius: 0.85,
                        // 아래 줄과 한 장으로 보이게, 가장자리로 갈수록 살짝만 짙어집니다.
                        colors: [
                          palette.paper,
                          palette.paper.withValues(alpha: dark ? 0.35 : 0.1),
                        ],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ScentGlobe(
                          report: report,
                          avatar: widget.avatar,
                          revealed: _revealed,
                          selectedDay: _selectedDay,
                          selectedMood: _selectedMood,
                          onSelectDay: (picked) => setState(() {
                            _selectedMood = null;
                            _selectedDay = _selectedDay == picked ? null : picked;
                          }),
                          onSelectMood: (mood) => setState(() {
                            _selectedDay = null;
                            _selectedMood = _selectedMood == mood ? null : mood;
                          }),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                          child: _GlobeInfo(
                            report: report,
                            avatar: widget.avatar,
                            selectedDay: _selectedDay,
                            selectedMood: _selectedMood,
                            topMoods: topMoods,
                            onOpenDay: (log) {
                              HapticFeedback.selectionClick();
                              ref.read(diaryOpenProvider.notifier).open(log.id);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasSlots) ...[
                    Divider(height: 1, color: palette.paperLine),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (morning.isNotEmpty)
                            _NoteSlotRow(
                              label: ReportText.morningNote,
                              value: ReportText.list(morning.map(trData)),
                            ),
                          if (day.isNotEmpty)
                            _NoteSlotRow(
                              label: ReportText.dayNote,
                              value: ReportText.list(day.map(trData)),
                            ),
                          if (night.isNotEmpty)
                            _NoteSlotRow(
                              label: ReportText.nightNote,
                              value: ReportText.list(night.map(trData)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          _BottleShelf(
            items: shelfItems,
            selected: shelfPicked,
            currentNumber: result.number,
            onPick: (r) {
              HapticFeedback.selectionClick();
              setState(() => _shelfNumber = r.number);
            },
            onOpen: (r) {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(ScentCharacterScreen.route(number: r.number));
            },
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            key: const Key('character_collection'),
            onPressed: () => Navigator.of(context).push(CharacterCollectionScreen.route()),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              shape: const StadiumBorder(),
            ),
            child: Text(tr('지난 캐릭터 모아 보기', 'See all my characters', 'これまでのキャラを見る')),
          ),
        ],
      ),
    );
  }
}

class _GlobeInfo extends StatelessWidget {
  const _GlobeInfo({
    required this.report,
    required this.avatar,
    required this.selectedDay,
    required this.selectedMood,
    required this.topMoods,
    required this.onOpenDay,
  });

  final CharacterReport report;
  final Avatar avatar;
  final ReportDay? selectedDay;
  final String? selectedMood;
  final List<String> topMoods;
  final ValueChanged<SprayLog> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);

    if (selectedDay case final day?) {
      final primary = day.logs.last;
      final extras = <String>{
        for (final l in day.logs)
          for (final raw in l.tags)
            if (!RecordTagCategory.mood.presets.contains(normalizeRecordTag(raw)))
              trData(normalizeRecordTag(raw)),
      }.where((s) => s.isNotEmpty).toList();
      final parts = [if (day.mood != null) trData(day.mood!), ...extras];
      final sub = parts.isNotEmpty
          ? parts.join(' · ')
          : primary.occasion != Occasion.custom
          ? primary.occasion.label
          : ReportText.noMood;
      final memo = day.logs.reversed
          .map((l) => l.memo?.trim())
          .where((m) => m != null && m.isNotEmpty)
          .firstOrNull;
      return PressableButton(
        onTap: () => onOpenDay(primary),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 52,
                height: 62,
                child: DiarySceneView(log: primary, avatar: primary.avatar ?? avatar),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ReportText.meOn(formatMonthDay(day.date)),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(sub, style: theme.textTheme.bodySmall?.copyWith(color: palette.inkSoft)),
                  if (memo != null)
                    Text(
                      '“$memo”',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: palette.ink),
                    ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: palette.inkSoft),
          ],
        ),
      );
    }

    if (selectedMood case final mood?) {
      final logs = report.moods.where((e) => e.$1 == mood).firstOrNull?.$2 ?? const <SprayLog>[];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            ReportText.hillPicked(mood, logs.length),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: palette.ink,
            ),
          ),
          ReportDayStrip(logs: logs, framed: false),
        ],
      );
    }

    return Column(
      children: [
        Text(
          ReportText.bottleCount(report.days.length, report.moods.length),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          topMoods.isEmpty ? ReportText.bottleNoMood : ReportText.bottleGround(topMoods),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: palette.inkSoft, height: 1.45),
        ),
      ],
    );
  }
}

class _NoteSlotRow extends StatelessWidget {
  const _NoteSlotRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final left = Text(
      label,
      style: theme.textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: palette.inkSoft,
      ),
    );
    final right = Text(
      value,
      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800, color: palette.ink),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: stacked
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, right])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: left),
                const SizedBox(width: 10),
                Expanded(flex: 4, child: right),
              ],
            ),
    );
  }
}
