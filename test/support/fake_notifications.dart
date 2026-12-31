import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:fragrance_diary/core/notifications.dart';

/// 휴대폰 대신 답하는 가짜 알림. 예약한 목록을 [plans]에 남깁니다.
class FakeNotifications implements NotificationBridge {
  FakeNotifications({
    this.permission = NotificationPermission.ask,
    this.answer = NotificationPermission.granted,
    this.supported = true,
    this.tap,
  });

  /// 지금 허용 상태.
  NotificationPermission permission;

  /// 허용 창에서 고를 답.
  NotificationPermission answer;

  /// 휴대폰 설정에서 종류별로 꺼 둔 것.
  Set<NotificationKind> blocked = const {};

  /// 정각 알람 허용 여부. null이면 물을 것이 없는 휴대폰(iPhone·Android 11까지)입니다.
  bool? exact;

  @override
  final bool supported;

  /// 앱을 연 알림.
  NotificationKind? tap;

  /// 살까 말까 알림이면 물을 기록.
  String? tapLogId;

  /// false면 예약에 실패합니다.
  bool scheduleOk = true;

  /// 있으면 휴대폰의 답이 늦은 것처럼 이것이 끝날 때까지 기다립니다.
  Completer<void>? scheduleGate;
  final plans = <Map<String, Object?>>[];
  int requests = 0;
  int settingsOpened = 0;
  int exactSettingsOpened = 0;
  VoidCallback? _onTap;

  List<Map<String, Object?>> get lastItems =>
      (plans.last['items']! as List<Object?>).cast<Map<String, Object?>>();

  /// 앱이 켜져 있을 때 알림을 누릅니다.
  void press(NotificationKind kind, {String? logId}) {
    tap = kind;
    tapLogId = logId;
    _onTap?.call();
  }

  @override
  Future<NotificationPermission> status() async => permission;

  @override
  Future<NotificationPermission> request() async {
    requests++;
    if (permission == NotificationPermission.ask) permission = answer;
    return permission;
  }

  @override
  Future<Set<NotificationKind>> blockedKinds() async => blocked;

  @override
  Future<bool?> exactAllowed() async => exact;

  @override
  Future<bool> openExactSettings() async {
    exactSettingsOpened++;
    return true;
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }

  @override
  Future<bool> schedule(Map<String, Object?> plan) async {
    plans.add(plan);
    await scheduleGate?.future;
    return scheduleOk;
  }

  @override
  Future<NotificationTap?> takeTap() async {
    final kind = tap;
    tap = null;
    return kind == null ? null : (kind: kind, logId: tapLogId);
  }

  @override
  set onTap(VoidCallback? callback) => _onTap = callback;
}
