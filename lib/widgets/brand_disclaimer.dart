import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../core/theme/tokens.dart';
import 'app_text.dart';

/// 상표권·비제휴 면책 고지 위젯.
/// 향수 카탈로그, 향수 상세, 향수 추가, 설정 시트 등에 일관된 톤으로 배치합니다.
class BrandDisclaimer extends StatelessWidget {
  const BrandDisclaimer({
    super.key,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpace.screen),
    this.compact = false,
  });

  final EdgeInsetsGeometry padding;
  final bool compact;

  static String get message => tr(
    '표기된 모든 브랜드명과 제품명은 제품 식별만을 위한 것이며, '
        '본 서비스는 해당 브랜드와 제휴·승인 관계가 없습니다. '
        '병 그림은 공식 이미지가 아닌 자체 제작 일러스트입니다.',
    'All brand and product names shown are for product identification purposes only. '
        'This service is not affiliated with, endorsed by, or sponsored by any listed brand. '
        'Bottle pictures are our own illustrations, not official images.',
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.52);
    if (compact) {
      return Padding(
        padding: padding,
        child: Text(
          message,
          style: theme.textTheme.labelSmall?.copyWith(color: muted, height: 1.45),
        ),
      );
    }
    final dark = theme.brightness == Brightness.dark;
    return Padding(
      padding: padding,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: (dark ? Colors.white : Colors.black).withValues(alpha: dark ? 0.045 : 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: theme.colorScheme.onSurface.withValues(alpha: dark ? 0.09 : 0.06),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1.5),
              child: Icon(Icons.info_outline_rounded, size: 14, color: muted),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: muted,
                  height: 1.45,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
