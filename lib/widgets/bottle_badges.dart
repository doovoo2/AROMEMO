import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../data/bottle_supply.dart';
import 'app_text.dart';

/// 병 구분 이름(본품 / 샘플). 일본어는 現品 대신 フルボトル을 씁니다.
String bottleKindLabel(BottleKind kind) =>
    kind == BottleKind.sample ? tr('샘플', 'Sample', 'サンプル') : tr('본품', 'Full bottle', 'フルボトル');

/// 살까 말까 결정 이름.
String bottleDecisionLabel(BottleDecision decision) => switch (decision) {
  BottleDecision.buy => tr('본품으로 사고 싶어요', 'Want a full bottle', 'フルボトルが欲しい'),
  BottleDecision.sampleEnough => tr('샘플로 충분해요', 'Sample is enough', 'サンプルで十分'),
  BottleDecision.notForMe => tr('안 맞아요', 'Not for me', '合わない'),
};

/// 컬렉션·기록 창에서 쓰는 짧은 "사고 싶어요" 표기.
String get wantFullBadgeLabel => tr('사고 싶어요', 'Want it', '欲しい');

/// "사고 싶어요" 표시는 아직 샘플로 쓰고 있을 때만 보여 줍니다(본품으로 바꾸면 숨김, 저장된 결정은 유지).
bool showWantFullBadge(BottleSetting? setting) =>
    setting != null && setting.kind == BottleKind.sample && setting.decision == BottleDecision.buy;

/// 샘플·사고 싶어요 작은 배지. 밝음·어두움 모두 대비 4.5 이상을 지킵니다.
class BottleMiniBadge extends StatelessWidget {
  const BottleMiniBadge({
    super.key,
    required this.label,
    this.positive = false,
    this.compact = false,
  });

  final String label;

  /// true이면 초록빛("사고 싶어요", "또 쓸래요"), false이면 분홍/강조빛("샘플").
  final bool positive;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final bg = positive
        ? (dark ? const Color(0xFF213C33) : const Color(0xFFDDEFE7))
        : (dark ? const Color(0xFF452432) : const Color(0xFFF9DCE5));
    final fg = positive
        ? (dark ? const Color(0xFFAEE2CC) : const Color(0xFF29584A))
        : (dark ? const Color(0xFFFFC1D4) : const Color(0xFF942D56));
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: compact ? 1.5 : 2.5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall?.copyWith(
          fontSize: compact ? 10 : 11,
          fontWeight: FontWeight.w700,
          color: fg,
          height: 1.2,
        ),
      ),
    );
  }
}

/// 샘플·사고 싶어요 배지 묶음. 샘플일 때만 표시하며 본품이면 빈 목록을 돌려줍니다.
List<Widget> bottleStatusBadges(BottleSetting? setting, {bool compact = false}) {
  if (setting == null || setting.kind != BottleKind.sample) return const [];
  return [
    BottleMiniBadge(label: bottleKindLabel(BottleKind.sample), compact: compact),
    if (showWantFullBadge(setting))
      BottleMiniBadge(label: wantFullBadgeLabel, positive: true, compact: compact),
  ];
}
