import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/notifications.dart';
import '../../state/notification_settings.dart';
import '../../widgets/app_toast.dart';

/// 알림을 켜지 못했을 때만 이유와 할 일을 알려 줍니다.
void showNotificationOutcome(BuildContext context, NotificationToggle result) {
  switch (result) {
    case NotificationToggle.saved:
      return;
    case NotificationToggle.blocked:
      final bridge = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(notificationBridgeProvider);
      showAppToast(
        context,
        tr(
          '휴대폰 설정에서 Aromemo 알림을 허용해 주세요',
          'Please allow Aromemo notifications in phone settings',
          '端末の設定でAromemoのお知らせを許可してください',
        ),
        icon: Icons.notifications_off_outlined,
        actionLabel: tr('설정 열기', 'Open settings', '設定を開く'),
        onAction: () => unawaited(bridge.openSettings()),
      );
    case NotificationToggle.failed:
      showAppToast(
        context,
        tr('설정을 저장하지 못했어요', 'Could not save the setting', '設定を保存できませんでした'),
        icon: Icons.error_outline_rounded,
      );
  }
}
