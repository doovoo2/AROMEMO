import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 한 화면에 꽉 맞춰 짠 화면이 플립 커버 화면처럼 아주 작은 곳에서 깨지지 않게 합니다.
/// 공간이 [minWidth]×[minHeight]보다 작을 때만 그 크기로 그리고 넘치는 만큼 스크롤하며,
/// 보통 폰·폴드에서는 아무것도 바꾸지 않습니다.
class MinSizeScroll extends StatelessWidget {
  const MinSizeScroll({super.key, required this.child, this.minWidth = 360, this.minHeight = 600});

  final Widget child;
  final double minWidth;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tooNarrow = constraints.hasBoundedWidth && constraints.maxWidth < minWidth;
        final tooShort = constraints.hasBoundedHeight && constraints.maxHeight < minHeight;
        if (!tooNarrow && !tooShort) return child;
        Widget body = SizedBox(
          width: tooNarrow ? minWidth : constraints.maxWidth,
          height: tooShort ? minHeight : math.max(0, constraints.maxHeight),
          child: child,
        );
        if (tooNarrow) {
          body = SingleChildScrollView(scrollDirection: Axis.horizontal, child: body);
        }
        if (tooShort) body = SingleChildScrollView(child: body);
        return body;
      },
    );
  }
}
