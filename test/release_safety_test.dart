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
}
