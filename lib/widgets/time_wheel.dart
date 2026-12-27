import 'package:material_ui/material_ui.dart' hide Text;

import 'app_text.dart';

/// 바퀴 여러 개를 나란히 놓고, 고른 줄에 옅은 띠를 깝니다.
class TimeWheelBand extends StatelessWidget {
  const TimeWheelBand({super.key, required this.extent, required this.wheels});

  final double extent;
  final List<Widget> wheels;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: extent * 4.3,
    child: Stack(
      children: [
        Center(
          child: Container(
            height: extent,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final wheel in wheels) Expanded(child: wheel)],
        ),
      ],
    ),
  );
}

/// 위아래로 굴려 고르는 바퀴 하나. 가운데에서 벗어난 칸을 누르면 그 칸으로 굴러갑니다.
class TimeWheel extends StatefulWidget {
  const TimeWheel({
    super.key,
    required this.name,
    required this.count,
    required this.index,
    required this.extent,
    required this.labelOf,
    required this.onChanged,
    this.loops = false,
  });

  /// 화면 읽기에서 부르는 이름.
  final String name;
  final int count;
  final int index;
  final double extent;
  final String Function(int index) labelOf;
  final ValueChanged<int> onChanged;

  /// 끝에서 처음으로 이어지는지(시·분).
  final bool loops;

  @override
  State<TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<TimeWheel> {
  late final FixedExtentScrollController _controller = FixedExtentScrollController(
    initialItem: widget.index,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _roll(int steps) {
    if (steps == 0) return;
    final target = _controller.selectedItem + steps;
    if (!widget.loops && (target < 0 || target >= widget.count)) return;
    if (MediaQuery.disableAnimationsOf(context)) return _controller.jumpToItem(target);
    _controller.animateToItem(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  /// 화면 읽기에서 위아래로 쓸어 한 칸 옮길 때의 값. 더 갈 곳이 없으면 null.
  String? _neighbor(int step) {
    final next = widget.index + step;
    if (widget.loops) return widget.labelOf(next % widget.count);
    return next < 0 || next >= widget.count ? null : widget.labelOf(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    Widget item(int i) {
      final selected = i == widget.index;
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.labelOf(i),
              maxLines: 1,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: ink.withValues(alpha: selected ? 1 : 0.45),
              ),
            ),
          ),
        ),
      );
    }

    final after = _neighbor(1);
    final before = _neighbor(-1);
    return Semantics(
      container: true,
      label: widget.name,
      value: widget.labelOf(widget.index),
      increasedValue: after,
      decreasedValue: before,
      onIncrease: after == null ? null : () => _roll(1),
      onDecrease: before == null ? null : () => _roll(-1),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _roll(((d.localPosition.dy - box.maxHeight / 2) / widget.extent).round()),
          child: ListWheelScrollView.useDelegate(
            controller: _controller,
            itemExtent: widget.extent,
            diameterRatio: 1.6,
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: widget.onChanged,
            childDelegate: widget.loops
                ? ListWheelChildLoopingListDelegate(
                    children: [for (var i = 0; i < widget.count; i++) item(i)],
                  )
                : ListWheelChildBuilderDelegate(
                    childCount: widget.count,
                    builder: (_, i) => item(i),
                  ),
          ),
        ),
      ),
    );
  }
}
