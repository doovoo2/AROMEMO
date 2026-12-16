import 'package:flutter/widgets.dart';

/// 화면에 보일 때만 [child]의 반복 애니메이션을 돌립니다.
///
/// 스크롤 화면은 아래쪽에 있어 보이지 않는 그림도 미리 만들어 두고, 시트가 덮은 화면도 계속 살아
/// 있습니다. 그대로 두면 아무도 보지 않는 애니메이션이 초당 60번 화면을 새로 그려 배터리를 씁니다.
class VisibleTicker extends StatefulWidget {
  const VisibleTicker({super.key, required this.child});

  final Widget child;

  @override
  State<VisibleTicker> createState() => _VisibleTickerState();
}

class _VisibleTickerState extends State<VisibleTicker> {
  ScrollPosition? _position;
  bool _onScreen = true;
  bool _checkScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = Scrollable.maybeOf(context)?.position;
    if (!identical(next, _position)) {
      _position?.removeListener(_scheduleCheck);
      _position = next?..addListener(_scheduleCheck);
    }
    // 화면 크기가 바뀌거나(접기·펼치기) 처음 놓일 때도 확인합니다.
    MediaQuery.sizeOf(context);
    _scheduleCheck();
  }

  @override
  void dispose() {
    _position?.removeListener(_scheduleCheck);
    super.dispose();
  }

  /// 스크롤 알림은 다시 배치하기 전에 오므로, 배치가 끝난 뒤의 위치로 판단합니다.
  void _scheduleCheck() {
    if (_checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      _check();
    });
  }

  void _check() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final onScreen = top < MediaQuery.sizeOf(context).height && top + box.size.height > 0;
    if (onScreen != _onScreen) setState(() => _onScreen = onScreen);
  }

  @override
  Widget build(BuildContext context) => TickerMode(
    enabled: _onScreen && (ModalRoute.isCurrentOf(context) ?? true),
    child: widget.child,
  );
}
