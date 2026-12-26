import 'package:material_ui/material_ui.dart' hide Text;

import 'app_text.dart';

/// 앱 이름 글자: `AROMEMO` 아래에 손글씨 `— My Fragrance Diary —`. 화면 머리글과 공유 카드가 함께 씁니다.
///
/// 크기는 정해져 있으므로(높이 약 45) 쓰는 곳에서 `FittedBox`로 맞춥니다.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    // 'My Fragrance Diary' 양옆의 가는 줄.
    Widget rule(EdgeInsets margin) => SizedBox(
      width: 22,
      child: Container(
        height: 0.9,
        margin: margin,
        color: (dark ? const Color(0xFFE8B8AC) : const Color(0xFFB97D70)).withValues(alpha: 0.58),
      ),
    );

    return IntrinsicWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'AROMEMO',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 19,
              fontWeight: FontWeight.w500,
              letterSpacing: 5.4,
              height: 1.12,
              color: dark
                  ? const Color(0xFFF3EAE6).withValues(alpha: 0.94)
                  : const Color(0xFF2B2428).withValues(alpha: 0.90),
            ),
          ),
          const SizedBox(height: 1),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              rule(const EdgeInsets.only(right: 8)),
              Text(
                'My Fragrance Diary',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Allura',
                  fontSize: 23,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.4,
                  height: 1.0,
                  color: dark ? const Color(0xFFE8B8AC) : const Color(0xFFB5786B),
                ),
              ),
              rule(const EdgeInsets.only(left: 8)),
            ],
          ),
        ],
      ),
    );
  }
}

/// 한 줄로만 쓰는 앱 이름. 자리가 좁거나 글씨를 키우면 'AROME…'처럼 잘리지 않고 작아집니다.
class BrandName extends StatelessWidget {
  const BrandName({
    super.key,
    required this.fontSize,
    required this.letterSpacing,
    this.fontWeight = FontWeight.w500,
    this.height,
    this.color,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final double fontSize;
  final double letterSpacing;
  final FontWeight fontWeight;
  final double? height;
  final Color? color;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(
      'AROMEMO',
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontFamily: 'Montserrat',
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
      ),
    ),
  );
}
