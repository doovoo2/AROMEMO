import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';

/// One UI식 큰 제목. 위쪽을 넉넉히 비워 두었다가(보는 영역)
/// 스크롤하면 작은 반투명 바로 접힙니다.
class LargeTitleHeaderDelegate extends SliverPersistentHeaderDelegate {
  LargeTitleHeaderDelegate({
    required this.title,
    required this.topPadding,
    this.subtitle,
    this.trailing,
    this.trailingWidth = 44,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// 오른쪽 버튼 묶음의 너비. 제목이 버튼 밑으로 들어가지 않게 비워 둡니다.
  final double trailingWidth;
  final double topPadding;

  static const double _collapsed = 56;
  static const double _expanded = 188;

  @override
  double get minExtent => topPadding + _collapsed;

  @override
  double get maxExtent => topPadding + _expanded;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final t = clamp01(shrinkOffset / (maxExtent - minExtent));
    final barOpacity = Curves.easeIn.transform(clamp01((t - 0.55) / 0.45));
    final titleSize = lerpDouble(34, 19, Curves.easeOut.transform(t))!;
    final subtitleOpacity = clamp01(1 - t * 2.2);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (barOpacity > 0)
          Opacity(
            opacity: barOpacity,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: (dark ? Colors.black : Colors.white).withValues(
                      alpha: dark ? 0.35 : 0.55,
                    ),
                    border: Border(
                      bottom: BorderSide(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: 20,
          right: trailing == null ? 20 : trailingWidth + 32,
          bottom: lerpDouble(18, 15, t),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (subtitle != null)
                Opacity(
                  opacity: subtitleOpacity,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineLarge?.copyWith(fontSize: titleSize, height: 1.1),
              ),
            ],
          ),
        ),
        if (trailing != null) Positioned(right: 16, bottom: 6, child: trailing!),
      ],
    );
  }

  @override
  bool shouldRebuild(covariant LargeTitleHeaderDelegate oldDelegate) =>
      oldDelegate.title != title ||
      oldDelegate.subtitle != subtitle ||
      oldDelegate.topPadding != topPadding ||
      oldDelegate.trailingWidth != trailingWidth ||
      oldDelegate.trailing != trailing;
}
