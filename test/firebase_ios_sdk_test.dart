import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// pub은 각 플러그인의 Package.swift에 선언된 네이티브 SDK 제약을 검사하지 않는다.
// 설치된 FlutterFire가 사용하는 두 형식(고정 버전과 최소 버전)을 직접 대조한다.
typedef _Requirement = ({bool exact, String version});

_Requirement _requirement(String name, String path) {
  final swift = File('$path/ios/$name/Package.swift').readAsStringSync();
  final dependency = RegExp(
    r'\.package\(\s*url:\s*"https://github\.com/firebase/firebase-ios-sdk(?:\.git)?",'
    r'\s*(exact|from):\s*(?:"(\d+\.\d+\.\d+)"|firebaseSdkVersion)\s*\)',
  ).firstMatch(swift);
  if (dependency == null) fail('$name의 Firebase iOS SDK 선언을 확인해 주세요.');
  final version =
      dependency[2] ??
      RegExp(r'let firebaseSdkVersion:\s*Version\s*=\s*"(\d+\.\d+\.\d+)"').firstMatch(swift)?[1];
  if (version == null) fail('$name의 Firebase iOS SDK 버전을 읽을 수 없습니다.');
  return (exact: dependency[1] == 'exact', version: version);
}

bool _accepts(_Requirement requirement, String pin) {
  if (requirement.exact) return requirement.version == pin;
  // SwiftPM의 from은 같은 주 버전 안에서 최소 버전 이상을 허용한다.
  final min = requirement.version.split('.').map(int.parse).toList();
  final sdk = pin.split('.').map(int.parse).toList();
  return sdk[0] == min[0] && (sdk[1] > min[1] || (sdk[1] == min[1] && sdk[2] >= min[2]));
}

void main() {
  test('모든 FlutterFire 플러그인이 firebase_core의 iOS SDK 버전을 허용한다', () {
    final config = jsonDecode(File('.flutter-plugins-dependencies').readAsStringSync());
    final ios = config['plugins']['ios'] as List;
    final requirements = <String, _Requirement>{};
    for (final plugin in ios) {
      final name = plugin['name'] as String;
      if (name.startsWith('firebase_') || name == 'cloud_functions') {
        requirements[name] = _requirement(name, plugin['path'] as String);
      }
    }
    final core = requirements['firebase_core'];
    if (core == null) fail('iOS 플러그인 목록에 firebase_core가 없습니다.');
    expect(core.exact, isTrue, reason: 'firebase_core의 고정 버전 선언을 확인해 주세요.');
    for (final entry in requirements.entries) {
      final constraint = entry.value;
      expect(
        _accepts(constraint, core.version),
        isTrue,
        reason:
            'firebase_core가 고정한 iOS SDK ${core.version}은 '
            '${entry.key}의 요구 조건(${constraint.version} ${constraint.exact ? '고정' : '이상'})과 맞지 않습니다.',
      );
    }
  });
}
