import 'dart:math' as math;

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import 'glass_sheet_style.dart';

/// 글래스 시트를 올리는 경로. 여닫는 움직임과 배경색은 패키지의 `GlassModalSheet.show`와 같습니다
/// (`test/record_sheet_discard_test.dart`가 비교).
///
/// `show`는 열 때 잰 화면 크기를 끝까지 씁니다. 그래서 시트를 열어 둔 채 폴더블을 반으로 접으면 제목과 닫기가
/// 화면 위로 잘리고, 접은 채 열었다가 펴면 반쪽 높이로 남았습니다(12-27 점검). 여기서는 접고 펼 때마다 다시 잽니다.
Future<T?> pushGlassSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  Color? barrierColor,
}) {
  final style = (GlassTheme.maybeOf(context)?.data ?? GlassThemeData.fallback()).style;
  final dark = GlassTheme.brightnessOf(context) == Brightness.dark;
  return Navigator.of(context).push(
    RawDialogRoute<T>(
      barrierLabel: tr('닫기', 'Close'),
      barrierColor:
          barrierColor ??
          (style == GlassStyle.classic
              ? GlassDefaults.barrierColor
              : Color(dark ? 0x6D000000 : 0x2B000000)),
      transitionDuration: const Duration(milliseconds: 500),
      transitionBuilder: (_, animation, _, child) => SlideTransition(
        position: animation.drive(
          Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutQuart)),
        ),
        child: child,
      ),
      // 반으로 접은 폴더블이면 경로가 접힌 선의 위(또는 왼쪽) 절반만 줍니다. 시트가 그 절반을 화면으로 알게 합니다.
      pageBuilder: (_, _, _) => LayoutBuilder(
        builder: (context, constraints) => MediaQuery(
          data: MediaQuery.of(context).copyWith(size: constraints.biggest),
          child: Builder(builder: builder),
        ),
      ),
    ),
  );
}

/// 플립 커버나 반으로 접은 화면처럼 아주 낮은 곳에서는 시트를 상태 표시줄 바로 아래까지 올려 내용을 더 보여 줍니다.
/// 보통 화면에서는 null(패키지 기본 높이)입니다.
double? lowScreenSheetHeight(BuildContext context) {
  final height = MediaQuery.sizeOf(context).height;
  return height < 520 ? height - math.max(8, MediaQuery.paddingOf(context).top) : null;
}

/// 앱 공통 글래스 시트(설정·PRO 안내)를 크게 엽니다.
Future<T?> showGlassSheet<T>(
  BuildContext context, {
  required Widget child,
  Set<GlassSheetDetent> detents = const {GlassSheetDetent.large},
  double fillThreshold = 0.60,
}) {
  final glass = appSheetGlass(context);
  final quality = appSheetQuality(context);
  return pushGlassSheet<T>(
    context,
    barrierColor: appSheetBarrier(context),
    builder: (context) => GlassModalSheetScaffold(
      initialState: GlassSheetState.full,
      detents: detents,
      fullSize: lowScreenSheetHeight(context),
      settings: glass,
      quality: quality,
      // 이 둘의 기본값은 show와 다릅니다.
      fillThreshold: fillThreshold,
      fillTransition: GlassFillTransition.instant,
      onStateChanged: (state) {
        if (state != GlassSheetState.hidden) return;
        final route = ModalRoute.of(context);
        if (route != null && route.isCurrent) Navigator.of(context).pop();
      },
      body: const SizedBox.shrink(),
      // 시트가 움직이는 동안 안의 글자·그림자를 다시 그리지 않게 따로 떼어 둡니다.
      sheet: RepaintBoundary(child: child),
    ),
  );
}
