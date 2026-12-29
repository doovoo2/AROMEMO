import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _main = 'android/app/src/main';

void main() {
  test('MainActivity가 키보드와 탐색 장치 변경을 직접 처리한다', () {
    final xml = File('$_main/AndroidManifest.xml').readAsStringSync();
    final activity = RegExp(r'<activity\s[^>]*android:name="[^"]*\.MainActivity"[^>]*>')
        .firstMatch(xml)!
        .group(0)!;
    final changes = RegExp(r'android:configChanges="([^"]+)"')
        .firstMatch(activity)!
        .group(1)!
        .split('|');
    expect(
      changes,
      containsAll(['keyboard', 'keyboardHidden', 'navigation', 'screenSize', 'smallestScreenSize']),
    );
  });

  for (final dir in ['values-v26', 'values-night-v26']) {
    test('$dir 두 테마에서 Android의 화면 전체 포커스 표시를 끈다', () {
      final xml = File('$_main/res/$dir/styles.xml').readAsStringSync();
      for (final name in ['LaunchTheme', 'NormalTheme']) {
        final style = RegExp('<style name="$name".*?</style>', dotAll: true).firstMatch(xml);
        expect(
          style?.group(0),
          contains('<item name="android:defaultFocusHighlightEnabled">false</item>'),
          reason: name,
        );
      }
    });
  }
}
