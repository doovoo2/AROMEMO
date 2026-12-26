import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../core/legal_links.dart';
import '../state/providers.dart';
import 'app_text.dart';

/// 로그인 화면과 시작 화면에서 함께 쓰는 개인정보처리방침 · 이용약관 링크 줄.
class LegalLinksRow extends ConsumerWidget {
  const LegalLinksRow({super.key, required this.color, this.privacyKey, this.termsKey});

  final Color color;
  final Key? privacyKey;
  final Key? termsKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lang = ref.watch(appLangProvider);
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      children: [
        LegalLinkButton(
          key: privacyKey,
          label: tr('개인정보처리방침', 'Privacy Policy', 'プライバシーポリシー'),
          color: color,
          onPressed: () => openLegalLink(context, ref, LegalLinks.privacy(lang)),
        ),
        if (!stacked)
          Padding(
            padding: LegalLinkButton.offCenter,
            child: Text(
              '·',
              style: theme.textTheme.bodySmall?.copyWith(color: color, fontSize: 11),
            ),
          ),
        LegalLinkButton(
          key: termsKey,
          label: tr('이용약관', 'Terms of Service', '利用規約'),
          color: color,
          onPressed: () => openLegalLink(context, ref, LegalLinks.terms(lang)),
        ),
      ],
    );
  }
}

/// 48dp 터치 영역을 지키면서 보이는 자리는 컴팩트하게 유지하는 약관·방침 링크 단추.
class LegalLinkButton extends StatelessWidget {
  const LegalLinkButton({
    super.key,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  /// 누르는 높이는 48이지만 위쪽에는 여백이 8뿐이라, 글자를 가운데보다 6만큼 위에 둡니다(보이는 자리는 그대로).
  static const offCenter = EdgeInsets.only(bottom: 12);

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: offCenter + const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        minimumSize: const Size(0, 48),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        foregroundColor: color,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: color,
          fontSize: 11,
          decoration: TextDecoration.underline,
          decorationColor: color,
        ),
      ),
    );
  }
}
