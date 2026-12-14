import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../core/billing/billing_service.dart';
import '../core/i18n.dart';
import '../core/legal_links.dart';
import '../core/theme/tokens.dart';
import '../data/pro_membership.dart';
import '../state/providers.dart';
import 'app_toast.dart';
import 'glass_sheet_style.dart';

/// Aromemo PRO 구독/평생권 페이월 시트를 엽니다.
/// 결제가 완료되어 PRO가 활성화되면 `true`를 반환합니다.
Future<bool> showPaywallSheet(
  BuildContext context, {
  PaywallFeature trigger = PaywallFeature.general,
}) async {
  HapticFeedback.selectionClick();
  // 설정 시트와 같은 리퀴드 글래스: 뒤 화면이 살짝 비칩니다. 내용이 길어 크게 열립니다.
  final result = await GlassModalSheet.show<bool>(
    context: context,
    initialState: GlassSheetState.full,
    // 기본은 크게 열면 불투명해집니다(60%부터). PRO 안내는 크게 열려도 글래스로 둡니다.
    fillThreshold: 1.0,
    detents: const {GlassSheetDetent.medium, GlassSheetDetent.large},
    barrierColor: appSheetBarrier(context),
    settings: appSheetGlass(context),
    quality: appSheetQuality(context),
    // 시트가 움직이는 동안 안의 글자·그림자를 다시 그리지 않게 따로 떼어 둡니다.
    builder: (_) => RepaintBoundary(child: _PaywallSheet(trigger: trigger)),
  );
  return result == true;
}

class _PaywallSheet extends ConsumerStatefulWidget {
  const _PaywallSheet({required this.trigger});

  final PaywallFeature trigger;

  @override
  ConsumerState<_PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends ConsumerState<_PaywallSheet> {
  ProPlan _selected = ProPlan.annual;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(billingProvider.notifier).refresh(paywall: true);
    });
  }

  Future<void> _submit(ProPlan? plan) async {
    HapticFeedback.selectionClick();
    final controller = ref.read(billingProvider.notifier);
    final result = plan == null ? await controller.restore() : await controller.purchase(plan);
    if (!mounted || result == BillingResult.canceled) return;
    showAppToast(context, _billingMessage(result));
    if (result == BillingResult.purchased || result == BillingResult.restored) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final billing = ref.watch(billingProvider);
    final pro = billing.pro;
    final disabled = billing.connection == BillingConnection.disabled;
    final canSubmit =
        !disabled &&
        !billing.busy &&
        !billing.loading &&
        billing.connection != BillingConnection.waiting;
    final offers = billing.offers;
    final selected = offers.containsKey(_selected) ? _selected : offers.keys.firstOrNull;
    final offer = offers[selected];
    final comparison = offers[ProPlan.annual]?.comparison(offers[ProPlan.monthly]);
    final lang = ref.watch(appLangProvider);

    final benefits = [
      (
        Icons.block_rounded,
        tr('광고 배너 완전 삭제', 'Remove all ad banners'),
        tr('방해 없이 쾌적하게 향기를 기록하고 감상해요', 'Clean, distraction-free fragrance journaling'),
        PaywallFeature.removeAds,
      ),
      (
        Icons.inventory_2_outlined,
        tr('내 컬렉션 무제한 등록', 'Unlimited My Collection'),
        tr('무료 5개 제한을 풀고 보유 향수를 모두 관리해요', 'Unlock beyond the 5-bottle free cap'),
        PaywallFeature.unlimitedCollection,
      ),
      (
        Icons.layers_rounded,
        tr('향수 레이어링 & 조합 저장', 'Perfume layering & combos'),
        tr('최대 3종 레이어링과 나만의 시그니처 조합을 원터치로 기록해요', 'Layer up to 3 scents and save signature combos'),
        PaywallFeature.layering,
      ),
      (
        Icons.auto_graph_rounded,
        tr('향기 통계 전체 기간 해금', 'Full Scent Stats & DNA'),
        tr('1주일뿐 아니라 이번 달 · 3개월 · 전체 리포트를 모두 열람해요', 'Unlock Monthly, 3-Month & All-Time recaps'),
        PaywallFeature.stats,
      ),
    ];

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 24), // 위: 글래스 시트 손잡이와 겹치지 않게
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 브랜드 아이콘 + PRO 타이틀
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.22),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/app_icon.webp',
                        fit: BoxFit.cover,
                        cacheWidth: 132,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Flexible(
                              child: Text(
                                'AROMEMO',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 19,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 4.2,
                                  height: 1.12,
                                ),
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
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.trigger.headline,
                          style: theme.textTheme.bodySmall?.copyWith(color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              // 4대 PRO 혜택 리스트
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: (dark ? Colors.white : accent).withValues(alpha: dark ? 0.05 : 0.06),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: accent.withValues(alpha: 0.16)),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < benefits.length; i++) ...[
                      if (i > 0) const SizedBox(height: 11),
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: benefits[i].$4 == widget.trigger
                                  ? accent
                                  : accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              benefits[i].$1,
                              size: 18,
                              color: benefits[i].$4 == widget.trigger ? Colors.white : accent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  benefits[i].$2,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  benefits[i].$3,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: muted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.check_circle_rounded, size: 18, color: accent),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 3가지 요금제 선택 카드 (연간 · 월간 · 평생 소장)
              for (final plan in const [ProPlan.annual, ProPlan.monthly, ProPlan.lifetime]) ...[
                _PlanCard(
                  plan: plan,
                  offer: offers[plan],
                  selected: selected == plan,
                  badge: plan == ProPlan.annual && comparison != null && comparison.discount > 0
                      ? tr(
                          '${comparison.discount}% 할인',
                          'Save ${comparison.discount}%',
                          '${comparison.discount}%オフ',
                        )
                      : null,
                  caption: _caption(plan, offers[plan], comparison?.monthly),
                  onTap: offers[plan] == null || billing.busy
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          setState(() => _selected = plan);
                        },
                ),
                const SizedBox(height: 10),
              ],
              if (disabled)
                Text(
                  tr('결제를 준비하고 있어요', 'Purchases are not available yet', '購入機能を準備中です'),
                  textAlign: TextAlign.center,
                )
              else if (billing.loadError != null || billing.connection == BillingConnection.retry)
                Text(
                  _billingMessage(
                    billing.connection == BillingConnection.retry
                        ? BillingResult.network
                        : billing.loadError!,
                  ),
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 6),
              FilledButton(
                key: const ValueKey('billing-purchase'),
                onPressed: canSubmit && offer != null && !pro.isPro
                    ? () => _submit(selected)
                    : null,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.card)),
                ),
                child: billing.busy || billing.loading
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        pro.isPro
                            ? tr('현재 이용 중인 플랜이에요', 'Current active plan')
                            : _purchaseLabel(selected, offer),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const ValueKey('billing-restore'),
                onPressed: canSubmit ? () => _submit(null) : null,
                child: Text(tr('구매 복원', 'Restore purchase', '購入を復元')),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => openLegalLink(context, ref, LegalLinks.terms(lang)),
                    child: Text(tr('이용약관', 'Terms of Use', '利用規約')),
                  ),
                  TextButton(
                    onPressed: () => openLegalLink(context, ref, LegalLinks.privacy(lang)),
                    child: Text(tr('개인정보처리방침', 'Privacy Policy', 'プライバシーポリシー')),
                  ),
                ],
              ),
              Text(
                tr(
                  '정기 결제는 Google Play / App Store 계정으로 청구되며, 갱신 24시간 전까지 언제든 해지할 수 있어요.',
                  'Subscriptions renew automatically via Google Play / App Store unless canceled at least 24h before renewal.',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: muted.withValues(alpha: 0.7),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _billingMessage(BillingResult result) => switch (result) {
  BillingResult.purchased => tr('PRO를 시작했어요.', 'PRO is now active.', 'PROが有効になりました。'),
  BillingResult.restored => tr('구매를 복원했어요.', 'Purchase restored.', '購入を復元しました。'),
  BillingResult.nothingToRestore => tr(
    '복원할 구매가 없어요.',
    'No purchases to restore.',
    '復元できる購入はありません。',
  ),
  BillingResult.canceled => '',
  BillingResult.pending => tr(
    '결제가 끝나면 PRO가 켜져요.',
    'PRO will activate when payment is complete.',
    'お支払いが完了するとPROが有効になります。',
  ),
  BillingResult.owned => tr(
    '이미 구매한 상품이에요. 구매 복원을 눌러 주세요.',
    'Already purchased. Tap Restore purchase.',
    '購入済みです。「購入を復元」をタップしてください。',
  ),
  BillingResult.network => tr(
    '네트워크 연결을 확인하고 다시 시도해 주세요.',
    'Check your connection and try again.',
    'ネットワーク接続を確認し、もう一度お試しください。',
  ),
  BillingResult.error => tr(
    '구매 정보를 확인하지 못했어요. 잠시 후 다시 시도해 주세요.',
    'Couldn’t confirm purchase details. Please try again later.',
    '購入情報を確認できませんでした。しばらくしてからもう一度お試しください。',
  ),
};

String _trial(BillingOffer offer) => offer.hasWeekTrial
    ? tr('7일 무료 체험', '7-day free trial', '7日間無料体験')
    : tr('무료 체험', 'Free trial', '無料体験');

String _purchaseLabel(ProPlan? plan, BillingOffer? offer) {
  if (offer == null || plan == null) return tr('PRO 시작하기', 'Get PRO', 'PROを始める');
  final price = offer.price;
  final terms = switch (plan) {
    ProPlan.annual => tr('연 $price', '$price/year', '年額 $price'),
    ProPlan.monthly => tr('월 $price', '$price/month', '月額 $price'),
    ProPlan.lifetime => tr('평생 소장 · $price', 'Lifetime · $price', '買い切り · $price'),
  };
  if (offer.hasTrial) {
    final trial = _trial(offer);
    return tr('$trial 후 $terms', '$trial, then $terms', '$trial 後 $terms');
  }
  return tr('$terms 구매하기', 'Buy · $terms', '$terms で購入');
}

String? _caption(ProPlan plan, BillingOffer? offer, String? monthly) {
  if (offer == null) return tr('현재 구매할 수 없어요', 'Currently unavailable', '現在購入できません');
  final parts = [
    if (plan == ProPlan.annual && monthly != null)
      tr('월 $monthly', '$monthly/month', '月あたり $monthly'),
    if (offer.hasTrial) _trial(offer),
    if (plan == ProPlan.monthly) tr('언제든 자유롭게 해지 가능', 'Cancel anytime'),
    if (plan == ProPlan.lifetime) tr('한 번만 결제', 'Pay once', 'お支払いは一度だけ'),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.onTap,
    required this.offer,
    this.caption,
    this.badge,
  });

  final ProPlan plan;
  final bool selected;
  final VoidCallback? onTap;
  final BillingOffer? offer;
  final String? caption;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: dark ? 0.18 : 0.09)
              : theme.colorScheme.onSurface.withValues(alpha: dark ? 0.04 : 0.03),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? accent
                : theme.colorScheme.onSurface.withValues(alpha: dark ? 0.14 : 0.10),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: selected ? accent : muted,
              size: 21,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 좁은 폰·긴 번역에서는 배지가 이름 아래 줄로 내려가 넘치지 않습니다.
                  Wrap(
                    spacing: 6,
                    runSpacing: 3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        plan.label,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if (badge != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: selected ? 0.92 : 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badge!,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: selected ? Colors.white : accent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (caption != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      caption!,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted, fontSize: 11.5),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            // 가격은 잘리면 안 되므로, 자리가 모자라면 글자를 줄여 한 줄에 다 보여 줍니다.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 124),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  offer?.price ?? '—',
                  maxLines: 1,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: selected ? accent : theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
