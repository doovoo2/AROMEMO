import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../data/pro_membership.dart';
import '../../data/scent_stats.dart';
import '../../data/weather_service.dart';
import '../../state/providers.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/pill_toggle.dart';
import '../../widgets/scent_share_sheet.dart';
import '../../widgets/surface_card.dart';
import '../record/record_sheet.dart';

/// 주간 · 월간 · 3개월 · 전체 향기 통계 및 향조 DNA 리포트 시트.
Future<void> showScentStatsSheet(BuildContext context) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _ScentStatsSheet(),
  );
}

class _ScentStatsSheet extends ConsumerStatefulWidget {
  const _ScentStatsSheet();

  @override
  ConsumerState<_ScentStatsSheet> createState() => _ScentStatsSheetState();
}

class _ScentStatsSheetState extends ConsumerState<_ScentStatsSheet> {
  late StatsRange _range = ref.read(isProProvider) ? StatsRange.thisMonth : StatsRange.lastWeek;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final pro = ref.watch(proProvider);
    final logs = ref.watch(logsProvider);
    final byId = ref.watch(catalogByIdProvider);
    final owned = ref.watch(collectionProvider);
    final todayWeather = ref.watch(weatherProvider);

    final activeRange = pro.isStatsLocked(_range) ? StatsRange.lastWeek : _range;

    final report = computeScentStats(
      logs: logs,
      catalogById: byId,
      ownedIds: owned,
      range: activeRange,
      now: DateTime.now(),
      todayWeather: todayWeather,
    );

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.86,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('향기 통계 · 결산', 'Scent Stats & Recap'),
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          report.periodTitle,
                          style: theme.textTheme.bodySmall?.copyWith(color: muted),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: report.totalLogs == 0
                        ? null
                        : () => showStatsShareCardSheet(context, report: report),
                    icon: const Icon(Icons.ios_share_rounded, size: 16),
                    label: Text(tr('결산 공유', 'Share')),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PillToggle(
                labels: [
                  for (final r in StatsRange.values)
                    pro.isStatsLocked(r) ? '${r.label} 🔒' : r.label,
                ],
                index: StatsRange.values.indexOf(activeRange),
                width: double.infinity,
                onChanged: (i) async {
                  final next = StatsRange.values[i];
                  if (pro.isStatsLocked(next)) {
                    final unlocked = await showPaywallSheet(context, trigger: PaywallFeature.stats);
                    if (unlocked && mounted) {
                      setState(() => _range = next);
                    }
                    return;
                  }
                  HapticFeedback.selectionClick();
                  setState(() => _range = next);
                },
              ),
              const SizedBox(height: 16),
              // 핵심 KPI 4종
              Row(
                children: [
                  Expanded(
                    child: _StatKpiTile(
                      label: tr('기록', 'Logs'),
                      value: '${report.totalLogs}',
                      unit: tr('건', ''),
                      accent: accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatKpiTile(
                      label: tr('총 분사', 'Sprays'),
                      value: '${report.totalSprays}',
                      unit: tr('회', ''),
                      accent: accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatKpiTile(
                      label: tr('착향일', 'Days'),
                      value: '${report.activeDays}',
                      unit: tr('일', 'd'),
                      accent: accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatKpiTile(
                      label: tr('레이어링', 'Layered', '重ね付け'),
                      value: '${report.layeredLogs}',
                      unit: tr('회', ''),
                      accent: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (report.totalLogs == 0)
                SurfaceCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.auto_graph_rounded,
                        size: 36,
                        color: accent.withValues(alpha: 0.6),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tr('이 기간에 남긴 분사 기록이 아직 없어요.', 'No spray logs in this period yet.'),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          '향수를 기록하면 나의 향조 DNA와 월간 결산이 자동으로 채워져요.',
                          'Log your scents to unlock your Scent DNA and monthly recap.',
                        ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ],
                  ),
                )
              else ...[
                // 0) 1주일 탭 전용: 날짜별 날씨 · 향수 · 해시태그 간략 타임라인
                if (activeRange == StatsRange.lastWeek && report.weeklyDays.isNotEmpty) ...[
                  SurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.wb_sunny_outlined, size: 17, color: accent),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                tr('최근 1주일 날씨 · 해시태그', "This Week's Weather & Hashtags"),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        for (final (idx, day) in report.weeklyDays.indexed) ...[
                          if (idx > 0)
                            Divider(
                              height: 16,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                            ),
                          _WeeklyDayRow(day: day, accent: accent, muted: muted),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                // 1) 향조 DNA 도넛 차트
                if (report.familyDna.isNotEmpty) ...[
                  SurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('나의 향조 DNA', 'My Olfactory DNA'),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            SizedBox(
                              width: 112,
                              height: 112,
                              child: CustomPaint(
                                painter: _DnaDonutPainter(
                                  items: report.familyDna,
                                  track: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${(report.familyDna.first.share * 100).round()}%',
                                        style: theme.textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w900,
                                          color: report.familyDna.first.color,
                                        ),
                                      ),
                                      Text(
                                        report.familyDna.first.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                children: [
                                  for (final item in report.familyDna)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 3),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 10,
                                            height: 10,
                                            decoration: BoxDecoration(
                                              color: item.color,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              item.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '${(item.share * 100).round()}%',
                                            style: theme.textTheme.labelMedium?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                // 2) 가장 많이 뿌린 향수 TOP 5
                if (report.topPerfumes.isNotEmpty) ...[
                  SurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('가장 많이 뿌린 향수 TOP 5', 'Top 5 Most-Worn Perfumes'),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 12),
                        for (final (idx, stat) in report.topPerfumes.indexed) ...[
                          if (idx > 0) const SizedBox(height: 10),
                          Row(
                            children: [
                              SizedBox(
                                width: 22,
                                child: Text(
                                  '${idx + 1}',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    color: idx == 0 ? accent : muted,
                                  ),
                                ),
                              ),
                              PerfumeImage(perfume: stat.perfume, size: 42),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      stat.perfume.displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: (stat.wearCount / report.topPerfumes.first.wearCount)
                                            .clamp(0.08, 1.0),
                                        minHeight: 6,
                                        backgroundColor: accent.withValues(alpha: 0.12),
                                        color: idx == 0 ? accent : stat.perfume.color,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    tr(
                                      '${stat.wearCount}회',
                                      '${stat.wearCount}×',
                                      '${stat.wearCount}回',
                                    ),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: accent,
                                    ),
                                  ),
                                  Text(
                                    '${(stat.share * 100).round()}%',
                                    style: theme.textTheme.labelSmall?.copyWith(color: muted),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                // 3) 무드 · 장소 · 시간대 하이라이트
                SurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('나의 착향 패턴', 'Wearing Patterns'),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (report.topOccasion != null)
                            _PatternBadge(
                              icon: report.topOccasion!.icon,
                              label: tr(
                                '주요 시점 · ${report.topOccasion!.label}',
                                'Peak · ${report.topOccasion!.label}',
                                'よく使うタイミング · ${report.topOccasion!.label}',
                              ),
                              color: accent,
                            ),
                          for (final place in report.topPlaces.take(2))
                            _PatternBadge(
                              icon: Icons.place_outlined,
                              label: '#${place.label}',
                              color: const Color(0xFF4D88B8),
                            ),
                          for (final mood in report.topMoodTags.take(2))
                            _PatternBadge(
                              icon: Icons.mood_rounded,
                              label: '#${trData(mood)}',
                              color: const Color(0xFFD96E94),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              // 4) 오랜만에 꺼내 볼 향수 (최근 30일 미착향 보유 향수)
              if (report.neglectedOwned.isNotEmpty) ...[
                const SizedBox(height: 14),
                SurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('최근 30일 쉬고 있는 내 향수', 'Bottles waiting in your collection'),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          '오랜만에 한 번 뿌려볼까요? 누르면 바로 기록 화면으로 이동해요.',
                          'Tap any bottle to log a fresh wear today.',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in report.neglectedOwned)
                            ActionChip(
                              avatar: PerfumeImage(perfume: p, size: 22),
                              label: Text(p.nameLocal, style: theme.textTheme.labelMedium),
                              onPressed: () {
                                Navigator.of(context).pop();
                                showRecordSheet(context, initial: p);
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklyDayRow extends StatelessWidget {
  const _WeeklyDayRow({required this.day, required this.accent, required this.muted});

  final WeeklyDayDigest day;
  final Color accent;
  final Color muted;

  static String _weekdayLabel(int weekday) {
    const ko = ['월', '화', '수', '목', '금', '토', '일'];
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final i = (weekday - 1).clamp(0, 6);
    return tr(ko[i], en[i]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perfumeLabel = day.perfumeNames.isEmpty
        ? tr('향수 기록', 'Perfume log')
        : day.perfumeNames.take(2).join(' · ');
    final primaryPerfume = day.perfumes.isEmpty ? null : day.perfumes.first;
    final secondPerfume = day.perfumes.length > 1 ? day.perfumes[1] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${day.date.month}/${day.date.day} (${_weekdayLabel(day.date.weekday)})',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${day.weatherKind.emoji} ${day.tempC.round()}°C ${day.weatherKind.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.82),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      perfumeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tr('${day.sprayCount}회', '${day.sprayCount}×', '${day.sprayCount}回'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: muted,
                    ),
                  ),
                ],
              ),
              if (day.hashtags.isNotEmpty) ...[
                const SizedBox(height: 5),
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    for (final tag in day.hashtags.take(5))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '#${trData(tag)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (primaryPerfume != null) ...[
          const SizedBox(width: 10),
          SizedBox(
            width: secondPerfume != null ? 62 : 48,
            height: 58,
            child: Stack(
              alignment: Alignment.centerRight,
              clipBehavior: Clip.none,
              children: [
                if (secondPerfume != null)
                  Positioned(
                    left: 0,
                    bottom: 2,
                    child: Opacity(
                      opacity: 0.86,
                      child: PerfumeImage(perfume: secondPerfume, size: 40),
                    ),
                  ),
                PerfumeImage(perfume: primaryPerfume, size: 54),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StatKpiTile extends StatelessWidget {
  const _StatKpiTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.accent,
  });

  final String label;
  final String value;
  final String unit;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          RichText(
            text: TextSpan(
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: accent,
              ),
              children: [
                TextSpan(text: value),
                if (unit.isNotEmpty)
                  TextSpan(
                    text: unit,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PatternBadge extends StatelessWidget {
  const _PatternBadge({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _DnaDonutPainter extends CustomPainter {
  _DnaDonutPainter({required this.items, required this.track});

  final List<FamilyDnaStat> items;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.16;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    var start = -math.pi / 2;
    for (final item in items) {
      final sweep = math.pi * 2 * item.share;
      if (sweep <= 0) continue;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = item.color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DnaDonutPainter old) => old.items != items || old.track != track;
}
