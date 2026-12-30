import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart' hide Text;

/// 내비게이터 위에 한 번만 둡니다. 시스템이 마우스도 traditional로 분류하므로
/// 키 입력 뒤에만 추적하고, 직접 누르면 즉시 원래 표시로 돌아갑니다.
class KeyboardFocusRing extends StatefulWidget {
  const KeyboardFocusRing({super.key, required this.child});

  final Widget child;

  @override
  State<KeyboardFocusRing> createState() => _KeyboardFocusRingState();
}

class _KeyboardFocusRingState extends State<KeyboardFocusRing> {
  bool _keyboard = false;
  bool _pending = false;
  Rect? _rect;

  /// 막대 뒤에 숨었는지 이미 살핀 자리.
  FocusNode? _revealed;

  @override
  void initState() {
    super.initState();
    FocusManager.instance
      ..addEarlyKeyEventHandler(_key)
      ..addListener(_track)
      ..addHighlightModeListener(_modeChanged);
  }

  @override
  void dispose() {
    FocusManager.instance
      ..removeEarlyKeyEventHandler(_key)
      ..removeListener(_track)
      ..removeHighlightModeListener(_modeChanged);
    super.dispose();
  }

  KeyEventResult _key(KeyEvent event) {
    _keyboard = true;
    _track();
    return KeyEventResult.ignored;
  }

  void _modeChanged(FocusHighlightMode mode) {
    if (mode == FocusHighlightMode.touch) _clear();
  }

  void _clear() {
    _keyboard = false;
    _revealed = null;
    if (_rect != null) setState(() => _rect = null);
  }

  void _track() {
    if (!_keyboard) return;
    WidgetsBinding.instance.ensureVisualUpdate();
    if (!_pending) _scheduleMeasure();
  }

  // 스크롤·회전·전환으로 이미 그리는 프레임만 따라갑니다.
  // 정지 상태에서는 다음 프레임을 요청하지 않습니다.
  void _scheduleMeasure() {
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (!mounted || !_keyboard) return;
      final focus = FocusManager.instance.primaryFocus;
      final target = focus?.context;
      final box =
          focus is FocusScopeNode ||
              FocusManager.instance.highlightMode != FocusHighlightMode.traditional ||
              target == null ||
              !target.mounted ||
              target.findAncestorStateOfType<EditableTextState>() != null
          ? null
          : target.findRenderObject();
      Rect? next;
      if (box is RenderBox && box.attached && box.hasSize) {
        if (focus != _revealed) {
          _revealed = focus;
          _reveal(target!, box);
        }
        next = _bounds(box);
        _scheduleMeasure();
      }
      if (next != _rect) setState(() => _rect = next);
    });
  }

  /// 포커스는 스크롤 칸의 끝까지만 따라오므로, 내용 위에 떠 있는 제목 줄·탭 막대 뒤에 숨을 수 있습니다.
  /// 위나 아래가 가려졌으면 가운데로 옮깁니다. 이미 다 보이면 움직이지 않습니다.
  void _reveal(BuildContext target, RenderBox box) {
    final scrollable = Scrollable.maybeOf(target, axis: Axis.vertical);
    final area = scrollable?.context.findRenderObject();
    if (area is! RenderBox || !area.hasSize) return;
    final view = View.of(target).viewId;
    bool seen(double y) {
      final result = HitTestResult();
      final at = box.localToGlobal(Offset(box.size.width / 2, y));
      RendererBinding.instance.hitTestInView(result, at, view);
      return result.path.any((entry) => entry.target == box);
    }

    final edge = box.size.height / 8;
    if (seen(edge) && seen(box.size.height - edge)) return;
    Scrollable.ensureVisible(target, alignment: box.size.height < area.size.height * .6 ? .5 : 0);
  }

  Rect? _bounds(RenderBox box) {
    final root = context.findRenderObject()! as RenderBox;
    var rect = Offset.zero & box.size;
    final transform = Matrix4.identity();
    RenderObject child = box;
    while (child != root) {
      final parent = child.parent;
      if (parent == null || !parent.paintsChild(child)) return null;
      transform.setIdentity();
      parent.applyPaintTransform(child, transform);
      rect = MatrixUtils.transformRect(transform, rect);
      final clip = parent.describeApproximatePaintClip(child);
      if (clip != null) rect = rect.intersect(clip);
      if (rect.isEmpty || !rect.isFinite) return null;
      child = parent;
    }
    final screen = Offset.zero & root.size;
    if (rect.contains(screen.center) &&
        rect.width >= screen.width * .9 &&
        rect.height >= screen.height * .9) {
      return null;
    }
    final visible = rect.intersect(screen);
    return visible.isEmpty ? null : visible.inflate(2).intersect(screen);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _clear(),
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_rect case final rect?)
          Positioned.fromRect(
            rect: rect,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: DecoratedBox(
                  key: const Key('keyboard_focus_ring'),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(width: 2, color: Theme.of(context).colorScheme.primary),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
