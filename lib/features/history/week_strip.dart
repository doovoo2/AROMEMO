import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../widgets/app_text.dart';
import 'day_dot.dart';

/// 그 주의 월요일.
DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// 월~일 한 줄. 옆으로 밀면 한 주씩 넘어갑니다.
class WeekStrip extends StatefulWidget {
  const WeekStrip({
    super.key,
    required this.monday,
    required this.first,
    required this.last,
    required this.onWeekChanged,
    required this.dayBuilder,
  });

  /// 보고 있는 주와, 밀어서 갈 수 있는 첫 주·마지막 주(모두 월요일).
  final DateTime monday;
  final DateTime first;
  final DateTime last;

  /// 손으로 밀어 다른 주에 멈췄을 때.
  final ValueChanged<DateTime> onWeekChanged;
  final Widget Function(DateTime day) dayBuilder;

  @override
  State<WeekStrip> createState() => _WeekStripState();
}

class _WeekStripState extends State<WeekStrip> {
  late final PageController _pages = PageController(initialPage: _indexOf(widget.monday));

  int get _lastIndex => _weeksBefore(widget.first);

  /// 0이 가장 최근 주이고, 지난 주일수록 커집니다(서머타임에 흔들리지 않게 UTC 날짜로 셉니다).
  int _weeksBefore(DateTime monday) {
    final last = widget.last;
    final days = DateTime.utc(
      last.year,
      last.month,
      last.day,
    ).difference(DateTime.utc(monday.year, monday.month, monday.day)).inDays;
    return (days / 7).round().clamp(0, 100000);
  }

  int _indexOf(DateTime monday) => _weeksBefore(monday).clamp(0, _lastIndex);

  DateTime _mondayAt(int index) =>
      DateTime(widget.last.year, widget.last.month, widget.last.day - 7 * index);

  @override
  void didUpdateWidget(WeekStrip old) {
    super.didUpdateWidget(old);
    if (old.monday == widget.monday && old.first == widget.first && old.last == widget.last) return;
    // 장을 넘기거나 달력에서 날을 고르면 그 주로 따라갑니다.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pages.hasClients) return;
      final target = _indexOf(widget.monday);
      final distance = ((_pages.page ?? target.toDouble()) - target).abs();
      if (distance < 0.01) return;
      if (distance > 1.5 || MediaQuery.disableAnimationsOf(context)) {
        _pages.jumpToPage(target);
      } else {
        _pages.animateToPage(
          target,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n is! ScrollEndNotification) return false;
    void settle() {
      if (!mounted || !_pages.hasClients) return;
      final monday = _mondayAt(_pages.page!.round());
      if (monday != widget.monday) widget.onWeekChanged(monday);
    }

    // 배치 도중에 멈춤 알림이 오면 그 자리에서 화면을 다시 만들 수 없어 다음 프레임으로 미룹니다.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => settle());
    } else {
      settle();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final style = DayDot.labelStyle(context);
    return Stack(
      children: [
        // 글자 크기에 맞는 높이를 잡아 주는 빈 칸(한 칸짜리 요일·동그라미·날짜).
        ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(' ', style: style),
              const SizedBox(height: 2 + DayDot.dotSize + 1),
              Text(' ', style: style),
            ],
          ),
        ),
        Positioned.fill(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: PageView.builder(
              controller: _pages,
              // 왼쪽이 지난 주입니다.
              reverse: true,
              itemCount: _lastIndex + 1,
              itemBuilder: (context, index) {
                final monday = _mondayAt(index);
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: widget.dayBuilder(
                            DateTime(monday.year, monday.month, monday.day + i),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
