import '../../data/pro_membership.dart';
import '../open_link.dart';

/// 구독 관리 화면 주소(스토어 제공 안전한 HTTPS 관리 주소 우선, 없으면 Google Play 구독 페이지).
Uri subscriptionUri(ProState pro) {
  final uri = Uri.tryParse(pro.managementUrl ?? '');
  if (uri != null && isSafeExternalUri(uri)) return uri;
  return Uri.https('play.google.com', '/store/account/subscriptions', {
    'package': 'com.aromemo.app',
  });
}
