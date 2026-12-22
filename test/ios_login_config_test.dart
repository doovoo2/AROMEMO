import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/provider_keys.dart';

void main() {
  test('iOS Info.plist는 카카오·LINE URL 스킴과 최소 조회 스킴만 갖고 Google·네이버 값은 넣지 않는다', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();

    // 카카오 네이티브 앱 키는 ProviderKeys와 일치해야 한다.
    expect(plist, contains('<string>kakao${ProviderKeys.kakaoNativeAppKey}</string>'));
    expect(plist, contains('<string>line3rdp.\$(PRODUCT_BUNDLE_IDENTIFIER)</string>'));

    // LSApplicationQueriesSchemes는 카카오 로그인(kakaokompassauth)과 LINE(lineauth2)만 둔다.
    final queriesBlock = RegExp(
      r'<key>LSApplicationQueriesSchemes</key>\s*<array>([\s\S]*?)</array>',
    ).firstMatch(plist);
    expect(queriesBlock, isNotNull);
    final querySchemes = RegExp(r'<string>([^<]+)</string>')
        .allMatches(queriesBlock!.group(1)!)
        .map((m) => m.group(1)!)
        .toList();
    expect(querySchemes, ['kakaokompassauth', 'lineauth2']);

    // 늦게 온 로그인 복귀 URL(인증 코드 포함)을 Flutter가 화면 경로로 열지 않게 끈다.
    expect(plist, matches(RegExp(r'<key>FlutterDeepLinkingEnabled</key>\s*<false/>')));

    // Google 클라이언트 ID·리버스 스킴과 2차 대상(네이버) 키는 저장소 Info.plist에 두지 않는다.
    for (final forbidden in [
      'GIDClientID',
      'GIDServerClientID',
      'com.googleusercontent.apps.',
      '.apps.googleusercontent.com',
      'NidClientID',
      'NidClientSecret',
      'NidAppName',
      'NidUrlScheme',
      'naversearchapp',
      'naversearchthirdlogin',
    ]) {
      expect(plist, isNot(contains(forbidden)), reason: forbidden);
    }
  });

  test('iOS 카카오 로그인은 카카오톡에서 그냥 돌아온 것을 취소로 끝내는 클라이언트를 쓴다', () {
    // 동작은 kakao_talk_return_test.dart가 확인합니다. 빠지면 iPhone 로그인 화면이 잠깁니다.
    final backend = File('lib/core/auth/firebase_auth_backend.dart').readAsStringSync();
    expect(
      backend,
      matches(
        RegExp(
          r'platform == TargetPlatform\.iOS\s*'
          r'\? kakao_sdk\.UserApi\(authCodeClient: KakaoTalkReturnAuthCodeClient\(\)\)\s*'
          r': kakao_sdk\.UserApi\.instance',
        ),
      ),
    );
  });

  test('저장소 추적 파일에 Google OAuth 클라이언트 ID가 없고 GoogleService-Info.plist는 Git 제외다', () {
    expect(
      Process.runSync('git', [
        'check-ignore',
        '-q',
        'ios/Runner/GoogleService-Info.plist',
      ]).exitCode,
      0,
    );

    final tracked = Process.runSync('git', [
      'ls-files',
      '-z',
      '--cached',
      '--others',
      '--exclude-standard',
      '--',
      'lib',
      'ios/Runner',
      'ios/Flutter',
      'ios/Runner.xcodeproj',
    ]);
    expect(tracked.exitCode, 0);
    for (final path in (tracked.stdout as String).split('\x00')) {
      if (path.isEmpty || !File(path).existsSync()) continue;
      if (path == 'ios/Flutter/configure_google_signin.sh') continue;
      final text = String.fromCharCodes(File(path).readAsBytesSync());
      expect(text, isNot(contains('com.googleusercontent.apps.')), reason: path);
      expect(text, isNot(contains('.apps.googleusercontent.com')), reason: path);
    }

    // Runner.entitlements는 변경하지 않고 빈 keychain-access-groups 배열을 유지한다.
    final entitlements = File('ios/Runner/Runner.entitlements').readAsStringSync();
    expect(entitlements, matches(RegExp(r'<key>keychain-access-groups</key>\s*<array/>')));
  });

  test('Xcode 프로젝트에 GoogleSignInConfig.swift와 Configure Google Sign-In 단계가 등록돼 있다', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect(project, contains('/* GoogleSignInConfig.swift in Sources */,'));
    expect(project, contains('path = GoogleSignInConfig.swift;'));

    final runner = project.split('PBXNativeTarget "Runner" */;').last.split('buildRules').first;
    expect(runner, contains('/* Configure Google Sign-In */,'));

    final phase = project.split('/* Configure Google Sign-In */ = {').last.split('\n\t\t};').first;
    expect(phase, contains('alwaysOutOfDate = 1;'));
    expect(phase, contains('runOnlyForDeploymentPostprocessing = 0;'));
    expect(phase, contains('showEnvVarsInLog = 0;'));
    expect(phase, contains(r'"${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"'));
    expect(phase, contains('/Flutter/configure_google_signin.sh'));

    final appDelegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(appDelegate, contains('"isGoogleSignInConfigured"'));
    expect(appDelegate, contains('GoogleSignInConfig.isConfigured()'));
  });

  if (!Platform.isWindows) {
    test('Google Sign-In 빌드 스크립트는 Release 누락·오류를 막고 Debug는 Google만 비활성화하며 멱등적으로 주입한다', () {
      final root = Directory.systemTemp.createTempSync('aromemo_google_signin_');
      addTearDown(() => root.deleteSync(recursive: true));

      final builtPlist = File('${root.path}/Info.plist');
      final googlePlist = File('${root.path}/GoogleService-Info.plist');

      void resetBuiltPlist() {
        builtPlist.writeAsStringSync(File('ios/Runner/Info.plist').readAsStringSync());
      }

      const fakeClientId = '123456789012-fakeclientid0000.apps.googleusercontent.com';
      const fakeReversedId = 'com.googleusercontent.apps.123456789012-fakeclientid0000';

      void writeGooglePlist({
        String? clientId = fakeClientId,
        String? reversedId = fakeReversedId,
        String? bundleId = 'com.aromemo.app',
      }) {
        final entries = StringBuffer();
        if (clientId != null) {
          entries.writeln('\t<key>CLIENT_ID</key>');
          entries.writeln('\t<string>$clientId</string>');
        }
        if (reversedId != null) {
          entries.writeln('\t<key>REVERSED_CLIENT_ID</key>');
          entries.writeln('\t<string>$reversedId</string>');
        }
        if (bundleId != null) {
          entries.writeln('\t<key>BUNDLE_ID</key>');
          entries.writeln('\t<string>$bundleId</string>');
        }
        googlePlist.writeAsStringSync(
          '<?xml version="1.0" encoding="UTF-8"?>\n'
          '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" '
          '"http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
          '<plist version="1.0">\n<dict>\n$entries</dict>\n</plist>\n',
        );
      }

      ProcessResult runScript(
        String configuration, {
        String? googlePath,
        String expectedBundleId = 'com.aromemo.app',
      }) => Process.runSync(
        '/bin/bash',
        ['ios/Flutter/configure_google_signin.sh'],
        environment: {
          'CONFIGURATION': configuration,
          'GOOGLE_SERVICE_INFO_PLIST': googlePath ?? googlePlist.path,
          'BUILT_INFO_PLIST': builtPlist.path,
          'EXPECTED_BUNDLE_ID': expectedBundleId,
        },
      );

      // 1) GoogleService-Info.plist 파일이 없을 때: Release는 실패, Debug·Profile은 성공(Google 미주입)
      resetBuiltPlist();
      final missingRelease = runScript('Release', googlePath: '${root.path}/missing.plist');
      expect(missingRelease.exitCode, 1);
      expect(missingRelease.stderr, contains('error:'));
      expect(missingRelease.stderr, contains('Missing GoogleService-Info.plist'));

      for (final mode in ['Debug', 'Profile']) {
        resetBuiltPlist();
        final res = runScript(mode, googlePath: '${root.path}/missing.plist');
        expect(res.exitCode, 0, reason: mode);
        final content = builtPlist.readAsStringSync();
        expect(content, isNot(contains('GIDClientID')));
        expect(content, isNot(contains('com.aromemo.google-signin')));
        expect(content, contains('kakao${ProviderKeys.kakaoNativeAppKey}'));
        expect(content, contains('line3rdp.'));
      }

      // 2) 잘못된 값·불일치: Release는 차단하고 비밀값을 오류 출력에 남기지 않는다.
      final badCases = <({String name, String? clientId, String? reversedId, String? bundleId})>[
        (
          name: 'missing CLIENT_ID',
          clientId: null,
          reversedId: fakeReversedId,
          bundleId: 'com.aromemo.app',
        ),
        (
          name: 'missing REVERSED_CLIENT_ID',
          clientId: fakeClientId,
          reversedId: null,
          bundleId: 'com.aromemo.app',
        ),
        (
          name: 'invalid CLIENT_ID',
          clientId: 'bad-client-id',
          reversedId: fakeReversedId,
          bundleId: 'com.aromemo.app',
        ),
        (
          name: 'invalid REVERSED_CLIENT_ID',
          clientId: fakeClientId,
          reversedId: 'bad-reversed',
          bundleId: 'com.aromemo.app',
        ),
        (
          name: 'mismatched REVERSED_CLIENT_ID',
          clientId: fakeClientId,
          reversedId: 'com.googleusercontent.apps.999999999999-other',
          bundleId: 'com.aromemo.app',
        ),
        (
          name: 'mismatched BUNDLE_ID',
          clientId: fakeClientId,
          reversedId: fakeReversedId,
          bundleId: 'com.other.app',
        ),
      ];
      for (final bad in badCases) {
        resetBuiltPlist();
        writeGooglePlist(
          clientId: bad.clientId,
          reversedId: bad.reversedId,
          bundleId: bad.bundleId,
        );
        final res = runScript('Release');
        expect(res.exitCode, 1, reason: bad.name);
        expect(res.stderr, contains('error:'), reason: bad.name);
        if (bad.clientId != null) {
          expect(res.stderr, isNot(contains(bad.clientId!)), reason: bad.name);
        }
        if (bad.reversedId != null) {
          expect(res.stderr, isNot(contains(bad.reversedId!)), reason: bad.name);
        }
      }

      // 3) 정상 주입 + 2회 실행 멱등성 + 이후 Debug에서 파일 누락 시 이전 주입값 제거
      resetBuiltPlist();
      writeGooglePlist();
      expect(runScript('Release').exitCode, 0);
      expect(runScript('Release').exitCode, 0);
      final injected = builtPlist.readAsStringSync();
      expect(injected, contains('<key>GIDClientID</key>'));
      expect(injected, contains('<string>$fakeClientId</string>'));
      expect(injected, contains('<string>$fakeReversedId</string>'));
      expect('com.aromemo.google-signin'.allMatches(injected).length, 1);
      expect(injected, contains('kakao${ProviderKeys.kakaoNativeAppKey}'));
      expect(injected, contains('line3rdp.'));

      // 이전 빌드 산출물에 값이 남아 있어도 Debug에서 파일이 없으면 깨끗이 제거한다.
      final debugCleaned = runScript('Debug', googlePath: '${root.path}/missing.plist');
      expect(debugCleaned.exitCode, 0);
      final cleaned = builtPlist.readAsStringSync();
      expect(cleaned, isNot(contains('GIDClientID')));
      expect(cleaned, isNot(contains(fakeClientId)));
      expect(cleaned, isNot(contains(fakeReversedId)));
      expect(cleaned, isNot(contains('com.aromemo.google-signin')));
      expect(cleaned, contains('kakao${ProviderKeys.kakaoNativeAppKey}'));
      expect(cleaned, contains('line3rdp.'));
    });
  }
}
