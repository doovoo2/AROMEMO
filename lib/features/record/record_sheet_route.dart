import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../widgets/discard_guard.dart';
import '../../widgets/glass_sheet_style.dart';

/// 기록 시트를 띄웁니다. 모양·움직임은 `GlassModalSheet.show(initialState: full, detents: {large})`와 같고,
/// 적던 내용이 있으면(builder가 받는 값이 true) 닫기 전에 한 번 묻는 것만 다릅니다.
///
/// `show`는 바깥을 누르거나 끌어내리면 `Navigator.pop`을 바로 불러 [PopScope]로 막을 수 없습니다. 그래서
/// 같은 시트([GlassModalSheetScaffold])를 우리 경로에 직접 올립니다. `test/record_sheet_discard_test.dart`가
/// 여닫는 위치·배경색이 `show`와 같은지 비교하므로, 패키지를 올릴 때 달라지면 그 테스트가 알려 줍니다.
///
/// [discardTitle]·[discardMessage]는 닫기 전에 묻는 말입니다. 시트가 `Navigator.pop`에 넘긴 값을 돌려줍니다.
Future<T?> pushRecordSheet<T>(
  BuildContext context, {
  required Widget Function(ValueNotifier<bool> hasDraft) builder,
  String? discardTitle,
  String? discardMessage,
}) {
  final style = (GlassTheme.maybeOf(context)?.data ?? GlassThemeData.fallback()).style;
  final dark = GlassTheme.brightnessOf(context) == Brightness.dark;
  final quality = appSheetQuality(context);
  // 반으로 접은 폴더블에서는 접힌 선의 한쪽에만 엽니다.
  final side = _foldSide(context);
  return Navigator.of(context).push(
    RawDialogRoute<T>(
      anchorPoint: side?.center,
      barrierLabel: tr('닫기', 'Close'),
      barrierColor: style == GlassStyle.classic
          ? GlassDefaults.barrierColor
          : Color(dark ? 0x6D000000 : 0x2B000000),
      transitionDuration: const Duration(milliseconds: 500),
      transitionBuilder: (_, animation, _, child) => SlideTransition(
        position: animation.drive(
          Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutQuart)),
        ),
        child: child,
      ),
      pageBuilder: (context, _, _) {
        final host = _RecordSheetHost(
          quality: quality,
          builder: builder,
          discardTitle: discardTitle,
          discardMessage: discardMessage,
        );
        if (side == null) return host;
        return MediaQuery(
          data: MediaQuery.of(context).removeDisplayFeatures(side).copyWith(size: side.size),
          child: host,
        );
      },
    ),
  );
}

/// 화면이 접힌 선으로 나뉘어 있으면 왼쪽 위에 가까운 쪽, 아니면 null.
Rect? _foldSide(BuildContext context) {
  final media = MediaQuery.of(context);
  final sides = DisplayFeatureSubScreen.subScreensInBounds(
    Offset.zero & media.size,
    DisplayFeatureSubScreen.avoidBounds(media),
  ).toList();
  if (sides.length < 2) return null;
  return sides.reduce((a, b) => b.topLeft.distance < a.topLeft.distance ? b : a);
}

class _RecordSheetHost extends StatefulWidget {
  const _RecordSheetHost({
    required this.quality,
    required this.builder,
    required this.discardTitle,
    required this.discardMessage,
  });

  final GlassQuality quality;
  final Widget Function(ValueNotifier<bool> hasDraft) builder;
  final String? discardTitle;
  final String? discardMessage;

  @override
  State<_RecordSheetHost> createState() => _RecordSheetHostState();
}

class _RecordSheetHostState extends State<_RecordSheetHost> {
  final _controller = GlassModalSheetController();
  final _hasDraft = ValueNotifier(false);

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
