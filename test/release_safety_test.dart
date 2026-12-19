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

  test('비공개 테스트 AAB는 업로드 키로 서명하되 광고는 Google 테스트 ID만 쓴다', () {
    // 대행 테스터 기기에서 실제 광고가 반복 호출되면 AdMob 무효 트래픽이 될 수 있다(12-20).
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(
      gradle,
      contains('val closedTestBuild = storeBuild && System.getenv("AROMEMO_CLOSED_TEST") == "1"'),
    );
    expect(gradle, contains('val admobAppId = if (storeBuild && !closedTestBuild) {'));
    final build = File('tool/build_release.ps1').readAsStringSync();
    expect(build, contains(r'[switch]$ClosedTest'));
    expect(build, contains(r"$env:AROMEMO_CLOSED_TEST = if ($ClosedTest)"));
    expect(build, contains(r'$env:AROMEMO_CLOSED_TEST = $previousClosedTest'));
    // 비공개 테스트 빌드 줄에는 실제 배너 ID를 넘기지 않고, 버전 이름으로 구분한다.
    final closedLine = build
        .split('\n')
        .singleWhere((l) => l.contains('build appbundle') && l.contains('--build-name'));
    expect(closedLine, isNot(contains('bannerDefine')));
    expect(closedLine, contains(r'--build-name=$closedName'));
    expect(build, contains("+ '-closedtest'"));
    // 만든 AAB의 매니페스트를 열어 광고 앱 ID와 버전 이름을 다시 확인한다.
    expect(build, contains('base/manifest/AndroidManifest.xml'));
    expect(build, contains(r"if ($Store -and $hasTestAds)"));
    expect(build, contains(r"if ($ClosedTest -and -not $hasTestAds)"));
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
