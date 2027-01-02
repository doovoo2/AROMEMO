import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;

import 'app_text.dart';

/// 화면 위에 떠 있는 토스트 수. 동의 창이 '기록했어요' 토스트와 겹치지 않도록 봅니다.
final ValueNotifier<int> activeToastCount = ValueNotifier<int>(0);

/// 버튼이 있는 알림은 오래 떠 있으므로, 새 알림이 오면 겹치지 않게 먼저 치웁니다.
VoidCallback? _hideActionToast;

/// 화면 위쪽에 잠깐 떴다 사라지는 알림(시트를 닫은 뒤에도 남도록 최상위 Overlay 사용).
///
/// [actionLabel]과 [onAction]을 주면 '되돌리기' 같은 버튼을 달고 더 오래 보여 줍니다. [onAction]은 화면이
/// 바뀐 뒤에 불릴 수 있으니 그때도 쓸 수 있는 값만 담아야 합니다.
void showAppToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_rounded,
  Widget? leading,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  showOverlayToast(
    overlay,
    message,
    icon: icon,
    leading: leading,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

/// 저장을 기다리는 동안 시트가 사라져도 앱의 최상위 오버레이에 알립니다.
///
/// [tapAnywhere]면 버튼뿐 아니라 알약 어디를 눌러도 [onAction]을 부릅니다. '되돌리기'처럼 잘못 누르면
/// 곤란한 일에는 쓰지 않습니다.
void showOverlayToast(
  OverlayState overlay,
  String message, {
  IconData icon = Icons.check_circle_rounded,
  Widget? leading,
  String? actionLabel,
  VoidCallback? onAction,
  bool tapAnywhere = false,
}) {
  if (!overlay.mounted) return;
  _hideActionToast?.call();
  var finished = false;
  void markDone() {
    if (finished) return;
    finished = true;
    activeToastCount.value = math.max(0, activeToastCount.value - 1);
  }

  activeToastCount.value++;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(
      message: message,
      icon: icon,
      leading: leading,
      actionLabel: onAction == null ? null : actionLabel,
      onAction: onAction,
      tapAnywhere: tapAnywhere,
      onDone: () {
        if (entry.mounted) entry.remove();
        entry.dispose();
        markDone();
      },
      onDisposed: markDone,
    ),
  );
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast({
    required this.message,
    required this.icon,
    required this.leading,
    required this.actionLabel,
    required this.onAction,
    required this.tapAnywhere,
    required this.onDone,
    required this.onDisposed,
  });

  final String message;
  final IconData icon;
  final Widget? leading;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool tapAnywhere;
  final VoidCallback onDone;
  final VoidCallback onDisposed;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    reverseDuration: const Duration(milliseconds: 220),
  );
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeIn,
  );
  late final Animation<Offset> _slide = Tween(
    begin: const Offset(0, -0.6),
    end: Offset.zero,
  ).animate(_curve);
  Timer? _hideTimer;
  bool _hiding = false;

  bool get _hasAction => widget.actionLabel != null;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    if (_hasAction) _hideActionToast = _hide;
    // 버튼이 있으면 읽고 누를 시간을 더 줍니다(화면 읽기를 쓰면 더 길게).
    final reading =
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.accessibleNavigation;
    // 알약 전체가 버튼이면 뒤의 화면을 가리니 조금 일찍 치웁니다.
    _hideTimer = Timer(
      _hasAction
          ? Duration(seconds: reading ? 15 : (widget.tapAnywhere ? 4 : 5))
          : const Duration(milliseconds: 2200),
      _hide,
    );
  }

  Future<void> _hide() async {
    if (_hiding || !mounted) return;
    _hiding = true;
    _hideTimer?.cancel();
    _forgetAction();
    await _controller.reverse();
    if (!mounted) return;
    widget.onDone();
  }

  void _forgetAction() {
    if (_hideActionToast == _hide) _hideActionToast = null;
  }

  void _runAction() {
    if (_hiding) return;
    _hide();
    widget.onAction?.call();
  }

  @override
  void dispose() {
    _forgetAction();
    _hideTimer?.cancel();
    _curve.dispose();
    _controller.dispose();
    widget.onDisposed();
    super.dispose();
  }

  Widget _actionButton(ThemeData theme) => TextButton(
    onPressed: _runAction,
    style: TextButton.styleFrom(
      minimumSize: const Size(48, 44),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      textStyle: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
    ),
    child: Text(widget.actionLabel!, maxLines: 1),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    // 글자를 크게 쓰면 단추를 아랫줄에 둡니다. 옆에 두면 문구가 좁은 기둥처럼 쪼개져 화면 위쪽을 덮습니다.
    final stacked = _hasAction && MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3;
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        widget.leading ?? Icon(widget.icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Flexible(
          child: Semantics(
            // 되돌릴 수 있다는 것을 화면 읽기로도 바로 알 수 있게 합니다.
            liveRegion: _hasAction,
            child: Text(
              widget.message,
              maxLines: stacked ? 3 : null,
              overflow: stacked ? TextOverflow.ellipsis : null,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        if (_hasAction && !stacked) ...[const SizedBox(width: 6), _actionButton(theme)],
      ],
    );
    final pill = Container(
      padding: stacked
          ? const EdgeInsets.fromLTRB(18, 12, 10, 4)
          : _hasAction
          ? const EdgeInsets.fromLTRB(18, 2, 8, 2)
          : widget.leading != null
          ? const EdgeInsets.fromLTRB(10, 7, 18, 7)
          : const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: dark ? const Color(0xEE24202E) : const Color(0xF2FFFFFF),
        borderRadius: BorderRadius.circular(stacked ? 24 : 999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: stacked
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [line, _actionButton(theme)],
            )
          : line,
    );
    final pad = MediaQuery.paddingOf(context);
    return Positioned(
      top: pad.top + 12,
      left: pad.left + 24,
      right: pad.right + 24,
      child: IgnorePointer(
        // 버튼이 없으면 뒤의 화면을 가리지 않습니다. 버튼이 있을 때도 알약 바깥은 뒤로 넘어갑니다.
        ignoring: !_hasAction,
        child: FadeTransition(
          opacity: _controller,
          child: SlideTransition(
            position: _slide,
            child: Center(
              child: Material(
                type: MaterialType.transparency,
                child: widget.tapAnywhere && _hasAction
                    ? GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        // 화면 읽기는 안에 있는 버튼 하나만 읽습니다.
                        excludeFromSemantics: true,
                        onTap: _runAction,
                        child: pill,
                      )
                    : pill,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
