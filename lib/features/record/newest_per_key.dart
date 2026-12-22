import 'package:flutter/widgets.dart';

/// [AnimatedSwitcher]에서 사라지는 중인 자식 가운데 키가 같은 것은 가장 나중 것만 남깁니다.
///
/// A→B→A→C처럼 전환이 끝나기 전에 빠르게 바꾸면 사라지는 A가 둘이 되어 "Duplicate keys" 오류가
/// 납니다. 지금 보이는 자식과 키가 같은 것은 [AnimatedSwitcher]가 이미 빼 줍니다.
List<Widget> newestPerKey(List<Widget> previous) {
  final byKey = <Key?, Widget>{};
  for (final child in previous) {
    byKey
      ..remove(child.key)
      ..[child.key] = child;
  }
  return byKey.values.toList();
}

/// 기본 배치(가운데로 겹치기)에 [newestPerKey]만 더한 것.
Widget newestPerKeyLayout(Widget? current, List<Widget> previous) =>
    AnimatedSwitcher.defaultLayoutBuilder(current, newestPerKey(previous));
