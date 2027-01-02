import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('테스트 APK는 업로드 키를 설치해도 디버그 서명을 유지한다', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('System.getenv("AROMEMO_STORE_BUILD") == "1"'));
    expect(gradle, contains('if (storeBuild) "release" else "debug"'));
    expect(gradle, contains('require(hasUploadKey)'));
    final build = File('tool/build_release.ps1').readAsStringSync();
    expect(build, contains(r"$env:AROMEMO_STORE_BUILD = if ($bundle)"));
    expect(build, contains(r'$bundle = $Store -or $ClosedTest'));
    expect(build, contains(r'$env:AROMEMO_STORE_BUILD = $previousStoreBuild'));
  });

  test('비공개 테스트 AAB는 업로드 키로 서명하고 버전 이름으로 정식 출시와 구분한다', () {
    final build = File('tool/build_release.ps1').readAsStringSync();
    expect(build, contains(r'[switch]$ClosedTest'));
    final closedLine = build
        .split('\n')
        .singleWhere((l) => l.contains('build appbundle') && l.contains('--build-name'));
    expect(closedLine, contains(r'--build-name=$closedName'));
    expect(build, contains("+ '-closedtest'"));
    // 만든 AAB의 매니페스트를 열어 광고 SDK가 없는지와 버전 이름을 다시 확인한다.
    expect(build, contains('base/manifest/AndroidManifest.xml'));
    expect(build, contains(r"$text.Contains('com.google.android.gms.ads')"));
    expect(build, contains(r"if ($ClosedTest -and -not $text.Contains('-closedtest'))"));
    expect(build, contains(r"if ($Store -and $text.Contains('-closedtest'))"));
  });

  test('시험 APK는 무료판과 PRO판을 파일 이름 끝으로 구분한다', () {
    final build = File('tool/build_release.ps1').readAsStringSync();
    expect(build, contains(r"elseif ($BillingTest) { 'test-PRO' } else { 'test-FREE' }"));
    expect(build, contains(r'"Aromemo-$version-$commit-$kind$ext"'));
  });

  test('기기 키와 nonce 생성에 시각 기반 난수를 사용하지 않는다', () {
    final codec = File('lib/core/secure_storage_codec.dart').readAsStringSync();
    expect(codec, contains('Random.secure()'));
    expect(codec, isNot(contains('Random(DateTime.now()')));
  });

  test('R8이 앱 시작 때 리플렉션으로 만드는 WorkManager 생성자를 지우지 않는다', () {
    // 광고 SDK가 가져왔던(12-31에 뺌) WorkManager(Room)는 앱 프로세스가 뜨자마자 기본 생성자로 만들어진다.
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
