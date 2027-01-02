import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/billing/billing_service.dart';
import '../core/billing/subscription_links.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import '../core/legal_links.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/tokens.dart';
import '../core/usage/usage.dart';
import '../data/models.dart';
import '../data/pro_membership.dart';
import '../data/sample_verdict.dart';
import '../data/stickers.dart';
import '../data/wear_cost.dart';
import '../features/verdict/sample_verdict_screen.dart' show verdictHeadline;
import '../state/providers.dart';
import 'app_text.dart';
import 'app_toast.dart';
import 'brand_wordmark.dart';
import 'glass_sheet_route.dart';
import 'handwritten_text.dart';
import 'perfume_image.dart';
import 'side_safe.dart';

/// Aromemo PRO 구독/평생권 페이월 시트를 엽니다.
/// 결제가 완료되어 PRO가 활성화되면 `true`를 반환합니다.
Future<bool> showPaywallSheet(
  BuildContext context, {
  PaywallFeature trigger = PaywallFeature.general,
}) async {
  HapticFeedback.selectionClick();
  // 설정 시트와 같은 리퀴드 글래스: 뒤 화면이 살짝 비칩니다. 내용이 길어 크게 열립니다.
  final result = await showGlassSheet<bool>(
    context,
    // 기본은 크게 열면 불투명해집니다(60%부터). PRO 안내는 크게 열려도 글래스로 둡니다.
    fillThreshold: 1.0,
    detents: const {GlassSheetDetent.medium, GlassSheetDetent.large},
    child: _PaywallSheet(trigger: trigger),
  );
  return result == true;
}

/// 내용을 내려 읽을 때 글이 글래스 시트 손잡이(위 5~10) 밑으로 지나가지 않게 스크롤 밖에 비우는 높이.
const _handleGap = 14.0;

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
      if (mounted) ref.read(usageProvider.notifier).mark(UsageMilestone.paywallSeen);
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
    final usage = ref.read(usageProvider.notifier);
    final result = plan == null ? await controller.restore() : await controller.purchase(plan);
    if (result == BillingResult.purchased) usage.mark(UsageMilestone.purchased35);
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
    final logs = ref.watch(logsProvider);
    final collection = ref.watch(collectionProvider);
    final settings = ref.watch(bottleSettingsProvider);
    final byId = ref.watch(catalogByIdProvider);
    final openedVerdicts = ref.watch(openedVerdictsProvider);
    final now = ref.watch(diaryClockProvider)();
    final storeName = deviceStoreName();
    final planNotice = _planLegalNotice(selected, offer, storeName);

    // 이미 열어 본 결과만 작은 종이에 쓰고, 아직 열지 않은 결과는 절대 보여 주지 않습니다.
    (Perfume, SampleVerdict)? previewVerdict;
    for (final id in openedVerdicts) {
      final perfume = byId[id];
      if (perfume == null) continue;
      final verdict = sampleVerdictFor(id, logs);
      if (verdict.ready) {
        previewVerdict = (perfume, verdict);
        break;
      }
    }

    (Perfume, WearCost)? previewCost;
    for (final id in collection) {
      final perfume = byId[id];
      final setting = settings[id];
      if (perfume == null || setting == null || setting.price == null) continue;
      final cost = wearCostFor(id, logs, setting, now);
      if (cost == null) continue;
      if (previewCost == null || cost.uses > previewCost.$2.uses) {
        previewCost = (perfume, cost);
      }
    }

    final highlighted = widget.trigger == PaywallFeature.sample
        ? PaywallFeature.unlimitedCollection
        : widget.trigger;
    final proStickers = Sticker.values.length - kFreeStickerCount;
    final benefits = [
      (
        Icons.inventory_2_outlined,
        tr(
          '본품 $kFreeCollectionLimit병 · 샘플 $kFreeSampleLimit개 넘게 담고 기록하기',
          'Unlimited full bottles & samples',
          'フルボトル$kFreeCollectionLimit本・サンプル$kFreeSampleLimit本を超えて記録',
        ),
        tr(
          '무료 본품 $kFreeCollectionLimit병 · 샘플 $kFreeSampleLimit개 제한 없이 모든 향수를 담고 기록해요. 구독이 끝나면 최근에 담은 본품 $kFreeCollectionLimit병 · 샘플 $kFreeSampleLimit개만 남아요',
          'Add and log every perfume beyond $kFreeCollectionLimit full bottles and $kFreeSampleLimit samples. When a subscription ends, the last $kFreeCollectionLimit full bottles and $kFreeSampleLimit samples stay',
          '無料のフルボトル$kFreeCollectionLimit本・サンプル$kFreeSampleLimit本の上限なしで、\u200Bすべての香水を追加・記録できます。定期購入が終わると最近追加したフルボトル$kFreeCollectionLimit本・サンプル$kFreeSampleLimit本が残ります',
        ),
        PaywallFeature.unlimitedCollection,
      ),
      (
        Icons.auto_graph_rounded,
        tr('처음부터 지금까지의 향기 통계', 'Full Scent Stats & DNA', '最初から今までの香り統計'),
        tr(
          '1주일뿐 아니라 이번 달 · 3개월 · 전체 리포트를 모두 열람해요',
          'Unlock Monthly, 3-Month & All-Time recaps',
          '1週間だけでなく今月・3か月・全期間のレポートを閲覧',
        ),
        PaywallFeature.stats,
      ),
      (
        Icons.theater_comedy_outlined,
        tr('이달의 향기 캐릭터, 한 달의 나를 모두', 'Your Scent Character in full', '今月の香りキャラで、1か月のわたしを全部'),
        tr(
          '자리마다 다른 나, 마음 달력, 잘 맞는 캐릭터, 나를 담은 향수병까지 열려요',
          'A different you in each place, your mood calendar, your best match, and you in a bottle',
          '場所ごとに違うわたし、気分カレンダー、\u200B相性ぴったりのキャラ、わたしを詰めた香水瓶まで見られます',
        ),
        PaywallFeature.character,
      ),
      (
        Icons.star_border_rounded,
        tr(
          '스티커 $proStickers장과 PRO 타이틀',
          '$proStickers PRO stickers & titles',
          'ステッカー$proStickers枚とPROの称号',
        ),
        tr(
          '레이어링과 PRO 클럽 스티커를 모을 수 있어요. 연간으로 시작하면 1년짜리 스티커도 바로 붙어요',
          'Collect the Layering and PRO Club stickers. Start with annual and the one-year sticker is yours right away',
          'レイヤリングとPROクラブのステッカーを集められます。年額で始めると1年のステッカーも\u200Bすぐもらえます',
        ),
        PaywallFeature.stickers,
      ),
      (
        Icons.layers_rounded,
        tr('향수 세 개까지 겹쳐 뿌린 기록', 'Perfume layering & combos', '最大3種のレイヤリング＆\u200B組み合わせ保存'),
        tr(
          '최대 3종 레이어링과 나만의 시그니처 조합을 원터치로 기록해요',
          'Layer up to 3 scents and save signature combos',
          '最大3種のレイヤリングと定番の組み合わせをワンタップで記録',
        ),
        PaywallFeature.layering,
      ),
      (
        Icons.auto_stories_outlined,
        tr('모든 샘플의 살까 말까 결과', 'Buy-or-skip verdict for every sample', 'すべてのサンプルの「買う？やめる？」結果'),
        tr(
          '무료 $kFreeVerdicts개 제한 없이 모든 샘플 결과를 확인해요',
          'See verdicts for every sample beyond the first $kFreeVerdicts',
          '無料$kFreeVerdicts本の上限なしで、\u200Bすべてのサンプル結果を見られます',
        ),
        PaywallFeature.verdict,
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
      phrases: true,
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
          phrases: true,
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
        phrases: true,
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 12,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
          height: 1.35,
        ),
      ),
      // App Store 결제는 환불을 Apple이 처리하므로, 어디에서 신청하는지 iPhone에서만 덧붙인다.
      if (defaultTargetPlatform == TargetPlatform.iOS) ...[
        const SizedBox(height: 6),
        Text(
          _appleRefundNotice(),
          key: const ValueKey('paywall-legal-apple-refund'),
          phrases: true,
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 12,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
            height: 1.35,
          ),
        ),
      ],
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
                    ? tr('현재 이용 중인 플랜이에요', 'Your current plan', '現在ご利用中のプランです')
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
        if (lang == AppLang.ja)
          TextButton(
            key: const ValueKey('paywall-tokushoho'),
            onPressed: () => openLegalLink(context, ref, LegalLinks.tokushoho),
            style: footerButtonStyle,
            child: const Text('特定商取引法に基づく表記'),
          ),
      ],
    );

    // 브랜드 아이콘 + PRO + 닫기 버튼
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset('assets/app_icon.webp', fit: BoxFit.cover, cacheWidth: 108),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Row(
            children: [
              const Flexible(
                child: BrandName(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 3.6,
                  height: 1.12,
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
    );

    final topChildren = <Widget>[
      Semantics(
        header: true,
        child: Text(
          widget.trigger.headline,
          phrases: true,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            height: 1.28,
            letterSpacing: -0.3,
          ),
        ),
      ),
      // 저절로 열린 창이라, 결제하지 않아도 이어서 쓸 수 있음을 분명히 적습니다(Google Play 구독 정책).
      if (widget.trigger == PaywallFeature.sample) ...[
        const SizedBox(height: 4),
        Text(
          tr('결제하지 않아도 기록은 계속할 수 있어요', 'You can keep logging without paying', '購入しなくても記録は続けられます'),
          key: const ValueKey('paywall-keep-free'),
          phrases: true,
          style: theme.textTheme.bodyMedium?.copyWith(color: muted, height: 1.35),
        ),
      ],
      const SizedBox(height: 12),
      // 내 기록으로 만든 작은 종이 두 장(없으면 예시 표시)
      _PaywallPreviewCards(
        lang: lang,
        verdict: previewVerdict,
        cost: previewCost,
        verdictFirst: widget.trigger == PaywallFeature.verdict,
      ),
      const SizedBox(height: 14),
      // PRO 혜택 리스트. 일기에 쓰는 것이 앞이고 살까 말까는 뒤입니다(12-27).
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
                key: Key('paywall_benefit_${benefits[i].$4.name}'),
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: benefits[i].$4 == highlighted
                          ? accent
                          : accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      benefits[i].$1,
                      size: 18,
                      color: benefits[i].$4 == highlighted ? Colors.white : accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          benefits[i].$2,
                          phrases: true,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          benefits[i].$3,
                          phrases: true,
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
          phrases: true,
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

    // 시트는 이미 상태 표시줄 아래에서 시작하므로 위쪽 여백을 또 비우지 않습니다.
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sheetMaxHeight = constraints.hasBoundedHeight
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height * 0.9;
          final visibleHeight = (sheetMaxHeight - submergedBottom).clamp(0.0, double.infinity);
          final compactHeight = visibleHeight < 480;
          final purchaseButton = buildPurchaseButton(compact: compactHeight);
          final side = wideGutter(constraints.maxWidth, 640);
          // 아주 낮은 화면에서 글자까지 크게 쓰면 제목 줄과 아래 구매 칸이 글이 보일 자리를 다 차지하므로,
          // 그때만 제목 줄도 같이 굴립니다.
          final pinned =
              !compactHeight ||
              visibleHeight >= 140 + 110 * MediaQuery.textScalerOf(context).scale(1);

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
                    const SizedBox(height: _handleGap),
                    Flexible(
                      child: _HeaderScroll(
                        header: header,
                        pinned: pinned,
                        padding: EdgeInsets.fromLTRB(side + 16, 0, side + 16, 8),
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
                    Container(
                      key: const ValueKey('paywall-legal-notice'),
                      padding: EdgeInsets.fromLTRB(side + 16, 6, side + 16, 8),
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

          return Container(
            constraints: BoxConstraints(maxHeight: sheetMaxHeight),
            padding: const EdgeInsets.only(top: _handleGap),
            child: _HeaderScroll(
              header: header,
              pinned: pinned,
              padding: EdgeInsets.fromLTRB(side + 20, 4, side + 20, 14 + submergedBottom),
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
          );
        },
      ),
    );
  }
}

/// 내용만 굴리고 제목 줄(닫기)은 위에 남겨 둡니다.
///
/// 이 창은 저절로 열리기도 하므로, 어디까지 내려 읽어도 닫기가 보여야 합니다(27-01-01 Mac 점검).
/// [pinned]가 아니면 제목 줄도 내용과 함께 굴러갑니다.
class _HeaderScroll extends StatefulWidget {
  const _HeaderScroll({
    required this.header,
    required this.pinned,
    required this.padding,
    required this.children,
  });

  final Widget header;
  final bool pinned;

  /// 제목 줄과 내용을 합친 전체의 여백.
  final EdgeInsets padding;
  final List<Widget> children;

  @override
  State<_HeaderScroll> createState() => _HeaderScrollState();
}

class _HeaderScrollState extends State<_HeaderScroll> {
  bool _scrolled = false;

  @override
  Widget build(BuildContext context) {
    final padding = widget.padding;
    final pinned = widget.pinned;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pinned) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(padding.left, padding.top, padding.right, 0),
            child: widget.header,
          ),
          // 글이 제목 줄 밑으로 들어가기 시작하면 가는 선으로 나눕니다(설정 창과 같음).
          SizedBox(
            height: 1,
            child: ColoredBox(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: _scrolled ? 0.1 : 0),
            ),
          ),
        ],
        Flexible(
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (notification) {
              final scrolled = notification.metrics.pixels > 4;
              if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
              return false;
            },
            child: SingleChildScrollView(
              padding: pinned ? padding.copyWith(top: 7) : padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!pinned) ...[widget.header, const SizedBox(height: 8)],
                  ...widget.children,
                ],
              ),
            ),
          ),
        ),
      ],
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

String _appleRefundNotice() => tr(
  'App Store 결제의 환불은 Apple이 처리해요. reportaproblem.apple.com에서 신청해 주세요.',
  'Apple handles refunds for App Store purchases. Request one at reportaproblem.apple.com.',
  'App Storeでの購入の返金はAppleが対応します。reportaproblem.apple.comから申請してください。',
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

/// PRO 화면 상단의 작은 일기장 종이 두 장(살까 말까 결과 + 한 번 쓸 때 값).
///
/// 열람한 결과가 없거나 산 값을 적은 향수가 없으면 실제 향수 이름·병 그림 없이 '예시'를 보여 줍니다.
class _PaywallPreviewCards extends StatelessWidget {
  const _PaywallPreviewCards({
    required this.lang,
    required this.verdict,
    required this.cost,
    required this.verdictFirst,
  });

  final AppLang lang;
  final (Perfume, SampleVerdict)? verdict;
  final (Perfume, WearCost)? cost;

  /// 살까 말까를 보려다 열었을 때만 그 종이를 앞에 둡니다.
  final bool verdictFirst;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final accent = theme.colorScheme.primary;
    final dark = theme.brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    final examplePrice = switch (lang) {
      AppLang.ko => formatPrice(12300, PriceCurrency.krw),
      AppLang.ja => formatPrice(1800, PriceCurrency.jpy),
      AppLang.en => formatPrice(12.3, PriceCurrency.usd),
    };

    Widget paperCard({
      required double angle,
      required Widget visual,
      required String text,
      Key? exampleKey,
    }) {
      return Transform.rotate(
        angle: angle,
        child: Container(
          constraints: BoxConstraints(
            minHeight: textScale >= 1.5 ? 0 : (lang == AppLang.en ? 156 : 132),
          ),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
          decoration: BoxDecoration(
            color: palette.paper,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.paperLine),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.24 : 0.08),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  visual,
                  if (exampleKey != null) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topRight,
                        child: Container(
                          key: exampleKey,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: dark ? 0.24 : 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            tr('예시', 'Example', '例'),
                            maxLines: 1,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              for (final line in text.split('\n'))
                HandwrittenText(
                  line,
                  // 일본어는 앱 글꼴로 그려 손글씨보다 크게 보이므로 작게 씁니다.
                  // 값만 있는 줄도 같은 글꼴로 맞춰야 숫자가 윗줄보다 작아지지 않습니다.
                  fontSize: L.isJa ? 13.5 : 17.5,
                  useAppFont: L.isJa,
                  maxLines: 2,
                  color: accent,
                ),
            ],
          ),
        ),
      );
    }

    final verdictPaper = paperCard(
      angle: textScale >= 1.5 ? 0 : (verdictFirst ? -0.021 : 0.021),
      exampleKey: verdict == null ? const Key('paywall_preview_verdict_example') : null,
      visual: verdict != null
          ? PerfumeImage(perfume: verdict!.$1, size: 46)
          : Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.auto_stories_outlined, size: 20, color: accent),
            ),
      text: verdict != null
          ? verdictHeadline(verdict!.$2)
          : tr(
              '세 번 중 두 번,\n또 뿌리고 싶었어요',
              '2 out of 3 times,\nI wanted to wear it again',
              '3回中2回、\nまたつけたいと思いました',
            ),
    );

    final costPaper = paperCard(
      angle: textScale >= 1.5 ? 0 : (verdictFirst ? 0.021 : -0.021),
      exampleKey: cost == null ? const Key('paywall_preview_cost_example') : null,
      visual: cost != null
          ? PerfumeImage(perfume: cost!.$1, size: 46)
          : Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.water_drop_outlined, size: 20, color: accent),
            ),
      text: cost != null
          ? tr(
              '한 번 쓸 때\n${formatPrice(cost!.$2.perUse, cost!.$2.currency)}',
              '${formatPrice(cost!.$2.perUse, cost!.$2.currency)}\nper wear',
              '1回あたり\n${formatPrice(cost!.$2.perUse, cost!.$2.currency)}',
            )
          : tr('한 번 쓸 때\n$examplePrice', '$examplePrice\nper wear', '1回あたり\n$examplePrice'),
    );

    final (left, right) = verdictFirst ? (verdictPaper, costPaper) : (costPaper, verdictPaper);
    return LayoutBuilder(
      builder: (context, box) {
        if (textScale >= 1.5 || box.maxWidth < 250) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 8), right],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 9),
            Expanded(child: right),
          ],
        );
      },
    );
  }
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
