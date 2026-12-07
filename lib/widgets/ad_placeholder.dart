import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/theme/tokens.dart';
import '../data/pro_membership.dart';
import '../state/providers.dart';
import 'paywall_sheet.dart';

/// 배너 광고가 들어갈 자리.
/// - PRO 멤버십(월간·연간·평생권) 이용자는 광고 배너가 완전히 제거됩니다.
/// - 네이티브 릴리스 빌드에서는 AdMob SDK 연동 전까지 플레이스홀더를 숨겨
///   Google Play '미완성/플레이스홀더 UI' 심사 거절을 방지합니다.
class AdPlaceholder extends ConsumerWidget {
  const AdPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isProProvider)) return const SizedBox.shrink();
    if (kReleaseMode && !kIsWeb) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final accent = theme.colorScheme.primary;
    final muted = ink.withValues(alpha: 0.45);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
      child: GestureDetector(
        onTap: () => showPaywallSheet(context, trigger: PaywallFeature.removeAds),
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: ink.withValues(alpha: 0.03),
            border: Border.all(color: ink.withValues(alpha: 0.14)),
          ),
          child: Row(
            children: [
              Icon(Icons.campaign_outlined, size: 18, color: muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('광고 배너 자리 · PRO에서 광고 제거', 'Ad banner · Go PRO to remove ads'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(color: muted),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'PRO',
                  style: TextStyle(
                    color: accent,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
