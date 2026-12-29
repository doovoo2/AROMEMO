import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/format.dart';
import '../core/i18n.dart';
import '../data/models.dart';
import '../state/providers.dart';
import 'app_text.dart';
import 'app_toast.dart';

/// 기록을 지울지 묻고, 지우기를 누르면 지웁니다.
Future<void> confirmDeleteLog(BuildContext context, SprayLog log) async {
  final logs = ProviderScope.containerOf(context, listen: false).read(logsProvider.notifier);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr('이 기록을 지울까요?', 'Delete this log?')),
      content: Text(
        tr(
          '${formatDateLong(log.sprayedAt)} ${formatTime(log.sprayedAt)} 기록이 사라져요.',
          'The log from ${formatDateLong(log.sprayedAt)} ${formatTime(log.sprayedAt)} will be removed.',
          '${formatDateLong(log.sprayedAt)} ${formatTime(log.sprayedAt)}の記録が削除されます。',
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('취소', 'Cancel'))),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
          child: Text(tr('지우기', 'Delete')),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  // 지우면 이 줄이 화면에서 사라지므로 안내를 먼저 띄웁니다.
  showAppToast(context, tr('기록을 지웠어요', 'Log deleted'), icon: Icons.delete_outline_rounded);
  logs.remove(log.id);
}

/// 고치기와 지우기를 넣어 둔 ⋯ 단추. 공유 옆에서 잘못 누르지 않게 한 번 더 열어야 보입니다.
class LogMenu extends StatelessWidget {
  const LogMenu({
    super.key,
    required this.color,
    required this.onEdit,
    required this.onDelete,
    this.height = 44,
  });

  final Color color;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      Color color,
      VoidCallback action,
    ) => PopupMenuItem(
      value: action,
      // 접으면서 원래 단추가 사라져도 메뉴 쪽의 context는 살아 있습니다.
      child: _CloseOnResize(
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return SizedBox(
      width: 36,
      height: height,
      child: PopupMenuButton<VoidCallback>(
        tooltip: tr('더 보기', 'More', 'その他'),
        padding: EdgeInsets.zero,
        position: PopupMenuPosition.under,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        icon: Icon(Icons.more_horiz_rounded, size: 22, color: color),
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          item(
            Icons.edit_outlined,
            tr('이 기록 고치기', 'Edit this log', 'この記録を編集'),
            theme.colorScheme.onSurface,
            onEdit,
          ),
          item(
            Icons.delete_outline_rounded,
            tr('이 기록 지우기', 'Delete this log'),
            theme.colorScheme.error,
            onDelete,
          ),
        ],
      ),
    );
  }
}

class _CloseOnResize extends StatefulWidget {
  const _CloseOnResize({required this.child});

  final Widget child;

  @override
  State<_CloseOnResize> createState() => _CloseOnResizeState();
}

class _CloseOnResizeState extends State<_CloseOnResize> {
  Size? _openedAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 옆에 시스템 영역이 있으면 단추가 있는 페이지와 메뉴의 폭이 다릅니다.
    // 메뉴가 처음 열린 크기와 같은 자리에서 비교합니다.
    final size = MediaQuery.sizeOf(context);
    _openedAt ??= size;
    if (size != _openedAt) {
      final menu = ModalRoute.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // 두 항목이 함께 다시 그려져도 이 메뉴만 한 번 닫습니다.
        if (menu != null && menu.isCurrent) menu.navigator?.pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
