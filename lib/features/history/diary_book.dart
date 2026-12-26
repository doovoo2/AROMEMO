import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';

/// 왼쪽 링에 묶인 다이어리: 한 장씩 손가락으로 넘깁니다.
/// 오른쪽으로 넘기면 지난 장, 왼쪽으로 넘기면 다음(최근) 장. 넘기는 장은 링을 축으로 들려 넘어갑니다.
class DiaryBook extends StatefulWidget {
  const DiaryBook({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.index,
    required this.onIndexChanged,
    this.preferredTurns,
    this.order,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// 지금 펼친 장(0 = 가장 오래된 장).
  final int index;
  final ValueChanged<int> onIndexChanged;

  /// 날짜·주차 이동 시 원하는 총 넘김 횟수(null이면 기본 장 수 기준).
  /// 예: 하루 이동은 1회, 주차 이동은 2일에 1페이지씩.
  final int? preferredTurns;

  /// 장들의 차례. 값이 바뀌면(기록의 날짜를 고쳐 다른 자리로 옮김) 넘기지 않고 [index] 장을 바로 펼칩니다.
  final Object? order;

  @override
  State<DiaryBook> createState() => DiaryBookState();
}

class DiaryBookState extends State<DiaryBook> with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );
  late int _shown = widget.index;

  /// +1: 다음 장으로 넘기는 중, −1: 지난 장으로 되넘기는 중, 0: 멈춤.
  int _dir = 0;
  double _dragged = 0;
  bool _settling = false;

  /// 날짜를 눌러 건너뛸 목표 장과, 지금 넘기는 장이 보여 줄 다음 장(여러 장을 한꺼번에 넘길 때).
  int? _goal;
  int? _jumpTo;
  int? _plannedTurns;
  bool _running = false;
  int _epoch = 0;

  int get _other => _jumpTo ?? _shown + _dir;
  bool get _otherValid => _dir != 0 && _other >= 0 && _other < widget.itemCount;

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void didUpdateWidget(DiaryBook oldWidget) {
    super.didUpdateWidget(oldWidget);
    final maxIdx = math.max(0, widget.itemCount - 1);
    final target = widget.index.clamp(0, maxIdx);
    if (widget.itemCount != oldWidget.itemCount || widget.order != oldWidget.order) {
      // 장 수나 차례가 바뀐 경우(기록 삭제·추가 등) 진행 중인 넘김을 안전하게 무효화해 인덱스 범위를 지킵니다.
      _epoch++;
      _turn.stop();
      _turn.value = 0;
      _dir = 0;
      _goal = null;
      _jumpTo = null;
      _plannedTurns = null;
      _running = false;
      _settling = false;
      _shown = target;
      return;
    }
    if (target == (_goal ?? _shown)) return;
    if (_reduceMotion) {
      if (_settling) return;
      _turn.value = 0;
      _dir = 0;
      _shown = target;
      return;
    }
    // 날짜·주차 이동 시: 지정된 넘김 횟수(하루=1장, 주차=2일에 1장)에 맞춰 부드럽게 넘깁니다.
    _goal = target;
    _plannedTurns = widget.preferredTurns;
    if (!_running && !_settling) _runToGoal();
  }

  Future<void> _runToGoal() async {
    final epoch = _epoch;
    _running = true;
    _settling = true;
    while (mounted && epoch == _epoch && _goal != null && _goal != _shown) {
      final int remaining = _goal! - _shown;
      final int dir = remaining < 0 ? -1 : 1;
      final int far = remaining.abs();
      final int desiredTurns = (_plannedTurns ?? (far > 4 ? 4 : far)).clamp(1, 4);
      final int turnsLeft = desiredTurns;
      final int step = turnsLeft <= 1 ? far : (far / turnsLeft).ceil().clamp(1, far);
      final int next = _shown + dir * (step < far ? step : far);
      final bool isSingleTurn = turnsLeft <= 1;
      if (_plannedTurns != null && _plannedTurns! > 1) {
        _plannedTurns = _plannedTurns! - 1;
      }
      setState(() {
        _dir = dir;
        _jumpTo = next;
        _turn.value = 0;
      });
      HapticFeedback.selectionClick();
      await _turn.animateTo(
        1,
        duration: Duration(milliseconds: isSingleTurn ? 400 : 230),
        curve: isSingleTurn ? Curves.easeOutCubic : Curves.easeInOutSine,
      );
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _shown = next.clamp(0, math.max(0, widget.itemCount - 1));
        _dir = 0;
        _jumpTo = null;
        _turn.value = 0;
      });
    }
    if (epoch != _epoch) return;
    _goal = null;
    _plannedTurns = null;
    _running = false;
    _settling = false;
    if (mounted) widget.onIndexChanged(_shown);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  bool _canTurn(int dir) {
    final target = _shown + dir;
    return target >= 0 && target < widget.itemCount;
  }

  /// 버튼이나 접근성 동작으로 한 장 넘깁니다.
  Future<void> turn(int dir) async {
    if (_settling || !_canTurn(dir)) return;
    setState(() => _dir = dir);
    await _complete(0);
  }

  void _onStart(DragStartDetails d) {
    if (_settling) return;
    _dragged = 0;
  }

  void _onUpdate(DragUpdateDetails d, double width) {
    if (_settling) return;
    _dragged += d.delta.dx;
    if (_dir == 0) {
      if (_dragged.abs() < 4) return;
      final dir = _dragged < 0 ? 1 : -1;
      if (!_canTurn(dir)) return;
      setState(() => _dir = dir);
    }
    if (_reduceMotion) return;
    _turn.value = (-_dragged * _dir / (width * 0.8)).clamp(0.0, 1.0);
  }

  void _onEnd(DragEndDetails d) {
    if (_settling) return;
    final vx = d.velocity.pixelsPerSecond.dx;
    if (_dir == 0) {
      // 한 번에 휙 넘긴 경우: 움직임이 거의 안 잡혀도 빠르게 튕겼으면 넘깁니다.
      final dir = vx < 0 ? 1 : -1;
      if (vx.abs() < 450 || !_canTurn(dir)) return;
      setState(() => _dir = dir);
      _complete(vx.abs());
      return;
    }
    final v = -vx * _dir;
    final done = _reduceMotion
        ? -_dragged * _dir > 48
        : v > 450 || (_turn.value > 0.38 && v > -250);
    if (done) {
      _complete(v);
    } else {
      _cancel();
    }
  }

  Future<void> _complete(double velocity) async {
    final epoch = _epoch;
    _settling = true;
    HapticFeedback.selectionClick();
    if (!_reduceMotion) {
      final rest = 1 - _turn.value;
      final ms = (420 * rest / (1 + velocity.clamp(0, 3000) / 1500)).round().clamp(120, 420);
      await _turn.animateTo(
        1,
        duration: Duration(milliseconds: ms),
        curve: Curves.easeOutCubic,
      );
    }
    if (!mounted || epoch != _epoch) return;
    final next = (_shown + _dir).clamp(0, math.max(0, widget.itemCount - 1)).toInt();
    setState(() {
      _shown = next;
      _dir = 0;
      _turn.value = 0;
      _settling = false;
    });
    if (!_followGoal()) widget.onIndexChanged(next);
  }

  /// 손으로 넘기던 장이 자리를 잡는 동안 다른 날짜를 눌렀으면 이어서 그 장으로 갑니다.
  bool _followGoal() {
    if (_goal != null && _goal != _shown) {
      _runToGoal();
      return true;
    }
    _goal = null;
    _plannedTurns = null;
    return false;
  }

  Future<void> _cancel() async {
    final epoch = _epoch;
    _settling = true;
    if (!_reduceMotion) {
      await _turn.animateTo(0, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    }
    if (!mounted || epoch != _epoch) return;
    setState(() {
      _dir = 0;
      _turn.value = 0;
      _settling = false;
    });
    _followGoal();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final count = widget.itemCount;
    final safeShown = count > 0 ? _shown.clamp(0, count - 1) : 0;
    Widget page(int i) => RepaintBoundary(child: _Paper(child: widget.itemBuilder(context, i)));

    // 정지·회전 중에도 같은 키와 위젯 구조를 유지해 아바타와 사진을 다시 로드하지 않는다.
    Widget layer(int i, Widget child, [double lift = 0]) =>
        _TurningPage(key: ValueKey('page$i'), progress: lift, child: child);

    // 페이지 내용·뒷장·링 철은 애니메이션 바깥에서 1회만 생성해 60~120Hz 프레임마다
    // 두 페이지 전체 위젯 트리가 재빌드되지 않게 합니다.
    final shownPage = count > 0 ? page(safeShown) : null;
    final otherPage = _otherValid ? page(_other) : null;
    final behind = count - 1 - safeShown;
    final behindEdges = [
      for (var k = math.min(3, math.max(1, behind)); k >= 1; k--)
        Positioned.fill(
          left: 0,
          top: k * 2.0,
          right: -k * 3.0,
          bottom: -k * 3.0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(palette.paper, palette.paperLine, 0.25 + k * 0.12),
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(6),
                right: Radius.circular(18),
              ),
              border: Border.all(color: palette.paperLine),
            ),
          ),
        ),
    ];
    final rings = Positioned(
      left: -6,
      top: 0,
      bottom: 0,
      width: 22,
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(painter: _RingsPainter(ink: palette.ink)),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Semantics(
          container: true,
          label: tr(
            '기록 다이어리 ${safeShown + 1}/$count쪽',
            'Diary page ${safeShown + 1}/$count',
            '記録ダイアリー ${safeShown + 1}/$countページ',
          ),
          onIncrease: _canTurn(1) ? () => turn(1) : null,
          onDecrease: _canTurn(-1) ? () => turn(-1) : null,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            // 손가락이 닿은 곳부터 따라오도록(움직임을 흘리지 않게).
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: _onStart,
            onHorizontalDragUpdate: (d) => _onUpdate(d, width),
            onHorizontalDragEnd: _onEnd,
            onHorizontalDragCancel: () {
              if (_dir != 0 && !_settling) _cancel();
            },
            child: AnimatedBuilder(
              animation: _turn,
              builder: (context, _) {
                final t = _turn.value;
                final layers = <Widget>[];
                if (_dir == 1 && otherPage != null && shownPage != null) {
                  // 지금 장이 링을 축으로 들려 왼쪽으로 넘어가고, 아래에서 다음 장이 드러납니다.
                  layers
                    ..add(layer(_other, otherPage))
                    ..add(_CastShadow(lift: t))
                    ..add(layer(safeShown, shownPage, t));
                } else if (_dir == -1 && otherPage != null && shownPage != null) {
                  // 지난 장이 링 쪽에서 내려와 지금 장을 덮습니다.
                  layers
                    ..add(layer(safeShown, shownPage))
                    ..add(_CastShadow(lift: 1 - t))
                    ..add(layer(_other, otherPage, 1 - t));
                } else if (shownPage != null) {
                  layers.add(layer(safeShown, shownPage));
                }
                return Stack(clipBehavior: Clip.none, children: [...behindEdges, ...layers, rings]);
              },
            ),
          ),
        );
      },
    );
  }
}

/// 다이어리 한 장의 종이: 오른쪽 모서리가 둥글고, 왼쪽에 링 구멍 자리가 있습니다.
class _Paper extends StatelessWidget {
  const _Paper({required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? Color.lerp(palette.paper, palette.paperLine, 0.18),
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(6),
          right: Radius.circular(18),
        ),
        border: Border.all(color: palette.paperLine),
        boxShadow: const [
          BoxShadow(color: Color(0x1A2A1F25), blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(6),
          right: Radius.circular(18),
        ),
        child: CustomPaint(
          painter: _HolesPainter(hole: palette.paperLine),
          child: child,
        ),
      ),
    );
  }
}

/// 기록 탭의 종이와 금속 링을 그대로 다시 쓰는 한 장짜리 다이어리 종이(살까 말까 결과·공유 카드 등).
class DiaryPaperSheet extends StatelessWidget {
  const DiaryPaperSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(24, 16, 16, 16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _Paper(
          color: palette.paper,
          child: Padding(padding: padding, child: child),
        ),
        Positioned(
          left: -6,
          top: 0,
          bottom: 0,
          width: 22,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(painter: _RingsPainter(ink: palette.ink)),
            ),
          ),
        ),
      ],
    );
  }
}

/// 링을 축(왼쪽 끝)으로 들려 넘어가는 장: 원근감 + 들릴수록 어두워지는 그늘.
class _TurningPage extends StatelessWidget {
  const _TurningPage({super.key, required this.progress, required this.child});

  /// 0 = 펼쳐 놓음, 1 = 링 쪽으로 세워짐.
  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // 90°(π/2) 부근의 원근 특이점에서 CanvasKit 텍스처가 깨지는 현상을 막기 위해
    // 최대 회전각을 살짝 제한하고 끝부분에서 부드럽게 페이드아웃합니다.
    final safeAngle = progress * math.pi * 0.44;
    final fade = progress > 0.80 ? ((1 - progress) / 0.20).clamp(0.0, 1.0) : 1.0;
    final s = math.sin(safeAngle);
    return Opacity(
      opacity: fade,
      child: Transform(
        alignment: Alignment.centerLeft,
        transform: progress == 0
            ? Matrix4.identity()
            : (Matrix4.identity()
                ..setEntry(3, 2, 0.0007)
                ..rotateY(safeAngle)),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            child,
            if (progress > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(6),
                        right: Radius.circular(18),
                      ),
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withValues(alpha: 0.28 * s),
                          Colors.black.withValues(alpha: 0.06 * s),
                          Colors.white.withValues(alpha: 0.10 * s),
                        ],
                        stops: const [0, 0.55, 1],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 들린 장이 아래 장에 드리우는 그림자(들린 정도 [lift] 0~1).
class _CastShadow extends StatelessWidget {
  const _CastShadow({required this.lift});

  final double lift;

  @override
  Widget build(BuildContext context) {
    final a = math.sin(lift * math.pi / 2);
    final edge = math.cos(lift * math.pi / 2);
    return Positioned.fill(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, c) {
            final x = c.maxWidth * edge;
            return Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(color: Colors.black.withValues(alpha: 0.10 * (1 - a))),
                ),
                Positioned(
                  left: x,
                  top: 0,
                  bottom: 0,
                  width: 24 + 36 * a,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withValues(alpha: 0.22 * (1 - a * 0.6)),
                          Colors.black.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 종이 왼쪽의 링 구멍.
class _HolesPainter extends CustomPainter {
  _HolesPainter({required this.hole});

  final Color hole;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = hole;
    for (final y in _ringYs(size.height)) {
      canvas.drawCircle(Offset(9, y), 3.4, paint);
    }
  }

  @override
  bool shouldRepaint(_HolesPainter old) => old.hole != hole;
}

/// 금속 링: 종이 구멍을 지나 왼쪽 바깥으로 둥글게.
class _RingsPainter extends CustomPainter {
  _RingsPainter({required this.ink});

  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final metal = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        colors: [Color(0xFF9EA4AE), Color(0xFFF1F3F6), Color(0xFF8A909A)],
      ).createShader(Offset.zero & size);
    final shade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = ink.withValues(alpha: 0.18);
    for (final y in _ringYs(size.height)) {
      final ring = Path()
        ..moveTo(15, y)
        ..cubicTo(15, y - 9, 1, y - 9, 1, y - 2)
        ..lineTo(1, y + 2)
        ..cubicTo(1, y + 7, 9, y + 7, 12, y + 4);
      canvas.drawPath(ring.shift(const Offset(0.8, 1.2)), shade);
      canvas.drawPath(ring, metal);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.ink != ink;
}

/// 링 자리: 위아래 여백을 두고 고르게.
List<double> _ringYs(double height) {
  final n = math.max(3, (height / 64).floor());
  final gap = (height - 48) / (n - 1);
  return [for (var i = 0; i < n; i++) 24 + gap * i];
}
