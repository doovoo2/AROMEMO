import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/links.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';

/// 브랜드 이름 통일과 리뷰·평점 사이트 검색어(12-17 사용자 요청).
void main() {
  test('같은 브랜드는 한글 이름이 하나다', () {
    final names = <String, Set<String>>{};
    for (final p in sampleCatalog) {
      names.putIfAbsent(p.brand.toLowerCase(), () => {}).add(p.brandKo);
    }
    names.removeWhere((_, ko) => ko.length == 1);
    expect(names, isEmpty);
  });

  test('BDK는 "BDK 퍼퓸"으로 보이고 "비디케이"로 찾아도 모두 나온다', () {
    final bdk = sampleCatalog.where((p) => p.brand == 'BDK Parfums').toList();
    expect(bdk, hasLength(11));
    for (final p in bdk) {
      expect(p.brandKo, 'BDK 퍼퓸');
      expect(p.matches('비디케이') && p.matches('bdk 퍼퓸'), isTrue, reason: p.id);
    }
  });

  test('킬리안은 리뷰·평점 사이트 세 곳 모두 "Kilian"으로 검색한다', () {
    final kilian = sampleCatalog.where((p) => p.brandKo == '킬리안').toList();
    expect(kilian, hasLength(18));
    for (final p in kilian) {
      final links = ratingLinksFor(p);
      expect(links, hasLength(3));
      for (final link in links) {
        expect(link.uri.queryParameters.values, contains('Kilian ${p.name}'), reason: link.name);
      }
    }
  });

  test('Parfumo는 작은따옴표가 깨지는 중간 주소를 거치지 않고, 다른 브랜드 검색어는 그대로다', () {
    final aventus = sampleCatalog.firstWhere((p) => p.id == 'creed_aventus');
    final parfumo = ratingLinksFor(aventus).firstWhere((l) => l.name == 'Parfumo').uri;
    expect(parfumo.path, '/s_perfumes_x.php');
    expect(parfumo.queryParameters['filter'], 'Creed Aventus');
  });
}
