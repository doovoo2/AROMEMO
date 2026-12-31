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

  test('Android는 알림에 필요한 권한만 추가하고 리시버와 작업을 비공개로 유지한다', () {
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
        'android.permission.SCHEDULE_EXACT_ALARM',
      ]),
    );
    // 알람 시계·일정 앱만 쓸 수 있어 Play 심사에서 거절됩니다.
    expect(manifest, isNot(contains('USE_EXACT_ALARM')));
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
    // 휴대폰 설정에서 '알람 및 리마인더'를 켜면 앱을 열지 않아도 정각 알람을 다시 겁니다.
    expect(
      receiver,
      contains('"android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED"'),
    );
    final job = RegExp(r'<service\b[^>]*DiaryNotificationJob[^>]*>').firstMatch(manifest)![0]!;
    expect(job, contains('android:exported="false"'));
    expect(job, contains('android:permission="android.permission.BIND_JOB_SERVICE"'));
    expect(
      source('android/app/proguard-rules.pro'),
      allOf(
        contains('-keep class com.aromemo.app.DiaryNotificationReceiver { public <init>(); }'),
        contains('-keep class com.aromemo.app.DiaryNotificationJob { public <init>(); }'),
      ),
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
    expect(android, contains('for (code in listOf(IDLE, SOON, EXACT))'));
  });

  test('삼성이 앱을 얼려 알람을 붙잡아도 예약 작업이 다음 알림 시각에 앱을 깨운다', () {
    final android = source('$kotlin/DiaryNotifications.kt');
    String body(String name) => RegExp('fun $name\\([\\s\\S]*?\\n    }').firstMatch(android)![0]!;
    // 예약이 바뀌는 길(앱에서 다시 짤 때, 알람·재부팅·시계 변경)마다 작업도 다시 겁니다.
    expect(body('replace'), contains('wakeAtNext()'));
    expect(body('receive'), contains('wakeAtNext()'));
    final next = body('wakeAtNext');
    // 지난 예약은 빼야 처리하지 못한 예약 하나 때문에 작업이 끝없이 돌지 않습니다.
    expect(next, contains('.filter { it > now }.minOrNull()'));
    expect(next, contains('.setMinimumLatency(wait)'));
    expect(next, contains('.setOverrideDeadline(wait + WAKE_SPAN)'));
    expect(next, contains('jobs.cancel(WAKE_JOB)'));
    expect(body('wake'), contains('<= now }'));
    // 앱의 예약 교체와 섞이지 않게 같은 작업 줄에서 처리합니다.
    final job = android.substring(android.indexOf('class DiaryNotificationJob'));
    expect(job, contains('DiaryNotifications.worker.execute'));
    expect(job, contains('jobFinished(params, false)'));
  });

  test('정각 알람은 허용했을 때 기록·살까 말까 알림에만 걸고, 나머지 알람은 그대로 둔다', () {
    final android = source('$kotlin/DiaryNotifications.kt');
    final schedule = RegExp(r'private fun schedule\([\s\S]*?\n    }').firstMatch(android)![0]!;
    // 허용을 거두면 Android가 정각 알람만 지우므로, 다른 두 알람을 먼저 걸어 둡니다.
    final guard = schedule.indexOf(
      'if (item.getString("kind") == NEWS || exactAllowed() == false) return',
    );
    expect(guard, greaterThan(schedule.indexOf('alarms.setWindow(')));
    expect(schedule.indexOf('alarms.setExactAndAllowWhileIdle('), greaterThan(guard));
    expect(schedule, contains('catch (_: SecurityException)'));
    expect(android, contains('SDK_INT < 31) null else alarms.canScheduleExactAlarms()'));
    expect(android, contains('Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM'));
    final activity = source('$kotlin/MainActivity.kt');
    expect(activity, contains('"exactNotifications" ->'));
    expect(activity, contains('"openExactNotificationSettings" ->'));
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
