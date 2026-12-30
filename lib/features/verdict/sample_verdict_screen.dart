import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../core/usage/usage.dart';
import '../../data/bottle_supply.dart';
import '../../data/models.dart';
import '../../data/pro_membership.dart';
import '../../data/sample_verdict.dart';
import '../../state/providers.dart';
import '../../widgets/app_background.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/bottle_badges.dart';
import '../../widgets/handwritten_text.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/scent_share_sheet.dart';
import '../../widgets/side_safe.dart';
import '../history/diary_book.dart';

/// 무료 한도를 확인한 뒤 살까 말까 결과 화면을 엽니다.
///
/// 실제로 결과 화면으로 들어갔으면 true, 결제 안내에서 취소하면 false.
Future<bool> openSampleVerdict(BuildContext context, WidgetRef ref, Perfume perfume) async {
  final pro = ref.read(proProvider);
  final opened = ref.read(openedVerdictsProvider);
  if (!canOpenVerdict(pro, opened, perfume.id)) {
    final unlocked = await showPaywallSheet(context, trigger: PaywallFeature.verdict);
    if (!unlocked || !context.mounted) return false;
  }
  await Navigator.of(context).push(SampleVerdictScreen.route(perfume));
  return true;
}

const _koNumerals = ['', '한', '두', '세', '네', '다섯', '여섯', '일곱', '여덟', '아홉', '열'];

/// 한국어 횟수 표현: 10까지는 한글 수사("세 번", "다섯 번"), 11부터는 숫자("11번").
String koTimesLabel(int n) => n >= 1 && n <= 10 ? '${_koNumerals[n]} 번' : '$n번';

/// 결과까지 남은 답: "세 번"(아직 답이 없을 때), "두 번 더" / "3 answers", "2 more answers" / "あと2回".
String answersLeftLabel(SampleVerdict verdict) {
  final left = math.max(1, kVerdictWears - verdict.total);
  final started = verdict.total > 0;
  return tr(
    started ? '${koTimesLabel(left)} 더' : koTimesLabel(left),
    enCount(left, started ? 'more answer' : 'answer'),
    started ? 'あと$left回' : '$left回',
  );
}

/// 살까 말까 결과 큰 문장(세 언어 모두 자연스럽게).
String verdictHeadline(SampleVerdict verdict) {
  final total = verdict.total;
  final yes = verdict.yes;
  final no = verdict.no;
  if (total == 0) {
    return tr('아직 답이\n모이지 않았어요', 'Not enough answers\nyet', 'まだ回答が\n集まっていません');
  }
  if (yes * 2 > total) {
    if (yes == total) {
      return tr(
        '${koTimesLabel(total)} 모두,\n또 뿌리고 싶었어요',
        'All $total times,\nI wanted to wear it again',
        '$total回とも、\nまたつけたいと思いました',
      );
    }
    return tr(
      '${koTimesLabel(total)} 중 ${koTimesLabel(yes)},\n또 뿌리고 싶었어요',
      '$yes out of $total times,\nI wanted to wear it again',
      '$total回中$yes回、\nまたつけたいと思いました',
    );
  }
  if (no * 2 > total) {
    if (no == total) {
      return tr(
        '${koTimesLabel(total)} 모두\n손이 가지 않았어요',
        'All $total times,\nI didn’t reach for it again',
        '$total回とも、\nあまり手が出ませんでした',
      );
    }
    return tr(
      '${koTimesLabel(total)} 중 ${koTimesLabel(no)}은\n손이 가지 않았어요',
      '$no out of $total times,\nI didn’t feel like wearing it again',
      '$total回中$no回は、\nあまり手が出ませんでした',
    );
  }
  return tr('아직은 마음이\n반반이에요', 'Still split\non this scent', 'まだ気持ちは\n半々です');
}

/// 잔향 문장: 남았다는 답 중 가장 긴 시간, 없으면 남지 않음 문구.
String verdictLongevityLine(SampleVerdict verdict) {
  final stayed = verdict.stayed;
  if (stayed == null) {
    return tr(
      '다시 물었을 때는 향이 남지 않았어요',
      'The scent had faded by each check-in',
      '聞き返したときは香りが残っていませんでした',
    );
  }
  final hours = stayed.inHours;
  if (hours >= 1) {
    return tr(
      '$hours시간 뒤에도 은은하게 남았어요',
      'Still lingered softly after ${enCount(hours, 'hour')}',
      '$hours時間後もほんのり残りました',
    );
  }
  final mins = math.max(1, stayed.inMinutes);
  return tr(
    '$mins분 뒤에도 은은하게 남았어요',
    'Still lingered softly after ${enCount(mins, 'minute')}',
    '$mins分後もほんのり残りました',
  );
}

String _wearAgainTagLabel(WearAgain again) => switch (again) {
  WearAgain.yes => tr('또 쓸래요', 'Again', 'また使いたい'),
  WearAgain.maybe => tr('글쎄요', 'Maybe', 'うーん'),
  WearAgain.no => tr('안 맞아요', 'Not for me', '合わない'),
};

/// 살까 말까 결과 화면 (A안: 기록 탭의 일기장 종이·고리·손글씨를 그대로 씀).
class SampleVerdictScreen extends ConsumerStatefulWidget {
  const SampleVerdictScreen({super.key, required this.perfume});

  final Perfume perfume;

  static Route<void> route(Perfume perfume) =>
      MaterialPageRoute<void>(builder: (_) => SampleVerdictScreen(perfume: perfume));

  @override
  ConsumerState<SampleVerdictScreen> createState() => _SampleVerdictScreenState();
}

class _SampleVerdictScreenState extends ConsumerState<SampleVerdictScreen> {
  bool _showAllWears = false;

  @override
  void initState() {
    super.initState();
    // 결과 화면의 첫 프레임이 보인 뒤 한 번만 연 향수를 기록하고, 처음 연 향수일 때만 숫자를 셉니다.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final id = widget.perfume.id;
      final alreadyOpened = ref.read(openedVerdictsProvider).contains(id);
      final ok = await ref.read(openedVerdictsProvider.notifier).markOpened(id);
      if (!mounted) return;
      if (!alreadyOpened && ok) {
        ref.read(usageProvider.notifier).mark(UsageMilestone.verdictOpened);
      }
    });
  }

  void _saveDecision(BottleSetting setting, BottleDecision choice) {
    HapticFeedback.selectionClick();
    final same = setting.decision == choice;
    final next = same ? setting.copyWith(clearDecision: true) : setting.copyWith(decision: choice);
    final ok = ref.read(bottleSettingsProvider.notifier).set(widget.perfume.id, next);
    if (!ok) {
      showAppToast(
        context,
        tr('저장하지 못했어요', "Couldn't save", '保存できませんでした'),
        icon: Icons.error_outline_rounded,
      );
      return;
    }
    showAppToast(
      context,
      same
          ? tr('결정을 해제했어요', 'Cleared your decision', '選択を解除しました')
          : tr(
              '저장했어요 · ${bottleDecisionLabel(choice)}',
              'Saved · ${bottleDecisionLabel(choice)}',
              '保存しました · ${bottleDecisionLabel(choice)}',
            ),
      icon: Icons.check_circle_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final quality = ref.watch(glassQualityProvider);
    final logs = ref.watch(logsProvider);
    final inCollection = ref.watch(collectionProvider).contains(widget.perfume.id);
    final setting = ref.watch(bottleSettingsProvider)[widget.perfume.id] ?? const BottleSetting();
    final isOwnedFull = inCollection && setting.kind == BottleKind.full;
    final verdict = sampleVerdictFor(widget.perfume.id, logs);
    final pad = MediaQuery.paddingOf(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    final totalWears = verdict.wears.length;
    final visibleWears = _showAllWears || totalWears <= 5
        ? verdict.wears
        : verdict.wears.sublist(totalWears - 5);
    final hiddenCount = totalWears - visibleWears.length;

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: Stack(
        children: [
          Positioned.fill(child: AppBackground(tint: widget.perfume.color)),
          SideSafe(
            child: Column(
              children: [
                SizedBox(height: pad.top + 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      GlassButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                        iconSize: 18,
                        width: 44,
                        height: 44,
                        label: tr('뒤로', 'Back', '戻る'),
                        useOwnLayer: true,
                        quality: quality,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                tr('살까 말까', 'Buy or skip?', '買う？やめる？'),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            BottleMiniBadge(
                              label: tr(
                                '샘플 ${verdict.total}번',
                                'Sample ×${verdict.total}',
                                'サンプル${verdict.total}回',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      GlassButton(
                        key: const Key('verdict_share_button'),
                        icon: const Icon(Icons.ios_share_rounded),
                        iconSize: 19,
                        width: 44,
                        height: 44,
                        label: tr('공유', 'Share', '共有'),
                        useOwnLayer: true,
                        quality: quality,
                        onTap: () => showVerdictShareCardSheet(
                          context,
                          perfume: widget.perfume,
                          verdict: verdict,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    padding: EdgeInsets.fromLTRB(24, 14, 18, pad.bottom + 24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DiaryPaperSheet(
                              child: VerdictPaperBody(
                                perfume: widget.perfume,
                                verdict: verdict,
                                wears: visibleWears,
                                hiddenCount: hiddenCount,
                                onShowMore: hiddenCount > 0
                                    ? () => setState(() => _showAllWears = true)
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (isOwnedFull)
                              Padding(
                                key: const Key('verdict_owned_full_notice'),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  tr(
                                    '지금은 본품으로 함께하고 있어요.',
                                    'You already have this as a full bottle.',
                                    '今はフルボトルで一緒に過ごしています。',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: palette.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            else ...[
                              _DecisionPrimaryButton(
                                key: const Key('verdict_decision_buy'),
                                label: bottleDecisionLabel(BottleDecision.buy),
                                selected: setting.decision == BottleDecision.buy,
                                onTap: () => _saveDecision(setting, BottleDecision.buy),
                              ),
                              const SizedBox(height: 8),
                              if (textScale >= 1.5) ...[
                                _DecisionSecondaryButton(
                                  key: const Key('verdict_decision_sampleEnough'),
                                  label: bottleDecisionLabel(BottleDecision.sampleEnough),
                                  selected: setting.decision == BottleDecision.sampleEnough,
                                  palette: palette,
                                  onTap: () => _saveDecision(setting, BottleDecision.sampleEnough),
                                ),
                                const SizedBox(height: 8),
                                _DecisionSecondaryButton(
                                  key: const Key('verdict_decision_notForMe'),
                                  label: bottleDecisionLabel(BottleDecision.notForMe),
                                  selected: setting.decision == BottleDecision.notForMe,
                                  palette: palette,
                                  onTap: () => _saveDecision(setting, BottleDecision.notForMe),
                                ),
                              ] else
                                Row(
                                  children: [
                                    Expanded(
                                      child: _DecisionSecondaryButton(
                                        key: const Key('verdict_decision_sampleEnough'),
                                        label: bottleDecisionLabel(BottleDecision.sampleEnough),
                                        selected: setting.decision == BottleDecision.sampleEnough,
                                        palette: palette,
                                        onTap: () =>
                                            _saveDecision(setting, BottleDecision.sampleEnough),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _DecisionSecondaryButton(
                                        key: const Key('verdict_decision_notForMe'),
                                        label: bottleDecisionLabel(BottleDecision.notForMe),
                                        selected: setting.decision == BottleDecision.notForMe,
                                        palette: palette,
                                        onTap: () =>
                                            _saveDecision(setting, BottleDecision.notForMe),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                            const SizedBox(height: 10),
                            Text(
                              tr(
                                '내 기록으로만 정리했어요.',
                                'Based only on your own logs.',
                                '自分の記録だけでまとめました。',
                              ),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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

/// 일기장 종이 안의 살까 말까 본문. 결과 화면과 9:16 공유 카드가 함께 씁니다.
/// 산 값은 절대 표시하지 않습니다.
class VerdictPaperBody extends StatelessWidget {
  const VerdictPaperBody({
    super.key,
    required this.perfume,
    required this.verdict,
    required this.wears,
    this.hiddenCount = 0,
    this.onShowMore,
    this.compact = false,
    this.poster = false,
  });

  final Perfume perfume;
  final SampleVerdict verdict;
  final List<SprayLog> wears;
  final int hiddenCount;
  final VoidCallback? onShowMore;
  final bool compact;
  final bool poster;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final accent = theme.colorScheme.primary;
    final headlineLines = verdictHeadline(verdict).split('\n');
    final longevity = verdictLongevityLine(verdict);
    final headSize = poster
        ? (L.isJa ? 19.5 : 26.5)
        : compact
        ? (L.isJa ? 15.0 : 20.0)
        : (L.isJa ? 20.0 : 25.0);
    final subSize = poster
        ? (L.isJa ? 15.0 : 20.5)
        : compact
        ? (L.isJa ? 12.5 : 16.0)
        : (L.isJa ? 15.5 : 20.0);
    final bottleSize = poster ? 72.0 : (compact ? 54.0 : 74.0);
    final rowPadding = poster
        ? (wears.length <= 3 ? 10.5 : 7.5)
        : compact
        ? 5.0
        : 8.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            PerfumeImage(perfume: perfume, size: bottleSize),
            SizedBox(width: compact ? 10 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (perfume.brandLocal.isNotEmpty)
                    Text(
                      perfume.brandLocal,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: compact ? 10 : 12,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  Text(
                    perfume.nameLocal,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontSize: poster ? 19 : (compact ? 16 : 20),
                      fontWeight: FontWeight.w800,
                      color: palette.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: poster ? 14 : (compact ? 8 : 12)),
        for (final line in headlineLines) ...[
          HandwrittenText(line, fontSize: headSize, maxLines: 2, color: accent),
          Container(height: 1, color: palette.paperLine),
          SizedBox(height: poster ? 5 : (compact ? 2 : 4)),
        ],
        HandwrittenText(longevity, fontSize: subSize, maxLines: 2, color: palette.ink),
        Container(height: 1, color: palette.paperLine),
        SizedBox(height: poster ? 10 : (compact ? 6 : 10)),
        if (hiddenCount > 0 && onShowMore != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('verdict_show_more'),
              onPressed: onShowMore,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              child: Text(
                tr(
                  '이전 기록 더 보기 ($hiddenCount건)',
                  'Show earlier (${enCount(hiddenCount, 'log')})',
                  '以前の記録を見る（$hiddenCount件）',
                ),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        for (final (i, log) in wears.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: palette.paperLine),
          _WearHistoryRow(log: log, compact: compact, verticalPadding: rowPadding),
        ],
      ],
    );
  }
}

class _WearHistoryRow extends StatelessWidget {
  const _WearHistoryRow({required this.log, required this.compact, required this.verticalPadding});

  final SprayLog log;
  final bool compact;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final d = log.sprayedAt;
    final date = '${d.month}/${d.day}';
    final detail = [
      log.occasion.label,
      if (log.weatherTempC != null) '${log.weatherTempC!.round()}°',
    ].join(' · ');
    final again = log.check?.again;

    Widget? tag;
    if (again != null) {
      final (bg, fg) = switch (again) {
        WearAgain.yes => (
          dark ? const Color(0xFF213C33) : const Color(0xFFDDEFE7),
          dark ? const Color(0xFFAEE2CC) : const Color(0xFF29584A),
        ),
        WearAgain.maybe => (
          dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFEEE6E9),
          palette.inkSoft,
        ),
        WearAgain.no => (
          dark ? const Color(0xFF452432) : const Color(0xFFF9DCE5),
          dark ? const Color(0xFFFFC1D4) : const Color(0xFF942D56),
        ),
      };
      tag = Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: compact ? 1.5 : 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
        child: Text(
          _wearAgainTagLabel(again),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: compact ? 9.5 : 11,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      );
    }

    final day = ConstrainedBox(
      constraints: BoxConstraints(minWidth: compact ? 34 : 44),
      child: Text(
        date,
        maxLines: 1,
        style: theme.textTheme.labelMedium?.copyWith(
          fontSize: compact ? 10.5 : 12.5,
          fontWeight: FontWeight.w800,
          color: palette.ink,
        ),
      ),
    );
    final about = Text(
      detail,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodySmall?.copyWith(
        fontSize: compact ? 10.5 : 12.5,
        color: palette.ink,
      ),
    );
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 좁게 나눈 화면에서 큰 글자를 쓰면 날짜와 답만으로 한 줄이 차므로, 상황은 아랫줄에 적습니다.
          if (tag != null && constraints.maxWidth < 110 * scale) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    day,
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: tag,
                      ),
                    ),
                  ],
                ),
                about,
              ],
            );
          }
          return Row(
            children: [
              day,
              const SizedBox(width: 8),
              Expanded(child: about),
              if (tag != null) ...[const SizedBox(width: 6), tag],
            ],
          );
        },
      ),
    );
  }
}

class _DecisionPrimaryButton extends StatelessWidget {
  const _DecisionPrimaryButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, 50),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (selected) ...[const Icon(Icons.check_rounded, size: 18), const SizedBox(width: 6)],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DecisionSecondaryButton extends StatelessWidget {
  const _DecisionSecondaryButton({
    super.key,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final bg = selected
        ? accent
        : (dark ? accent.withValues(alpha: 0.22) : const Color(0xFFF9DCE5));
    final fg = selected
        ? theme.colorScheme.onPrimary
        : (dark ? const Color(0xFFFFC1D4) : const Color(0xFF942D56));
    return Semantics(
      button: true,
      selected: selected,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.chip)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (selected) ...[const Icon(Icons.check_rounded, size: 16), const SizedBox(width: 4)],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(color: fg, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
