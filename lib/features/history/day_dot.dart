import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../data/day_phrase.dart';
import '../../widgets/app_text.dart';

/// 기록 탭의 하루 한 칸: 그날 향의 노트 그림 동그라미와 날짜. 주간 줄과 한 달 달력이 함께 씁니다.
///
/// 기록이 없는 지난 날은 점선 동그라미, 아직 오지 않은 날과 첫 기록 전의 날은 날짜만 흐리게 보입니다.
class DayDot extends StatelessWidget {
  const DayDot({
    super.key,
    required this.day,
    required this.phrase,
    required this.recorded,
    required this.selected,
    required this.today,
    required this.onTap,
    this.outside = false,
    this.showWeekday = true,
    this.showDot = true,
  });

  static const double dotSize = 36;

  final DateTime day;
  final DayPhrase? phrase;
  final bool recorded;
  final bool selected;
  final bool today;

  /// 아직 오지 않았거나 일기를 쓰기 전이라, 비었다고 표시하지 않을 날.
  final bool outside;
  final bool showWeekday;

  /// false면 동그라미 자리까지 없애고 날짜만 둡니다(한 줄이 모두 [outside]일 때).
  final bool showDot;
  final VoidCallback onTap;

  static TextStyle? labelStyle(BuildContext context) =>
      Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 11);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final style = labelStyle(context);
    return Semantics(
      button: recorded,
      selected: selected,
      label: tr(
        '${day.month}월 ${day.day}일 ${weekdayShort(day)}요일, '
            '${recorded ? phrase?.text ?? '기록 있음' : '기록 없음'}',
        '${weekdayShort(day)}, ${formatMonthDay(day)}, '
            "${recorded ? phrase?.text ?? 'Logged' : 'No log'}",
        '${formatDateLong(day)}、${recorded ? phrase?.text ?? '記録あり' : '記録なし'}',
      ),
      onTap: recorded ? onTap : null,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: recorded ? onTap : null,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showWeekday) ...[
              Text(
                weekdayShort(day),
                maxLines: 1,
                style: style?.copyWith(
                  color: today ? accent : muted,
                  fontWeight: today ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
            ],
            if (showDot)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: dotSize,
                height: dotSize,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? accent : Colors.transparent, width: 2),
                ),
                child: recorded
                    ? NoteBadge(phrase: phrase, size: 28)
                    : outside
                    ? null
                    : CustomPaint(painter: _DashedCircle(muted.withValues(alpha: 0.32))),
              ),
            const SizedBox(height: 1),
            Text(
              '${day.day}',
              maxLines: 1,
              style: style?.copyWith(
                color: selected || today
                    ? accent
                    : (outside ? muted.withValues(alpha: 0.4) : muted),
                fontWeight: selected || today ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 노트 그림 동그라미(계열 색 바탕).
class NoteBadge extends StatelessWidget {
  const NoteBadge({super.key, required this.phrase, required this.size});

  final DayPhrase? phrase;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = phrase;
    final color = p?.kind.color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.16),
      decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.22)),
      child: p == null
          ? Icon(Icons.edit_note_rounded, size: size * 0.6, color: color)
          : Image.asset(p.info.assetPath, fit: BoxFit.contain, gaplessPlayback: true),
    );
  }
}

class _DashedCircle extends CustomPainter {
  _DashedCircle(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final r = size.shortestSide / 2 - 2;
    final c = size.center(Offset.zero);
    const n = 12;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, math.pi / n, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
}
