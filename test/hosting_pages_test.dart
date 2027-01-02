import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/legal_links.dart';

/// Firebase Hosting 정적 안내 페이지(개인정보처리방침·이용약관·계정 삭제 안내) 검증 테스트.
void main() {
  const publicRoot = 'hosting/public';
  const langs = ['ko', 'en', 'ja'];
  const docSlugs = ['privacy', 'terms', 'delete-account'];
  // 운영자 정보(12-14 사용자 확정). 운영자 이름은 법적 표기라 영어·일본어 쪽에도 한글 그대로 씁니다.
  const operatorName = '최윤석';
  const operatorEmail = 'youni-4ever@hanmail.net';
  const effectiveDates = {'ko': '2026년 12월 16일', 'en': 'December 16, 2026', 'ja': '2026年12月16日'};
  // 이용약관은 12-17에 'PRO 종료 후 컬렉션' 항목을 더해 시행일이 다릅니다.
  const termsDates = {'ko': '2026년 12월 17일', 'en': 'December 17, 2026', 'ja': '2026年12月17日'};

  final expectedHtmlPaths = <String>[
    '$publicRoot/index.html',
    for (final lang in langs) '$publicRoot/$lang/index.html',
    for (final lang in langs)
      for (final slug in docSlugs) '$publicRoot/$lang/$slug/index.html',
  ];
  const sellerPage = '$publicRoot/ja/tokushoho/index.html';

  File? resolveInternalTarget(String rawUrl) {
    final cleaned = rawUrl.split('#').first.split('?').first;
    if (cleaned.isEmpty || cleaned == '/') {
      return File('$publicRoot/index.html');
    }
    if (!cleaned.startsWith('/')) return null;
    final trimmed = cleaned.endsWith('/')
        ? cleaned.substring(1, cleaned.length - 1)
        : cleaned.substring(1);
    final direct = File('$publicRoot/$trimmed');
    if (direct.existsSync()) return direct;
    final dirIndex = File('$publicRoot/$trimmed/index.html');
    if (dirIndex.existsSync()) return dirIndex;
    return null;
  }

  test('app-ads.txt는 사이트 루트에 BOM 없이 AdMob 한 줄만 담는다', () {
    final bytes = File('$publicRoot/app-ads.txt').readAsBytesSync();
    expect(
      ascii.decode(bytes),
      matches(RegExp(r'^google\.com, pub-\d{16}, DIRECT, f08c47fec0942fa0\n$')),
    );
    expect(ascii.decode(bytes), isNot(contains('3940256099942544'))); // Google 테스트 ID
  });

  test('루트 1쪽 + 언어 목차 3쪽 + 문서 9쪽이 모두 존재하고 <html lang>이 정확하다', () {
    for (final path in expectedHtmlPaths) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: '필수 HTML 파일이 없습니다: $path');
      final html = file.readAsStringSync();
      final match = RegExp(r'<html\s+lang="([^"]+)"').firstMatch(html);
      expect(match, isNotNull, reason: '<html lang> 속성이 없습니다: $path');
      final expectedLang = path == '$publicRoot/index.html'
          ? 'en'
          : path.split('/')[2]; // hosting/public/<lang>/...
      expect(match![1], expectedLang, reason: '<html lang> 불일치: $path');
    }
  });

  test('영어·일본어 쪽에는 한글 음절·자모가 없다(운영자 이름 제외)', () {
    final hangul = RegExp(r'[\uAC00-\uD7A3\u1100-\u11FF\u3130-\u318F]');
    final placeholderPattern = RegExp(operatorName);
    for (final lang in ['en', 'ja']) {
      final paths = [
        '$publicRoot/$lang/index.html',
        for (final slug in docSlugs) '$publicRoot/$lang/$slug/index.html',
      ];
      for (final path in paths) {
        final content = File(path).readAsStringSync().replaceAll(placeholderPattern, '');
        final matches = hangul.allMatches(content).map((m) => m[0]).toList();
        expect(matches, isEmpty, reason: '$path 에 한글이 섞여 있습니다: $matches');
      }
    }
  });

  test('모든 쪽에 다른 언어 전환 링크가 있고 내부 링크·자산 경로가 실제 파일을 가리킨다', () {
    final attrRef = RegExp(r'''(?:href|src)="([^"]+)"''');

    // 루트에는 세 언어 목차 링크가 있어야 함(JS가 꺼져 있어도 선택 가능).
    final rootHtml = File('$publicRoot/index.html').readAsStringSync();
    for (final lang in langs) {
      expect(rootHtml, contains('href="/$lang/"'));
    }

    for (final path in expectedHtmlPaths) {
      final html = File(path).readAsStringSync();

      // 언어 목차·문서 페이지에는 서로 다른 언어 전환 링크가 모두 있어야 함.
      if (path != '$publicRoot/index.html') {
        final parts = path.split('/');
        final slug = parts.length == 5 ? parts[3] : null;
        for (final targetLang in langs) {
          final expectedHref = slug == null ? '/$targetLang/' : '/$targetLang/$slug';
          expect(html, contains('href="$expectedHref"'), reason: '$path 에 $expectedHref 링크가 없습니다');
        }
      }

      for (final m in attrRef.allMatches(html)) {
        final url = m[1]!;
        if (url.startsWith('http://') ||
            url.startsWith('https://') ||
            url.startsWith('mailto:') ||
            url.startsWith('#')) {
          continue;
        }
        final resolved = resolveInternalTarget(url);
        expect(resolved, isNotNull, reason: '$path 의 내부 링크가 깨졌습니다: $url');
      }
    }

    // assets/ 아래 파일이 모두 최소 한 곳 이상에서 참조되어 쓰지 않는 파일이 없는지 확인.
    final allHtml = [for (final p in expectedHtmlPaths) File(p).readAsStringSync()].join('\n');
    final assetFiles = Directory('$publicRoot/assets').listSync().whereType<File>();
    for (final asset in assetFiles) {
      final name = asset.uri.pathSegments.last;
      expect(allHtml, contains('/assets/$name'), reason: '쓰지 않는 자산 파일이 있습니다: $name');
    }
  });

  test('외부 스크립트·인라인 스크립트·외부 글꼴·쿠키 코드·추적 키워드가 없다', () {
    final allFiles = Directory(publicRoot)
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (f) => f.path.endsWith('.html') || f.path.endsWith('.css') || f.path.endsWith('.js'),
        );

    final externalScript = RegExp(r'''<script[^>]+src=["'](?:https?:)?//''', caseSensitive: false);
    final inlineScriptBody = RegExp(
      r'<script(?![^>]*\bsrc=)[^>]*>[\s\S]*?</script>',
      caseSensitive: false,
    );
    final forbiddenPatterns = <String, RegExp>{
      '외부 글꼴': RegExp(
        r'fonts\.googleapis\.com|fonts\.gstatic\.com|use\.typekit\.net|@font-face|@import\s+url',
        caseSensitive: false,
      ),
      '쿠키 설정 코드': RegExp(r'document\.cookie|Set-Cookie', caseSensitive: false),
      '추적·분석 키워드': RegExp(
        r'googletagmanager|google-analytics|\bgtag\b|analytics\.js|fbevents|doubleclick|clarity\.ms|hotjar|mixpanel|amplitude|\bsentry\b',
        caseSensitive: false,
      ),
    };

    for (final file in allFiles) {
      final text = file.readAsStringSync();
      expect(externalScript.hasMatch(text), isFalse, reason: '${file.path} 에 외부 <script src> 존재');
      expect(inlineScriptBody.hasMatch(text), isFalse, reason: '${file.path} 에 인라인 <script> 존재');
      for (final entry in forbiddenPatterns.entries) {
        expect(
          entry.value.hasMatch(text),
          isFalse,
          reason: '${file.path} 에 금지 항목(${entry.key})이 포함되어 있습니다',
        );
      }
    }
  });

  test('자리 표시가 남지 않고 모든 문서 페이지에 운영자 이름·이메일·시행일이 있다', () {
    final placeholder = RegExp(r'\{\{[^}]*\}\}');
    for (final path in expectedHtmlPaths) {
      final text = File(path).readAsStringSync();
      expect(placeholder.hasMatch(text), isFalse, reason: '$path 에 채우지 않은 자리 표시가 있습니다');
      // 9개 문서 페이지에는 운영자 이름·이메일·언어별 시행일이 모두 있어야 함.
      final parts = path.split('/');
      if (parts.length == 5) {
        expect(text, contains(operatorName), reason: path);
        expect(text, contains('mailto:$operatorEmail'), reason: path);
        final dates = parts[3] == 'terms' ? termsDates : effectiveDates;
        expect(text, contains(dates[parts[2]]!), reason: path);
      }
    }
  });

  test('개인정보처리방침에 언어별 필수 항목 제목이 모두 포함된다', () {
    final requiredHeadings = <String, List<String>>{
      'ko': [
        '처리 목적, 처리 항목 및 보유·이용 기간',
        '위치정보 및 사진의 처리',
        '제3자 제공 및 판매',
        '처리의 위탁',
        '국외 이전',
        '파기 절차 및 방법',
        '정보주체의 권리',
        '안전성 확보 조치',
        '만 14세 미만',
        '자동 수집 장치',
        '개인정보 보호책임자',
        '권익침해에 대한 구제 방법',
        '변경 및 시행일',
      ],
      'ja': [
        '取得する情報',
        '利用目的',
        '位置情報および写真について',
        '第三者提供および販売について',
        '業務委託について',
        '外国にある第三者への提供',
        '14歳未満の利用者について',
        'Cookie・広告識別子について',
        '外部送信について',
        '個人情報の消去手続きおよび方法',
        '安全管理措置',
        '開示等の請求窓口',
        '苦情・相談窓口',
        '変更および施行日',
      ],
      'en': [
        'Information Processed, Purposes, and Retention',
        'Location Data and Photos',
        'Disclosure to Third Parties, Sale, and Service Providers',
        'International Data Transfers',
        'Data Deletion Procedures',
        'Your Rights and How to Exercise Them',
        'Security Measures',
        'Users Under Age 14',
        'Cookies and Automated Tracking',
        'Operator and Privacy Contact',
        'Changes and Effective Date',
      ],
    };

    for (final entry in requiredHeadings.entries) {
      final html = File('$publicRoot/${entry.key}/privacy/index.html').readAsStringSync();
      final headings = RegExp(
        r'<h2[^>]*>(.*?)</h2>',
        dotAll: true,
      ).allMatches(html).map((m) => m[1]!).toList();
      for (final required in entry.value) {
        expect(
          headings.any((h) => h.contains(required)),
          isTrue,
          reason: '${entry.key}/privacy 에 필수 제목 "$required" 이 없습니다',
        );
      }
    }

    // 영어 개인정보처리방침은 특정 국가 법(GDPR·CCPA) 준수를 단정하지 않는다.
    final enPrivacy = File('$publicRoot/en/privacy/index.html').readAsStringSync();
    expect(RegExp(r'\b(GDPR|CCPA|CPRA)\b', caseSensitive: false).hasMatch(enPrivacy), isFalse);
  });

  test('이용약관에는 가격 숫자와 운영자 주소지 관할 문구가 없다', () {
    final priceNumber = RegExp(
      r'4,900|39,000|79,000|119,000|3\.99|29\.99|[58]9\.99|¥490|¥3,900|¥7,900|¥12,000',
    );
    for (final lang in langs) {
      final terms = File('$publicRoot/$lang/terms/index.html').readAsStringSync();
      expect(priceNumber.hasMatch(terms), isFalse, reason: '$lang/terms 에 가격 숫자가 있습니다');
      expect(terms, isNot(contains('주소지')));
      expect(terms, isNot(contains('본점 소재지')));
    }
  });

  test('세 언어가 같은 조건을 말한다: 환불 기한 두 가지를 모두 지켜야 하고, 직접 고른 도시와 기본 도시의 좌표 전송, 카카오 회원 식별자를 알린다', () {
    String page(String lang, String slug) =>
        File('$publicRoot/$lang/$slug/index.html').readAsStringSync();

    // 전자상거래법 제17조 제3항: 3개월과 30일 중 하나라도 지나면 청약철회를 할 수 없다(법제처 14-0404).
    expect(page('ko', 'terms'), contains('3개월 이내, 그 사실을 안 날 또는 알 수 있었던 날부터 30일 이내'));
    expect(page('en', 'terms'), contains('both within 3 months of supply and within 30 days'));
    expect(page('ja', 'terms'), contains('3か月以内、かつ、その事実を知った日または知り得た日から30日以内'));

    for (final (lang, texts) in [
      ('ko', ['선택한 도시의 좌표', '기본 도시(서울)의 좌표', '카카오 회원 식별자', '법령에 따라 제공해야 하는 경우를 제외하고']),
      (
        'en',
        [
          'coordinates of the city you selected',
          'default city (Seoul)',
          'Kakao user identifier during account deletion',
          'except where required by law',
        ],
      ),
      ('ja', ['選択した都市の座標', '既定の都市（ソウル）の座標', 'Kakao会員識別子', '法令に基づく場合を除き']),
    ]) {
      for (final text in texts) {
        expect(page(lang, 'privacy'), contains(text), reason: '$lang/privacy');
      }
    }
  });

  test('일본어 쪽에 어색한 표현이 다시 들어오지 않는다', () {
    for (final slug in docSlugs) {
      final html = File('$publicRoot/ja/$slug/index.html').readAsStringSync();
      for (final bad in ['香水記録日記', '天気おすすめ', 'のためのみに', '第9項', '<em>', '運営者非経由']) {
        expect(html, isNot(contains(bad)), reason: 'ja/$slug: $bad');
      }
      // 절 번호는 1부터 빠짐없이 이어진다.
      final numbers = [
        for (final m in RegExp(r'<h2>(?:第)?(\d+)(?:条|\.)').allMatches(html)) int.parse(m[1]!),
      ];
      expect(numbers, [for (var i = 1; i <= numbers.length; i++) i], reason: 'ja/$slug 절 번호');
      expect(numbers, isNotEmpty, reason: slug);
    }
  });

  test('일본어 판매자 표시 쪽은 법이 정한 항목을 담고, 약관과 같은 조건을 말하고, 일본어 쪽 어디서나 갈 수 있다', () {
    final html = File(sellerPage).readAsStringSync();
    final text = html.replaceAll(RegExp('<[^>]+>'), '');
    for (final item in [
      '販売業者',
      '所在地・電話番号',
      '遅滞なくメールで開示', // 주소와 전화는 요청하면 바로 알려 주는 조건으로만 뺄 수 있다.
      '販売価格',
      '価格以外に必要な料金',
      'お支払い方法',
      'お支払い時期',
      '提供時期',
      '自動的に更新', // 정기 구독 조건, 반품 조건, 동작 환경은 뺄 수 없다.
      'お支払い総額の目安',
      '解約方法',
      '次回更新日の24時間前まで',
      '返品・返金はお受けしていません',
      '日割り返金はありません',
      '動作環境',
      'iOS 15.0以降',
      'Android 7.0以降',
      operatorName,
      operatorEmail,
    ]) {
      expect(text, contains(item));
    }
    expect(
      File('$publicRoot/ja/terms/index.html').readAsStringSync(),
      allOf(contains('次回更新日の24時間前まで'), contains('id="pro"')),
    );
    // 집 주소와 전화번호, 가격 숫자는 싣지 않는다(가격은 스토어에서 받은 값만 보여 준다).
    expect(text, isNot(matches(RegExp(r'〒|\d{2,4}-\d{3,4}-\d{4}|[¥￥]\d|\d円'))));
    expect(text.replaceAll(operatorName, ''), isNot(matches(RegExp('[\uAC00-\uD7A3]'))));
    expect(
      File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync(),
      contains('IPHONEOS_DEPLOYMENT_TARGET = 15.0;'),
    );

    for (final m in RegExp('(?:href|src)="(/[^"]*)"').allMatches(html)) {
      expect(resolveInternalTarget(m[1]!), isNotNull, reason: m[1]);
    }
    for (final page in ['', for (final slug in docSlugs) '/$slug']) {
      expect(
        File('$publicRoot/ja$page/index.html').readAsStringSync(),
        contains('href="/ja/tokushoho"'),
      );
    }
    expect(
      resolveInternalTarget(LegalLinks.tokushoho.path)!.path.replaceAll('\\', '/'),
      sellerPage,
    );
  });

  test('앱 LegalLinks 주소와 호스팅 파일 경로가 1:1로 일치한다', () {
    for (final lang in AppLang.values) {
      final uris = [
        LegalLinks.privacy(lang),
        LegalLinks.terms(lang),
        LegalLinks.deleteAccount(lang),
      ];
      for (final uri in uris) {
        expect('${uri.scheme}://${uri.host}', LegalLinks.host);
        final resolved = resolveInternalTarget(uri.path);
        expect(resolved, isNotNull, reason: 'LegalLinks 주소에 대응하는 파일이 없습니다: $uri');
        expect(resolved!.path.replaceAll('\\', '/'), '$publicRoot${uri.path}/index.html');
      }
    }
  });

  test('위치정보 원칙: 운영자가 위치를 수집·저장한다는 반대 표현이 없고 OpenWeather 공식 방침 링크가 있으며 Open-Meteo가 남지 않는다', () {
    final forbiddenLocationPhrases = [
      '운영자가 위치를 수집',
      '운영자가 위치정보를 수집',
      '위치정보를 수집합니다',
      '위치를 서버에 저장',
      '좌표를 서버로 전송',
      'we collect your location',
      'operator collects location',
      '位置情報を収集します',
      '位置情報を保存します',
      // 지역 이름은 운영체제가 서버로 바꿀 수 있어(Android Geocoder) 기기 안에서만 한다고 쓰지 않습니다.
      '외부 위치 서비스가 아니라',
      'resolved locally',
      '外部の位置情報サービスではなく',
    ];

    for (final path in expectedHtmlPaths) {
      final lower = File(path).readAsStringSync().toLowerCase();
      for (final phrase in forbiddenLocationPhrases) {
        expect(lower, isNot(contains(phrase.toLowerCase())), reason: '$path 에 금지 문구 "$phrase" 존재');
      }
      expect(lower, isNot(contains('open-meteo')), reason: '$path 에 이전 날씨 제공자 open-meteo가 남아 있습니다');
    }

    for (final lang in langs) {
      final privacy = File('$publicRoot/$lang/privacy/index.html').readAsStringSync();
      expect(privacy, contains('https://openweather.co.uk/privacy-policy'));
      expect(privacy, contains('Openweather Ltd'));
      expect(privacy, contains('Geocoder'), reason: '$lang 지역 이름 변환 안내');
    }
  });

  test('3개 언어 개인정보처리방침에 결제(RevenueCat)·설치 ID·온디바이스 문장이 있고, 광고 SDK가 없다고 알린다', () {
    final koPrivacy = File('$publicRoot/ko/privacy/index.html').readAsStringSync();
    for (final required in [
      'RevenueCat',
      'https://www.revenuecat.com/privacy',
      'compliance@revenuecat.com',
      '제28조의8 제1항 제3호',
      '앱에는 광고 SDK가 들어 있지 않습니다',
      '설치 ID',
      '외부 서버로 전송되지 않으며',
      'Google Play',
      '3년',
    ]) {
      expect(koPrivacy, contains(required), reason: 'ko/privacy 누락: $required');
    }

    final enPrivacy = File('$publicRoot/en/privacy/index.html').readAsStringSync();
    for (final required in [
      'RevenueCat',
      'https://www.revenuecat.com/privacy',
      'compliance@revenuecat.com',
      'does not include an advertising SDK',
      'Installation ID',
      'not transmitted to external servers',
      'Google Play',
      '3 years',
    ]) {
      expect(enPrivacy, contains(required), reason: 'en/privacy 누락: $required');
    }

    final jaPrivacy = File('$publicRoot/ja/privacy/index.html').readAsStringSync();
    for (final required in [
      'RevenueCat',
      'https://www.revenuecat.com/privacy',
      'compliance@revenuecat.com',
      '広告SDKは含まれていません',
      'インストールID',
      '外部サーバーへ送信されず',
      'Google Play',
      '3年間',
    ]) {
      expect(jaPrivacy, contains(required), reason: 'ja/privacy 누락: $required');
    }

    // 일본어 외부송신 절에 4개 주요 전송 대상이 모두 포함되는지 확인.
    final extSection = RegExp(r'<section[^>]+id="external-transmission"[^>]*>([\s\S]*?)</section>')
        .firstMatch(jaPrivacy);
    expect(extSection, isNotNull, reason: 'ja/privacy 에 external-transmission 절이 없습니다');
    final extHtml = extSection![1]!;
    for (final target in ['Google LLC', 'RevenueCat, Inc.', 'Openweather Ltd', 'LY Corporation']) {
      expect(extHtml, contains(target), reason: 'ja/privacy 外部送信について 누락: $target');
    }

    // 광고를 넣었던 때의 안내가 남아 있지 않은지 확인.
    final oldAdText = [
      RegExp('Google Mobile Ads', caseSensitive: false),
      RegExp('AdMob', caseSensitive: false),
      RegExp('partner-sites'),
    ];
    for (final path in expectedHtmlPaths) {
      final text = File(path).readAsStringSync();
      for (final pattern in oldAdText) {
        expect(pattern.hasMatch(text), isFalse, reason: '$path 에 옛 광고 안내가 남아 있습니다: $pattern');
      }
    }
  });

  test('RevenueCat으로 이용자 수·구매·매출 합계를 본다는 목적을 세 언어의 목적·위탁·이전 항목에 모두 적는다', () {
    // 운영 노트 2단계에서 합계를 봅니다(27-01-03 사용자). 동의받는 '사용 숫자'와는 다른 것이라고 함께 알립니다.
    const totals = {
      'ko': ('이용자 수·구매·매출 합계', 3, '선택과는 별개입니다'),
      'en': ('total numbers of users, purchases, and sales', 3, 'They are separate from the'),
      'ja': ('利用者数・購入・売上の合計', 4, 'とは別のものです'),
    };
    totals.forEach((lang, expected) {
      final (phrase, count, separate) = expected;
      final html = File('$publicRoot/$lang/privacy/index.html').readAsStringSync();
      expect(phrase.allMatches(html), hasLength(count), reason: '$lang/privacy 합계 목적 누락');
      expect(html, contains(separate), reason: '$lang/privacy 동의와 별개라는 말 누락');
    });
  });

  test('3개 언어 이용약관 제4조에 청약철회 제한·법정 예외 4가지·환불 절차가 반영되고 무료 체험·절대 환불 불가 표현이 없다', () {
    String proSection(String lang) {
      final html = File('$publicRoot/$lang/terms/index.html').readAsStringSync();
      final match = RegExp(r'<section[^>]+id="pro"[^>]*>([\s\S]*?)</section>').firstMatch(html);
      expect(match, isNotNull, reason: '$lang/terms 에 id="pro" 절이 없습니다');
      return match![1]!;
    }

    final koPro = proSection('ko');
    for (final required in [
      '청약철회',
      '제17조 제2항 제5호',
      '표시·광고',
      '운영자의 책임',
      '미성년자',
      '중복 결제',
      '1·2번은 관계 법령에 따라 요청일로부터 <strong>3영업일 이내</strong>',
      '3·4번은 요청일로부터 <strong>30일 이내</strong>',
      '부분 환불',
      '구독 관리',
      '구매 복원',
      '30일 이내',
      '평생 이용권',
    ]) {
      expect(koPro, contains(required), reason: 'ko/terms 제4조 누락: $required');
    }

    final enPro = proSection('en');
    for (final required in [
      'withdrawal',
      'Article 17(2)(5)',
      'displayed or advertised',
      'attributable to the Operator',
      'minor',
      'duplicate charge',
      '<strong>within 3 business days</strong> of your request for exceptions 1 and 2',
      '<strong>within 30 days</strong> of your request for exceptions 3 and 4',
      'partial refund',
      'Manage subscription',
      'Restore purchase',
      '30 days',
      'Lifetime',
    ]) {
      expect(enPro, contains(required), reason: 'en/terms 제4조 누락: $required');
    }

    final jaPro = proSection('ja');
    for (final required in [
      '申込み撤回',
      '第17条第2項第5号',
      '表示・広告',
      '運営者の責め',
      '未成年者',
      '重複課金',
      '例外事由1・2については関係法令に従いご請求日から<strong>3営業日以内</strong>',
      '3・4についてはご請求日から<strong>30日以内</strong>',
      '一部返金',
      '定期購入を管理',
      '購入を復元',
      '30日以内',
      '買い切りプラン',
    ]) {
      expect(jaPro, contains(required), reason: 'ja/terms 제4조 누락: $required');
    }

    final forbiddenTrialAndNoRefund = [
      RegExp(r'무료\s*체험'),
      RegExp(r'free\s+trial', caseSensitive: false),
      RegExp(r'無料体験|無料トライアル'),
      RegExp(r'어떠한\s*경우에도\s*환불\s*불가'),
      RegExp(r'일체\s*환불하지\s*않'),
      RegExp(r'환불\s*불가|환불이\s*불가'),
      RegExp(r'no\s+refunds?\s+under\s+any\s+circumstances', caseSensitive: false),
      RegExp(r'non-refundable\s+under\s+any\s+circumstances', caseSensitive: false),
      RegExp(r'all\s+sales\s+are\s+final', caseSensitive: false),
      RegExp(r'いかなる場合も返金不可|一切返金しません|返金不可'),
    ];
    for (final path in expectedHtmlPaths) {
      final text = File(path).readAsStringSync();
      for (final pattern in forbiddenTrialAndNoRefund) {
        expect(pattern.hasMatch(text), isFalse, reason: '$path 에 금지 표현이 있습니다: $pattern');
      }
    }
  });

  test('3개 언어 이용약관에 PRO가 끝나면 최근에 담은 본품 5병과 샘플 3개만 남는다는 내용이 있다', () {
    const required = {
      'ko': ['가장 최근에 담은 본품 5병과 샘플 3개만 남고', '컬렉션에 담은 향수만 새로 기록', '기록과 사진은 삭제되지 않습니다'],
      'en': [
        'only the 5 full bottles and 3 samples you added most recently',
        'only for perfumes in your collection',
        'are not deleted',
      ],
      'ja': ['最後に追加したフルボトル5本とサンプル3本だけが残り', 'コレクションに入っている香水のみ', '記録と写真は削除されません'],
    };
    for (final lang in langs) {
      final html = File('$publicRoot/$lang/terms/index.html').readAsStringSync();
      for (final text in required[lang]!) {
        expect(html, contains(text), reason: '$lang/terms');
      }
    }
  });

  test('3개 언어 계정 삭제 안내에 RevenueCat 삭제 요청, 스토어 주문 기록 보관, 약관 제4조 링크가 있다', () {
    final koDelete = File('$publicRoot/ko/delete-account/index.html').readAsStringSync();
    for (final required in [
      'RevenueCat',
      'Google Play',
      '해지도 환불 요청도 아닙니다',
      'href="/ko/terms#pro"',
    ]) {
      expect(koDelete, contains(required), reason: 'ko/delete-account 누락: $required');
    }

    final enDelete = File('$publicRoot/en/delete-account/index.html').readAsStringSync();
    for (final required in [
      'RevenueCat',
      'Google Play',
      'neither a subscription cancellation nor a refund request',
      'href="/en/terms#pro"',
    ]) {
      expect(enDelete, contains(required), reason: 'en/delete-account 누락: $required');
    }

    final jaDelete = File('$publicRoot/ja/delete-account/index.html').readAsStringSync();
    for (final required in [
      'RevenueCat',
      'Google Play',
      '解約でも返金請求でもありません',
      'href="/ja/terms#pro"',
    ]) {
      expect(jaDelete, contains(required), reason: 'ja/delete-account 누락: $required');
    }
  });

  test('모든 HTML 파일의 여는/닫는 태그 짝이 맞고 site.css에 정의된 클래스만 사용한다', () {
    final css = File('$publicRoot/assets/site.css').readAsStringSync();
    final cssNoComments = css.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
    final definedClasses = <String>{
      for (final m in RegExp(
        r'\.([a-zA-Z][a-zA-Z0-9_-]*)(?=[\s{,:\[\.]|$)',
      ).allMatches(cssNoComments))
        m[1]!,
    };
    const voidTags = {
      'meta',
      'link',
      'img',
      'br',
      'hr',
      'input',
      'source',
      'area',
      'base',
      'col',
      'embed',
      'param',
      'track',
      'wbr',
    };
    final tagPattern = RegExp(r'<(/?)([a-zA-Z][a-zA-Z0-9]*)\b([^>]*)>');
    final classAttrPattern = RegExp(r'''\bclass="([^"]+)"''');

    for (final path in expectedHtmlPaths) {
      final html = File(path).readAsStringSync().replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');

      for (final m in classAttrPattern.allMatches(html)) {
        for (final cls in m[1]!.trim().split(RegExp(r'\s+'))) {
          expect(
            definedClasses.contains(cls),
            isTrue,
            reason: '$path 에 site.css에 없는 클래스 "$cls" 가 사용되었습니다',
          );
        }
      }

      final stack = <String>[];
      for (final m in tagPattern.allMatches(html)) {
        final isClosing = m[1] == '/';
        final tag = m[2]!.toLowerCase();
        final attrs = m[3]!;
        if (voidTags.contains(tag) || attrs.trimRight().endsWith('/')) continue;
        if (isClosing) {
          expect(stack, isNotEmpty, reason: '$path 에 짝 없는 닫는 태그 </$tag>');
          final opened = stack.removeLast();
          expect(opened, tag, reason: '$path 태그 중첩 오류: <$opened> 를 </$tag> 로 닫았습니다');
        } else {
          stack.add(tag);
        }
      }
      expect(stack, isEmpty, reason: '$path 에 닫히지 않은 태그가 있습니다: $stack');
    }
  });

  test('만 14세 미만을 대상으로 하지 않고(12-15 결정) 14세 미만에게 게스트 이용을 권하지 않는다', () {
    final inviteUnder14 = [
      RegExp(r'만 14세 미만[^<]*게스트'),
      RegExp(r'under (?:age )?14[^<]*guest', caseSensitive: false),
      RegExp(r'14歳未満[^<]*ゲスト'),
    ];
    for (final path in expectedHtmlPaths) {
      final text = File(path).readAsStringSync();
      for (final pattern in inviteUnder14) {
        expect(pattern.hasMatch(text), isFalse, reason: '$path 에 14세 미만 게스트 이용 안내가 남아 있습니다');
      }
    }
    final notDirected = {
      'ko': '만 14세 미만 아동을 대상으로 하지 않습니다',
      'en': 'not directed to children under 14',
      'ja': '14歳未満の方を対象としていません',
    };
    // 12-26: 배너 없이 출시하고 14세 미만에게는 사용 통계를 요청하지 않습니다.
    final under14Usage = {
      'ko': ['이용자의 기기에만 저장되며', '사용 숫자를 보내지 않습니다'],
      'en': ['stored only on your device', 'does not send usage counts'],
      'ja': ['利用者の端末にのみ保存され', '利用状況の集計データを送信しません'],
    };
    for (final lang in langs) {
      final privacy = File('$publicRoot/$lang/privacy/index.html').readAsStringSync();
      expect(privacy, contains(notDirected[lang]!), reason: '$lang/privacy');
      for (final phrase in under14Usage[lang]!) {
        expect(privacy, contains(phrase), reason: '$lang/privacy');
      }
    }
  });

  test('스토어가 알려 주는 나이대를 저장하거나 보내지 않는다고 세 언어로 알린다', () {
    const phrases = {
      'ko': ['Google Play가 알려 주는 나이대', '저장하거나 운영자 서버로 보내지 않습니다'],
      'en': ['age range provided by the App Store or Google Play', 'do not store it or send it'],
      'ja': ['Google Playから提供される年齢層', '保存や運営者のサーバーへの送信は行いません'],
    };
    for (final lang in langs) {
      final privacy = File('$publicRoot/$lang/privacy/index.html').readAsStringSync();
      for (final phrase in phrases[lang]!) {
        expect(privacy, contains(phrase), reason: '$lang/privacy');
      }
    }
  });

  test('선택 동의, 합계 보관 기간, 광고 중단과 사전 안내를 세 언어로 알린다', () {
    const phrases = {
      'ko': ['사용 숫자 보내기', '13개월', '처음 연 주', '검색어', '광고를 표시하지 않습니다'],
      'en': [
        'Send usage counts',
        '13 months',
        'week you first opened',
        'search terms',
        'do not show ads',
      ],
      'ja': ['利用状況の集計データを送信', '13か月', '初めて開いた週', '検索語', '広告を表示していません'],
    };
    for (final lang in langs) {
      final privacy = File('$publicRoot/$lang/privacy/index.html').readAsStringSync();
      for (final phrase in [...phrases[lang]!, 'IP', 'Firestore']) {
        expect(privacy, contains(phrase), reason: '$lang/privacy');
      }
      final terms = File('$publicRoot/$lang/terms/index.html').readAsStringSync();
      expect(terms, contains(phrases[lang]!.last), reason: '$lang/terms');
    }
  });

  test('네이버 로그인·토큰 폐기·개인정보처리방침 링크가 3개 언어 문서에 반영되어 있다', () {
    final koPrivacy = File('$publicRoot/ko/privacy/index.html').readAsStringSync();
    for (final required in [
      '네이버 로그인',
      '회원 식별자만 처리',
      '네이버 접근 토큰',
      '네이버 주식회사',
      'https://policy.naver.com/policy/privacy.html',
      '국내 법인',
      '네이버 연동 해제(토큰 폐기)',
    ]) {
      expect(koPrivacy, contains(required), reason: 'ko/privacy 누락: $required');
    }

    final enPrivacy = File('$publicRoot/en/privacy/index.html').readAsStringSync();
    for (final required in [
      'Naver Login',
      'Naver user identifier',
      'Naver access token',
      'NAVER Corp.',
      'https://policy.naver.com/policy/privacy_en.html',
      'Naver token revocation',
    ]) {
      expect(enPrivacy, contains(required), reason: 'en/privacy 누락: $required');
    }

    final jaPrivacy = File('$publicRoot/ja/privacy/index.html').readAsStringSync();
    for (final required in [
      'Naverログイン',
      'Naverアクセストークン',
      'NAVER Corp.',
      'https://policy.naver.com/policy/privacy_en.html',
      'Naverトークン失効',
    ]) {
      expect(jaPrivacy, contains(required), reason: 'ja/privacy 누락: $required');
    }

    expect(
      File('$publicRoot/ko/delete-account/index.html').readAsStringSync(),
      allOf(contains('네이버'), contains('네이버 연동 해제(토큰 폐기)')),
    );
    expect(
      File('$publicRoot/en/delete-account/index.html').readAsStringSync(),
      allOf(contains('Naver'), contains('Naver disconnect (token revocation)')),
    );
    expect(
      File('$publicRoot/ja/delete-account/index.html').readAsStringSync(),
      allOf(contains('Naver'), contains('Naverの連携解除（トークン失効）')),
    );

    expect(File('$publicRoot/ko/terms/index.html').readAsStringSync(), contains('네이버'));
    expect(File('$publicRoot/en/terms/index.html').readAsStringSync(), contains('Naver'));
    expect(File('$publicRoot/ja/terms/index.html').readAsStringSync(), contains('Naver'));
  });

  test('firebase.json이 올바른 JSON이고 functions 설정을 유지하며 hosting 보안 헤더를 포함한다', () {
    final raw = File('firebase.json').readAsStringSync();
    final json = jsonDecode(raw) as Map<String, dynamic>;

    // 기존 functions 설정 유지 확인
    final functions = json['functions'] as Map<String, dynamic>?;
    expect(functions, isNotNull);
    expect(functions!['source'], 'functions');
    expect(functions['runtime'], 'nodejs22');
    expect(functions['predeploy'], ['npm --prefix functions run build']);

    // hosting 설정 확인
    final hosting = json['hosting'] as Map<String, dynamic>?;
    expect(hosting, isNotNull);
    expect(hosting!['public'], publicRoot);
    expect(hosting['cleanUrls'], isTrue);
    expect(hosting['trailingSlash'], isFalse);

    final headerRules = (hosting['headers'] as List).cast<Map<String, dynamic>>();
    final allHeaders = <String, String>{
      for (final rule in headerRules)
        for (final h in (rule['headers'] as List).cast<Map<String, dynamic>>())
          h['key'] as String: h['value'] as String,
    };
    expect(allHeaders['X-Content-Type-Options'], 'nosniff');
    expect(allHeaders['Referrer-Policy'], 'no-referrer');
    final csp = allHeaders['Content-Security-Policy'] ?? '';
    expect(csp, contains("default-src 'none'"));
    expect(csp, contains("script-src 'self'"));
    expect(csp, isNot(contains('unsafe-inline')));
  });
}
