import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/notifications.dart';

void main() {
  const main = 'android/app/src/main';
  const kotlin = '$main/kotlin/com/aromemo/app';
  String source(String path) => File(path).readAsStringSync();

  test('Android와 iOS가 같은 알림 채널에서 요청 다섯 가지와 탭을 처리한다', () {
    final activity = source('$kotlin/MainActivity.kt');
    final delegate = source('ios/Runner/AppDelegate.swift');
    for (final host in [activity, delegate]) {
      expect(host, contains('"com.fragrancediary/native"'));
      expect(host, contains('invokeMethod("notificationTapped"'));
    }
    for (final method in [
      'notificationStatus',
      'requestNotifications',
      'openNotificationSettings',
      'scheduleNotifications',
      'takeNotificationTap',
    ]) {
      expect(activity, contains('"$method" ->'));
      expect(delegate, contains('case "$method":'));
    }
    // 종류별로 끄는 설정은 Android에만 있습니다.
    expect(activity, contains('"blockedNotificationKinds" ->'));
    final blocked = RegExp(r'fun blockedKinds\(\)[\s\S]*?\n    }')
        .firstMatch(source('$kotlin/DiaryNotifications.kt'))![0]!;
    expect(blocked, contains('SDK_INT < 26'));
    expect(
      blocked,
      contains('getNotificationChannel(it)?.importance'),
      reason: '안 만든 채널은 막힌 것이 아님',
    );
    expect(blocked, contains('IMPORTANCE_NONE'));
    expect(activity, contains('override fun onNewIntent'));
    expect(activity, contains('requestCode == REQ_NOTIFICATIONS'));
    expect(activity, contains('requestCode != REQ_COARSE_LOCATION'));
  });

  test('Android는 알림 게시와 재부팅 권한만 추가하고 비공개 리시버를 유지한다', () {
    final manifest = source('$main/AndroidManifest.xml');
    final permissions = RegExp(r'<uses-permission\b[^>]*>')
        .allMatches(manifest)
        .map((m) => m[0]!)
        .where((tag) => !tag.contains('tools:node="remove"'))
        .map((tag) => RegExp(r'android:name="([^"]+)"').firstMatch(tag)![1]);
    expect(
      permissions,
      unorderedEquals([
        'android.permission.INTERNET',
        'android.permission.ACCESS_COARSE_LOCATION',
        'android.permission.POST_NOTIFICATIONS',
        'android.permission.RECEIVE_BOOT_COMPLETED',
      ]),
    );
    expect(manifest, isNot(contains('EXACT_ALARM')));
    final receiver = RegExp(r'<receiver\b[^>]*DiaryNotificationReceiver[^>]*>[\s\S]*?</receiver>')
        .firstMatch(manifest)![0]!;
    expect(receiver, contains('android:exported="false"'));
    for (final action in [
      'BOOT_COMPLETED',
      'MY_PACKAGE_REPLACED',
      'TIME_SET',
      'TIMEZONE_CHANGED',
    ]) {
      expect(receiver, contains('"android.intent.action.$action"'));
    }
    expect(
      source('android/app/proguard-rules.pro'),
      contains('-keep class com.aromemo.app.DiaryNotificationReceiver { public <init>(); }'),
    );
    final android = source('$kotlin/DiaryNotifications.kt');
    expect(android, contains('PendingIntent.FLAG_IMMUTABLE'));
    // 알림 종류의 이름은 Dart의 NotificationKind와 같아야 예약과 탭이 이어집니다.
    final swift = source('ios/Runner/DiaryNotifications.swift');
    for (final kind in NotificationKind.values) {
      expect(android, contains(' = "${kind.name}"'));
      expect(swift, contains('"${kind.name}"'));
    }
    // setAndAllowWhileIdle만 쓰면 Android 12부터 최대 1시간 늦습니다(12-27 갤럭시에서 확인). 10분 안에 울리는
    // setWindow를 같이 걸고, 취소할 때도 둘 다 지웁니다.
    expect(android, contains('setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, '));
    expect(android, contains('setWindow(AlarmManager.RTC_WAKEUP, at, SOON_WINDOW, '));
    expect(android, contains('SOON_WINDOW = 60_000L'));
    expect(android, contains('for (code in listOf(IDLE, SOON))'));
    expect(android, isNot(contains('setExact')));
  });

  test('살까 말까 알림은 기록마다 따로 뜨고, 누르면 어느 기록인지 앱에 알려 준다', () {
    final android = source('$kotlin/DiaryNotifications.kt');
    // 번호 하나를 같이 쓰면 나중에 온 알림이 앞의 것을 덮으므로 예약 이름을 꼬리표로 붙입니다.
    expect(android, contains('val tag = if (kind == REASK) key else null'));
    expect(android, contains('manager.notify(tag, id, notification)'));
    expect(android, contains('manager.activeNotifications'));
    expect(android, contains('.setAction(TAP + key)'));
    expect(android, contains('removePrefix(TAP)'));
    final swift = source('ios/Runner/DiaryNotifications.swift');
    expect(swift, contains('pendingTap = key'));
  });

  test('Android가 업데이트 뒤 직접 만든 소식에는 제목과 본문 모두에 광고 표시를 붙인다', () {
    final android = source('$kotlin/DiaryNotifications.kt');
    expect(android, contains('val prefix = news.getString("adPrefix")'));
    expect(android, contains('put("title", prefix + title)'));
    expect(android, contains('put("body", prefix + body + news.getString("offHint"))'));
    expect(android, contains('news.put("known"'));
  });

  test('iOS는 알림 파일을 Runner에 넣고 장면 연결 때도 탭을 받는다', () {
    final project = source('ios/Runner.xcodeproj/project.pbxproj');
    expect(project, contains('path = DiaryNotifications.swift;'));
    expect(project, contains('/* DiaryNotifications.swift in Sources */,'));
    expect(
      source('ios/Runner/SceneDelegate.swift'),
      contains('connectionOptions.notificationResponse'),
    );
    final swift = source('ios/Runner/DiaryNotifications.swift');
    expect(swift, contains('center.delegate = self'));
    expect(swift, contains('requestAuthorization(options: [.alert, .sound])'));
    expect(swift, contains('UNCalendarNotificationTrigger(dateMatching: date, repeats: false)'));
    expect(swift, isNot(contains('removeAllPendingNotificationRequests')));
    expect(swift, isNot(contains('removeAllDeliveredNotifications')));
  });
}
