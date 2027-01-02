import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/theme/app_palette.dart';
import '../../../widgets/app_text.dart';

/// 보고서 칸의 제목과 짧은 안내.
class ReportSectionHeader extends StatelessWidget {
  const ReportSectionHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: palette.ink,
              height: 1.3,
            ),
          ),
        ),
        if (subtitle case final subtitle?) ...[
          const SizedBox(height: 3),
          Text(
            subtitle,
            phrases: true,
            style: theme.textTheme.bodySmall?.copyWith(color: palette.inkSoft, height: 1.45),
          ),
        ],
      ],
    );
  }
}

/// 화면에 들어올 때 아래에서 18dp 떠오르며 한 번만 열립니다(0.55초).
///
/// 한 번 열린 뒤에는 위로 갔다 와도 다시 움직이지 않습니다. '동작 줄이기'면 바로 최종 모습입니다.
/// 열리기 전에도 화면 낭독기는 내용을 읽을 수 있습니다.
class RevealOnShow extends StatefulWidget {
  const RevealOnShow({super.key, required this.child, this.onReveal});

  final Widget child;

  /// 칸이 처음 보일 때 한 번. 프레임이 끝난 뒤에 부르므로 `setState`를 써도 됩니다.
  final VoidCallback? onReveal;

  @override
  State<RevealOnShow> createState() => _RevealOnShowState();
}

class _RevealOnShowState extends State<RevealOnShow> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  /// 그려지는 프레임마다(스크롤, 위 칸이 접히는 때) 자리를 확인합니다. 새 프레임을 부르지는 않습니다.
  void _watch() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || _shown) return;
    final still = MediaQuery.disableAnimationsOf(context);
    if (!still && !_inView()) return _watch();
    _shown = true;
    still ? _controller.value = 1 : _controller.forward();
    widget.onReveal?.call();
  });

  /// 칸의 윗부분이 화면 아래 끝에서 조금 올라왔는지.
  bool _inView() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    return box.localToGlobal(Offset.zero).dy < MediaQuery.sizeOf(context).height - 40;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // 열리기 전과 뒤의 위젯 모양이 같아야 안쪽 칸의 상태(고른 날, 펼친 줄)가 처음으로 돌아가지 않습니다.
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = MediaQuery.disableAnimationsOf(context)
          ? 1.0
          : Curves.easeOutCubic.transform(_controller.value);
      return Opacity(
        opacity: t,
        alwaysIncludeSemantics: true,
        child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: child),
      );
    },
  );
}

/// 누르면 그 자리에서 아래로 펼쳐지는 칸.
///
/// '동작 줄이기'면 바로 펼칩니다. `AnimatedSize`는 길이가 0인 움직임을 받으면 배치 중에 오류를 냅니다.
class ReportExpand extends StatelessWidget {
  const ReportExpand({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: child,
        );
}

/// 0에서 최종 숫자까지 한 번만 올라가는 숫자 글자.
///
/// 테스트와 화면 읽기에서는 처음부터 최종 글자([finalText])가 그대로 들어 있고,
/// 애니메이션이 도는 짧은 동안(0.6초)만 숫자 올라가는 모습을 위에 그립니다.
class CountUpText extends StatefulWidget {
  const CountUpText({
    super.key,
    required this.target,
    required this.finalText,
    required this.format,
    required this.active,
    this.style,
    this.textAlign = TextAlign.start,
  });

  final int target;
  final String finalText;
  final String Function(int value) format;
  final bool active;
  final TextStyle? style;
  final TextAlign textAlign;

  @override
  State<CountUpText> createState() => _CountUpTextState();
}

class _CountUpTextState extends State<CountUpText> with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _played = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeStart();
  }

  @override
  void didUpdateWidget(CountUpText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target != widget.target) {
      _played = false;
      _controller?.stop();
    }
    _maybeStart();
  }

  void _maybeStart() {
    if (_played || !widget.active || widget.target <= 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _played = true;
      return;
    }
    _played = true;
    final ctrl = _controller ??=
        AnimationController(vsync: this, duration: const Duration(milliseconds: 580))
          ..addStatusListener((s) {
            if (s == AnimationStatus.completed && mounted) setState(() {});
          });
    ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final animating = ctrl != null && ctrl.isAnimating && !MediaQuery.disableAnimationsOf(context);
    final base = Text(
      widget.finalText,
      maxLines: 1,
      softWrap: false,
      textAlign: widget.textAlign,
      style: widget.style,
    );
    if (!animating) return base;
    return Stack(
      alignment: widget.textAlign == TextAlign.end
          ? Alignment.centerRight
          : widget.textAlign == TextAlign.center
          ? Alignment.center
          : Alignment.centerLeft,
      children: [
        Opacity(opacity: 0, child: base),
        ExcludeSemantics(
          child: AnimatedBuilder(
            animation: ctrl,
            builder: (context, _) {
              final p = 1 - math.pow(1 - ctrl.value, 3);
              final v = (widget.target * p).round().clamp(0, widget.target);
              return CustomPaint(
                painter: _InlineTextPainter(
                  text: widget.format(v),
                  style: DefaultTextStyle.of(context).style.merge(widget.style),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                  align: widget.textAlign,
                ),
                child: Opacity(opacity: 0, child: base),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _InlineTextPainter extends CustomPainter {
  const _InlineTextPainter({
    required this.text,
    required this.style,
    required this.textDirection,
    required this.textScaler,
    required this.align,
  });

  final String text;
  final TextStyle style;
  final TextDirection textDirection;
  final TextScaler textScaler;
  final TextAlign align;

  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
    )..layout(maxWidth: size.width + 20);
    final dx = switch (align) {
      TextAlign.end || TextAlign.right => size.width - painter.width,
      TextAlign.center => (size.width - painter.width) / 2,
      _ => 0.0,
    };
    painter.paint(canvas, Offset(dx, (size.height - painter.height) / 2));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_InlineTextPainter old) =>
      old.text != text || old.style != style || old.align != align;
}
