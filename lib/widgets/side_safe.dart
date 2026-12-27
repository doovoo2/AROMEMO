import 'dart:math' as math;

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' show GlassVerticalBar;
import 'package:material_ui/material_ui.dart';

/// 화면 옆을 시스템이 쓰는 기기에서 내용이 그 칸을 피하게 합니다.
///
/// iPhone Duo는 오른쪽 84만큼에 시계·상태 표시와 탭 바를 두고, 그 칸에 들어간 단추는 눌리지 않습니다.
/// 배경은 화면 전체에 그대로 깔고 내용만 이 위젯으로 감쌉니다. 옆이 비어 있는 기기에서는 달라지는 것이 없습니다.
///
/// 안쪽 화면은 폭에 맞춰 칸 수·글자 폭을 정하므로, [MediaQuery]의 폭도 남은 만큼으로 줄여 줍니다.
class SideSafe extends StatelessWidget {
  const SideSafe({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final side = EdgeInsets.only(left: media.padding.left, right: media.padding.right);
    // 접고 펼 때 안쪽 화면이 새로 만들어지지 않게 위젯 모양은 늘 같게 둡니다.
    return Padding(
      padding: side,
      child: MediaQuery(
        data: media
            .removePadding(removeLeft: true, removeRight: true)
            .removeViewPadding(removeLeft: true, removeRight: true)
            .copyWith(size: side.deflateSize(media.size)),
        child: child,
      ),
    );
  }
}

/// iPhone Duo는 시계가 옆 칸에 있어 위쪽 여백이 0입니다. 제목이 둥근 모서리에 걸리지 않게 조금 띄웁니다.
/// 옆 칸은 `viewPadding`으로 알아보므로 `padding`만 바꿉니다.
class StripTopInset extends StatelessWidget {
  const StripTopInset({super.key, required this.child});

  static const double min = 14;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final top = GlassVerticalBar.maybeOf(context) == null
        ? media.padding.top
        : math.max(media.padding.top, min);
    // 접고 펼 때 화면이 새로 만들어지지 않게 위젯 모양은 늘 같게 둡니다.
    return MediaQuery(
      data: media.copyWith(padding: media.padding.copyWith(top: top)),
      child: child,
    );
  }
}

/// 탭 화면 맨 아래에서 떠 있는 탭 바에 가려지는 높이. iPhone Duo에서는 탭 바가 옆 칸으로 옮겨 가 거의 비울 필요가 없습니다.
double tabBarRoom(BuildContext context) => GlassVerticalBar.maybeOf(context) == null ? 94 : 12;

/// 폭이 [width]인 넓은 화면(펼친 폴더블·태블릿)에서 내용을 가운데 [maxWidth] 안에 모을 때 양옆에 두는 여백. 휴대폰에서는 0입니다.
/// 여백을 스크롤 안쪽에 두면 화면 가장자리를 밀어도 스크롤됩니다.
double wideGutter(double width, double maxWidth) => math.max(0, (width - maxWidth) / 2);
