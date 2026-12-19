import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/app_toast.dart';
import 'i18n.dart';
import 'open_link.dart';

/// 개인정보처리방침·이용약관·계정 삭제 안내(Firebase Hosting) 주소 상수 및 언어별 경로 생성.
abstract final class LegalLinks {
  static const host = 'https://aromemo.web.app';

  static Uri privacy(AppLang lang) => Uri.parse('$host/${lang.name}/privacy');
  static Uri terms(AppLang lang) => Uri.parse('$host/${lang.name}/terms');
  static Uri deleteAccount(AppLang lang) => Uri.parse('$host/${lang.name}/delete-account');
}

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

Future<bool> _defaultExternalLauncher(Uri uri) async {
  if (!isSafeExternalUri(uri)) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// 외부 브라우저 실행 함수(테스트에서 호출된 주소를 검증할 수 있도록 분리).
final legalUrlLauncherProvider = Provider<ExternalUrlLauncher>((_) => _defaultExternalLauncher);

/// 약관·개인정보처리방침 등 법적 안내 링크를 외부 브라우저로 엽니다.
Future<void> openLegalLink(BuildContext context, WidgetRef ref, Uri uri) async {
  var ok = false;
  if (isSafeExternalUri(uri)) {
    try {
      ok = await ref.read(legalUrlLauncherProvider)(uri);
    } catch (_) {
      ok = false;
    }
  }
  if (!ok && context.mounted) {
    showAppToast(
      context,
      tr('링크를 열 수 없어요', "Couldn't open the link", 'リンクを開けませんでした'),
      icon: Icons.error_outline_rounded,
    );
  }
}
