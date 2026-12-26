import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../core/usage/usage.dart';
import '../../data/bottle_supply.dart';
import '../../data/models.dart';
import '../../data/sample_verdict.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/bottle_badges.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/surface_card.dart';
import '../verdict/sample_verdict_screen.dart';

/// 다시 묻기 카드 부위 요약: 좌우 같은 횟수는 하나로 합쳐 보여 줍니다(일기 카드는 기존 summaryOf 유지).
String wearCheckPartsSummary(Map<BodyPart, int> points) {
  const pairs = <(BodyPart, BodyPart, String, String, String)>[
    (BodyPart.earL, BodyPart.earR, '귀 뒤', 'Behind ears', '耳の裏'),
    (BodyPart.neckL, BodyPart.neckR, '목', 'Neck', '首'),
    (BodyPart.collarboneL, BodyPart.collarboneR, '쇄골', 'Collarbones', '鎖骨'),
    (BodyPart.elbowL, BodyPart.elbowR, '팔 안쪽', 'Inner elbows', '肘の内側'),
    (BodyPart.wristL, BodyPart.wristR, '손목', 'Wrists', '手首'),
    (BodyPart.kneeBackL, BodyPart.kneeBackR, '무릎 뒤', 'Behind knees', '膝の裏'),
    (BodyPart.ankleL, BodyPart.ankleR, '발목', 'Ankles', '足首'),
  ];
  final byPart = <BodyPart, (BodyPart, BodyPart, String, String, String)>{
    for (final p in pairs) ...{p.$1: p, p.$2: p},
  };
  final consumed = <BodyPart>{};
  final out = <String>[];
  String countLabel(String name, int n) => tr('$name $n번', '$name ×$n', '$name $n回');

  for (final MapEntry(key: part, value: count) in points.entries) {
    if (count <= 0 || consumed.contains(part)) continue;
    final pair = byPart[part];
    if (pair != null) {
      final (left, right, ko, en, ja) = pair;
      final lc = points[left] ?? 0;
      final rc = points[right] ?? 0;
      if (lc > 0 && lc == rc) {
        consumed
          ..add(left)
          ..add(right);
        out.add(countLabel(tr(ko, en, ja), lc + rc));
        continue;
      }
    }
    consumed.add(part);
    out.add(countLabel(part.label, count));
  }
  return out.join(' · ');
}

/// 방금 답을 저장해 완료 상태로 보이는 다시 묻기 카드 정보.
class WearCheckAnswered {
  const WearCheckAnswered({required this.perfumeId, required this.logId, required this.sprayedAt});

  final String perfumeId;
  final String logId;
  final DateTime sprayedAt;
}

class WearCheckAnsweredController extends Notifier<WearCheckAnswered?> {
  @override
  WearCheckAnswered? build() => null;

  void set(WearCheckAnswered value) => state = value;

  void clear() => state = null;
}

/// 홈에서 다시 묻기 카드가 완료 상태로 남아 있는지(로그인 권유 카드와 겹치지 않도록 공유).
final wearCheckAnsweredProvider = NotifierProvider<WearCheckAnsweredController, WearCheckAnswered?>(
  WearCheckAnsweredController.new,
);

/// 홈 '오늘' 카드 바로 아래에 나오는 샘플 다시 묻기 카드.
///
/// `pendingWearCheckProvider`가 있을 때만 보이고, 두 질문에 모두 답해 저장되면
/// '고마워요' 없이 조용히 남은 횟수 점 또는 '결과 보기' 상태로 바뀝니다.
class WearCheckCard extends ConsumerStatefulWidget {
  const WearCheckCard({super.key});

  @override
  ConsumerState<WearCheckCard> createState() => _WearCheckCardState();
}

class _WearCheckCardState extends ConsumerState<WearCheckCard> {
  String? _draftLogId;
  ScentStay? _stay;
  WearAgain? _again;
  bool _saving = false;
  final Set<String> _countedLogIds = <String>{};
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // 앱으로 돌아오면 'N시간 전'과 다시 고르기(24시간)를 지금 시각으로 다시 그립니다.
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _syncDraftLog(String? logId) {
    if (_draftLogId == logId) return;
    _draftLogId = logId;
    _stay = null;
    _again = null;
  }

  Future<void> _selectStay(SprayLog log, ScentStay stay) async {
    if (_saving) return;
    HapticFeedback.selectionClick();
    setState(() => _stay = _stay == stay ? null : stay);
    if (_stay != null && _again != null) await _commit(log, _stay!, _again!);
  }

  Future<void> _selectAgain(SprayLog log, WearAgain again) async {
    if (_saving) return;
    HapticFeedback.selectionClick();
    setState(() => _again = _again == again ? null : again);
    if (_stay != null && _again != null) await _commit(log, _stay!, _again!);
  }

  Future<void> _commit(SprayLog log, ScentStay stay, WearAgain again) async {
    _saving = true;
    final answeredAt = ref.read(diaryClockProvider)();
    final ok = await ref
        .read(logsProvider.notifier)
        .saveWearCheck(log.id, WearCheck(stay: stay, again: again, answeredAt: answeredAt));
    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      showAppToast(
        context,
        tr('저장하지 못했어요. 다시 시도해 주세요', "Couldn't save. Please try again.", '保存できませんでした。もう一度お試しください。'),
        icon: Icons.error_outline_rounded,
      );
      return;
    }
    if (_countedLogIds.add(log.id)) {
      ref.read(usageProvider.notifier).mark(UsageMilestone.sampleRechecked);
    }
    ref
        .read(wearCheckAnsweredProvider.notifier)
        .set(WearCheckAnswered(perfumeId: log.perfumeId, logId: log.id, sprayedAt: log.sprayedAt));
    setState(() {
      _saving = false;
      _draftLogId = null;
      _stay = null;
      _again = null;
    });
  }

  void _dismissPending(SprayLog log) {
    HapticFeedback.selectionClick();
    setState(() {
      _draftLogId = null;
      _stay = null;
      _again = null;
    });
    ref.read(wearCheckDismissedProvider.notifier).dismiss(log.id);
  }

  void _closeAnswered() {
    HapticFeedback.selectionClick();
    ref.read(wearCheckAnsweredProvider.notifier).clear();
  }

  Future<void> _repickAnswered(WearCheckAnswered answered) async {
    if (_saving) return;
    HapticFeedback.selectionClick();
    setState(() => _saving = true);
    final ok = await ref.read(logsProvider.notifier).saveWearCheck(answered.logId, null);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) {
      showAppToast(
        context,
        tr('저장하지 못했어요. 다시 시도해 주세요', "Couldn't save. Please try again.", '保存できませんでした。もう一度お試しください。'),
        icon: Icons.error_outline_rounded,
      );
      return;
    }
    ref.read(wearCheckAnsweredProvider.notifier).clear();
  }

  Future<void> _openVerdict(Perfume perfume) async {
    final opened = await openSampleVerdict(context, ref, perfume);
    if (opened && mounted) {
      ref.read(wearCheckAnsweredProvider.notifier).clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(pendingWearCheckProvider);
    final answered = ref.watch(wearCheckAnsweredProvider);
    final logs = ref.watch(logsProvider);
    final byId = ref.watch(catalogByIdProvider);
    final settings = ref.watch(bottleSettingsProvider);
    final now = ref.watch(diaryClockProvider)();

    if (pending != null) {
      _syncDraftLog(pending.id);
      final perfume = byId[pending.perfumeId];
      if (perfume == null) return const SizedBox.shrink();
      final verdict = sampleVerdictFor(perfume.id, logs);
      return Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.md, AppSpace.screen, 0),
        child: _AskingCard(
          log: pending,
          perfume: perfume,
          verdict: verdict,
          now: now,
          stay: _stay,
          again: _again,
          saving: _saving,
          onStay: (s) => _selectStay(pending, s),
          onAgain: (a) => _selectAgain(pending, a),
          onClose: () => _dismissPending(pending),
        ),
      );
    }

    if (answered == null) return const SizedBox.shrink();
    final perfume = byId[answered.perfumeId];
    if (perfume == null) return const SizedBox.shrink();
    final verdict = sampleVerdictFor(perfume.id, logs);
    final logStillExists = logs.any((l) => l.id == answered.logId && l.check != null);
    final isSample = (settings[answered.perfumeId]?.kind ?? BottleKind.full) == BottleKind.sample;
    final within24h = now.difference(answered.sprayedAt) < const Duration(hours: 24);
    final canRepick = logStillExists && isSample && within24h;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.md, AppSpace.screen, 0),
      child: _AnsweredCard(
        perfume: perfume,
        verdict: verdict,
        saving: _saving,
        onClose: _closeAnswered,
        onRepick: canRepick ? () => _repickAnswered(answered) : null,
        onOpenVerdict: () => _openVerdict(perfume),
      ),
    );
  }
}

class _AskingCard extends StatelessWidget {
  const _AskingCard({
    required this.log,
    required this.perfume,
    required this.verdict,
    required this.now,
    required this.stay,
    required this.again,
    required this.saving,
    required this.onStay,
    required this.onAgain,
    required this.onClose,
  });

  final SprayLog log;
  final Perfume perfume;
  final SampleVerdict verdict;
  final DateTime now;
  final ScentStay? stay;
  final WearAgain? again;
  final bool saving;
  final ValueChanged<ScentStay> onStay;
  final ValueChanged<WearAgain> onAgain;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final hours = math.max(1, now.difference(log.sprayedAt).inHours);
    final parts = wearCheckPartsSummary(log.points);
    final timeAndParts = [
      tr('$hours시간 전', '${hours}h ago', '$hours時間前'),
      if (parts.isNotEmpty) parts,
    ].join(' · ');
    final remaining = math.max(0, kVerdictWears - verdict.total);
    final progressText = verdict.ready
        ? tr('답을 더하면 결과가 새로 정리돼요', 'Your verdict updates with this answer', '答えると結果が更新されます')
        : remaining == 1
        ? tr('이번에 답하면 결과가 나와요', 'Answer this to see your verdict', 'これに答えると結果が出ます')
        : tr(
            '${koTimesLabel(remaining)} 더 답하면 결과가 나와요',
            '${enCount(remaining, 'more answer')} to see your verdict',
            'あと$remaining回答えると結果が出ます',
          );

    return SurfaceCard(
      key: const Key('wear_check_card'),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: PerfumeImage(perfume: perfume, size: 70),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('아까 그 향, 지금 어때요?', 'How is that scent now?', 'さっきの香り、今はどう？'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          perfume.displayName,
                          style: theme.textTheme.bodySmall?.copyWith(color: muted),
                        ),
                        BottleMiniBadge(label: bottleKindLabel(BottleKind.sample), compact: true),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(timeAndParts, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                  ],
                ),
              ),
              IconButton(
                key: const Key('wear_check_close'),
                tooltip: tr('닫기', 'Close', '閉じる'),
                constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                onPressed: saving ? null : onClose,
                // 색을 정하지 않으면 홈 화면 틀의 기본값인 파란색을 물려받습니다.
                icon: Icon(Icons.close_rounded, size: 20, color: muted),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('아직 향이 나나요?', 'Can you still smell it?', 'まだ香っていますか？'),
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                _ChoiceRow<ScentStay>(
                  options: [
                    (ScentStay.strong, tr('잘 나요', 'Strong', 'しっかり')),
                    (ScentStay.soft, tr('은은해요', 'Soft', 'ほんのり')),
                    (ScentStay.gone, tr('안 나요', 'Gone', '消えた')),
                  ],
                  selected: stay,
                  keyOf: (v) => Key('wear_check_stay_${v.name}'),
                  onSelected: saving ? null : onStay,
                ),
                const SizedBox(height: 14),
                Text(
                  tr('또 뿌리고 싶어요?', 'Would you wear it again?', 'またつけたいですか？'),
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                _ChoiceRow<WearAgain>(
                  options: [
                    (WearAgain.yes, tr('네', 'Yes', 'はい')),
                    (WearAgain.maybe, tr('글쎄요', 'Maybe', 'うーん')),
                    (WearAgain.no, tr('아니요', 'No', 'いいえ')),
                  ],
                  selected: again,
                  keyOf: (v) => Key('wear_check_again_${v.name}'),
                  onSelected: saving ? null : onAgain,
                ),
                const SizedBox(height: 16),
                Divider(height: 1, thickness: 1, color: palette.paperLine),
                const SizedBox(height: 12),
                _VerdictDotsRow(filled: verdict.total, label: progressText),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnsweredCard extends StatelessWidget {
  const _AnsweredCard({
    required this.perfume,
    required this.verdict,
    required this.saving,
    required this.onClose,
    required this.onRepick,
    required this.onOpenVerdict,
  });

  final Perfume perfume;
  final SampleVerdict verdict;
  final bool saving;
  final VoidCallback onClose;
  final VoidCallback? onRepick;
  final VoidCallback onOpenVerdict;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final remaining = math.max(0, kVerdictWears - verdict.total);
    final statusLine = verdict.ready
        ? tr('살까 말까 결과가 준비됐어요', 'Your buy-or-skip verdict is ready', '「買う？やめる？」の結果が出ました')
        : tr(
            '${koTimesLabel(remaining)} 더 뿌리면 결과가 나와요',
            remaining == 1
                ? 'Wear once more for your verdict'
                : 'Wear $remaining more times for your verdict',
            'あと$remaining回つけると結果が出ます',
          );

    return SurfaceCard(
      key: const Key('wear_check_card'),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PerfumeImage(perfume: perfume, size: 46),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          perfume.displayName,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        BottleMiniBadge(label: bottleKindLabel(BottleKind.sample), compact: true),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _VerdictDotsRow(filled: verdict.total, label: statusLine, textColor: muted),
                  ],
                ),
              ),
              IconButton(
                key: const Key('wear_check_close'),
                tooltip: tr('닫기', 'Close', '閉じる'),
                constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                onPressed: onClose,
                // 색을 정하지 않으면 홈 화면 틀의 기본값인 파란색을 물려받습니다.
                icon: Icon(Icons.close_rounded, size: 20, color: muted),
              ),
            ],
          ),
          if (verdict.ready) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: FilledButton(
                key: const Key('wear_check_verdict_button'),
                onPressed: onOpenVerdict,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  shape: const StadiumBorder(),
                ),
                child: Text(tr('결과 보기', 'See verdict', '結果を見る')),
              ),
            ),
          ],
          if (onRepick != null) ...[
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('wear_check_repick_button'),
                onPressed: saving ? null : onRepick,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  foregroundColor: muted,
                ),
                child: Text(
                  tr('다시 고르기', 'Change answer', '選び直す'),
                  style: theme.textTheme.labelMedium?.copyWith(color: muted),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.options,
    required this.selected,
    required this.keyOf,
    required this.onSelected,
  });

  final List<(T value, String label)> options;
  final T? selected;
  final Key Function(T value) keyOf;
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    Widget pill(T value, String label, {required bool stretch}) {
      final on = selected == value;
      final child = Text(
        label,
        maxLines: stretch ? 1 : 2,
        textAlign: TextAlign.center,
        style: theme.textTheme.labelLarge?.copyWith(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: on ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
        ),
      );
      return Semantics(
        container: true,
        button: true,
        selected: on,
        label: label,
        excludeSemantics: true,
        onTap: onSelected == null ? null : () => onSelected!(value),
        child: Material(
          color: on ? accent : (dark ? Colors.white.withValues(alpha: 0.08) : Colors.white),
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: keyOf(value),
            onTap: onSelected == null ? null : () => onSelected!(value),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: on
                      ? accent
                      : (dark ? Colors.white.withValues(alpha: 0.16) : palette.paperLine),
                ),
              ),
              alignment: Alignment.center,
              child: stretch ? FittedBox(fit: BoxFit.scaleDown, child: child) : child,
            ),
          ),
        ),
      );
    }

    if (textScale >= 1.5) {
      return Wrap(
        spacing: 7,
        runSpacing: 7,
        children: [for (final (value, label) in options) pill(value, label, stretch: false)],
      );
    }

    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 7),
          Expanded(child: pill(options[i].$1, options[i].$2, stretch: true)),
        ],
      ],
    );
  }
}

class _VerdictDotsRow extends StatelessWidget {
  const _VerdictDotsRow({required this.filled, required this.label, this.textColor});

  final int filled;
  final String label;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = textColor ?? theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final count = filled.clamp(0, kVerdictWears);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < kVerdictWears; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < count ? accent : Colors.transparent,
                  border: Border.all(color: accent, width: 1.5),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(label, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        ),
      ],
    );
  }
}
