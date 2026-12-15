import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('테스트 APK는 업로드 키를 설치해도 디버그 서명을 유지한다', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('System.getenv("AROMEMO_STORE_BUILD") == "1"'));
    expect(gradle, contains('if (storeBuild) "release" else "debug"'));
    expect(gradle, contains('require(hasUploadKey)'));
    final build = File('tool/build_release.ps1').readAsStringSync();
    expect(build, contains(r"$env:AROMEMO_STORE_BUILD = if ($Store)"));
    expect(build, contains(r'$env:AROMEMO_STORE_BUILD = $previousStoreBuild'));
  });

  test('기기 키와 nonce 생성에 시각 기반 난수를 사용하지 않는다', () {
    final codec = File('lib/core/secure_storage_codec.dart').readAsStringSync();
    expect(codec, contains('Random.secure()'));
    expect(codec, isNot(contains('Random(DateTime.now()')));
  });

  test('R8이 앱 시작 때 리플렉션으로 만드는 WorkManager 생성자를 지우지 않는다', () {
    // 광고 SDK가 가져오는 WorkManager(Room)는 앱 프로세스가 뜨자마자 기본 생성자로 만들어진다.
    // 라이브러리 규칙은 클래스 이름만 지켜 생성자가 사라졌고, 앱이 화면을 띄우기 전에 종료됐다(12-15).
    final rules = File('android/app/proguard-rules.pro').readAsStringSync();
    for (final base in ['androidx.room.RoomDatabase', 'androidx.work.InputMerger']) {
      final rule = RegExp(
        '-keep class \\* extends ${RegExp.escape(base)} \\{\\s*<init>\\(\\);\\s*\\}',
      );
      expect(rule.hasMatch(rules), isTrue, reason: base);
    }
    final build = File('tool/build_release.ps1').readAsStringSync();
    expect(build, contains(r'build\app\outputs\mapping\release\usage.txt'));
  });
}
