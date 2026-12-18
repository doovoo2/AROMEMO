import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/ads/ad_config.dart';
import 'package:fragrance_diary/core/ads/ads_service_io.dart';
import 'package:fragrance_diary/core/billing/billing_cache.dart';
import 'package:fragrance_diary/core/billing/billing_service.dart';
import 'package:fragrance_diary/core/billing/subscription_links.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/open_link.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;
import 'package:shared_preferences/shared_preferences.dart';

rc.CustomerInfo _customer({required rc.Store store, String? managementUrl}) {
  final expiry = DateTime.now().add(const Duration(days: 30)).toUtc().toIso8601String();
  final entitlement = rc.EntitlementInfo(
    'pro',
    true,
    true,
    '2026-12-01T00:00:00Z',
    '2026-12-01T00:00:00Z',
    'aromemo_pro',
    false,
    store: store,
    expirationDate: expiry,
    productPlanIdentifier: 'monthly-autorenewing',
    verification: rc.VerificationResult.verified,
  );
  return rc.CustomerInfo(
    rc.EntitlementInfos(
      {'pro': entitlement},
      {'pro': entitlement},
      verification: rc.VerificationResult.verified,
    ),
    const {},
    const ['aromemo_pro'],
    const [],
    const [],
    '',
    '',
    const {},
    '',
    managementURL: managementUrl,
  );
}

ProState _sub({String? url, BillingStore store = BillingStore.unknown}) => ProState(
  active: true,
  productId: ProPlan.monthly.productId,
  expiresAt: DateTime.now().add(const Duration(days: 15)),
  willRenew: true,
  managementUrl: url,
  store: store,
  source: ProSource.store,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    L.current = AppLang.ko;
    openExternalOverride = null;
    debugDefaultTargetPlatformOverride = null;
  });

  group('iOS·타 플랫폼 구독 관리 링크 및 결제처 보존', () {
    test('proFromCustomer가 RevenueCat 스토어 정보를 BillingStore로 정확히 매핑한다', () {
      expect(proFromCustomer(_customer(store: rc.Store.appStore)).store, BillingStore.appStore);
      expect(proFromCustomer(_customer(store: rc.Store.macAppStore)).store, BillingStore.appStore);
      expect(proFromCustomer(_customer(store: rc.Store.playStore)).store, BillingStore.playStore);
      expect(proFromCustomer(_customer(store: rc.Store.stripe)).store, BillingStore.other);
      expect(proFromCustomer(_customer(store: rc.Store.promotional)).store, BillingStore.other);
      expect(proFromCustomer(_customer(store: rc.Store.unknownStore)).store, BillingStore.unknown);
      // 테스트 빌드의 RevenueCat 테스트 스토어 구매도 지금 기기의 스토어 관리 화면을 연다.
      expect(proFromCustomer(_customer(store: rc.Store.testStore)).store, BillingStore.unknown);
    });

    test('BillingCache는 결제 스토어 정보를 저장·복원하고 구버전 캐시는 unknown으로 읽는다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = BillingCache(prefs, testStore: false);

      await cache.savePro('u1', _sub(store: BillingStore.appStore));
      expect(cache.readPro('u1').store, BillingStore.appStore);

      await cache.savePro('u1', _sub(store: BillingStore.playStore));
      expect(cache.readPro('u1').store, BillingStore.playStore);

      await cache.savePro('u1', _sub(store: BillingStore.other));
      expect(cache.readPro('u1').store, BillingStore.other);

      expect(BillingStore.fromName(null), BillingStore.unknown);
      expect(BillingStore.fromName('unexpected_value'), BillingStore.unknown);
    });

    test('subscriptionUri가 관리 주소·실제 구매처·교차 플랫폼·미확인 스토어를 정확히 처리한다', () {
      const customHttps = 'https://billing.example.com/manage';
      expect(
        subscriptionUri(
          _sub(url: customHttps, store: BillingStore.other),
          platform: TargetPlatform.iOS,
        ).toString(),
        customHttps,
      );

      // App Store 구매는 Android에서 열어도 App Store 구독 관리를 반환합니다.
      expect(
        subscriptionUri(_sub(store: BillingStore.appStore), platform: TargetPlatform.android),
        kAppleSubscriptionsUri,
      );
      // Google Play 구매는 iOS에서 열어도 Google Play 구독 관리를 반환합니다.
      expect(
        subscriptionUri(_sub(store: BillingStore.playStore), platform: TargetPlatform.iOS),
        kGooglePlaySubscriptionsUri,
      );
      // 외부·기타 스토어 구매는 관리 주소가 없으면 잘못된 스토어로 보내지 않습니다.
      expect(
        subscriptionUri(_sub(store: BillingStore.other), platform: TargetPlatform.iOS),
        isNull,
      );
      expect(
        subscriptionUri(_sub(store: BillingStore.other), platform: TargetPlatform.android),
        isNull,
      );
      // 구매처 미확인이면서 관리 주소가 없거나 안전하지 않으면 현재 모바일 플랫폼 스토어를 씁니다.
      for (final badUrl in [null, '', 'http://insecure.example.com', 'javascript:alert(1)']) {
        expect(
          subscriptionUri(_sub(url: badUrl), platform: TargetPlatform.iOS),
          kAppleSubscriptionsUri,
          reason: 'iOS $badUrl',
        );
        expect(
          subscriptionUri(_sub(url: badUrl), platform: TargetPlatform.android),
          kGooglePlaySubscriptionsUri,
          reason: 'Android $badUrl',
        );
        expect(
          subscriptionUri(_sub(url: badUrl), platform: TargetPlatform.windows),
          isNull,
          reason: 'Windows $badUrl',
        );
      }
    });

    testWidgets('관리 주소를 특정할 수 없는 외부 결제처에서는 링크를 열지 않고 3개 언어 안내를 띄운다', (tester) async {
      final opened = <Uri>[];
      openExternalOverride = (uri) async {
        opened.add(uri);
        return true;
      };
      final korean = RegExp(r'[가-힣]');
      final cases = <(AppLang, String)>[
        (AppLang.ko, '구독을 구매한 스토어나 결제 서비스에서 관리·해지할 수 있어요'),
        (AppLang.en, 'Manage or cancel your subscription in the store'),
        (AppLang.ja, 'ご購入元のストアまたは決済サービスから定期購入を管理・解約できます'),
      ];

      for (final (lang, expected) in cases) {
        L.current = lang;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => openSubscriptionManagement(
                    context,
                    _sub(store: BillingStore.other),
                    platform: TargetPlatform.iOS,
                  ),
                  child: const Text('manage'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('manage'));
        await tester.pump(const Duration(milliseconds: 200));

        final toast = find.textContaining(expected);
        expect(toast, findsOneWidget, reason: lang.name);
        if (lang != AppLang.ko) {
          final text = tester.widget<Text>(toast).data ?? '';
          expect(korean.hasMatch(text), isFalse, reason: lang.name);
        }
        expect(opened, isEmpty);

        await tester.pump(const Duration(seconds: 4));
      }
    });
  });

  group('광고 배너 플랫폼별 sdkInt 분기', () {
    const channel = MethodChannel('com.fragrancediary/native');

    test('supportsInlineAdaptiveForPlatform은 iOS에서 참, Android는 API 29 이상만 참을 반환한다', () {
      expect(supportsInlineAdaptiveForPlatform(web: false, platform: TargetPlatform.iOS), isTrue);
      expect(
        supportsInlineAdaptiveForPlatform(
          web: false,
          platform: TargetPlatform.android,
          androidSdkInt: 29,
        ),
        isTrue,
      );
      expect(
        supportsInlineAdaptiveForPlatform(
          web: false,
          platform: TargetPlatform.android,
          androidSdkInt: 28,
        ),
        isFalse,
      );
      expect(supportsInlineAdaptiveForPlatform(web: true, platform: TargetPlatform.iOS), isFalse);
      expect(
        supportsInlineAdaptiveForPlatform(web: false, platform: TargetPlatform.windows),
        isFalse,
      );
    });

    test('AdMobAdsService는 iOS에서 Android 전용 sdkInt 채널을 호출하지 않고 참을 반환한다', () async {
      final calls = <String>[];
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return 29;
      });

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final iosService = AdMobAdsService();
      expect(await iosService.supportsInlineAdaptiveBanner(), isTrue);
      expect(calls, isEmpty);

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final androidService = AdMobAdsService();
      expect(await androidService.supportsInlineAdaptiveBanner(), isTrue);
      expect(calls, ['sdkInt']);

      calls.clear();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return 28;
      });
      final oldAndroid = AdMobAdsService();
      expect(await oldAndroid.supportsInlineAdaptiveBanner(), isFalse);
      expect(calls, ['sdkInt']);
    });
  });

  group('iOS 앱 아이콘 세트와 시작 화면 배경', () {
    test('AppIcon.appiconset의 모든 아이콘이 규격 크기와 24비트 불투명 PNG(알파 없음)를 만족한다', () {
      const dir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      final json =
          jsonDecode(File('$dir/Contents.json').readAsStringSync()) as Map<String, dynamic>;
      final images = (json['images'] as List).cast<Map<String, dynamic>>();
      expect(images, isNotEmpty);

      for (final entry in images) {
        final name = entry['filename'] as String;
        final sizeParts = (entry['size'] as String).split('x');
        final scale = double.parse((entry['scale'] as String).replaceAll('x', ''));
        final expectedPx = (double.parse(sizeParts[0]) * scale).round();

        final file = File('$dir/$name');
        expect(file.existsSync(), isTrue, reason: name);
        final bytes = file.readAsBytesSync();
        // PNG 시그니처 + IHDR(width: 16..19, height: 20..23, colorType: 25)
        expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10], reason: name);
        final width = (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
        final height = (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
        final colorType = bytes[25];
        expect(width, expectedPx, reason: '$name width');
        expect(height, expectedPx, reason: '$name height');
        expect(colorType, 2, reason: '$name must be opaque 24-bit RGB PNG (no alpha)');
      }
    });

    test('LaunchScreen.storyboard가 기본 흰색 대신 Aromemo 플로럴 크림 배경을 사용한다', () {
      final storyboard = File('ios/Runner/Base.lproj/LaunchScreen.storyboard').readAsStringSync();
      expect(storyboard, contains('red="0.98039215686274506"'));
      expect(storyboard, contains('green="0.94117647058823528"'));
      expect(storyboard, contains('blue="0.92549019607843142"'));
      expect(storyboard, isNot(contains('red="1" green="1" blue="1"')));
    });
  });
}
