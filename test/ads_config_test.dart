import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/ads/ad_config.dart';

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

  test('lib·android·tool에 테스트 ID 외 ca-app-pub- 값이 없고 상수는 Dart·Gradle 각 한곳뿐이다', () {
    final files = Process.runSync('git', [
      'ls-files',
      '--cached',
      '--others',
      '--exclude-standard',
      '--',
      'lib',
      'android',
      'tool',
    ]);
    expect(files.exitCode, 0);

    final fullId = RegExp(r'ca-app-pub-\d+[~/]\d+');
    final publisherLiteral = RegExp(r'ca-app-pub-\d+');
    final foundFull = <String, List<String>>{};
    final nonTestPublisher = <String>[];

    for (final path in (files.stdout as String).split(RegExp(r'\r?\n'))) {
      if (path.isEmpty || !File(path).existsSync()) continue;
      final text = String.fromCharCodes(File(path).readAsBytesSync());
      final matches = fullId.allMatches(text).map((m) => m[0]!).toList();
      if (matches.isNotEmpty) foundFull[path] = matches;
      for (final m in publisherLiteral.allMatches(text)) {
        if (m[0] != 'ca-app-pub-3940256099942544') {
          nonTestPublisher.add('$path: ${m[0]}');
        }
      }
    }

    expect(nonTestPublisher, isEmpty, reason: '테스트 게시자 외 ca-app-pub- 값이 존재합니다');
    expect(foundFull, {
      'lib/core/ads/ad_config.dart': [_googleTestAdaptiveBannerId],
      'android/app/build.gradle.kts': [_googleTestAppId],
    });
  });
}
