import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/theme/tokens.dart';

/// 배너 광고가 들어갈 자리(레이아웃 확인용).
/// 네이티브 릴리스 빌드에서는 AdMob SDK 연동 전까지 플레이스홀더를 숨겨
/// Google Play '미완성/플레이스홀더 UI' 심사 거절을 방지합니다.
class AdPlaceholder extends StatelessWidget {
  const AdPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    if (kReleaseMode && !kIsWeb) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final muted = ink.withValues(alpha: 0.45);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: ink.withValues(alpha: 0.03),
          border: Border.all(color: ink.withValues(alpha: 0.14)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.campaign_outlined, size: 18, color: muted),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                tr('광고 배너 자리 · AdMob은 Phase 1에서 연결', 'Ad banner spot · AdMob comes in Phase 1'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
