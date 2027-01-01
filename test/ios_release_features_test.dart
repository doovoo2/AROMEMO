import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/firebase_auth_backend.dart';

/// 결제나 Apple 로그인, 나이대 권한이 빠진 iPhone 출시 빌드가 심사에 올라가지 않게 막는 장치를 확인합니다.
void main() {
  const script = 'ios/Flutter/validate_release_features.sh';

  test('Runner 빌드가 컴파일 전에 출시 기능 검사를 실행한다', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    final runner = project.split('PBXNativeTarget "Runner" */;').last.split('buildRules').first;
    final check = runner.indexOf('/* Validate Release Features */,');
    expect(check, greaterThan(0));
    expect(check, lessThan(runner.indexOf('/* Run Script */,')));
    final phase = project.split('/* Validate Release Features */ = {').last.split('\n\t\t};').first;
    expect(phase, contains('alwaysOutOfDate = 1;'));
    expect(phase, contains('runOnlyForDeploymentPostprocessing = 0;'));
    expect(phase, contains('/Flutter/validate_release_features.sh'));
    // Mac에서 실행하므로 줄 끝에 CR이 있으면 안 된다.
    expect(File(script).readAsStringSync(), isNot(contains('\r')));
  });

  test('Apple 로그인은 권한과 앱 코드가 함께 켜지거나 함께 꺼져 있다', () {
    final entitled = File('ios/Runner/Runner.entitlements')
        .readAsStringSync()
        .contains('<key>com.apple.developer.applesignin</key>');
    expect(
      entitled,
      FirebaseAuthBackend.appleSignInReady,
      reason: '한쪽만 켜면 단추가 안 되거나 출시 빌드 검사가 헛돕니다',
    );
    // 출시 빌드 검사(bash)가 찾는 줄이 그대로 있는지 봅니다.
    expect(
      File('lib/core/auth/firebase_auth_backend.dart').readAsStringSync(),
      contains('appleSignInReady = ${FirebaseAuthBackend.appleSignInReady};'),
    );
  });

  if (!Platform.isWindows) {
    test('출시 빌드만 결제 키와 Apple 로그인을 검사하고 키는 찍지 않는다', () {
      final root = Directory.systemTemp.createTempSync('aromemo_release_');
      addTearDown(() => root.deleteSync(recursive: true));
      final entitlements = File('${root.path}/ios/Runner/Runner.entitlements')
        ..createSync(recursive: true);
      final backend = File('${root.path}/lib/core/auth/firebase_auth_backend.dart')
        ..createSync(recursive: true);

      String defines(String? key) => [
        'FLUTTER_VERSION=3.50.1',
        if (key != null) 'AROMEMO_RC_KEY=$key',
      ].map((v) => base64.encode(utf8.encode(v))).join(',');
      ProcessResult check({
        String mode = 'Release',
        String id = 'com.aromemo.app',
        String? key = 'appl_fake',
      }) => Process.runSync(
        '/bin/bash',
        [script],
        environment: {
          'CONFIGURATION': mode,
          'PRODUCT_BUNDLE_IDENTIFIER': id,
          'SRCROOT': '${root.path}/ios',
          'CODE_SIGN_ENTITLEMENTS': 'Runner/Runner.entitlements',
          'DART_DEFINES': defines(key),
        },
      );

      entitlements.writeAsStringSync('<dict/>');
      backend.writeAsStringSync('static const appleSignInReady = false;');
      expect(check(mode: 'Debug', key: null).exitCode, 0);
      expect(check(mode: 'Profile', key: null).exitCode, 0);
      expect(check(id: 'io.example.device01', key: null).exitCode, 0);
      final nothing = check(key: null);
      expect(nothing.exitCode, 1);
      expect(
        nothing.stderr,
        allOf(contains('billing'), contains('applesignin'), contains('declared-age-range')),
      );

      const apple = '<key>com.apple.developer.applesignin</key>';
      entitlements.writeAsStringSync('$apple<key>com.apple.developer.declared-age-range</key>');
      expect(check().exitCode, 1, reason: '앱 코드에서 아직 꺼져 있음');
      backend.writeAsStringSync('static const appleSignInReady = true;');
      entitlements.writeAsStringSync(apple);
      expect(check().exitCode, 1, reason: '나이대 권한이 빠짐');
      entitlements.writeAsStringSync('$apple<key>com.apple.developer.declared-age-range</key>');
      expect(check().exitCode, 0);
      expect(check(key: 'appl_').exitCode, 1);
      for (final key in ['goog_fake', 'test_fake', 'sk_fake']) {
        final result = check(key: key);
        expect(result.exitCode, 1, reason: key);
        expect(result.stderr, isNot(contains(key)), reason: key);
      }
    });
  }
}
