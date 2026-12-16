import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/format.dart';
import 'app_text.dart';
import 'glass_sheet_style.dart';

/// One UI식 큰 제목. 위쪽을 넉넉히 비워 두었다가(보는 영역)
/// 스크롤하면 작은 반투명 바로 접힙니다.
class LargeTitleHeaderDelegate extends SliverPersistentHeaderDelegate {
  LargeTitleHeaderDelegate({
    required this.title,
    required this.topPadding,
    this.subtitle,
    this.trailing,
    this.trailingWidth = 44,
    this.showBrandHeader = false,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// 오른쪽 버튼 묶음의 너비. 제목이 버튼 밑으로 들어가지 않게 비워 둡니다.
  final double trailingWidth;
  final double topPadding;

  /// true이면 확장 상태 상단 여백에 앱 아이콘 + `AROMEMO — My Fragrance Diary —` 로고을 표시합니다.
  final bool showBrandHeader;

  static const double _collapsed = 56;
  static const double _expanded = 178;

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
    final brandOpacity = Curves.easeOut.transform(clamp01(1 - t * 2.4));

    final quality = appSheetQuality(context);
    final maxBlur = switch (quality) {
      GlassQuality.minimal => 0.0,
      GlassQuality.standard => 10.0,
      GlassQuality.premium => 18.0,
    };
    final barBg = DecoratedBox(
      decoration: BoxDecoration(
        color: (dark ? Colors.black : Colors.white).withValues(
          alpha: (maxBlur == 0 ? (dark ? 0.78 : 0.88) : (dark ? 0.35 : 0.55)) * barOpacity,
        ),
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.06 * barOpacity),
          ),
        ),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        if (barOpacity > 0)
          maxBlur > 0
              ? ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: maxBlur * barOpacity,
                      sigmaY: maxBlur * barOpacity,
                    ),
                    child: barBg,
                  ),
                )
              : barBg,
        if (showBrandHeader && brandOpacity > 0.01)
          Positioned(
            left: 20,
            right: 20,
            top: topPadding + lerpDouble(20, 4, t)!,
            child: IgnorePointer(
              child: Opacity(
                opacity: brandOpacity,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: const Color(0xFFB97D70).withValues(alpha: dark ? 0.36 : 0.28),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFB97D70).withValues(alpha: dark ? 0.24 : 0.18),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/app_icon.webp',
                          fit: BoxFit.cover,
                          cacheWidth: 162,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: IntrinsicWidth(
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
                                  SizedBox(
                                    width: 22,
                                    child: Container(
                                      height: 0.9,
                                      margin: const EdgeInsets.only(right: 8),
                                      color:
                                          (dark ? const Color(0xFFE8B8AC) : const Color(0xFFB97D70))
                                              .withValues(alpha: 0.58),
                                    ),
                                  ),
                                  Text(
                                    'My Fragrance Diary',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontFamily: 'Allura',
                                      fontSize: 23,
                                      fontWeight: FontWeight.w400,
                                      letterSpacing: 0.4,
                                      height: 1.0,
                                      color: dark
                                          ? const Color(0xFFE8B8AC)
                                          : const Color(0xFFB5786B),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 22,
                                    child: Container(
                                      height: 0.9,
                                      margin: const EdgeInsets.only(left: 8),
                                      color:
                                          (dark ? const Color(0xFFE8B8AC) : const Color(0xFFB97D70))
                                              .withValues(alpha: 0.58),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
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
      oldDelegate.trailing != trailing ||
      oldDelegate.showBrandHeader != showBrandHeader;
}
