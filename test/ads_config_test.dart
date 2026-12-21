import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/ads/ad_config.dart';

const _iosTestAppId = 'ca-app-pub-3940256099942544~1458002511';
const _googleTestAppId = 'ca-app-pub-3940256099942544~3347511713';
const _googleTestAdaptiveBannerId = 'ca-app-pub-3940256099942544/9214589741';

void main() {
  test('테스트 빌드 경로에서 쓰는 배너 단위 ID는 Google 적응형 테스트 값과 정확히 같다', () {
    expect(kTestAndroidBannerAdUnitId, _googleTestAdaptiveBannerId);
    expect(
      resolveBannerAdUnitId(definedUnitId: '', web: false, platform: TargetPlatform.android),
      _googleTestAdaptiveBannerId,
    );
    // 웹·iOS·데스크톱에서는 비활성
    expect(
      resolveBannerAdUnitId(definedUnitId: '', web: true, platform: TargetPlatform.android),
      isNull,
    );
    expect(
      resolveBannerAdUnitId(definedUnitId: '', web: false, platform: TargetPlatform.iOS),
      isNull,
    );
    expect(
      resolveBannerAdUnitId(definedUnitId: '', web: false, platform: TargetPlatform.windows),
      isNull,
    );
    // 형식이 틀리면 광고를 쓰지 않음
    for (final bad in [
      'ca-app-pub-123/456',
      'ca-app-pub-3940256099942544~3347511713',
      'invalid',
      ' ca-app-pub-1234567890123456/1234567890 ',
    ]) {
      expect(
        resolveBannerAdUnitId(definedUnitId: bad, web: false, platform: TargetPlatform.android),
        isNull,
        reason: bad,
      );
    }
    // 올바른 형식만 통과
    expect(
      resolveBannerAdUnitId(
        definedUnitId: 'ca-app-pub-1234567890123456/1234567890',
        web: false,
        platform: TargetPlatform.android,
      ),
      'ca-app-pub-1234567890123456/1234567890',
    );
  });

  test('Android API 29 이상에서만 인라인 적응형 배너를 사용한다', () {
    expect(supportsInlineAdaptiveForSdk(null), isFalse);
    expect(supportsInlineAdaptiveForSdk(24), isFalse);
    expect(supportsInlineAdaptiveForSdk(28), isFalse);
    expect(supportsInlineAdaptiveForSdk(29), isTrue);
    expect(supportsInlineAdaptiveForSdk(36), isTrue);
  });

  test('Gradle과 AndroidManifest의 테스트 앱 ID와 스토어 검증 규칙이 정확하다', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('val testAdMobAppId = "$_googleTestAppId"'));
    expect(gradle, contains('manifestPlaceholders["admobAppId"] = admobAppId'));
    expect(gradle, contains('localProperties.getProperty("admob.appId")'));
    expect(gradle, contains('Missing admob.appId'));
    expect(gradle, contains('Invalid admob.appId format'));
    expect(gradle, contains('Test AdMob App ID is not allowed for store build'));

    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('com.google.android.gms.ads.APPLICATION_ID'));
    expect(manifest, contains(r'android:value="${admobAppId}"'));

    final buildScript = File('tool/build_release.ps1').readAsStringSync();
    expect(buildScript, contains(r'admob\.bannerUnitId'));
    expect(buildScript, contains(r'^ca-app-pub-\d{16}/\d{10}$'));
    expect(buildScript, contains('AROMEMO_ADMOB_BANNER='));
    expect(buildScript, contains(r'$bannerUnitId'));
    expect(buildScript, contains(r'$bannerEncoded'));
  });

  test('iOS Info.plist는 구성별 앱 ID를 읽고 Debug·Profile은 모든 SDK에서 샘플을 쓴다', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(
      plist,
      matches(
        RegExp(r'<key>GADApplicationIdentifier</key>\s*<string>\$\(AROMEMO_GAD_APP_ID\)</string>'),
      ),
    );
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    for (final mode in ['Debug', 'Profile', 'Release']) {
      final reference = RegExp(
        r'(\w+) /\* ' +
            mode +
            r'\.xcconfig \*/ = \{isa = PBXFileReference;.*path = Flutter/' +
            mode +
            r'\.xcconfig;',
      ).firstMatch(project);
      expect(reference, isNotNull, reason: mode);
      final config = project
          .split('baseConfigurationReference = ${reference![1]} ')
          .last
          .split('\n\t\t};')
          .first;
      expect(config, contains('INFOPLIST_FILE = Runner/Info.plist;'));
      expect(config, contains('name = $mode;'));
      if (mode == 'Release') continue;
      final settings = File('ios/Flutter/$mode.xcconfig').readAsLinesSync();
      expect(settings, contains('#include "Generated.xcconfig"'));
      expect(settings.where((line) => line.contains('AROMEMO_GAD_APP_ID')), [
        'AROMEMO_GAD_APP_ID = $_iosTestAppId',
      ]);
      expect(settings.join(), isNot(contains('AdMob.local.xcconfig')));
    }
  });

  test('iOS Release는 Git에서 제외한 로컬 파일을 읽고 Archive에도 검사 단계를 실행한다', () {
    final release = File('ios/Flutter/Release.xcconfig').readAsStringSync();
    expect(release, contains('#include? "AdMob.local.xcconfig"'));
    expect(release, isNot(contains('AROMEMO_GAD_APP_ID')));
    expect(
      Process.runSync('git', ['check-ignore', '-q', 'ios/Flutter/AdMob.local.xcconfig']).exitCode,
      0,
    );
    final scheme = File('ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme')
        .readAsStringSync();
    expect(scheme, matches(RegExp(r'<ArchiveAction\s+buildConfiguration = "Release"')));
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    final runner = project.split('PBXNativeTarget "Runner" */;').last.split('buildRules').first;
    expect(runner, contains('/* Validate AdMob App ID */,'));
    final phase = project.split('/* Validate AdMob App ID */ = {').last.split('\n\t\t};').first;
    expect(phase, contains('alwaysOutOfDate = 1;'));
    expect(phase, contains('runOnlyForDeploymentPostprocessing = 0;'));
    expect(phase, contains('/Flutter/validate_admob_app_id.sh'));
    final script = File('ios/Flutter/validate_admob_app_id.sh').readAsStringSync();
    expect(script, contains(r'^ca-app-pub-[0-9]{16}~[0-9]{10}$'));
    expect(script, contains('ca-app-pub-3940256099942544~'));
  });

  if (!Platform.isWindows) {
    test('iOS 빌드 검사는 Release에서만 로컬 앱 ID 누락·형식 오류·샘플 게시자·덮어쓰기를 막는다', () {
      final root = Directory.systemTemp.createTempSync('aromemo_admob_');
      addTearDown(() => root.deleteSync(recursive: true));
      final local = File('${root.path}/Flutter/AdMob.local.xcconfig');
      local.parent.createSync();
      const fake = 'ca-app-pub-0000000000000000~0000000000';
      ProcessResult validate(String mode, String id) => Process.runSync(
        '/bin/bash',
        ['ios/Flutter/validate_admob_app_id.sh'],
        environment: {'CONFIGURATION': mode, 'SRCROOT': root.path, 'AROMEMO_GAD_APP_ID': id},
      );
      for (final mode in ['Debug', 'Profile']) {
        expect(validate(mode, '').exitCode, 0);
        expect(validate(mode, _iosTestAppId).exitCode, 0);
      }
      expect(validate('Release', fake).exitCode, 1);
      for (final id in [
        '',
        'invalid',
        '${fake}1',
        fake.replaceFirst('~', '/'),
        _iosTestAppId,
        _googleTestAppId,
      ]) {
        local.writeAsStringSync('AROMEMO_GAD_APP_ID = $id\n');
        final result = validate('Release', id);
        expect(result.exitCode, 1);
        expect(result.stderr, contains('error:'));
        if (id.isNotEmpty) expect(result.stderr, isNot(contains(id)));
      }
      local.writeAsStringSync('AROMEMO_GAD_APP_ID = $fake\n');
      expect(validate('Release', fake).exitCode, 0);
      expect(validate('Release', '${fake.substring(0, fake.length - 1)}1').exitCode, 1);
    });
  }

  test('lib·android·ios·tool에는 지정된 테스트 ID만 있다', () {
    final files = Process.runSync('git', [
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
    expect(files.exitCode, 0);

    final fullId = RegExp(r'ca-app-pub-\d+[~/]\d+');
    final publisherLiteral = RegExp(r'ca-app-pub-\d+');
    final foundFull = <String, List<String>>{};
    final nonTestPublisher = <String>[];

    for (final path in (files.stdout as String).split('\x00')) {
      if (path.isEmpty || !File(path).existsSync()) continue;
      final text = String.fromCharCodes(File(path).readAsBytesSync());
      final matches = fullId.allMatches(text).map((m) => m[0]!).toList();
      if (matches.isNotEmpty) foundFull[path] = matches;
      for (final m in publisherLiteral.allMatches(text)) {
        if (m[0] != 'ca-app-pub-3940256099942544') {
          nonTestPublisher.add(path);
        }
      }
    }

    expect(nonTestPublisher, isEmpty, reason: '테스트 게시자 외 ca-app-pub- 값이 존재합니다');
    expect(foundFull, {
      'lib/core/ads/ad_config.dart': [_googleTestAdaptiveBannerId],
      'android/app/build.gradle.kts': [_googleTestAppId],
      'ios/Flutter/Debug.xcconfig': [_iosTestAppId],
      'ios/Flutter/Profile.xcconfig': [_iosTestAppId],
    });
  });
}
