import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/app_toast.dart';
import 'i18n.dart';

/// 테스트에서 [openExternal]이 호출한 주소를 확인하기 위한 대리 실행기.
@visibleForTesting
Future<bool> Function(Uri uri)? openExternalOverride;

/// 외부로 열어도 안전한 링크인지 검사합니다(HTTPS + 호스트 필수 + 자격증명 금지).
bool isSafeExternalUri(Uri uri) =>
    uri.scheme.toLowerCase() == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty;

/// 외부 링크를 인앱 브라우저(Android Custom Tabs / iOS SFSafariViewController)로 엽니다.
Future<void> openExternal(BuildContext context, Uri uri) => openSafely(
  context,
  uri,
  openExternalOverride ?? (uri) => launchUrl(uri, mode: LaunchMode.inAppBrowserView),
);

/// 안전한 링크만 [open]으로 열고, 열지 못하면 알려 줍니다.
Future<void> openSafely(BuildContext context, Uri uri, Future<bool> Function(Uri uri) open) async {
  var ok = false;
  try {
    ok = isSafeExternalUri(uri) && await open(uri);
  } catch (_) {}
  if (!ok && context.mounted) {
    showAppToast(
      context,
      tr('링크를 열 수 없어요', "Couldn't open the link"),
      icon: Icons.error_outline_rounded,
    );
  }
}
