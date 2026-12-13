import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 위치 좌표가 운영자 서버로 가지 않게 지키는 테스트.
///
/// 개인위치정보를 단말기에서만 쓰고 운영자 시스템으로 보내지 않으면 위치기반서비스사업 신고 대상이
/// 아닙니다. 좌표를 읽는 곳과 보내는 곳이 늘어나면 이 테스트가 먼저 알려 줍니다.
void main() {
  final sources = {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))
        f.path.replaceAll('\\', '/'): f.readAsStringSync(),
  };

  test('기기 위치를 읽는 코드는 날씨 조회 파일 두 곳뿐이다', () {
    final readers = [
      for (final e in sources.entries)
        if (e.value.contains('getCoarseLocation') || e.value.contains("'geolocation'")) e.key,
    ];
    expect(
      readers,
      unorderedEquals(['lib/data/weather_fetcher_stub.dart', 'lib/data/weather_fetcher_web.dart']),
    );
  });

  test('앱(기기)과 웹에서 좌표를 받는 외부 주소는 날씨 API 하나뿐이다', () {
    final app = sources['lib/data/weather_fetcher_stub.dart']!;
    final hosts = RegExp(r"Uri\.https\(\s*'([^']+)'").allMatches(app).map((m) => m[1]).toSet();
    expect(hosts, {'api.open-meteo.com'});
    expect(app, isNot(contains('http://')));
    // 좌표는 약 1km 단위로 줄여서 보냅니다.
    expect(app, contains("'latitude': lat.toStringAsFixed(2)"));
    expect(app, contains("'longitude': lon.toStringAsFixed(2)"));

    final web = sources['lib/data/weather_fetcher_web.dart']!;
    final webHosts = RegExp(r'https://([A-Za-z0-9.-]+)').allMatches(web).map((m) => m[1]).toSet();
    expect(webHosts, {'api.open-meteo.com'});
    expect(web, isNot(contains('http://')));
    expect(web, contains('latitude=\${lat.toStringAsFixed(2)}'));
    expect(web, contains('longitude=\${lon.toStringAsFixed(2)}'));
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
  });

  test('운영자 서버용 코드에는 좌표도, 보내는 코드도 없다', () {
    final repo = sources['lib/data/remote_catalog_repository.dart']!;
    final code = repo.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');
    expect(code, isNot(contains('HttpClient')));
    expect(code, isNot(contains('http.')));
    expect(RegExp(r'\b(lat|lon|latitude|longitude)\b').hasMatch(code), isFalse);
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
}
