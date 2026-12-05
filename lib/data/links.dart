import '../core/i18n.dart';
import 'models.dart';

class ExternalLink {
  const ExternalLink({required this.name, required this.uri, required this.caption});

  final String name;
  final Uri uri;
  final String caption;
}

/// 국내 판매처 검색 링크(롯데ON·바이슈코 형식은 2026-12-01 사이트에서 확인).
/// 실제 서비스에서는 상품별 제휴 링크로 교체합니다.
List<ExternalLink> shopLinksFor(Perfume p) {
  final q = p.koQuery;
  return [
    ExternalLink(
      name: tr('쿠팡', 'Coupang'),
      uri: Uri.https('www.coupang.com', '/np/search', {'q': q}),
      caption: tr('제휴(쿠팡 파트너스) 예정', 'Affiliate (Coupang Partners) planned'),
    ),
    ExternalLink(
      name: tr('네이버 쇼핑', 'Naver Shopping'),
      uri: Uri.https('search.shopping.naver.com', '/search/all', {'query': q}),
      caption: tr('가격 비교', 'Price comparison'),
    ),
    ExternalLink(
      name: tr('롯데ON', 'Lotte ON'),
      uri: Uri.https('www.lotteon.com', '/csearch/search/search', {
        'render': 'search',
        'platform': 'pc',
        'q': q,
        'mallId': '1',
      }),
      caption: tr('백화점 정품', 'Department store genuine'),
    ),
    ExternalLink(
      name: tr('바이슈코', 'Bysuco'),
      uri: Uri.https('www.bysuco.com', '/product', {'keyword': q}),
      caption: tr('해외직구', 'Overseas direct'),
    ),
  ];
}

/// 외부 평점 사이트는 라이선스를 받기 전까지 링크만 겁니다(콘텐츠 복제 없음).
/// 프로토타입이라 검색 결과로 연결하며, 실제 서비스는 향수별 정확한 URL을 DB에 둡니다.
List<ExternalLink> ratingLinksFor(Perfume p) => [
  ExternalLink(
    name: 'Fragrantica',
    uri: Uri.https('www.google.com', '/search', {'q': 'site:fragrantica.com ${p.enQuery}'}),
    caption: tr('평점·리뷰 보러 가기', 'See ratings · reviews'),
  ),
  ExternalLink(
    name: 'Parfumo',
    uri: Uri.https('www.google.com', '/search', {'q': 'site:parfumo.com ${p.enQuery}'}),
    caption: tr('평점·리뷰 보러 가기', 'See ratings · reviews'),
  ),
];
