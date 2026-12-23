import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../data/diary_place.dart';
import '../../data/models.dart';
import '../../data/pro_membership.dart';
import '../../data/scent_stats.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/pill_toggle.dart';
import '../../widgets/scent_share_sheet.dart';
import '../../widgets/surface_card.dart';
import '../record/record_sheet.dart';

/// 주간 · 월간 · 3개월 · 전체 향기 통계 및 향조 DNA 리포트 시트.
Future<void> showScentStatsSheet(BuildContext context) async {
  HapticFeedback.selectionClick();
  final picked = await showModalBottomSheet<Perfume?>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _ScentStatsSheet(),
  );
  if (picked != null && context.mounted) {
    await showRecordSheet(context, initial: picked);
  }
}

class _ScentStatsSheet extends ConsumerStatefulWidget {
  const _ScentStatsSheet();

  @override
  ConsumerState<_ScentStatsSheet> createState() => _ScentStatsSheetState();
}

class _ScentStatsSheetState extends ConsumerState<_ScentStatsSheet> {
  late StatsRange _range = ref.read(isProProvider) ? StatsRange.thisMonth : StatsRange.lastWeek;

  // 같은 입력 조합에서 불필요한 통계 재집계를 피합니다.
  List<SprayLog>? _cLogs;
  Map<String, Perfume>? _cById;
  Set<String>? _cOwned;
  StatsRange? _cRange;
  DateTime? _cDay;
  ScentStatsReport? _cReport;

  ScentStatsReport _getReport({
    required List<SprayLog> logs,
    required Map<String, Perfume> byId,
    required Set<String> owned,
    required StatsRange range,
    required DateTime now,
  }) {
    if (_cReport != null &&
        identical(_cLogs, logs) &&
        identical(_cById, byId) &&
        identical(_cOwned, owned) &&
        _cRange == range &&
        isSameScentStatsCacheDay(_cDay, now)) {
      return _cReport!;
    }
    _cLogs = logs;
    _cById = byId;
    _cOwned = owned;
    _cRange = range;
    _cDay = now;
    return _cReport = computeScentStats(
      logs: logs,
      catalogById: byId,
      ownedIds: owned,
      range: range,
      now: now,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final dark = theme.brightness == Brightness.dark;
    final pro = ref.watch(proProvider);
    final logs = ref.watch(logsProvider);
    final byId = ref.watch(catalogByIdProvider);
    final owned = ref.watch(collectionProvider);

    final isLocked = pro.isStatsLocked(_range);
    final now = DateTime.now();
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.86;

    final rawReport = _getReport(logs: logs, byId: byId, owned: owned, range: _range, now: now);
    final displayReport = isLocked && rawReport.totalLogs == 0
        ? _buildLockedPreviewReport(range: _range, now: now, catalogById: byId)
        : rawReport;

    final statsContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 핵심 KPI 4종
        Row(
          children: [
            Expanded(
              child: _StatKpiTile(
                label: tr('기록', 'Logs', '記録'),
                value: '${displayReport.totalLogs}',
                unit: tr('건', '', '件'),
                accent: accent,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatKpiTile(
                label: tr('총 분사', 'Sprays', '総プッシュ'),
                value: '${displayReport.totalSprays}',
                unit: tr('회', '', '回'),
                accent: accent,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatKpiTile(
                label: tr('착향일', 'Days', 'つけた日'),
                value: '${displayReport.activeDays}',
                unit: tr('일', 'd', '日'),
                accent: accent,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatKpiTile(
                label: tr('레이어링', 'Layered', '重ね付け'),
                value: '${displayReport.layeredLogs}',
                unit: tr('회', '', '回'),
                accent: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (displayReport.totalLogs == 0)
          SurfaceCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.auto_graph_rounded, size: 36, color: accent.withValues(alpha: 0.6)),
                const SizedBox(height: 8),
                Text(
                  tr(
                    '이 기간에 남긴 분사 기록이 아직 없어요.',
                    'No spray logs in this period yet.',
                    'この期間のスプレー記録はまだありません。',
                  ),
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    '향수를 기록하면 나의 향조 DNA와 월간 결산이 자동으로 채워져요.',
                    'Log your scents to unlock your Scent DNA and monthly recap.',
                    '記録を続けると、あなたの香調DNAと月間レポートが自動で作成されます。',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          )
        else ...[
          // 0) 1주일 탭 전용: 날짜별 날씨 · 향수 · 해시태그 간략 타임라인
          if (_range == StatsRange.lastWeek && displayReport.weeklyDays.isNotEmpty) ...[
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
                          tr(
                            '최근 1주일 날씨 · 해시태그',
                            "Past Week's Weather & Hashtags",
                            '直近1週間の天気・ハッシュタグ',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final (idx, day) in displayReport.weeklyDays.indexed) ...[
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
          if (displayReport.familyDna.isNotEmpty) ...[
            SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('나의 향조 DNA', 'My Scent DNA', 'あなたの香調DNA'),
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
                            items: displayReport.familyDna,
                            track: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                          ),
                          // 도넛 크기는 고정이라 글자를 크게 쓰면 안쪽에 맞춰 줄입니다.
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 72),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 112),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${(displayReport.familyDna.first.share * 100).round()}%',
                                        style: theme.textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w900,
                                          color: displayReport.familyDna.first.color,
                                        ),
                                      ),
                                      Text(
                                        displayReport.familyDna.first.label,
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
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          children: [
                            for (final item in displayReport.familyDna)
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
          if (displayReport.topPerfumes.isNotEmpty) ...[
            SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('가장 많이 뿌린 향수 TOP 5', 'Top 5 Most-Sprayed Perfumes', 'よく使った香水 TOP 5'),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  for (final (idx, stat) in displayReport.topPerfumes.indexed) ...[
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
                                  value:
                                      (stat.sprayCount / displayReport.topPerfumes.first.sprayCount)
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
                            // 영어('12 sprays')는 길어서, 좁은 화면·큰 글씨에서는 줄여 한 줄로 둡니다.
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 84),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  tr(
                                    '${stat.sprayCount}회',
                                    enCount(stat.sprayCount, 'spray'),
                                    '${stat.sprayCount}回',
                                  ),
                                  maxLines: 1,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: accent,
                                  ),
                                ),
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
                  tr('나의 착향 패턴', 'Wearing Patterns', 'あなたの香りのつけ方'),
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (displayReport.topOccasion != null)
                      _PatternBadge(
                        icon: displayReport.topOccasion!.icon,
                        label: tr(
                          '주요 시점 · ${displayReport.topOccasion!.label}',
                          'Most often · ${displayReport.topOccasion!.label}',
                          'よく使うタイミング · ${displayReport.topOccasion!.label}',
                        ),
                        color: accent,
                      ),
                    for (final place in displayReport.topPlaces.take(2))
                      _PatternBadge(
                        icon: Icons.place_outlined,
                        label: '#${place.label}',
                        color: const Color(0xFF4D88B8),
                      ),
                    for (final mood in displayReport.topMoodTags.take(2))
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
        if (!isLocked && displayReport.neglectedOwned.isNotEmpty) ...[
          const SizedBox(height: 14),
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('최근 30일 쉬고 있는 내 향수', 'Bottles waiting in your collection', '最近30日お休み中の香水'),
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    '오랜만에 한 번 뿌려볼까요? 누르면 바로 기록 화면으로 이동해요.',
                    'Tap any bottle to log a fresh wear today.',
                    '久しぶりにまとってみませんか？タップで記録画面へ進みます。',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in displayReport.neglectedOwned)
                      ActionChip(
                        avatar: PerfumeImage(perfume: p, size: 22),
                        label: Text(p.nameLocal, style: theme.textTheme.labelMedium),
                        onPressed: () => Navigator.of(context).pop(p),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );

    return SafeArea(
      child: SizedBox(
        height: sheetHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 아주 작은 화면(플립 커버)에서 글자를 크게 써도 넘치지 않게, 제목 칸이 길어지면 따로 스크롤합니다.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: math.max(120, sheetHeight - 80)),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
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
                                tr('향기 통계 · 결산', 'Scent Stats & Recap', '香りレポート'),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                displayReport.periodTitle,
                                style: theme.textTheme.bodySmall?.copyWith(color: muted),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: isLocked || rawReport.totalLogs == 0
                              ? null
                              : () => showStatsShareCardSheet(context, report: rawReport),
                          icon: const Icon(Icons.ios_share_rounded, size: 16),
                          label: Text(tr('결산 공유', 'Share', '共有')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    PillToggle(
                      labels: [
                        for (final r in StatsRange.values)
                          pro.isStatsLocked(r) ? '${r.label} 🔒' : r.label,
                      ],
                      index: StatsRange.values.indexOf(_range),
                      width: double.infinity,
                      onChanged: (i) {
                        HapticFeedback.selectionClick();
                        setState(() => _range = StatsRange.values[i]);
                      },
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: isLocked
                  ? Stack(
                      children: [
                        Positioned.fill(
                          child: ExcludeSemantics(
                            child: IgnorePointer(
                              child: RepaintBoundary(
                                child: ClipRect(
                                  child: ImageFiltered(
                                    imageFilter: ImageFilter.blur(
                                      sigmaX: 6.5,
                                      sigmaY: 6.5,
                                      tileMode: TileMode.decal,
                                    ),
                                    child: SingleChildScrollView(
                                      physics: const NeverScrollableScrollPhysics(),
                                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                                      child: statsContent,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  theme.colorScheme.surface.withValues(alpha: dark ? 0.14 : 0.12),
                                  theme.colorScheme.surface.withValues(alpha: dark ? 0.44 : 0.36),
                                  theme.colorScheme.surface.withValues(alpha: dark ? 0.72 : 0.64),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                            child: _StatsProLockCard(
                              range: _range,
                              accent: accent,
                              muted: muted,
                              onUpgrade: () =>
                                  showPaywallSheet(context, trigger: PaywallFeature.stats),
                              onBackToWeek: () {
                                HapticFeedback.selectionClick();
                                setState(() => _range = StatsRange.lastWeek);
                              },
                            ),
                          ),
                        ),
                      ],
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                      child: statsContent,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 기록이 아직 없는 기간을 잠금 상태로 미리 볼 때, 차트·랭킹 실루엣을 보여 주기 위한 샘플 리포트.
ScentStatsReport _buildLockedPreviewReport({
  required StatsRange range,
  required DateTime now,
  required Map<String, Perfume> catalogById,
}) {
  final (logs, sprays, days, layered) = switch (range) {
    StatsRange.thisMonth => (18, 54, 14, 4),
    StatsRange.last3Months => (52, 158, 41, 12),
    StatsRange.allTime => (128, 386, 96, 31),
    StatsRange.lastWeek => (6, 18, 5, 1),
  };
  final samplePerfumes = catalogById.values.take(5).toList();
  const shares = [0.34, 0.24, 0.18, 0.14, 0.10];
  final topPerfumes = [
    for (final (idx, p) in samplePerfumes.indexed)
      PerfumeWearStat(
        perfume: p,
        wearCount: math.max(1, (logs * shares[idx]).round()),
        sprayCount: math.max(2, (sprays * shares[idx]).round()),
        share: shares[idx],
      ),
  ];
  return ScentStatsReport(
    range: range,
    anchorDate: now,
    totalLogs: logs,
    totalSprays: sprays,
    activeDays: days,
    uniquePerfumes: samplePerfumes.length,
    layeredLogs: layered,
    topPerfumes: topPerfumes,
    familyDna: const [
      FamilyDnaStat(
        keyKo: '플로럴',
        labelEn: 'Floral',
        count: 42,
        share: 0.42,
        color: Color(0xFFD96E94),
      ),
      FamilyDnaStat(
        keyKo: '우디',
        labelEn: 'Woody',
        count: 26,
        share: 0.26,
        color: Color(0xFF9C7248),
      ),
      FamilyDnaStat(
        keyKo: '시트러스',
        labelEn: 'Citrus',
        count: 18,
        share: 0.18,
        color: Color(0xFFE0A43B),
      ),
      FamilyDnaStat(
        keyKo: '머스크',
        labelEn: 'Musk',
        count: 14,
        share: 0.14,
        color: Color(0xFF7B87A8),
      ),
    ],
    topMoodTags: const ['설레임', '차분함'],
    topPlaces: const [DiaryPlace.cafe, DiaryPlace.office],
    neglectedOwned: const [],
    topOccasion: Occasion.beforeWork,
  );
}

class _StatsProLockCard extends StatelessWidget {
  const _StatsProLockCard({
    required this.range,
    required this.accent,
    required this.muted,
    required this.onUpgrade,
    required this.onBackToWeek,
  });

  final StatsRange range;
  final Color accent;
  final Color muted;
  final VoidCallback onUpgrade;
  final VoidCallback onBackToWeek;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: dark ? 0.90 : 0.92),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accent.withValues(alpha: 0.30)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.36 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [accent, const Color(0xFFD4A34A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.lock_open_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'AROMEMO',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 3.2,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [accent, const Color(0xFFD4A34A)]),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'PRO',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            switch (range) {
              StatsRange.lastWeek => tr(
                '1주일 향기 결산을 열어보세요',
                'Unlock Your Weekly Recap',
                '1週間の香りレポートを解放',
              ),
              StatsRange.thisMonth => tr(
                '이번 달 향기 결산을 열어보세요',
                'Unlock Your Monthly Recap',
                '今月の香りレポートを解放',
              ),
              StatsRange.last3Months => tr(
                '3개월 향기 결산을 열어보세요',
                'Unlock Your 3-Month Recap',
                '3か月の香りレポートを解放',
              ),
              StatsRange.allTime => tr(
                '전체 향기 결산을 열어보세요',
                'Unlock Your All-Time Recap',
                '全期間の香りレポートを解放',
              ),
            },
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              '향조 DNA 도넛 차트 · 가장 많이 뿌린 TOP 5 · 착향 패턴과 월간·3개월·전체 결산을 모두 확인할 수 있어요.',
              'Explore your Scent DNA donut chart, Top 5 most-worn perfumes, and wearing patterns across Monthly, 3-Month, and All-Time recaps.',
              '香調DNAドーナツチャート・よく使ったTOP 5・香りのつけ方を今月・3か月・全期間で確認できます。',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.45),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onUpgrade,
              icon: const Icon(Icons.auto_awesome_rounded, size: 17),
              label: Text(
                tr('AROMEMO PRO 시작하기', 'Start AROMEMO PRO', 'AROMEMO PROを始める'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              '월간 · 연간 · 평생 소장 중에서 고를 수 있어요',
              'Choose monthly, annual, or lifetime',
              '月額・年額・買い切りから選べます',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(color: muted),
          ),
          TextButton(
            onPressed: onBackToWeek,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: muted,
            ),
            child: Text(tr('무료 1주일 통계로 돌아가기', 'Back to free 1-week stats', '無料の1週間統計に戻る')),
          ),
        ],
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
    const ja = ['月', '火', '水', '木', '金', '土', '日'];
    final i = (weekday - 1).clamp(0, 6);
    return tr(ko[i], en[i], ja[i]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perfumeLabel = day.perfumeNames.isEmpty
        ? tr('향수 기록', 'Perfume log', '香りの記録')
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
                  // 그날 저장된 날씨가 있을 때만 보여 줍니다.
                  if (day.weatherKind case final weather?) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          [
                            weather.emoji,
                            if (day.tempC case final t?) '${t.round()}°C',
                            weather.label,
                          ].join(' '),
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
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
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
