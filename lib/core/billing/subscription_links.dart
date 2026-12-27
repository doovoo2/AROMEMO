import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../../data/pro_membership.dart';
import '../../widgets/app_toast.dart';
import '../i18n.dart';
import '../open_link.dart';

/// Google Play 구독 관리 페이지 주소.
final kGooglePlaySubscriptionsUri = Uri.https('play.google.com', '/store/account/subscriptions', {
  'package': 'com.aromemo.app',
});

/// Apple App Store 구독 관리 페이지 주소.
final kAppleSubscriptionsUri = Uri.https('apps.apple.com', '/account/subscriptions');

/// 구독 관리 화면 주소를 결정합니다.
///
/// 1. 스토어 SDK가 제공한 안전한 HTTPS 관리 주소(`managementUrl`)가 있으면 최우선으로 사용합니다.
/// 2. 관리 주소가 없으면 실제 구매 스토어(`pro.store`)에 맞는 관리 페이지를 반환합니다(타 플랫폼 구매 포함).
/// 3. 외부·프로모션 등 기타 결제처(`BillingStore.other`)인데 관리 주소가 없으면 잘못된 스토어로 보내지 않고 `null`을 반환합니다.
/// 4. 구매처 미확인(`BillingStore.unknown`)이면 현재 모바일 플랫폼(iOS/macOS → App Store, Android → Google Play)의 관리 페이지를 사용합니다.
Uri? subscriptionUri(ProState pro, {TargetPlatform? platform}) {
  final uri = Uri.tryParse(pro.managementUrl ?? '');
  if (uri != null && isSafeExternalUri(uri)) return uri;
  return switch (pro.store) {
    BillingStore.appStore => kAppleSubscriptionsUri,
    BillingStore.playStore => kGooglePlaySubscriptionsUri,
    BillingStore.other => null,
    BillingStore.unknown => switch (platform ?? defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => kAppleSubscriptionsUri,
      TargetPlatform.android => kGooglePlaySubscriptionsUri,
      _ => null,
    },
  };
}

/// 안내 문구에 쓰는 스토어 이름. 산 곳을 알면 그 스토어, 모르면 지금 기기의 스토어만 적습니다.
/// iPhone 화면에 다른 스토어 이름이 나오면 App Store 심사(지침 2.3.10)에 걸릴 수 있습니다.
String subscriptionStoreName(ProState pro, {TargetPlatform? platform}) => switch (pro.store) {
  BillingStore.appStore => 'App Store',
  BillingStore.playStore => 'Google Play',
  BillingStore.other || BillingStore.unknown => deviceStoreName(platform: platform),
};

/// 지금 기기에서 결제를 맡는 스토어 이름.
String deviceStoreName({TargetPlatform? platform}) => switch (platform ?? defaultTargetPlatform) {
  TargetPlatform.iOS || TargetPlatform.macOS => 'App Store',
  _ => 'Google Play',
};

/// 구독 관리 화면을 열거나, 관리 링크를 특정할 수 없는 외부 결제처인 경우 안내 메시지를 띄웁니다.
Future<void> openSubscriptionManagement(
  BuildContext context,
  ProState pro, {
  TargetPlatform? platform,
}) async {
  final uri = subscriptionUri(pro, platform: platform);
  if (uri != null) {
    await openExternal(context, uri);
    return;
  }
  if (!context.mounted) return;
  showAppToast(
    context,
    tr(
      '구독을 구매한 스토어나 결제 서비스에서 관리·해지할 수 있어요',
      'Manage or cancel your subscription in the store or billing service where you subscribed',
      'ご購入元のストアまたは決済サービスから定期購入を管理・解約できます',
    ),
    icon: Icons.info_outline_rounded,
  );
}
