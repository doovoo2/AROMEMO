import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import 'app_text.dart';

/// 적던 내용이 있을 때만([dirty]) 화면을 닫기 전에 한 번 묻습니다.
///
/// 뒤로 가기와 `Navigator.maybePop`이 여기를 지납니다. 저장하고 닫을 때는 `Navigator.pop`을 그대로 쓰면
/// 묻지 않습니다. 글자 칸처럼 `setState` 없이 바뀌는 입력은 `ListenableBuilder`로 감싸 [dirty]를 다시 계산하세요.
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({
    super.key,
    required this.dirty,
    required this.title,
    required this.message,
    this.keepLabel,
    required this.child,
  });

  final bool dirty;
  final String title;
  final String message;

  /// 버리지 않고 남는 단추의 글(없으면 '계속 쓰기').
  final String? keepLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      final leave = await confirmDiscard(
        context,
        title: title,
        message: message,
        keepLabel: keepLabel,
      );
      if (leave && context.mounted) navigator.pop();
    },
    child: child,
  );
}

/// "버릴까요?" 확인 창. 밖을 누르거나 뒤로 가면 버리지 않습니다.
Future<bool> confirmDiscard(
  BuildContext context, {
  required String title,
  required String message,
  String? keepLabel,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('버리기', 'Discard', '破棄する')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(keepLabel ?? tr('계속 쓰기', 'Keep editing', '続けて書く')),
          ),
        ],
      ),
    ) ??
    false;
