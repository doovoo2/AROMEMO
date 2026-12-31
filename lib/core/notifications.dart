import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 휴대폰의 알림 허용 상태. [ask]는 아직 한 번도 묻지 않은 상태입니다.
enum NotificationPermission { granted, ask, denied }

/// 알림의 종류. 이름은 네이티브 코드와 맞춘 값이라 바꾸지 않습니다.
enum NotificationKind { reminder, reask, news }

/// 앱을 연 알림. 살까 말까 알림이면 [logId]가 물을 기록입니다.
typedef NotificationTap = ({NotificationKind kind, String? logId});

extension NotificationTaps on NotificationTap {
  /// 예약할 때 붙인 이름(`reask-<기록 번호>`, `reminder-20261227`)에서 읽습니다.
  static NotificationTap? parse(String? key) {
    if (key == null) return null;
    for (final kind in NotificationKind.values) {
      final prefix = '${kind.name}-';
      if (!key.startsWith(prefix)) continue;
      return (
        kind: kind,
        logId: kind == NotificationKind.reask ? key.substring(prefix.length) : null,
      );
    }
    return null;
  }
}

/// 예약할 알림 하나. [at]은 시간대가 없는 벽시계 시각(`yyyy-MM-ddTHH:mm`)입니다.
@immutable
class PlannedNotification {
  const PlannedNotification({
    required this.key,
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
  });

  final String key;
  final NotificationKind kind;
  final String at;
  final String title;
  final String body;

  Map<String, Object?> toMap() => {
    'key': key,
    'kind': kind.name,
    'at': at,
    'title': title,
    'body': body,
  };
}

/// 벽시계 시각 표기. 서머타임으로 없는 시각이어도 고른 시·분을 그대로 적습니다.
String wallClock(DateTime day, int minuteOfDay) {
  String two(int n) => '$n'.padLeft(2, '0');
  return '${'${day.year}'.padLeft(4, '0')}-${two(day.month)}-${two(day.day)}'
      'T${two(minuteOfDay ~/ 60)}:${two(minuteOfDay % 60)}';
}

/// 휴대폰 안에서만 예약하는 알림. 서버·푸시 토큰을 쓰지 않습니다.
/// 약속은 `docs/briefs/2026-12-27-notifications.md`에 있습니다.
abstract interface class NotificationBridge {
  bool get supported;
  Future<NotificationPermission> status();
  Future<NotificationPermission> request();

  /// 앱 알림은 허용했지만 휴대폰 설정에서 종류별로 꺼 둔 것(Android만 있음).
  Future<Set<NotificationKind>> blockedKinds();
  Future<bool> openSettings();

  /// 휴대폰 설정의 '알람 및 리마인더'에서 정각 알람을 허용했는지.
  /// 물을 것이 없는 휴대폰(iPhone·Android 11까지)이면 null입니다.
  Future<bool?> exactAllowed();
  Future<bool> openExactSettings();

  /// 앞서 예약한 것을 모두 지우고 [plan]으로 바꿉니다.
  Future<bool> schedule(Map<String, Object?> plan);

  /// 앱을 연 알림. 한 번 꺼내면 비워집니다.
  Future<NotificationTap?> takeTap();

  /// 앱이 켜져 있는 동안 알림을 누르면 불립니다.
  set onTap(VoidCallback? callback);
}

class NativeNotificationBridge implements NotificationBridge {
  NativeNotificationBridge();

  static const _nativeChannel = MethodChannel('com.fragrancediary/native');

  @override
  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<T?> _call<T>(String method, [Object? args]) async {
    if (!supported) return null;
    try {
      return await _nativeChannel.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static NotificationPermission _permission(String? name) =>
      NotificationPermission.values.asNameMap()[name] ?? NotificationPermission.denied;

  @override
  Future<NotificationPermission> status() async =>
      _permission(await _call<String>('notificationStatus'));

  @override
  Future<NotificationPermission> request() async =>
      _permission(await _call<String>('requestNotifications'));

  @override
  Future<Set<NotificationKind>> blockedKinds() async {
    if (defaultTargetPlatform != TargetPlatform.android) return const {};
    final names = await _call<List<Object?>>('blockedNotificationKinds') ?? const [];
    return {
      for (final kind in NotificationKind.values)
        if (names.contains(kind.name)) kind,
    };
  }

  @override
  Future<bool> openSettings() async => await _call<bool>('openNotificationSettings') ?? false;

  @override
  Future<bool?> exactAllowed() async => defaultTargetPlatform == TargetPlatform.android
      ? await _call<bool>('exactNotifications')
      : null;

  @override
  Future<bool> openExactSettings() async =>
      await _call<bool>('openExactNotificationSettings') ?? false;

  @override
  Future<bool> schedule(Map<String, Object?> plan) async =>
      await _call<bool>('scheduleNotifications', plan) ?? false;

  @override
  Future<NotificationTap?> takeTap() async =>
      NotificationTaps.parse(await _call<String>('takeNotificationTap'));

  @override
  set onTap(VoidCallback? callback) {
    if (!supported) return;
    _nativeChannel.setMethodCallHandler(
      callback == null
          ? null
          : (call) async {
              if (call.method == 'notificationTapped') callback();
            },
    );
  }
}

/// 테스트에서 가짜로 바꿉니다.
final notificationBridgeProvider = Provider<NotificationBridge>((_) => NativeNotificationBridge());
