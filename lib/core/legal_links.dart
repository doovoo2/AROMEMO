import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'i18n.dart';
import 'open_link.dart';

/// 개인정보처리방침·이용약관·계정 삭제 안내(Firebase Hosting) 주소 상수 및 언어별 경로 생성.
abstract final class LegalLinks {
  static const host = 'https://aromemo.web.app';

  static Uri privacy(AppLang lang) => Uri.parse('$host/${lang.name}/privacy');
  static Uri terms(AppLang lang) => Uri.parse('$host/${lang.name}/terms');
  static Uri deleteAccount(AppLang lang) => Uri.parse('$host/${lang.name}/delete-account');

  /// 일본 특정상거래법의 판매자 표시. 일본에서만 필요해 일본어 쪽만 있습니다.
  static final tokushoho = Uri.parse('$host/ja/tokushoho');
}

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

/// 외부 브라우저 실행 함수(테스트에서 호출된 주소를 검증할 수 있도록 분리).
final legalUrlLauncherProvider = Provider<ExternalUrlLauncher>(
  (_) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

/// 약관·개인정보처리방침 등 법적 안내 링크를 외부 브라우저로 엽니다.
Future<void> openLegalLink(BuildContext context, WidgetRef ref, Uri uri) =>
    openSafely(context, uri, ref.read(legalUrlLauncherProvider));
