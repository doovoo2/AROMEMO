import 'package:material_ui/material_ui.dart' hide Text;

import 'app_text.dart';

/// 스프링처럼 미끄러지는 알약형 토글(글래스 시트 안에서 쓰는 가벼운 세그먼트).
class PillToggle extends StatelessWidget {
  const PillToggle({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.width = 200,
    this.height = 40,
    this.tapPadding = EdgeInsets.zero,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final double width;
  final double height;

  /// 보이는 알약 바깥으로 더 눌리게 할 여백. 그만큼 자리를 차지하므로 옆 간격에서 덜어 냅니다.
  final EdgeInsets tapPadding;

  /// 글자 칸 바깥(알약의 테두리와 [tapPadding])을 누르면 가까운 쪽을 고릅니다.
  void _tapEdge(BuildContext context, TapUpDetails d) {
    final w = (context.size?.width ?? 0) - tapPadding.horizontal;
    if (w <= 0 || labels.isEmpty) return;
    final i = ((d.localPosition.dx - tapPadding.left) / w * labels.length).floor();
    onChanged(i.clamp(0, labels.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final n = labels.length;
    final selected = index < 0 ? 0 : (index >= n ? n - 1 : index);
    final x = n <= 1 ? 0.0 : -1 + 2 * selected / (n - 1);

    final pill = Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: dark ? 0.12 : 0.07),
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(x, 0),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF3A3346) : Colors.white,
                  borderRadius: BorderRadius.circular(height / 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Semantics(
                    container: true,
                    button: true,
                    selected: i == selected,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(i),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 200),
                              style: (theme.textTheme.labelLarge ?? const TextStyle()).copyWith(
                                fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: i == selected ? 0.95 : 0.55,
                                ),
                              ),
                              child: Text(labels[i], maxLines: 1),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapUp: (d) => _tapEdge(context, d),
      child: Padding(padding: tapPadding, child: pill),
    );
  }
}
