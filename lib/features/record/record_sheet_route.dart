import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../widgets/discard_guard.dart';
import '../../widgets/glass_sheet_route.dart';
import '../../widgets/glass_sheet_style.dart';

/// 기록 시트를 띄웁니다. 모양·움직임은 `GlassModalSheet.show(initialState: full, detents: {large})`와 같고,
/// 적던 내용이 있으면(builder가 받는 값이 true) 닫기 전에 한 번 묻는 것만 다릅니다.
///
/// `show`는 바깥을 누르거나 끌어내리면 `Navigator.pop`을 바로 불러 [PopScope]로 막을 수 없습니다. 그래서
/// 같은 시트([GlassModalSheetScaffold])를 우리 경로([pushGlassSheet])에 직접 올립니다. `test/record_sheet_discard_test.dart`가
/// 여닫는 위치·배경색이 `show`와 같은지 비교하므로, 패키지를 올릴 때 달라지면 그 테스트가 알려 줍니다.
///
/// 적던 내용을 이어서 여는 것이면 [startsDirty]를 켭니다. 시트가 처음 그려지기 전에 뒤로 가도 묻습니다.
///
/// [discardTitle]·[discardMessage]는 닫기 전에 묻는 말입니다. 시트가 `Navigator.pop`에 넘긴 값을 돌려줍니다.
Future<T?> pushRecordSheet<T>(
  BuildContext context, {
  required Widget Function(ValueNotifier<bool> hasDraft) builder,
  String? discardTitle,
  String? discardMessage,
  bool startsDirty = false,
}) {
  final quality = appSheetQuality(context);
  return pushGlassSheet<T>(
    context,
    builder: (_) => _RecordSheetHost(
      quality: quality,
      builder: builder,
      discardTitle: discardTitle,
      discardMessage: discardMessage,
      startsDirty: startsDirty,
    ),
  );
}

class _RecordSheetHost extends StatefulWidget {
  const _RecordSheetHost({
    required this.quality,
    required this.builder,
    required this.discardTitle,
    required this.discardMessage,
    required this.startsDirty,
  });

  final GlassQuality quality;
  final Widget Function(ValueNotifier<bool> hasDraft) builder;
  final String? discardTitle;
  final String? discardMessage;
  final bool startsDirty;

  @override
  State<_RecordSheetHost> createState() => _RecordSheetHostState();
}

class _RecordSheetHostState extends State<_RecordSheetHost> {
  final _controller = GlassModalSheetController();
  late final _hasDraft = ValueNotifier(widget.startsDirty);

  // 같은 위젯을 계속 넘겨, 물을지가 바뀔 때 기록 시트 안쪽까지 다시 만들지 않습니다.
  late final Widget _sheet = RepaintBoundary(child: widget.builder(_hasDraft));

  @override
  void dispose() {
    _hasDraft.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).maybePop();

  /// 시트가 화면 아래로 내려갔을 때: 닫아도 되면 닫고, 적던 내용이 있으면 물어보는 동안 제자리로 되돌립니다.
  Future<void> _onSheetState(GlassSheetState state) async {
    if (state != GlassSheetState.hidden) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    await Navigator.of(context).maybePop();
    if (mounted && route.isActive) _controller.snapToState(GlassSheetState.full);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: _hasDraft,
    child: _sheet,
    builder: (context, dirty, sheet) => DiscardGuard(
      dirty: dirty,
      title: widget.discardTitle ?? tr('적던 내용을 버릴까요?', 'Discard this log?', '入力中の記録を破棄しますか？'),
      message:
          widget.discardMessage ??
          tr('저장하지 않은 기록은 사라져요.', "What you've added won't be saved.", '保存していない内容は消えます。'),
      child: GlassModalSheetScaffold(
        controller: _controller,
        initialState: GlassSheetState.full,
        detents: const {GlassSheetDetent.large},
        quality: widget.quality,
        fullSize: lowScreenSheetHeight(context),
        // 이 둘은 show의 기본값입니다(GlassModalSheetScaffold의 기본값과 다릅니다).
        fillThreshold: 0.60,
        fillTransition: GlassFillTransition.instant,
        // 적던 내용이 있으면 끌어내려도 되튀고, 바깥을 누르면 아래 body가 받아 묻습니다.
        dismissible: !dirty,
        barrierDismissible: !dirty,
        onStateChanged: _onSheetState,
        body: dirty
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: _close,
              )
            : const SizedBox.shrink(),
        sheet: sheet!,
      ),
    ),
  );
}
