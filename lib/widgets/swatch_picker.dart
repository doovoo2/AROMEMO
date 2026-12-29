import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import 'surface_card.dart';

/// 색 고르기: 동그란 견본을 탭하면 스프링처럼 커지며 선택됩니다.
class SwatchPicker extends StatelessWidget {
  const SwatchPicker({
    super.key,
    required this.colors,
    required this.index,
    required this.onChanged,
    this.spots,
  });

  final List<Color> colors;
  final int index;
  final ValueChanged<int> onChanged;

  /// 두 색이 섞인 무늬(호피)면 견본에 함께 보일 색. 한 가지 색이면 null입니다.
  final List<Color?>? spots;

  static const double _size = 36;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < colors.length; i++)
          PressableButton(
            onTap: () => onChanged(i),
            selected: i == index,
            // 스프링(넘쳤다 돌아오는) 느낌은 크기에만 줍니다. 여백·테두리에 넘치는 곡선을 쓰면
            // 선택이 풀릴 때 여백이 잠깐 음수가 되어 오류(디버그 빌드의 빨간 상자)가 납니다.
            child: Semantics(
              // 색만 보이는 단추라, 몇 번째 색인지라도 읽어 줍니다.
              label: tr(
                '색 ${i + 1} / ${colors.length}',
                'Color ${i + 1} of ${colors.length}',
                '色 ${i + 1} / ${colors.length}',
              ),
              child: AnimatedScale(
                scale: i == index ? 1.08 : 1,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  width: _size,
                  height: _size,
                  padding: EdgeInsets.all(i == index ? 3 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i == index ? accent : Colors.black.withValues(alpha: 0.08),
                      width: i == index ? 2.2 : 1,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: switch (spots?[i]) {
                        final spot? => SweepGradient(
                          colors: [colors[i], spot, colors[i], spot, spot, colors[i]],
                        ),
                        null => RadialGradient(
                          center: const Alignment(-0.35, -0.4),
                          colors: [Color.lerp(colors[i], Colors.white, 0.25)!, colors[i]],
                        ),
                      },
                    ),
                    child: i == index
                        ? Icon(
                            Icons.check_rounded,
                            size: _size * 0.42,
                            color: colors[i].computeLuminance() > 0.55
                                ? Colors.black54
                                : Colors.white,
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
