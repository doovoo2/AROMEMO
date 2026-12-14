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
  const effectiveDates = {'ko': '2026년 12월 15일', 'en': 'December 15, 2026', 'ja': '2026年12月15日'};

  final expectedHtmlPaths = <String>[
    '$publicRoot/index.html',
    for (final lang in langs) '$publicRoot/$lang/index.html',
    for (final lang in langs)
      for (final slug in docSlugs) '$publicRoot/$lang/$slug/index.html',
  ];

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
        expect(text, contains(effectiveDates[parts[2]]!), reason: path);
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
        '安全管理措置',
        '開示等の請求窓口',
        '苦情・相談窓口',
        '変更および施行日',
      ],
      'en': [
        'Information Processed, Purposes, and Retention',
        'Location Data and Photos',
        'Third-Party Provision, Sale, and Service Providers',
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
    final priceNumber = RegExp(r'4,900|39,000|79,000|3\.99|29\.99|59\.99');
    for (final lang in langs) {
      final terms = File('$publicRoot/$lang/terms/index.html').readAsStringSync();
      expect(priceNumber.hasMatch(terms), isFalse, reason: '$lang/terms 에 가격 숫자가 있습니다');
      expect(terms, isNot(contains('주소지')));
      expect(terms, isNot(contains('본점 소재지')));
    }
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

  test('위치정보 원칙: 운영자가 위치를 수집·저장한다는 반대 표현이 없고 Open-Meteo 안내 링크가 있다', () {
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
    ];

    for (final path in expectedHtmlPaths) {
      final lower = File(path).readAsStringSync().toLowerCase();
      for (final phrase in forbiddenLocationPhrases) {
        expect(lower, isNot(contains(phrase.toLowerCase())), reason: '$path 에 금지 문구 "$phrase" 존재');
      }
    }

    for (final lang in langs) {
      final privacy = File('$publicRoot/$lang/privacy/index.html').readAsStringSync();
      expect(privacy, contains('https://open-meteo.com/en/terms'));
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
