import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// iOS 권한 설명(3개 언어)과 개인정보 선언 파일이 Xcode 프로젝트에 빠짐없이 들어 있는지 확인합니다.
/// 실제 빌드와 권한 창은 Mac에서 다시 확인합니다.
void main() {
  const runner = 'ios/Runner';
  const required = [
    'NSCameraUsageDescription',
    'NSPhotoLibraryUsageDescription',
    'NSPhotoLibraryAddUsageDescription',
    'NSLocationWhenInUseUsageDescription',
  ];
  final hangul = RegExp(r'[가-힣]');

  Map<String, String> readStrings(String lang) {
    final text = File('$runner/$lang.lproj/InfoPlist.strings').readAsStringSync();
    final entries = <String, String>{};
    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('/*')) continue;
      final match = RegExp(r'^"(\w+)" = "((?:[^"\\]|\\.)*)";$').firstMatch(trimmed);
      expect(match, isNotNull, reason: '$lang 줄 형식: $trimmed');
      entries[match!.group(1)!] = match.group(2)!;
    }
    return entries;
  }

  test('Info.plist에 권한 설명 기본 문구(영어), 대략적 위치 기본값, 지원 언어가 있다', () {
    final plist = File('$runner/Info.plist').readAsStringSync();
    for (final key in required) {
      final match = RegExp('<key>$key</key>\\s*<string>([^<]+)</string>').firstMatch(plist);
      expect(match, isNotNull, reason: key);
      expect(hangul.hasMatch(match!.group(1)!), isFalse, reason: '$key 기본 문구는 영어');
    }
    expect(
      RegExp(r'<key>NSLocationDefaultAccuracyReduced</key>\s*<true/>').hasMatch(plist),
      isTrue,
    );
    // 정확한 위치를 따로 요청하지 않는다(Android도 대략적 위치만 씀).
    expect(plist.contains('NSLocationTemporaryUsageDescriptionDictionary'), isFalse);
    expect(plist.contains('NSLocationAlwaysAndWhenInUseUsageDescription'), isFalse);
    final langs = RegExp(r'<key>CFBundleLocalizations</key>\s*<array>([\s\S]*?)</array>')
        .firstMatch(plist);
    expect(langs, isNotNull);
    for (final lang in ['en', 'ko', 'ja']) {
      expect(langs!.group(1), contains('<string>$lang</string>'));
    }
  });

  test('3개 언어 권한 설명의 키가 같고, 영어·일본어에 한국어가 섞이지 않는다', () {
    final en = readStrings('en');
    final ko = readStrings('ko');
    final ja = readStrings('ja');
    expect(en.keys.toSet(), containsAll(required));
    // 광고 없이 출시하므로 추적 허용 문구를 남기지 않는다. 광고를 넣을 때 Info.plist와 함께 다시 넣는다.
    expect(en.keys, isNot(contains('NSUserTrackingUsageDescription')));
    expect(ko.keys.toSet(), en.keys.toSet());
    expect(ja.keys.toSet(), en.keys.toSet());
    for (final value in [...en.values, ...ja.values]) {
      expect(hangul.hasMatch(value), isFalse, reason: value);
    }
    for (final value in ko.values) {
      expect(hangul.hasMatch(value), isTrue, reason: value);
    }
    // 위치 설명은 운영자 서버로 보내지 않는다는 원칙과 맞아야 한다.
    expect(ko['NSLocationWhenInUseUsageDescription'], contains('운영자 서버로 보내지 않아요'));
    expect(en['NSLocationWhenInUseUsageDescription'], contains('never sent to our servers'));
  });

  test('Xcode 프로젝트가 권한 설명과 개인정보 선언을 리소스로 포함하고 ID가 겹치지 않는다', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    final ids = RegExp(
      r'^\t\t([0-9A-F]{24}) /\*',
      multiLine: true,
    ).allMatches(project).map((m) => m.group(1)!).toList();
    expect(ids.toSet().length, ids.length, reason: '같은 ID로 두 항목을 정의하면 Xcode가 프로젝트를 열지 못함');
    expect(project, contains('/* InfoPlist.strings in Resources */,'));
    expect(project, contains('/* PrivacyInfo.xcprivacy in Resources */,'));
    for (final lang in ['en', 'ko', 'ja']) {
      expect(project, contains('path = $lang.lproj/InfoPlist.strings;'));
    }
    final regions = RegExp(r'knownRegions = \(([\s\S]*?)\);').firstMatch(project)!.group(1)!;
    expect(regions, allOf(contains('ko,'), contains('ja,'), contains('en,')));
    expect(project.split('{').length, project.split('}').length);
  });

  test('앱 개인정보 선언은 추적하지 않고, 정확한 위치나 사용자 콘텐츠를 수집한다고 적지 않는다', () {
    final manifest = File('$runner/PrivacyInfo.xcprivacy').readAsStringSync();
    expect(RegExp(r'<key>NSPrivacyTracking</key>\s*<false/>').hasMatch(manifest), isTrue);
    expect(manifest, contains('NSPrivacyCollectedDataTypeCoarseLocation'));
    expect(manifest.contains('NSPrivacyCollectedDataTypePreciseLocation'), isFalse);
    expect(manifest.contains('NSPrivacyCollectedDataTypePhotosorVideos'), isFalse);
    expect(manifest.contains('NSPrivacyCollectedDataTypeOtherUserContent'), isFalse);
  });
}
