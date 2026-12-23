import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import 'app_text.dart';

/// '취소 / [action]' 확인 창. 밖을 누르거나 뒤로 가면 취소로 봅니다. 되돌릴 수 없는 일은 [danger].
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required Widget content,
  required String action,
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) {
        final colors = Theme.of(context).colorScheme;
        return AlertDialog(
          scrollable: true,
          title: Text(title),
          content: content,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(tr('취소', 'Cancel', 'キャンセル')),
            ),
            FilledButton(
              style: danger
                  ? FilledButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.onError,
                    )
                  : null,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(action),
            ),
          ],
        );
      },
    ) ??
    false;
