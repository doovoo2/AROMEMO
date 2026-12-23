import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/format.dart';
import 'app_text.dart';
import 'glass_sheet_style.dart';

/// 제목 뒤로 목록이 지나갈 때 깔리는 반투명 바.
class _HeaderBar extends StatelessWidget {
  const _HeaderBar({required this.opacity});

  final double opacity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final blur = appSheetQuality(context) == GlassQuality.minimal ? 0.0 : 10.0;
    final bar = DecoratedBox(
      decoration: BoxDecoration(
        color: (dark ? Colors.black : Colors.white).withValues(
          alpha: (blur == 0 ? (dark ? 0.78 : 0.88) : (dark ? 0.35 : 0.55)) * opacity,
        ),
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.onSurface.withValues(alpha: 0.06 * opacity)),
        ),
      ),
    );
    if (blur == 0) return bar;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur * opacity, sigmaY: blur * opacity),
        child: bar,
      ),
    );
  }
}

/// 제목과 오른쪽 단추만 한 줄에 두는 낮은 머리줄. 목록을 빨리 보여 줘야 하는 향수 탭에서 씁니다.
/// 높이는 그대로이고, 스크롤하면 뒤에 반투명 바만 깔립니다.
class CompactTitleHeaderDelegate extends SliverPersistentHeaderDelegate {
  CompactTitleHeaderDelegate({required this.title, required this.topPadding, this.trailing});

  final String title;
  final Widget? trailing;
  final double topPadding;

  @override
  double get minExtent => topPadding + 60;

  @override
  double get maxExtent => minExtent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final bar = Curves.easeIn.transform(clamp01(shrinkOffset / 24));
    return Stack(
      fit: StackFit.expand,
      children: [
        if (bar > 0) _HeaderBar(opacity: bar),
        Positioned(
          left: 20,
          right: 16,
          top: topPadding + 8,
          height: 44,
          child: Row(
            children: [
              Expanded(
                // 글자를 크게 쓰거나 폭이 좁으면 한 줄에 맞게 줄입니다.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.headlineLarge
                        ?.copyWith(fontSize: 30, height: 1.1, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            ],
          ),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(covariant CompactTitleHeaderDelegate oldDelegate) =>
      oldDelegate.title != title ||
      oldDelegate.topPadding != topPadding ||
      oldDelegate.trailing != trailing;
}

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
  static const double _titleSize = 34;
  static const double _bottomGap = 18;

  static const double _titleHeight = 1.1;
  static const double _subtitleGap = 4;

  /// 펼친 상태에서 앱 이름 줄의 자리.
  static const double _brandTop = 20;
  static const double _brandHeight = 54;

  /// 펼친 상태에서 앱 이름 줄 아래로 날짜·제목이 쓸 수 있는 높이.
  static const double _textRoom = _expanded - _bottomGap - _brandTop - _brandHeight;

  /// 펼친 상태에서 날짜·제목 글자의 높이(둘 사이 간격은 뺌).
  double _textHeight(TextStyle? subtitleStyle, TextScaler scaler) =>
      (subtitle == null
          ? 0
          : scaler.scale(subtitleStyle?.fontSize ?? 14) * (subtitleStyle?.height ?? 1.43)) +
      scaler.scale(_titleSize) * _titleHeight;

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
    final titleSize = lerpDouble(_titleSize, 19, Curves.easeOut.transform(t))!;
    final subtitleOpacity = clamp01(1 - t * 2.2);

    // 휴대폰 글자를 크게 쓰면 날짜 줄이 위로 자라 앱 이름과 겹칩니다. 펼친 상태에서 겹치지 않을 만큼만
    // 글자를 줄이고(접히면 원래 배율), 간격이 좁아진 만큼 앱 이름을 더 일찍 지웁니다.
    // 기본 글자 크기에서는 fit 1, 속도 2.4로 전과 같습니다.
    final scaler = MediaQuery.textScalerOf(context);
    var fit = 1.0;
    var brandFade = 2.4;
    if (showBrandHeader) {
      const minGap = 4.0;
      final subtitleStyle = theme.textTheme.titleSmall;
      final room = _textRoom - (subtitle == null ? 0 : _subtitleGap);
      final height = _textHeight(subtitleStyle, scaler);
      if (height > room - minGap) fit = lerpDouble((room - minGap) / height, 1, t)!;
      final normalGap = room - _textHeight(subtitleStyle, TextScaler.noScaling);
      brandFade *= (normalGap / math.max(minGap, room - height)).clamp(1.0, 6.0);
    }
    TextScaler? fitted(double fontSize) =>
        fit == 1 ? null : TextScaler.linear(scaler.scale(fontSize) / fontSize * fit);
    final brandOpacity = Curves.easeOut.transform(clamp01(1 - t * brandFade));

    return Stack(
      fit: StackFit.expand,
      children: [
        if (barOpacity > 0) _HeaderBar(opacity: barOpacity),
        if (showBrandHeader && brandOpacity > 0.01)
          Positioned(
            left: 20,
            right: 20,
            top: topPadding + lerpDouble(_brandTop, 4, t)!,
            child: IgnorePointer(
              child: Opacity(
                opacity: brandOpacity,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: _brandHeight,
                      height: _brandHeight,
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
                      // 넓은 화면에서 글자를 키워도 아이콘보다 높아져 날짜를 밀지 않게 합니다.
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: _brandHeight),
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
                                            (dark
                                                    ? const Color(0xFFE8B8AC)
                                                    : const Color(0xFFB97D70))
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
                                            (dark
                                                    ? const Color(0xFFE8B8AC)
                                                    : const Color(0xFFB97D70))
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
                    ),
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          left: 20,
          right: trailing == null ? 20 : trailingWidth + 32,
          bottom: lerpDouble(_bottomGap, 15, t),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (subtitle != null)
                Opacity(
                  opacity: subtitleOpacity,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: _subtitleGap),
                    child: Text(
                      subtitle!,
                      textScaler: fitted(theme.textTheme.titleSmall?.fontSize ?? 14),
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
                textScaler: fitted(titleSize),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontSize: titleSize,
                  height: _titleHeight,
                ),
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
