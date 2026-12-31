import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 광고 SDK 없이 출시합니다(12-31 사용자). 끄는 것이 아니라 앱에 들어 있지 않아야 합니다.
/// 광고를 다시 넣을 때의 순서: docs/briefs/2026-12-31-ads-removed.md
void main() {
  test('패키지 목록에 광고 SDK와 그 SDK만 쓰던 웹뷰가 없다', () {
    for (final path in ['pubspec.yaml', 'pubspec.lock']) {
      final text = File(path).readAsStringSync();
      for (final name in ['google_mobile_ads', 'webview_flutter', 'app_tracking_transparency']) {
        expect(text, isNot(contains(name)), reason: '$path: $name');
      }
    }
  });

  test('앱·Android·iOS·빌드 도구에 광고 코드와 광고 ID가 남아 있지 않다', () {
    final listed = Process.runSync('git', [
      'ls-files',
      '-z',
      '--cached',
      '--others',
      '--exclude-standard',
      '--',
      'lib',
      'android',
      'ios',
      'tool',
    ]);
    expect(listed.exitCode, 0);
    final traces = RegExp(
      r'ca-app-pub-\d|GADApplicationIdentifier|GAD_APP_ID|google-mobile-ads|user-messaging-platform|'
      r'gms\.ads\.APPLICATION_ID|MobileAds|ads_enabled|AdBanner|SKAdNetwork|admob',
      caseSensitive: false,
    );
    final found = <String, String>{};
    for (final path in (listed.stdout as String).split('\x00')) {
      if (path.isEmpty || !File(path).existsSync()) continue;
      final hit = traces.firstMatch(String.fromCharCodes(File(path).readAsBytesSync()));
      if (hit != null) found[path] = hit[0]!;
    }
    expect(found, isEmpty);
  });
}
