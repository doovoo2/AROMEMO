import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// 숨쉬기·맥박처럼 작은 장식용 움직임의 값(0 → 1 → 0).
///
/// AnimationController의 반복은 화면 주사율(120Hz 폰은 초당 120번)로 화면 전체를 다시 합성해 폰이
/// 따뜻해집니다(12-17 갤럭시 S26 울트라). 천천히 움직이는 장식은 초당 30번이면 충분하므로 타이머로
/// 값을 바꾸고, [cycles]번 오간 뒤에는 멈춰 화면을 쉬게 합니다.
class GentleLoop extends ChangeNotifier implements ValueListenable<double> {
  GentleLoop({required this.halfCycle});

  /// 0에서 1까지 가는 시간.
  final Duration halfCycle;

  static const cycles = 3;
  static const frame = Duration(microseconds: 33334);

  Timer? _timer;
  bool _enabled = false;
  int _elapsed = 0;

  int get _cycle => halfCycle.inMicroseconds * 2;

  @override
  double get value {
    final t = (_elapsed % _cycle) / halfCycle.inMicroseconds;
    return t <= 1 ? t : 2 - t;
  }

  /// 화면이 보이고 '동작 줄이기'가 꺼져 있을 때만 움직입니다(`didChangeDependencies`에서 부릅니다).
  void follow(BuildContext context) =>
      _setEnabled(TickerMode.valuesOf(context).enabled && !MediaQuery.disableAnimationsOf(context));

  /// 보이게 되면 [cycles]번 움직이고, 가려지면 그 자리에서 멈췄다가 다시 보일 때 이어집니다.
  void _setEnabled(bool enabled) {
    if (_enabled == enabled) return;
    _enabled = enabled;
    _timer?.cancel();
    _timer = null;
    if (!enabled) return;
    _elapsed %= _cycle;
    _timer = Timer.periodic(frame, (_) => _tick());
  }

  void _tick() {
    _elapsed += frame.inMicroseconds;
    if (_elapsed >= _cycle * cycles) {
      _elapsed = 0;
      _timer?.cancel();
      _timer = null;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }
}
