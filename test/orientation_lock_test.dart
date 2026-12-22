import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 휴대폰은 세로로만 쓰고(12-23 결정), 펼친 폴더블과 태블릿은 그대로 돌아가야 합니다.
/// 가로로 눕힌 휴대폰에서는 오늘 화면의 다이어리가 63~78px만 보였습니다.
void main() {
  List<String> orientations(String plist, String key) {
    final list = RegExp(
      '<key>${RegExp.escape(key)}</key>\\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(plist);
    expect(list, isNotNull, reason: '$key가 없습니다.');
    return [
      for (final m in RegExp('<string>(.*?)</string>').allMatches(list!.group(1)!)) m.group(1)!,
    ];
  }

  test('iPhone은 세로만, iPad는 네 방향 모두', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(orientations(plist, 'UISupportedInterfaceOrientations'), [
      'UIInterfaceOrientationPortrait',
    ]);
    expect(orientations(plist, 'UISupportedInterfaceOrientations~ipad'), hasLength(4));
  });

  test('Android는 좁은 화면만 세로로 고정하고, 켤 때와 접고 펼 때 다시 판단', () {
    final activity = File('android/app/src/main/kotlin/com/aromemo/app/MainActivity.kt')
        .readAsStringSync();
    expect(activity, contains('LARGE_SCREEN_MIN_DP = 600'));
    expect(activity, contains('config.smallestScreenWidthDp < LARGE_SCREEN_MIN_DP'));
    expect(activity, contains('SCREEN_ORIENTATION_PORTRAIT'));
    expect(activity, contains('SCREEN_ORIENTATION_UNSPECIFIED'));
    for (final (hook, call) in const [
      ('override fun onCreate(', 'keepPhonePortrait(resources.configuration)'),
      ('override fun onConfigurationChanged(', 'keepPhonePortrait(newConfig)'),
    ]) {
      final start = activity.indexOf(hook);
      expect(start, isNonNegative, reason: '$hook 가 없습니다.');
      expect(activity.substring(start, activity.indexOf('\n    }', start)), contains(call));
    }

    // 매니페스트에 고정하면 태블릿과 펼친 폴더블까지 세로로 묶입니다.
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, isNot(contains('android:screenOrientation')));
    // 접거나 펼 때 화면을 새로 만들지 않고 onConfigurationChanged로 받아야 적던 내용이 남습니다.
    expect(manifest, contains('smallestScreenSize'));
  });
}
