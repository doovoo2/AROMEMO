import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 위치 좌표가 운영자 서버로 가지 않고, 날씨 API 키·주소가 로그·충돌 보고로 새지 않게 지키는 테스트.
///
/// 개인위치정보를 단말기에서만 쓰고 운영자 시스템으로 보내지 않으면 위치기반서비스사업 신고 대상이
/// 아닙니다. 좌표를 읽는 곳과 보내는 곳이 늘어나면 이 테스트가 먼저 알려 줍니다.
void main() {
  final sources = {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))
        f.path.replaceAll('\\', '/'): f.readAsStringSync(),
  };

  test('기기 위치를 읽는 코드는 기기 날씨 조회 파일 하나뿐이다', () {
    final readers = [
      for (final e in sources.entries)
        if (e.value.contains('getCoarseLocation') || e.value.contains("'geolocation'")) e.key,
    ];
    expect(readers, ['lib/data/weather_fetcher_stub.dart']);
  });

  test('기기에서 좌표를 받는 외부 주소는 OpenWeather 하나뿐이고 웹은 날씨를 호출하지 않는다', () {
    final app = sources['lib/data/weather_fetcher_stub.dart']!;
    final hosts = RegExp(r"Uri\.https\(\s*'([^']+)'").allMatches(app).map((m) => m[1]).toSet();
    expect(hosts, {'api.openweathermap.org'});
    expect(app, isNot(contains('http://')));
    // 좌표는 약 1km 단위로 줄여서 보냅니다.
    expect(app, contains("'lat': lat.toStringAsFixed(2)"));
    expect(app, contains("'lon': lon.toStringAsFixed(2)"));

    final web = sources['lib/data/weather_fetcher_web.dart']!;
    expect(web, isNot(contains('https://')));
    expect(web, isNot(contains('http://')));
    expect(web, isNot(contains('geolocation')));
    expect(web, isNot(contains('fetch(')));
    expect(web, isNot(contains('_jsFetch')));
  });

  test('날씨 조회 파일 밖에서는 위도·경도를 어디로도 보내지 않는다', () {
    final offenders = <String>[];
    for (final e in sources.entries) {
      if (e.key.contains('weather_fetcher_')) continue;
      // 도시 목록(고정 좌표)과 날씨 조회를 부르는 곳은 좌표를 다루지만 보내지 않습니다.
      if (e.key.endsWith('weather_cities.dart')) continue;
      if (RegExp(r"'(latitude|longitude|lat|lon|lng)'\s*:").hasMatch(e.value)) offenders.add(e.key);
    }
    expect(offenders, isEmpty, reason: '좌표를 요청에 담는 코드가 새로 생겼습니다');
    expect(sources.containsKey('lib/core/remote_settings.dart'), isTrue);
  });

  test('날씨 조회 파일과 Remote Config 파일은 키·주소를 로그나 충돌 보고로 남기지 않는다', () {
    const guarded = [
      'lib/data/weather_fetcher_stub.dart',
      'lib/data/weather_fetcher_web.dart',
      'lib/core/remote_settings.dart',
    ];
    final logCall = RegExp(r'\blog\(');
    for (final path in guarded) {
      final code = sources[path]!;
      expect(code, isNot(contains('print(')), reason: '$path 에 print( 호출이 있습니다');
      expect(code, isNot(contains('debugPrint(')), reason: '$path 에 debugPrint( 호출이 있습니다');
      expect(logCall.hasMatch(code), isFalse, reason: '$path 에 log( 호출이 있습니다');
      expect(code, isNot(contains('recordError')), reason: '$path 에 recordError 가 있습니다');
      expect(
        code,
        isNot(contains('FirebaseCrashlytics')),
        reason: '$path 에 FirebaseCrashlytics 가 있습니다',
      );
    }
  });

  test('iOS 위치 조회는 사용 중 권한과 OS 주소 변환만 쓰고 좌표를 전송·기록하지 않는다', () {
    final swift = {
      for (final file in Directory('ios/Runner').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.swift')) file.path.replaceAll('\\', '/'): file.readAsStringSync(),
    };
    const locationFile = 'ios/Runner/WeatherLocation.swift';
    final weather = swift[locationFile]!;
    expect(weather, contains('requestWhenInUseAuthorization()'));
    expect(weather, contains('reverseGeocodeLocation('));
    final forbidden = RegExp(
      r'\b(print|debugPrint|dump|NSLog|os_log|Logger|OSLog|log|URLSession|URLRequest|'
      r'NSURLConnection|NWConnection|WebSocket|Analytics|Crashlytics|Firestore|'
      r'Firebase\w*|recordError|requestAlwaysAuthorization|requestTemporaryFullAccuracyAuthorization|'
      r'allowsBackgroundLocationUpdates)\b|https?://',
    );
    for (final entry in swift.entries) {
      final code = entry.value.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');
      expect(forbidden.firstMatch(code)?.group(0), isNull, reason: entry.key);
      if (entry.key == locationFile) {
        expect(
          RegExp(r'\b(FileManager|FileHandle|UserDefaults|write|appendToFile|UIPasteboard)\b')
              .hasMatch(code),
          isFalse,
        );
      } else {
        expect(
          RegExp(r'\b(CLLocation\w*|CLGeocoder|latitude|longitude|lat|lon)\b').hasMatch(code),
          isFalse,
          reason: entry.key,
        );
      }
    }
    final dart = sources['lib/data/weather_fetcher_stub.dart']!;
    for (final key in ['lat', 'lon']) {
      expect(dart, contains("'$key': double.parse($key.toStringAsFixed(2))"));
    }
  });

  test('Android 위치 조회는 좌표를 기록하거나 보내지 않는다', () {
    final kotlin = {
      for (final file in Directory(
        'android/app/src/main/kotlin',
      ).listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.kt')) file.path.replaceAll('\\', '/'): file.readAsStringSync(),
    };
    final forbidden = RegExp(
      r'\b(Log|println|print|Timber|HttpURLConnection|HttpsURLConnection|URL|OkHttpClient|Socket|'
      r'WebSocket|Firebase\w*|Crashlytics|Firestore|Analytics|recordException|'
      r'ACCESS_FINE_LOCATION|ACCESS_BACKGROUND_LOCATION)\b|https?://',
    );
    final readers = <String>[];
    for (final entry in kotlin.entries) {
      final code = entry.value
          .split('\n')
          .where((l) => !RegExp(r'^\s*(//|\*|/\*)').hasMatch(l))
          .join('\n');
      expect(forbidden.firstMatch(code)?.group(0), isNull, reason: entry.key);
      if (RegExp(r'\b(latitude|longitude)\b').hasMatch(code)) readers.add(entry.key);
    }
    expect(readers, ['android/app/src/main/kotlin/com/aromemo/app/MainActivity.kt']);
  });

  test('서버 함수는 위치 좌표 키를 쓰지 않는다', () {
    final files = Directory('functions/src').listSync(recursive: true).whereType<File>();
    expect(files, isNotEmpty);
    final coordinate = RegExp(r'\b(lat|lon|latitude|longitude|lng)\b', caseSensitive: false);
    final offenders = [
      for (final file in files)
        if (coordinate.hasMatch(file.readAsStringSync())) file.path,
    ];
    expect(offenders, isEmpty, reason: '서버 함수에 위치 좌표 키가 생겼습니다');
  });

  test('광고 코드에는 위치 좌표 키·키워드·콘텐츠 주소·연령 태그·로그·충돌 보고가 없다', () {
    final adFiles = {
      for (final e in sources.entries)
        if (e.key.startsWith('lib/core/ads/') ||
            e.key == 'lib/state/ads_controller.dart' ||
            e.key == 'lib/widgets/ad_banner.dart')
          e.key: e.value,
    };
    expect(adFiles.keys, contains('lib/core/ads/ad_config.dart'));
    expect(adFiles.keys, contains('lib/core/ads/ads_service_io.dart'));
    expect(adFiles.keys, contains('lib/state/ads_controller.dart'));
    expect(adFiles.keys, contains('lib/widgets/ad_banner.dart'));

    final coordKey = RegExp(r"'(latitude|longitude|lat|lon|lng)'\s*:");
    final logCall = RegExp(r'\blog\(');
    final under14Only = [
      RegExp(r'tagForUnderAgeOfConsent: under14 \? true : null'),
      RegExp(
        r'ageRestrictedTreatment: under14\s*\? gma\.AgeRestrictedTreatment\.child'
        r'\s*: gma\.AgeRestrictedTreatment\.unspecified',
      ),
    ];
    const forbidden = [
      'keywords',
      'contentUrl',
      'neighboringContentUrls',
      'customTargeting',
      'publisherProvidedId',
      'tagForChildDirectedTreatment',
      'tagForUnderAgeOfConsent',
      'ageRestrictedTreatment',
      'testDeviceIds',
      'print(',
      'debugPrint(',
      'recordError',
      'FirebaseCrashlytics',
      'CrashReporting',
    ];
    for (final entry in adFiles.entries) {
      final path = entry.key;
      // 연령 설정은 만 14세 미만이라고 답한 기기에만 붙입니다(12-15 결정). 그 밖의 연령 태그는 금지.
      var code = entry.value;
      if (path == 'lib/core/ads/ads_service_io.dart') {
        for (final allowed in under14Only) {
          expect(allowed.allMatches(code), hasLength(1), reason: '$path: ${allowed.pattern}');
          code = code.replaceFirst(allowed, '');
        }
      }
      expect(coordKey.hasMatch(code), isFalse, reason: '$path 에 좌표 키가 있습니다');
      expect(logCall.hasMatch(code), isFalse, reason: '$path 에 log( 호출이 있습니다');
      for (final token in forbidden) {
        expect(code, isNot(contains(token)), reason: '$path 에 금지 토큰($token)이 있습니다');
      }
    }
    expect(sources['lib/core/ads/ads_service_io.dart'], contains('const gma.AdRequest()'));
  });
}
