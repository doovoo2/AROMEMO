import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/billing/billing_service.dart';
import '../core/billing/subscription_links.dart';
import '../core/i18n.dart';
import '../core/legal_links.dart';
import '../core/theme/tokens.dart';
import '../data/pro_membership.dart';
import '../state/providers.dart';
import 'app_text.dart';
import 'app_toast.dart';
import 'glass_sheet_style.dart';

/// Aromemo PRO 구독/평생권 페이월 시트를 엽니다.
/// 결제가 완료되어 PRO가 활성화되면 `true`를 반환합니다.
Future<bool> showPaywallSheet(
  BuildContext context, {
  PaywallFeature trigger = PaywallFeature.general,
}) async {
  HapticFeedback.selectionClick();
  final screenHeight = MediaQuery.sizeOf(context).height;
  // 설정 시트와 같은 리퀴드 글래스: 뒤 화면이 살짝 비칩니다. 내용이 길어 크게 열립니다.
  final result = await GlassModalSheet.show<bool>(
    context: context,
    initialState: GlassSheetState.full,
    fullSize: screenHeight < 480 ? 0.94 : null,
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

  /// '다시 시도'로 가격을 다시 받는 중(끝날 때까지 단추를 그 자리에 잠가 둡니다).
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(billingProvider.notifier).refresh(paywall: true);
    });
  }

  Future<void> _retryOffers() async {
    HapticFeedback.selectionClick();
    setState(() => _retrying = true);
    await ref.read(billingProvider.notifier).refresh(paywall: true);
    if (mounted) setState(() => _retrying = false);
  }

  Future<void> _submit(ProPlan? plan) async {
    HapticFeedback.selectionClick();
    final controller = ref.read(billingProvider.notifier);
    final result = plan == null ? await controller.restore() : await controller.purchase(plan);
    if (!mounted || result == BillingResult.canceled) return;
    showAppToast(context, _billingMessage(result));
    // 닫히는 동안이거나 약관이 위에 열려 있으면, 여기서 닫을 때 뒤의 기록 시트나 약관이 대신 닫힙니다.
    if ((result == BillingResult.purchased || result == BillingResult.restored) &&
        ModalRoute.of(context)?.isCurrent == true) {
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
    final loadFailed = billing.loadError != null || billing.connection == BillingConnection.retry;
    // 아직 가격도 오류도 받지 못한 동안. 판매하지 않는 것과 구분해 보여 줍니다.
    final pricesPending = offers.isEmpty && !disabled && (billing.loading || !loadFailed);
    final selected = offers.containsKey(_selected) ? _selected : offers.keys.firstOrNull;
    final offer = offers[selected];
    final comparison = offers[ProPlan.annual]?.comparison(offers[ProPlan.monthly]);
    final lang = ref.watch(appLangProvider);
    final storeName = defaultTargetPlatform == TargetPlatform.iOS ? 'App Store' : 'Google Play';
    final planNotice = _planLegalNotice(selected, offer, storeName);

    final benefits = [
      (
        Icons.block_rounded,
        tr('광고 배너 완전 삭제', 'Remove all ad banners', '広告バナーを完全非表示'),
        tr(
          '방해 없이 쾌적하게 향기를 기록하고 감상해요',
          'Clean, distraction-free fragrance journaling',
          '広告なしで快適に香りを記録・鑑賞できます',
        ),
        PaywallFeature.removeAds,
      ),
      (
        Icons.inventory_2_outlined,
        tr('내 컬렉션 무제한 등록', 'Unlimited My Collection', 'マイコレクション無制限登録'),
        tr(
          '무료 5개 제한 없이 모든 향수를 담고 기록해요. 구독이 끝나면 최근에 담은 5개만 남아요',
          'Add and log every perfume beyond the free 5. When a subscription ends, the last 5 you added stay',
          '無料5本の上限なしで、すべての香水を追加・記録できます。定期購入が終わると最後に追加した5本が残ります',
        ),
        PaywallFeature.unlimitedCollection,
      ),
      (
        Icons.layers_rounded,
        tr('향수 레이어링 & 조합 저장', 'Perfume layering & combos', 'レイヤリング＆組み合わせ保存'),
        tr(
          '최대 3종 레이어링과 나만의 시그니처 조합을 원터치로 기록해요',
          'Layer up to 3 scents and save signature combos',
          '最大3種のレイヤリングと定番の組み合わせをワンタップ記録',
        ),
        PaywallFeature.layering,
      ),
      (
        Icons.auto_graph_rounded,
        tr('향기 통계 전체 기간 해금', 'Full Scent Stats & DNA', '香り統計の全期間を解放'),
        tr(
          '1주일뿐 아니라 이번 달 · 3개월 · 전체 리포트를 모두 열람해요',
          'Unlock Monthly, 3-Month & All-Time recaps',
          '1週間だけでなく今月・3ヶ月・全期間のレポートを閲覧',
        ),
        PaywallFeature.stats,
      ),
    ];

    final legalTint = theme.colorScheme.onSurface.withValues(alpha: dark ? 0.07 : 0.045);
    final legalBorderSide = BorderSide(
      color: theme.colorScheme.onSurface.withValues(alpha: dark ? 0.22 : 0.16),
    );
    final footerButtonStyle = TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );

    final withdrawalText = Text(
      _withdrawalNotice(),
      key: const ValueKey('paywall-legal-withdrawal'),
      style: theme.textTheme.bodySmall?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.92),
        height: 1.32,
      ),
    );

    final planAndExceptionsChildren = <Widget>[
      if (planNotice != null) ...[
        Text(
          planNotice,
          key: const ValueKey('paywall-legal-plan'),
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.84),
            height: 1.35,
          ),
        ),
        const SizedBox(height: 6),
      ],
      Text(
        _exceptionsNotice(),
        key: const ValueKey('paywall-legal-exceptions'),
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 12,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
          height: 1.35,
        ),
      ),
    ];

    Widget buildPurchaseButton({required bool compact}) => FilledButton(
      key: const ValueKey('billing-purchase'),
      onPressed: canSubmit && offer != null && !pro.isPro ? () => _submit(selected) : null,
      style: FilledButton.styleFrom(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 11 : 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.card)),
      ),
      child: billing.busy || billing.loading
          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                pro.isPro
                    ? tr('현재 이용 중인 플랜이에요', 'Current active plan', '現在ご利用中のプランです')
                    : _purchaseLabel(selected, offer),
                maxLines: 1,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
    );

    final manageButton = pro.isSubscription
        ? OutlinedButton.icon(
            key: const ValueKey('paywall-manage-subscription'),
            onPressed: () => openSubscriptionManagement(context, pro),
            icon: const Icon(Icons.open_in_new_rounded, size: 17),
            label: Text(tr('구독 관리', 'Manage subscription', '定期購入を管理')),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.card)),
            ),
          )
        : null;

    final footerLinks = Wrap(
      alignment: WrapAlignment.center,
      spacing: 4,
      children: [
        TextButton(
          key: const ValueKey('billing-restore'),
          onPressed: canSubmit ? () => _submit(null) : null,
          style: footerButtonStyle,
          child: Text(tr('구매 복원', 'Restore purchase', '購入を復元')),
        ),
        TextButton(
          onPressed: () => openLegalLink(context, ref, LegalLinks.terms(lang)),
          style: footerButtonStyle,
          child: Text(tr('이용약관', 'Terms of Use', '利用規約')),
        ),
        TextButton(
          onPressed: () => openLegalLink(context, ref, LegalLinks.privacy(lang)),
          style: footerButtonStyle,
          child: Text(tr('개인정보처리방침', 'Privacy Policy', 'プライバシーポリシー')),
        ),
      ],
    );

    final topChildren = <Widget>[
      // 브랜드 아이콘 + PRO 타이틀 + 닫기 버튼
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
              child: Image.asset('assets/app_icon.webp', fit: BoxFit.cover, cacheWidth: 132),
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
          const SizedBox(width: 4),
          IconButton(
            key: const ValueKey('paywall-close'),
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).pop(false);
            },
            color: theme.colorScheme.onSurface,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.padded),
            icon: Icon(Icons.close_rounded, semanticLabel: tr('닫기', 'Close', '閉じる')),
          ),
        ],
      ),
      const SizedBox(height: 16),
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
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          benefits[i].$3,
                          style: theme.textTheme.bodySmall?.copyWith(color: muted, fontSize: 11.5),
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
      const SizedBox(height: 14),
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
          caption: pricesPending
              ? _loadingPrices()
              : _caption(plan, offers[plan], comparison?.monthly),
          onTap: offers[plan] == null || billing.busy
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  setState(() => _selected = plan);
                },
        ),
        const SizedBox(height: 10),
      ],
      if (disabled) ...[
        Text(
          tr('결제를 준비하고 있어요', 'Purchases are not available yet', '購入機能を準備中です'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
      ] else if (loadFailed || _retrying) ...[
        Text(
          loadFailed
              ? _billingMessage(
                  billing.connection == BillingConnection.retry
                      ? BillingResult.network
                      : billing.loadError!,
                )
              : _loadingPrices(),
          textAlign: TextAlign.center,
        ),
        Center(
          child: TextButton(
            key: const ValueKey('billing-retry'),
            onPressed: _retrying || billing.loading || billing.busy ? null : _retryOffers,
            child: Text(tr('다시 시도', 'Try again', 'もう一度試す')),
          ),
        ),
        const SizedBox(height: 8),
      ],
    ];

    final submergedBottom = GlassModalSheetStateProvider.of(context)?.submergedBottom ?? 0.0;

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sheetMaxHeight = constraints.hasBoundedHeight
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height * 0.9;
          final visibleHeight = (sheetMaxHeight - submergedBottom).clamp(0.0, double.infinity);
          final compactHeight = visibleHeight < 480;
          final purchaseButton = buildPurchaseButton(compact: compactHeight);

          if (compactHeight) {
            // 플립 커버처럼 매우 낮은 화면에서는 청약철회 제한 문구와 구매 버튼을 하단에 함께 고정해
            // 구매 버튼과 같은 화면에 항상 보이도록 합니다.
            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: sheetMaxHeight),
              child: Padding(
                padding: EdgeInsets.only(bottom: submergedBottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ...topChildren,
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: legalTint,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.fromBorderSide(legalBorderSide),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: planAndExceptionsChildren,
                              ),
                            ),
                            if (manageButton != null) ...[const SizedBox(height: 8), manageButton],
                            const SizedBox(height: 4),
                            footerLinks,
                          ],
                        ),
                      ),
                    ),
                    Container(
                      key: const ValueKey('paywall-legal-notice'),
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                      decoration: BoxDecoration(
                        color: Color.alphaBlend(legalTint, theme.colorScheme.surface),
                        border: Border(top: legalBorderSide),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [withdrawalText, const SizedBox(height: 6), purchaseButton],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: sheetMaxHeight),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                18,
                20,
                14 + submergedBottom,
              ), // 위: 글래스 시트 손잡이와 겹치지 않게
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...topChildren,
                  // 법정 표시 상자(청약철회 제한 · 요금제별 결제/갱신/해지 · 예외/미성년자 안내)
                  Container(
                    key: const ValueKey('paywall-legal-notice'),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: legalTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.fromBorderSide(legalBorderSide),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        withdrawalText,
                        const SizedBox(height: 5),
                        ...planAndExceptionsChildren,
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  purchaseButton,
                  if (manageButton != null) ...[const SizedBox(height: 8), manageButton],
                  const SizedBox(height: 4),
                  footerLinks,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

String _withdrawalNotice() => tr(
  '결제 즉시 PRO가 시작되어 청약철회(환불)가 제한돼요. 구매 전에 무료 버전으로 미리 써 보세요.',
  'PRO starts as soon as you pay, so cancellation and refunds of the purchase are limited. Try the free version before you buy.',
  'お支払いと同時にPROが始まるため、購入の撤回(返金)は制限されます。購入前に無料版でお試しください。',
);

String? _planLegalNotice(ProPlan? plan, BillingOffer? offer, String store) {
  if (plan == null || offer == null) return null;
  final price = offer.price;
  return switch (plan) {
    ProPlan.monthly => tr(
      '오늘 $price 결제 후, 해지하지 않으면 매월 $store 계정으로 자동 결제돼요. 다음 결제일 24시간 전까지 $store 구독에서 해지하면 다음 결제부터 청구되지 않고, 이미 결제한 기간 끝까지 이용할 수 있어요(남은 기간 부분 환불 없음).',
      '$price is charged today and renews monthly through your $store account unless canceled. Cancel in $store subscriptions at least 24 hours before the next billing date to stop future charges; you keep PRO until the end of the paid period (no partial refunds).',
      '本日$priceが請求され、解約しない限り毎月$storeアカウントで自動更新されます。次回請求日の24時間前までに$storeの定期購入から解約すると以降の請求は停止し、支払済みの期間の終了まで利用できます(残り期間の日割り返金はありません)。',
    ),
    ProPlan.annual => tr(
      '오늘 $price 결제 후, 해지하지 않으면 매년 $store 계정으로 자동 결제돼요. 다음 결제일 24시간 전까지 $store 구독에서 해지하면 다음 결제부터 청구되지 않고, 이미 결제한 기간 끝까지 이용할 수 있어요(남은 기간 부분 환불 없음).',
      '$price is charged today and renews annually through your $store account unless canceled. Cancel in $store subscriptions at least 24 hours before the next billing date to stop future charges; you keep PRO until the end of the paid period (no partial refunds).',
      '本日$priceが請求され、解約しない限り毎年$storeアカウントで自動更新されます。次回請求日の24時間前までに$storeの定期購入から解約すると以降の請求は停止し、支払済みの期間の終了まで利用できます(残り期間の日割り返金はありません)。',
    ),
    ProPlan.lifetime => tr(
      '$price 한 번 결제로 계속 이용할 수 있어요. 자동 갱신되지 않아요.',
      'One-time payment of $price. No automatic renewal.',
      '$priceの一回払いで、ずっと利用できます。自動更新はありません。',
    ),
  };
}

String _exceptionsNotice() => tr(
  'PRO가 안내와 다르거나 제공되지 않은 경우, 결제 오류·중복 결제가 있으면 환불해 드려요. 미성년자가 법정대리인의 동의 없이 결제한 경우 본인 또는 법정대리인이 취소할 수 있어요. 자세한 내용은 이용약관 제4조를 확인하세요.',
  "We refund purchases if PRO differs from what was described or is not provided, or if there was a billing error or duplicate charge. If a minor paid without a parent or guardian's consent, the minor or the guardian may cancel. See Section 4 of the Terms of Use.",
  'PROが説明と異なる場合や提供されない場合、決済エラー・二重請求があった場合は返金します。未成年者が法定代理人の同意なく支払った場合、本人または法定代理人が取り消すことができます。詳しくは利用規約第4条をご確認ください。',
);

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
  BillingResult.unverified => tr(
    '결제를 확인하지 못했어요. 이미 결제됐을 수 있으니 다시 결제하지 말고 잠시 뒤 구매 복원을 눌러 주세요.',
    'We couldn’t verify the payment. You may already have been charged, so don’t pay again. Tap Restore purchase in a moment.',
    '決済を確認できませんでした。すでに支払いが完了している可能性があるため、再度購入せず、しばらくしてから「購入を復元」をタップしてください。',
  ),
  BillingResult.error => tr(
    '구매 정보를 확인하지 못했어요. 잠시 후 다시 시도해 주세요.',
    'Couldn’t confirm purchase details. Please try again later.',
    '購入情報を確認できませんでした。しばらくしてからもう一度お試しください。',
  ),
};

String _purchaseLabel(ProPlan? plan, BillingOffer? offer) {
  if (offer == null || plan == null) return tr('PRO 시작하기', 'Get PRO', 'PROを始める');
  final price = offer.price;
  return switch (plan) {
    ProPlan.annual => tr('연 $price 구독하기', 'Subscribe · $price/year', '年額 $price で登録'),
    ProPlan.monthly => tr('월 $price 구독하기', 'Subscribe · $price/month', '月額 $price で登録'),
    ProPlan.lifetime => tr('평생 소장 · $price 구매하기', 'Buy · Lifetime · $price', '買い切り · $price で購入'),
  };
}

String _loadingPrices() => tr('가격을 불러오는 중…', 'Loading prices…', '価格を読み込み中…');

String? _caption(ProPlan plan, BillingOffer? offer, String? monthly) {
  if (offer == null) return tr('현재 구매할 수 없어요', 'Currently unavailable', '現在購入できません');
  final parts = [
    if (plan == ProPlan.annual && monthly != null)
      tr('월 $monthly', '$monthly/month', '月あたり $monthly'),
    if (plan == ProPlan.monthly) tr('언제든 자유롭게 해지 가능', 'Cancel anytime', 'いつでも解約可能'),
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

    final card = GestureDetector(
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
    // 화면 낭독기가 카드 하나를 '단추, 선택됨'으로 읽습니다.
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      selected: selected,
      child: card,
    );
  }
}
