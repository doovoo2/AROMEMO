import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../data/models.dart';
import '../../widgets/app_text.dart';
import 'occasion_chip.dart';

/// 뿌린 날짜·시각과 시점.
typedef SprayedWhen = ({DateTime at, Occasion occasion});

/// 남긴 기록의 날짜·시각과 시점을 고치는 창. 확인을 누르면 고른 값을, 그냥 닫으면 null을 돌려줍니다.
///
/// [original]은 기록에 처음 남아 있던 시각입니다. 기기 시계가 바뀌어 앞으로 올 시각이 되었더라도 그대로 둘 수 있습니다.
Future<SprayedWhen?> showWhenSheet(
  BuildContext context, {
  required SprayedWhen value,
  required DateTime original,
  required bool hasWeather,
}) => showModalBottomSheet<SprayedWhen>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => WhenSheet(value: value, original: original, hasWeather: hasWeather),
);

class WhenSheet extends StatefulWidget {
  const WhenSheet({
    super.key,
    required this.value,
    required this.original,
    required this.hasWeather,
  });

  final SprayedWhen value;
  final DateTime original;

  /// 기록에 날씨가 남아 있는지. 다른 날로 옮기면 빠진다고 알려 줍니다.
  final bool hasWeather;

  @override
  State<WhenSheet> createState() => _WhenSheetState();
}

class _WhenSheetState extends State<WhenSheet> {
  /// 오늘(또는 기록한 날)부터 이만큼 전까지 고를 수 있습니다.
  static const _daysBack = 365;

  late final DateTime _first;
  late final int _dayCount;
  late int _day;
  late int _half = widget.value.at.hour ~/ 12;
  late int _hour = widget.value.at.hour % 12;
  late int _minute = widget.value.at.minute;
  late Occasion _occasion = widget.value.occasion;

  @override
  void initState() {
    super.initState();
    // 서머타임이 있는 곳에서도 하루씩 어긋나지 않게 날짜 차이는 UTC로 셉니다.
    DateTime dayOf(DateTime t) => DateTime.utc(t.year, t.month, t.day);
    final days = [dayOf(DateTime.now()), dayOf(widget.original), dayOf(widget.value.at)]..sort();
    _first = days.first.subtract(const Duration(days: _daysBack));
    _dayCount = days.last.difference(_first).inDays + 1;
    _day = dayOf(widget.value.at).difference(_first).inDays;
  }

  DateTime _dayAt(int index) => DateTime(_first.year, _first.month, _first.day + index);

  /// 고른 시각. 분까지 처음과 같으면 초까지 그대로 둡니다.
  DateTime get _picked {
    final day = _dayAt(_day);
    final at = DateTime(day.year, day.month, day.day, _half * 12 + _hour, _minute);
    for (final kept in [widget.original, widget.value.at]) {
      final minute = DateTime(kept.year, kept.month, kept.day, kept.hour, kept.minute);
      if (minute == at) return kept;
    }
    return at;
  }

  bool _allowed(DateTime at) => at == widget.original || !at.isAfter(DateTime.now());

  void _set(VoidCallback change) {
    HapticFeedback.selectionClick();
    setState(change);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final at = _picked;
    final allowed = _allowed(at);
    final extent = math.max(40.0, MediaQuery.textScalerOf(context).scale(16) * 1.9);

    String halfLabel(int i) => i == 0 ? tr('오전', 'AM', '午前') : tr('오후', 'PM', '午後');
    String hourLabel(int i) => '${i == 0 ? 12 : i}';
    final wheels = [
      (
        flex: 5,
        wheel: _Wheel(
          name: tr('날짜', 'Date', '日付'),
          count: _dayCount,
          index: _day,
          extent: extent,
          labelOf: (i) {
            final day = _dayAt(i);
            return L.isEn
                ? '${weekdayShort(day)}, ${formatMonthDay(day)}'
                : '${formatMonthDay(day)} ${weekdayShort(day)}';
          },
          onChanged: (i) => _set(() => _day = i),
        ),
      ),
      (
        flex: 2,
        wheel: _Wheel(
          name: tr('시', 'Hour', '時'),
          count: 12,
          index: _hour,
          loops: true,
          extent: extent,
          labelOf: hourLabel,
          onChanged: (i) => _set(() => _hour = i),
        ),
      ),
      (
        flex: 2,
        wheel: _Wheel(
          name: tr('분', 'Minute', '分'),
          count: 60,
          index: _minute,
          loops: true,
          extent: extent,
          labelOf: (i) => i.toString().padLeft(2, '0'),
          onChanged: (i) => _set(() => _minute = i),
        ),
      ),
    ];
    // 한국어·일본어는 '오전 7:40', 영어는 '7:40 AM' 순서입니다.
    wheels.insert(L.isEn ? 3 : 1, (
      flex: 2,
      wheel: _Wheel(
        name: tr('오전·오후', 'AM or PM', '午前・午後'),
        count: 2,
        index: _half,
        extent: extent,
        labelOf: halfLabel,
        onChanged: (i) => _set(() => _half = i),
      ),
    ));

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr('언제 뿌렸나요?', 'When did you spray?', 'いつつけましたか？'),
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  // 고를 수 없는 시간이면 까닭을 바퀴 바로 위의 같은 자리에 보입니다(바퀴가 밀리지 않게).
                  Semantics(
                    liveRegion: !allowed,
                    child: Text(
                      allowed
                          ? '${formatDateFull(at, DateTime.now())} · ${formatTime(at)}'
                          : tr(
                              '앞으로 올 시간은 고를 수 없어요',
                              "You can't pick a time that hasn't come yet",
                              'これからの時間は選べません',
                            ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: allowed ? muted : theme.colorScheme.error,
                        fontWeight: allowed ? null : FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: extent * 4.3,
                    child: Stack(
                      children: [
                        Center(
                          child: Container(
                            height: extent,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (:flex, :wheel) in wheels)
                              Expanded(flex: flex, child: wheel),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final o in occasionOrder)
                        // 글자를 아주 크게 써서 한 칸이 화면보다 넓어지면 줄여서 다 보여 줍니다.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 40),
                            child: IntrinsicWidth(
                              child: IntrinsicHeight(
                                child: OccasionChip(
                                  occasion: o,
                                  selected: o == _occasion,
                                  onTap: () => _set(() => _occasion = o),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (widget.hasWeather) ...[
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline_rounded, size: 16, color: muted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            tr(
                              '날짜를 다른 날로 바꾸면 날씨 표시는 빠져요. 그날의 날씨를 다시 알 수 없어서예요.',
                              "Moving this log to another day removes its weather, because that day's weather can't be looked up.",
                              '別の日に変えると、天気の表示はなくなります。その日の天気を調べ直せないためです。',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            child: FilledButton(
              onPressed: allowed
                  ? () => Navigator.of(context).pop((at: at, occasion: _occasion))
                  : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 50),
                shape: const StadiumBorder(),
                textStyle: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              child: Text(tr('확인', 'Done', '確認')),
            ),
          ),
        ],
      ),
    );
  }
}

/// 위아래로 굴려 고르는 바퀴 하나. 가운데에서 벗어난 칸을 누르면 그 칸으로 굴러갑니다.
class _Wheel extends StatefulWidget {
  const _Wheel({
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
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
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
