import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../data/bottle_supply.dart';
import '../../data/models.dart';
import '../../data/pro_membership.dart';
import '../../data/sample_verdict.dart';
import '../../data/wear_cost.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/bottle_badges.dart';
import '../../widgets/handwritten_text.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/stagger_in.dart';
import '../../widgets/surface_card.dart';
import '../home/wear_check_card.dart';
import '../record/ask_time_sheet.dart';
import '../verdict/sample_verdict_screen.dart';
import 'sample_end_sheet.dart';

/// 향수 상세의 '내 병' 카드(기존 '남은 양 예상' 자리와 합침).
///
/// 컬렉션에 담은 향수에만 보이며 구분(본품/샘플), 용량, 산 날, 산 값(1회당 값 포함),
/// 남은 양 예상, 다 쓰면 또 살까요?(본품만), 샘플 살까 말까 결과 진입을 한곳에서 다룹니다.
class MyBottleCard extends ConsumerStatefulWidget {
  const MyBottleCard({super.key, required this.perfume});

  final Perfume perfume;

  @override
  ConsumerState<MyBottleCard> createState() => _MyBottleCardState();
}

class _MyBottleCardState extends ConsumerState<MyBottleCard> {
  bool _editing = false;

  String _day(DateTime d, DateTime now) =>
      d.year == now.year ? formatMonthDay(d) : formatDateYear(d);

  String _times(double v) {
    final s = v.toStringAsFixed(1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  /// 병 설정을 바꾸고, 실패하면 알림만 띄웁니다. 성공 시 되돌리기 알림을 띄울 수 있습니다.
  bool _saveSetting(BottleSetting next, {String? undoMessage}) {
    HapticFeedback.selectionClick();
    final id = widget.perfume.id;
    final container = ProviderScope.containerOf(context, listen: false);
    final settings = container.read(bottleSettingsProvider.notifier);
    final before = container.read(bottleSettingsProvider)[id];
    if (!settings.set(id, next)) {
      showAppToast(
        context,
        tr('저장하지 못했어요', "Couldn't save", '保存できませんでした'),
        icon: Icons.error_outline_rounded,
      );
      return false;
    }
    if (undoMessage != null) {
      showAppToast(
        context,
        undoMessage,
        icon: Icons.water_drop_rounded,
        actionLabel: tr('되돌리기', 'Undo', '元に戻す'),
        onAction: () {
          if (!container.read(bottleSettingsProvider).containsKey(id)) return;
          before == null ? settings.remove(id) : settings.set(id, before);
        },
      );
    }
    return true;
  }

  Future<void> _pickKind(BottleSetting setting) async {
    HapticFeedback.selectionClick();
    final chosen = await showModalBottomSheet<BottleKind>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final accent = theme.colorScheme.primary;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Text(
                    tr('병 구분 바꾸기', 'Change bottle type', 'ボトルタイプを変更'),
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                for (final kind in BottleKind.values)
                  ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    leading: Icon(
                      kind == BottleKind.sample
                          ? Icons.science_outlined
                          : Icons.local_drink_outlined,
                      color: setting.kind == kind ? accent : null,
                    ),
                    title: Text(
                      bottleKindLabel(kind),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: setting.kind == kind ? accent : null,
                      ),
                    ),
                    subtitle: Text(
                      kind == BottleKind.sample
                          ? tr(
                              '본품이 되기 전, 잠깐 만나 보는 향 · ${maxSampleMl}ml까지',
                              'A scent you’re just meeting · up to ${maxSampleMl}ml',
                              '迎える前に、少しだけ試す香り · ${maxSampleMl}mlまで',
                            )
                          : tr(
                              '남은 양 예상과 다 쓰면 또 살지 기록해요',
                              'Track estimated sprays left and whether you’d rebuy',
                              '残量の目安やリピート予定を記録します',
                            ),
                    ),
                    trailing: setting.kind == kind
                        ? Icon(Icons.check_rounded, color: accent)
                        : null,
                    onTap: () => Navigator.of(ctx).pop(kind),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen == null || chosen == setting.kind || !mounted) return;
    final id = widget.perfume.id;
    final collection = ref.read(collectionProvider.notifier);
    if (!collection.changeKind(id, chosen)) {
      final unlocked = await showPaywallSheet(context, trigger: PaywallFeature.unlimitedCollection);
      if (!unlocked || !mounted) return;
      if (!collection.changeKind(id, chosen)) {
        showAppToast(
          context,
          tr('저장하지 못했어요', "Couldn't save", '保存できませんでした'),
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  Future<void> _pickBoughtOn(BottleSetting setting, DateTime now) async {
    HapticFeedback.selectionClick();
    final today = DateTime(now.year, now.month, now.day);
    final initial = setting.boughtOn != null && !setting.boughtOn!.isAfter(today)
        ? setting.boughtOn!
        : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1990),
      lastDate: today,
      helpText: tr('산 날 고르기', 'Pick purchase date', '購入日を選択'),
    );
    if (picked == null || !mounted) return;
    _saveSetting(setting.copyWith(boughtOn: picked));
  }

  Future<void> _editPrice(BottleSetting setting) async {
    HapticFeedback.selectionClick();
    final result = await showDialog<_PriceDialogResult>(
      context: context,
      builder: (_) => _PriceInputDialog(initial: setting.price),
    );
    if (result == null || !mounted) return;
    if (result.cleared) {
      _saveSetting(setting.copyWith(clearPrice: true));
    } else if (result.price case final price?) {
      _saveSetting(setting.copyWith(price: price));
    }
  }

  void _toggleRebuy(BottleSetting setting, bool value) {
    final next = setting.rebuy == value
        ? setting.copyWith(clearRebuy: true)
        : setting.copyWith(rebuy: value);
    _saveSetting(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final id = widget.perfume.id;
    final logs = ref.watch(logsProvider);
    final supply = ref.watch(bottleSupplyProvider(id));
    final openedAt = supply.openedAt;
    final setting = supply.setting;
    final now = ref.watch(diaryClockProvider)();
    final cost = wearCostFor(id, logs, setting, now);
    final verdict = sampleVerdictFor(id, logs);
    final perDay = supply.perDay;
    final runOut = supply.runOutAt;
    final (_, levelLabel) = bottleStartLevels.firstWhere(
      (l) => l.$1 == setting.startLevel,
      orElse: () => bottleStartLevels.first,
    );
    final pct = (supply.level * 100).round();

    final isSample = setting.kind == BottleKind.sample;
    final String forecast;
    if (supply.empty && isSample) {
      forecast = tr(
        '기록상으로는 이 샘플을 다 썼어요. 본품으로 들일까요, 보내 줄까요?',
        'According to your logs, this sample is used up. Get a full bottle, or let it go?',
        '記録では、このサンプルを使い切りました。フルボトルを迎えますか、お別れしますか？',
      );
    } else if (supply.empty) {
      forecast = tr(
        '기록상으로는 다 썼어요! 새 병을 열었다면 아래 버튼을 눌러 주세요.',
        "According to your logs, it's used up! If you opened a new bottle, tap the button below.",
      );
    } else if (runOut != null) {
      final date = runOutDateLabel(runOut, now);
      // "약 / 21개월 후"처럼 갈라지지 않고 한 덩어리로 줄이 바뀌게 붙입니다.
      final after = runOutAfterLabel(runOut, now).replaceAll(' ', '\u00A0');
      forecast = tr(
        '이 속도면 $date 다 써요 · $after',
        'At this pace it runs out $date · $after',
        'このペースなら$dateに使い切ります · $after',
      );
    } else if (supply.logCount == 0) {
      forecast = tr(
        '뿌리고 기록하면 남은 횟수와 다 쓰는 때를 알려 드려요.',
        "Spray and log, and we'll tell you how many sprays are left and when it runs out.",
      );
    } else {
      forecast = tr(
        '최근 60일 기록이 없어 다 쓰는 때는 아직 셀 수 없어요.',
        "No logs in the last 60 days, so we can't estimate when it runs out yet.",
      );
    }

    String times(String n) => tr('$n회', n, '$n回');
    Widget stat(String label, String value) => Expanded(
      child: Column(
        children: [
          Text(value, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(color: muted),
          ),
        ],
      ),
    );

    Widget choices(List<(String label, bool selected, BottleSetting next)> options) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (label, selected, next) in options)
          ChoiceChip(
            label: Text(label),
            selected: selected,
            showCheckmark: false,
            onSelected: (_) => _saveSetting(next),
          ),
      ],
    );

    final newBottleButton = FilledButton.tonalIcon(
      onPressed: () => _saveSetting(
        setting.newBottle(ref.read(diaryClockProvider)()),
        undoMessage: tr(
          isSample ? '새 샘플부터 다시 셀게요' : '새 병으로 바꿨어요 · 이제부터 새로 셀게요',
          isSample ? 'Counting from the new sample' : 'New bottle set · counting starts now',
          isSample ? '新しいサンプルから数え直します' : '新しいボトルにしました · ここから数え直します',
        ),
      ),
      icon: const Icon(Icons.water_drop_rounded, size: 18),
      label: Text(
        isSample
            ? tr('새 샘플을 열었어요', 'I opened a new sample', '新しいサンプルを開けました')
            : tr('새 병 열었어요', 'I opened a new bottle', '新しいボトルを開けました'),
      ),
    );

    final showVerdictSection = isSample || verdict.total > 0;
    final showDropLine =
        cost != null && cost.lastMonthPerUse != null && cost.perUse < cost.lastMonthPerUse!;

    return StaggerIn(
      index: 3,
      child: SurfaceCard(
        key: const Key('my_bottle_card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 머리줄: 내 병 + 구분·용량 배지
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.water_drop_outlined, size: 20, color: accent),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Semantics(
                        header: true,
                        child: Text(
                          tr('내 병', 'My bottle', 'マイボトル'),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
                BottleMiniBadge(
                  label: isSample ? bottleKindLabel(setting.kind) : trData(levelLabel),
                ),
              ],
            ),

            // 샘플 살까 말까 결과 칸(샘플이거나 지난 답이 있을 때)
            if (showVerdictSection) ...[
              const SizedBox(height: 12),
              _SampleVerdictBox(
                perfume: widget.perfume,
                verdict: verdict,
                kind: setting.kind,
                decision: setting.decision,
                onOpen: () => openSampleVerdict(context, ref, widget.perfume),
              ),
            ],

            // 한 번 쓸 때 값(산 값이 있을 때) / 안내 한 줄(없을 때)
            const SizedBox(height: 14),
            if (cost != null) ...[
              Text(
                tr(
                  '${cost.uses}번 함께한 향',
                  'Worn ${enCount(cost.uses, 'time')}',
                  '${cost.uses}回まとった香り',
                ),
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              const SizedBox(height: 2),
              Text(
                tr(
                  '한 번 쓸 때 ${formatPrice(cost.perUse, cost.currency)}',
                  '${formatPrice(cost.perUse, cost.currency)} per wear',
                  '1回あたり ${formatPrice(cost.perUse, cost.currency)}',
                ),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              if (showDropLine) ...[
                const SizedBox(height: 2),
                HandwrittenText(
                  tr(
                    '지난달보다 ${formatPrice(cost.lastMonthPerUse! - cost.perUse, cost.currency)} 내려갔어요',
                    'Down ${formatPrice(cost.lastMonthPerUse! - cost.perUse, cost.currency)} from last month',
                    '先月より${formatPrice(cost.lastMonthPerUse! - cost.perUse, cost.currency)}下がりました',
                  ),
                  fontSize: L.isJa ? 16 : 20,
                  maxLines: 2,
                  color: accent,
                ),
              ],
            ] else if (setting.price != null) ...[
              Text(
                tr(
                  '한 번 뿌리면 한 번 쓸 때 값을 계산해 드려요',
                  'Log a wear to see your cost per wear',
                  '記録すると1回あたりの金額が見られます',
                ),
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ] else ...[
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _editPrice(setting),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    tr(
                      '산 값을 적으면 한 번 쓸 때 값을 볼 수 있어요',
                      'Add what you paid to see your cost per wear',
                      '購入価格を入れると1回あたりの金額が見られます',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),

            // 키-값 줄(구분 · 산 날 · 산 값 · 남은 양 예상 · 다 쓰면 또 살까요?)
            _KvRow(
              rowKey: const Key('my_bottle_kind_row'),
              label: tr('구분', 'Type', 'タイプ'),
              value: '${bottleKindLabel(setting.kind)} · ${setting.ml}ml',
              onTap: () => _pickKind(setting),
            ),
            _KvRow(
              rowKey: const Key('my_bottle_bought_on_row'),
              label: tr('산 날', 'Bought on', '購入日'),
              value: setting.boughtOn == null
                  ? tr('적기', 'Add', '入力')
                  : formatDateYear(setting.boughtOn!),
              placeholder: setting.boughtOn == null,
              clearKey: const Key('my_bottle_bought_on_clear'),
              clearTooltip: tr('산 날 지우기', 'Clear purchase date', '購入日を消去'),
              onClear: setting.boughtOn == null
                  ? null
                  : () => _saveSetting(setting.copyWith(clearBoughtOn: true)),
              onTap: () => _pickBoughtOn(setting, now),
            ),
            _KvRow(
              rowKey: const Key('my_bottle_price_row'),
              label: tr('산 값', 'Price paid', '購入価格'),
              value: setting.price == null
                  ? tr('적기', 'Add', '入力')
                  : formatPrice(setting.price!.amount, setting.price!.currency),
              placeholder: setting.price == null,
              onTap: () => _editPrice(setting),
            ),
            _KvRow(
              label: tr('남은 양 예상', 'Estimated amount left', '残量の目安'),
              value: '$pct%',
              highlight: true,
            ),
            if (!isSample)
              _RebuyRow(rebuy: setting.rebuy, onSelect: (v) => _toggleRebuy(setting, v)),

            Divider(height: 20, thickness: 1, color: palette.paperLine),

            // 기존 남은 양 예상 세부 정보 및 게이지
            Semantics(
              label: tr(
                '남은 분사 약 ${supply.remaining}회, 전체 ${supply.total}회 중',
                'About ${supply.remaining} of ${supply.total} sprays left',
                '残り約${supply.remaining}回（全${supply.total}回中）',
              ),
              excludeSemantics: true,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(
                    tr(
                      '약 ${groupDigits(supply.remaining)}회',
                      'About ${groupDigits(supply.remaining)} ${supply.remaining == 1 ? 'spray' : 'sprays'}',
                      '約${groupDigits(supply.remaining)}回',
                    ),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      tr(
                        '남음 · ${_times(supply.remainingMl)}ml',
                        'left · ${_times(supply.remainingMl)}ml',
                        '残り · ${_times(supply.remainingMl)}ml',
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _LevelGauge(level: supply.level, color: widget.perfume.color),
            const SizedBox(height: 14),
            Row(
              children: [
                stat(tr('총 분사', 'Total sprays'), times(groupDigits(supply.total))),
                stat(tr('기록한 분사', 'Logged sprays'), times(groupDigits(supply.used))),
                stat(
                  tr('최근 사용', 'Recent use'),
                  perDay == null
                      ? '–'
                      : perDay >= 1
                      ? tr(
                          '하루 ${_times(perDay)}회',
                          '${_times(perDay)} a day',
                          '1日${_times(perDay)}回',
                        )
                      : tr(
                          '주 ${_times(perDay * 7)}회',
                          '${_times(perDay * 7)} a week',
                          '週${_times(perDay * 7)}回',
                        ),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.event_available_outlined, size: 18, color: accent),
                const SizedBox(width: 8),
                Expanded(child: Text(forecast, style: theme.textTheme.bodyMedium)),
              ],
            ),
            if (supply.empty) ...[
              const SizedBox(height: 8),
              if (isSample)
                FilledButton.tonal(
                  key: const Key('my_bottle_sample_end'),
                  onPressed: () => showSampleEndSheet(context, widget.perfume),
                  child: Text(tr('정하기', 'Decide', '決める')),
                )
              else
                newBottleButton,
            ],
            const SizedBox(height: 6),
            if (openedAt != null)
              Text(
                tr(
                  '${_day(openedAt, now)}에 연 병의 기록만 세고 있어요.',
                  'Counting only what you logged since opening this bottle on ${_day(openedAt, now)}.',
                  '${_day(openedAt, now)}に開けたボトルの記録だけを数えています。',
                ),
                style: theme.textTheme.labelSmall?.copyWith(color: muted),
              ),
            Text(
              tr(
                '1회 ${mlPerSpray}ml 기준이에요. 분사구에 따라 조금씩 달라요.',
                'Based on ${mlPerSpray}ml per spray. It varies a little by nozzle.',
                '1回${mlPerSpray}mlで計算しています。ノズルによって少し変わります。',
              ),
              style: theme.textTheme.labelSmall?.copyWith(color: muted),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => _editing = !_editing),
                icon: AnimatedRotation(
                  turns: _editing ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.expand_more_rounded, size: 18),
                ),
                label: Text(
                  isSample
                      ? tr('샘플 용량 · 남은 양 바꾸기', 'Change sample size · amount left', 'サンプルの容量・残量を変更')
                      : tr('병 용량 · 남은 양 바꾸기', 'Change bottle size · amount left'),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: !_editing
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSample
                              ? tr(
                                  '샘플 용량(${maxSampleMl}ml까지)',
                                  'Sample size (up to ${maxSampleMl}ml)',
                                  'サンプルの容量(${maxSampleMl}mlまで)',
                                )
                              : tr('병 용량', 'Bottle size'),
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 6),
                        choices([
                          for (final ml in bottleSizeChoices(setting.kind))
                            ('${ml}ml', ml == setting.ml, setting.copyWith(ml: ml)),
                        ]),
                        const SizedBox(height: 12),
                        Text(
                          openedAt == null
                              ? tr('기록을 시작할 때 남아 있던 양', 'Amount left when you started logging')
                              : tr(
                                  '이 병을 열 때 들어 있던 양',
                                  'Amount in this bottle when opened',
                                  '開けたときの残量',
                                ),
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 6),
                        choices([
                          for (final (level, label) in bottleStartLevels)
                            (
                              isSample && level == 1
                                  ? tr('새 샘플', 'New sample', '新しいサンプル')
                                  : trData(label),
                              level == setting.startLevel,
                              setting.copyWith(startLevel: level),
                            ),
                        ]),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (!supply.empty) newBottleButton,
                            if (openedAt != null)
                              TextButton(
                                onPressed: () => _saveSetting(
                                  setting.countingAllLogs(),
                                  undoMessage: tr(
                                    '처음 기록부터 다시 셌어요',
                                    'Counting from your first log again',
                                    '最初の記録から数え直しました',
                                  ),
                                ),
                                child: Text(
                                  tr('처음 기록부터 세기', 'Count from my first log', '最初の記録から数える'),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                '산 값은 공유 카드에 나오지 않아요.',
                'Purchase price never appears on share cards.',
                '購入価格はシェアカードに表示されません。',
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// 컬렉션에서 뺀 뒤에도 예전에 모아 둔 샘플 결과가 있으면 열어 볼 수 있는 작은 카드.
class PastVerdictCard extends ConsumerWidget {
  const PastVerdictCard({super.key, required this.perfume, required this.verdict});

  final Perfume perfume;
  final SampleVerdict verdict;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setting = ref.watch(bottleSettingsProvider)[perfume.id];
    return StaggerIn(
      index: 3,
      child: SurfaceCard(
        child: _SampleVerdictBox(
          perfume: perfume,
          verdict: verdict,
          kind: setting?.kind ?? BottleKind.full,
          decision: setting?.decision,
          onOpen: () => openSampleVerdict(context, ref, perfume),
        ),
      ),
    );
  }
}

class _SampleVerdictBox extends StatelessWidget {
  const _SampleVerdictBox({
    required this.perfume,
    required this.verdict,
    required this.kind,
    required this.decision,
    required this.onOpen,
  });

  final Perfume perfume;
  final SampleVerdict verdict;
  final BottleKind kind;
  final BottleDecision? decision;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final filled = verdict.total.clamp(0, kVerdictWears);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                tr('살까 말까', 'Buy or skip?', '買う？やめる？'),
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
              if (decision case final chosen?
                  when kind == BottleKind.sample || chosen != BottleDecision.buy)
                BottleMiniBadge(
                  label: chosen == BottleDecision.buy
                      ? wantFullBadgeLabel
                      : bottleDecisionLabel(chosen),
                  positive: chosen == BottleDecision.buy,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (verdict.ready)
            FilledButton.tonal(
              key: const Key('my_bottle_verdict_button'),
              onPressed: onOpen,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                shape: const StadiumBorder(),
              ),
              child: Text(tr('결과 보기', 'See verdict', '結果を見る')),
            )
          else
            Row(
              children: [
                for (var i = 0; i < kVerdictWears; i++) ...[
                  if (i > 0) const SizedBox(width: 5),
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < filled ? accent : Colors.transparent,
                      border: Border.all(color: accent, width: 1.5),
                    ),
                  ),
                ],
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    tr(
                      '${answersLeftLabel(verdict)} 답하면 나와요',
                      '${answersLeftLabel(verdict)} to see it',
                      '${answersLeftLabel(verdict)}答えると出ます',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ),
              ],
            ),
          if (!verdict.ready && kind == BottleKind.sample) _WearCheckStatus(perfumeId: perfume.id),
        ],
      ),
    );
  }
}

/// 뿌린 횟수가 아니라 답한 횟수를 세므로, 지금 답할지 언제 물을지를 여기서 바로 보여 줍니다.
class _WearCheckStatus extends ConsumerWidget {
  const _WearCheckStatus({required this.perfumeId});

  final String perfumeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final now = ref.watch(diaryClockProvider)();
    final next = ref
        .watch(openWearChecksProvider)
        .where((log) => log.perfumeId == perfumeId)
        .firstOrNull;
    if (next != null && !next.askAt.isAfter(now)) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: WearCheckCard(perfumeId: perfumeId),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            next == null
                ? tr(
                    '샘플을 뿌리고 기록하면, 언제 다시 물어볼지 정할 수 있어요.',
                    'Log a wear, then pick when we should ask how it was.',
                    keepJapanesePhrases('つけて記録すると、いつたずねるかを決められます。'),
                  )
                : tr(
                    '${askTimeLabel(next.askAt, now)}에 물어볼게요',
                    'We’ll ask ${askTimeLabel(next.askAt, now)}',
                    '${askTimeLabel(next.askAt, now)}にたずねます',
                  ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: next == null ? muted : theme.colorScheme.onSurface,
              fontWeight: next == null ? null : FontWeight.w700,
            ),
          ),
          if (next != null)
            TextButton(
              key: const Key('my_bottle_ask_time'),
              onPressed: () => pickAskTime(context, next.id),
              style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
              child: Text(tr('시간 바꾸기', 'Change time', '時間を変える')),
            ),
        ],
      ),
    );
  }
}

class _KvRow extends StatelessWidget {
  const _KvRow({
    this.rowKey,
    this.clearKey,
    this.clearTooltip,
    required this.label,
    required this.value,
    this.placeholder = false,
    this.highlight = false,
    this.onTap,
    this.onClear,
  });

  final Key? rowKey;
  final Key? clearKey;
  final String? clearTooltip;
  final String label;
  final String value;
  final bool placeholder;
  final bool highlight;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final valueColor = placeholder
        ? muted
        : highlight
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurface;

    final inner = Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: placeholder ? FontWeight.w500 : FontWeight.w700,
                    color: valueColor,
                  ),
                ),
              ),
              if (onClear == null && onTap != null) ...[
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 18, color: muted),
              ],
            ],
          ),
        ],
      ),
    );

    final mainPart = onTap == null
        ? KeyedSubtree(key: rowKey, child: inner)
        : Semantics(
            button: true,
            label: '$label: $value',
            excludeSemantics: true,
            onTap: onTap,
            child: InkWell(key: rowKey, onTap: onTap, child: inner),
          );

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.paperLine)),
      ),
      child: onClear == null
          ? mainPart
          : Row(
              children: [
                Expanded(child: mainPart),
                Semantics(
                  container: true,
                  button: true,
                  label: clearTooltip ?? tr('지우기', 'Clear', '消去'),
                  excludeSemantics: true,
                  onTap: onClear,
                  child: IconButton(
                    key: clearKey,
                    tooltip: clearTooltip ?? tr('지우기', 'Clear', '消去'),
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.padded),
                    onPressed: onClear,
                    icon: Icon(Icons.close_rounded, size: 18, color: muted),
                  ),
                ),
              ],
            ),
    );
  }
}

class _RebuyRow extends StatelessWidget {
  const _RebuyRow({required this.rebuy, required this.onSelect});

  final bool? rebuy;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    Widget chip(bool value, Key key, String label) {
      final selected = rebuy == value;
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        onTap: () => onSelect(value),
        child: ChoiceChip(
          key: key,
          label: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: selected ? accent : null,
            ),
          ),
          selected: selected,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          onSelected: (_) => onSelect(value),
        ),
      );
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.paperLine)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            tr('다 쓰면 또 살까요?', 'Buy again when empty?', '使い切ったらまた買う？'),
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              chip(true, const Key('my_bottle_rebuy_yes'), tr('또 살래요', 'Yes', 'また買う')),
              chip(false, const Key('my_bottle_rebuy_no'), tr('이번만요', 'No', '今回だけ')),
            ],
          ),
        ],
      ),
    );
  }
}

class _PriceDialogResult {
  const _PriceDialogResult({this.price, this.cleared = false});
  final BottlePrice? price;
  final bool cleared;
}

class _PriceInputDialog extends StatefulWidget {
  const _PriceInputDialog({this.initial});

  final BottlePrice? initial;

  @override
  State<_PriceInputDialog> createState() => _PriceInputDialogState();
}

class _PriceInputDialogState extends State<_PriceInputDialog> {
  static PriceCurrency _defaultCurrency() => switch (L.current) {
    AppLang.ko => PriceCurrency.krw,
    AppLang.ja => PriceCurrency.jpy,
    AppLang.en => PriceCurrency.usd,
  };

  static String _symbolOf(PriceCurrency c) => switch (c) {
    PriceCurrency.krw => '₩',
    PriceCurrency.usd => r'$',
    PriceCurrency.jpy => '¥',
    PriceCurrency.eur => '€',
    PriceCurrency.gbp => '£',
  };

  static bool _allowsDecimal(PriceCurrency c) => c != PriceCurrency.krw && c != PriceCurrency.jpy;

  late PriceCurrency _currency = widget.initial?.currency ?? _defaultCurrency();
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial == null
        ? ''
        : _allowsDecimal(widget.initial!.currency)
        ? widget.initial!.amount.toString()
        : widget.initial!.amount.round().toString(),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double? get _parsed => parsePriceInput(_controller.text, _currency);

  bool get _hasInvalidInput => _controller.text.trim().isNotEmpty && _parsed == null;

  void _submit() {
    final value = _parsed;
    if (value == null) return;
    Navigator.of(context).pop(
      _PriceDialogResult(
        price: BottlePrice(amount: value, currency: _currency),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final parsed = _parsed;
    return AlertDialog(
      scrollable: true,
      title: Text(tr('산 값 적기', 'Price paid', '購入価格を入力')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in PriceCurrency.values)
                ChoiceChip(
                  label: Text('${_symbolOf(c)} ${c.name.toUpperCase()}'),
                  selected: _currency == c,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _currency = c),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('price_input_field'),
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(decimal: _allowsDecimal(_currency)),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              prefixText: '${_symbolOf(_currency)} ',
              hintText: _currency == PriceCurrency.krw
                  ? '320,000'
                  : _currency == PriceCurrency.jpy
                  ? '32,000'
                  : '240.00',
              errorText: _hasInvalidInput
                  ? tr(
                      '0보다 크고 1억 이하인 숫자를 적어 주세요',
                      'Enter an amount above 0 up to 100,000,000',
                      '0より大きく1億以下の数字を入力してください',
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              '산 값은 공유 카드에 나오지 않아요.',
              'Purchase price never appears on share cards.',
              '購入価格はシェアカードに表示されません。',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
      actions: [
        if (widget.initial != null)
          TextButton(
            key: const Key('price_clear_button'),
            onPressed: () => Navigator.of(context).pop(const _PriceDialogResult(cleared: true)),
            child: Text(tr('지우기', 'Clear', '消去')),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('취소', 'Cancel', 'キャンセル')),
        ),
        FilledButton(
          key: const Key('price_save_button'),
          onPressed: parsed == null ? null : _submit,
          child: Text(tr('저장', 'Save', '保存')),
        ),
      ],
    );
  }
}

/// 병 모양 대신 가로 눈금: 남은 비율만큼 향수 색으로 채웁니다.
class _LevelGauge extends StatelessWidget {
  const _LevelGauge({required this.level, required this.color});

  final double level;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = colors.primary;
    final track = colors.onSurface.withValues(alpha: 0.07);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 14,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: track)),
            FractionallySizedBox(
              widthFactor: level.clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color.lerp(color, accent, 0.25)!, color.withValues(alpha: 0.85)],
                  ),
                ),
                child: const SizedBox.expand(),
              ),
            ),
            // 25%마다 눈금.
            Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: i == 3
                          ? const SizedBox.shrink()
                          : Container(width: 1, height: 6, color: accent.withValues(alpha: 0.25)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
