import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/i18n.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/avatar.dart';
import '../../../data/character_report.dart';
import '../../../data/character_report_text.dart';
import '../../../data/record_tags.dart';
import '../../../widgets/app_text.dart';
import '../../../widgets/character_card.dart';
import '../../../widgets/diary_scene_view.dart';
import '../../../widgets/surface_card.dart';
import 'reveal.dart';

/// 4번 칸(PRO): 자리마다 다른 나.
///
/// 장소(2곳 이상) 또는 뿌린 때별로 아바타 장면과 마음·옷차림·향·한 줄을 보여 줍니다.
/// 탭으로 고르거나 옆으로 밀어 넘깁니다.
class ScenesSection extends StatefulWidget {
  const ScenesSection({super.key, required this.report, required this.avatar});

  final CharacterReport report;
  final Avatar avatar;

  @override
  State<ScenesSection> createState() => _ScenesSectionState();
}

class _ScenesSectionState extends State<ScenesSection> {
  int _index = 0;
  int _direction = 1;

  @override
  void didUpdateWidget(ScenesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= widget.report.scenes.length) _index = 0;
  }

  void _select(int next) {
    final total = widget.report.scenes.length;
    if (total <= 1) return;
    final clamped = ((next % total) + total) % total;
    if (clamped == _index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _direction = clamped > _index ? 1 : -1;
      _index = clamped;
    });
  }

  static List<(String, int)> _moodCounts(ReportScene scene) {
    final counts = <String, int>{};
    for (final log in scene.logs) {
      final seen = <String>{};
      for (final raw in log.tags) {
        final tag = normalizeRecordTag(raw);
        if (RecordTagCategory.mood.presets.contains(tag) && seen.add(tag)) {
          counts.update(tag, (n) => n + 1, ifAbsent: () => 1);
        }
      }
    }
    return [for (final mood in scene.moods) (mood, counts[mood] ?? 0)];
  }

  @override
  Widget build(BuildContext context) {
    final scenes = widget.report.scenes;
    if (scenes.isEmpty) return const SizedBox.shrink();

    final palette = AppPalette.of(context);
    final scene = scenes[_index.clamp(0, scenes.length - 1)];
    final byPlace = scenes.first.occasion == null;
    final moodCounts = _moodCounts(scene);
    final topMoods = moodCounts.isEmpty
        ? const <String>[]
        : [
            for (final (m, c) in moodCounts)
              if (c == moodCounts.first.$2) m,
          ];
    final still = MediaQuery.disableAnimationsOf(context);

    return RevealOnShow(
      child: Column(
        key: const Key('character_scenes'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportSectionHeader(
            title: ReportText.scenesTitle(byPlace: byPlace),
            subtitle: ReportText.scenesHint,
          ),
          const SizedBox(height: 12),
          if (scenes.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (i, item) in scenes.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    _SceneTab(label: item.label, selected: i == _index, onTap: () => _select(i)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          GestureDetector(
            onHorizontalDragEnd: scenes.length <= 1
                ? null
                : (details) {
                    final v = details.primaryVelocity ?? 0;
                    if (v < -180) _select(_index + 1);
                    if (v > 180) _select(_index - 1);
                  },
            child: SurfaceCard(
              padding: const EdgeInsets.all(14),
              child: AnimatedSwitcher(
                duration: still ? Duration.zero : const Duration(milliseconds: 300),
                transitionBuilder: (child, anim) {
                  if (still) return child;
                  final slide = Tween<Offset>(
                    begin: Offset(_direction * 0.08, 0),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic));
                  return FadeTransition(
                    opacity: anim,
                    child: SlideTransition(position: slide, child: child),
                  );
                },
                child: Column(
                  key: ValueKey('${scene.label}_$_index'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(
                      aspectRatio: 1.12,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            DiarySceneView.at(
                              place: (place: scene.place, phase: scene.phase),
                              avatar: scene.avatar ?? widget.avatar,
                            ),
                            Positioned(
                              left: 10,
                              top: 10,
                              right: 10,
                              child: Align(
                                alignment: Alignment.topLeft,
                                // 가운데 선 사람의 얼굴을 가리지 않게 왼쪽 안에서만 줄을 바꿉니다.
                                child: FractionallySizedBox(
                                  widthFactor: 0.42,
                                  child: Align(
                                    alignment: Alignment.topLeft,
                                    child: _SceneTag(
                                      label: ReportText.scenePlace(scene.label),
                                      count: ReportText.sceneCount(scene.logs.length),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (topMoods.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      HandLines(
                        ReportText.sceneMood(topMoods, only: scene.moods.length == 1),
                        size: 22,
                        color: palette.accent,
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (moodCounts.isNotEmpty)
                      _FactRow(
                        label: ReportText.factMood,
                        value: ReportText.list(
                          moodCounts.map((e) => ReportText.times(trData(e.$1), e.$2)),
                        ),
                      ),
                    if (scene.look case final look?)
                      _FactRow(label: ReportText.factLook, value: look.label),
                    if (scene.scents.isNotEmpty)
                      _FactRow(
                        label: ReportText.factScent,
                        value: ReportText.list(
                          scene.scents.map((e) => ReportText.times(e.$1.nameLocal, e.$2.length)),
                        ),
                      ),
                    if (scene.line case final line?)
                      _FactRow(label: ReportText.factLine, value: '“$line”'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SceneTag extends StatelessWidget {
  const _SceneTag({required this.label, required this.count});

  final String label;
  final String count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: palette.paper.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.25,
                color: palette.ink,
              ),
            ),
            Text(count, style: theme.textTheme.labelSmall?.copyWith(color: palette.inkSoft)),
          ],
        ),
      ),
    );
  }
}

class _SceneTab extends StatelessWidget {
  const _SceneTab({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? palette.accent : palette.paper,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? palette.accent : palette.paperLine),
          ),
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: selected ? theme.colorScheme.onPrimary : palette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final labelWidget = Text(
      label,
      style: theme.textTheme.labelMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: palette.inkSoft,
      ),
    );
    final valueWidget = Text(
      value,
      style: theme.textTheme.bodyMedium?.copyWith(color: palette.ink, height: 1.4),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [labelWidget, const SizedBox(height: 2), valueWidget],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 84, child: labelWidget),
                const SizedBox(width: 10),
                Expanded(child: valueWidget),
              ],
            ),
    );
  }
}
