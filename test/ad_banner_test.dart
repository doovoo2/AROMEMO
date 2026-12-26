import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/ads/ad_config.dart';
import 'package:fragrance_diary/core/ads/ads_service.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/tokens.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/state/ads_controller.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/ad_banner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_ads.dart';
import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

void main() {
  tearDown(() => L.current = AppLang.ko);

  Future<ProviderContainer> mountBanner(
    WidgetTester tester, {
    required FakeAdsService ads,
    ProState pro = free,
    Size surface = const Size(360, 740),
    Widget body = const Column(children: [AdBanner()]),
  }) async {
    SharedPreferences.setMockInitialValues({AuthController.onboardingKey: true});
    final prefs = await SharedPreferences.getInstance();
    final auth = FakeAuthBackend();
    final billing = FakeBilling()..enabled = false;
    addTearDown(auth.close);
    addTearDown(billing.updates.close);
    await tester.binding.setSurfaceSize(surface);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(auth),
        billingServiceProvider.overrideWithValue(billing),
        proOverride(pro),
        adsEnabledProvider.overrideWithValue(true),
        adsServiceProvider.overrideWithValue(ads),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: Scaffold(body: body)),
      ),
    );
    return container;
  }

  testWidgets('받기 전 높이 0, 받은 뒤 보임, 제거 시 dispose 호출, 리빌드해도 중복 요청 없음', (tester) async {
    final ads = FakeAdsService()..inlineAdaptive = true;
    final container = await mountBanner(tester, ads: ads, surface: const Size(360, 740));

    // 받기 전에는 높이 0이며 "PRO로 광고 없애기" 링크도 숨김
    expect(tester.getSize(find.byType(AdBanner)).height, 0);
    expect(find.byKey(const ValueKey('ad_banner_remove_ads')), findsNothing);

    await tester.pump();
    await tester.pump();

    expect(ads.bannerRequests, hasLength(1));
    final req = ads.bannerRequests.single;
    expect(req.inlineAdaptive, isTrue);
    expect(req.width, (360 - AppSpace.screen * 2).floor());
    expect(req.maxHeight, kInlineBannerMaxHeight);
    // 아직 onLoaded 전이므로 여전히 높이 0
    expect(tester.getSize(find.byType(AdBanner)).height, 0);
    expect(find.byKey(const ValueKey('ad_banner_remove_ads')), findsNothing);

    // 로드 성공
    req.succeed(const AdBannerSize(width: 320, height: 60));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('fake_ad_widget_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('ad_banner_remove_ads')), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('fake_ad_widget_1'))), const Size(320, 60));
    expect(tester.getSize(find.byType(AdBanner)).height, greaterThan(60));

    // 리빌드해도 새 광고 요청을 보내지 않음
    container.read(appLangProvider.notifier).select(AppLang.en);
    await tester.pump();
    expect(ads.bannerRequests, hasLength(1));

    // 위젯이 사라지면 dispose 호출
    await tester.pumpWidget(const SizedBox());
    expect(req.handle.disposeCalls, 1);
  });

  testWidgets('로드 실패 시 dispose 후 높이 0 유지, 링크 숨김, 자동 재시도 루프 없음', (tester) async {
    final ads = FakeAdsService();
    await mountBanner(tester, ads: ads);
    await tester.pump();
    await tester.pump();

    expect(ads.bannerRequests, hasLength(1));
    final req = ads.bannerRequests.single;
    req.fail();
    await tester.pumpAndSettle();

    expect(req.handle.disposeCalls, 1);
    expect(tester.getSize(find.byType(AdBanner)).height, 0);
    expect(find.byKey(const ValueKey('ad_banner_remove_ads')), findsNothing);

    // 시간이 지나거나 다시 그려도 같은 위젯에서 재요청하지 않음
    await tester.pump(const Duration(seconds: 10));
    expect(ads.bannerRequests, hasLength(1));
  });

  testWidgets('PRO 사용자는 위젯 높이 0이고 배너 요청 0회다', (tester) async {
    final ads = FakeAdsService()..autoCompleteBanner = true;
    await mountBanner(tester, ads: ads, pro: paid);
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byType(AdBanner)).height, 0);
    expect(ads.bannerRequests, isEmpty);
    expect(ads.consentUpdateCalls, 0);
    expect(ads.initializeCalls, 0);
  });

  testWidgets('개인정보 옵션 창 닫힘 뒤 canRequestAds가 false가 되면 배너가 사라지고 dispose된다', (tester) async {
    final ads = FakeAdsService()
      ..privacyRequired = true
      ..autoCompleteBanner = true;
    ads.onShowPrivacyOptionsForm = () => ads.canRequest = false;
    final container = await mountBanner(tester, ads: ads);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('fake_ad_widget_1')), findsOneWidget);

    await container.read(adsProvider.notifier).showPrivacyOptionsForm();
    await tester.pump();

    expect(find.byKey(const ValueKey('fake_ad_widget_1')), findsNothing);
    expect(tester.getSize(find.byType(AdBanner)).height, 0);
    expect(ads.bannerRequests.single.handle.disposeCalls, 1);
  });

  testWidgets('PRO로 광고 없애기 링크를 누르면 removeAds 맥락의 페이월 시트가 열린다', (tester) async {
    final ads = FakeAdsService()..autoCompleteBanner = true;
    await mountBanner(tester, ads: ads);
    await tester.pump();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('ad_banner_remove_ads')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.text(PaywallFeature.removeAds.headline), findsOneWidget);
  });

  testWidgets('만 14세 미만이라고 답하면 떠 있던 배너를 없애고 맞춤형이 아닌 광고를 새로 요청한다', (tester) async {
    final ads = FakeAdsService()..autoCompleteBanner = true;
    final container = await mountBanner(tester, ads: ads);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(ads.bannerRequests.single.under14, isFalse);

    await container.read(under14Provider.notifier).set(true);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(ads.bannerRequests.first.handle.disposeCalls, 1);
    expect(ads.bannerRequests, hasLength(2));
    expect(ads.bannerRequests.last.under14, isTrue);
  });

  group('SliverAdBanner — 화면에 가까워질 때만 요청', () {
    Future<(ValueNotifier<double>, ScrollController)> mountSliver(
      WidgetTester tester,
      FakeAdsService ads,
      double before,
    ) async {
      final height = ValueNotifier(before);
      final scroll = ScrollController();
      addTearDown(height.dispose);
      addTearDown(scroll.dispose);
      await mountBanner(
        tester,
        ads: ads,
        surface: const Size(360, 700),
        body: ValueListenableBuilder(
          valueListenable: height,
          builder: (_, value, _) => CustomScrollView(
            controller: scroll,
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: value)),
              const SliverAdBanner(),
              const SliverToBoxAdapter(child: SizedBox(height: 3000)),
            ],
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      return (height, scroll);
    }

    testWidgets('반 화면 아래에 있으면 요청하지 않고, 4분의 1 화면 앞까지 오면 한 번만 요청한다', (tester) async {
      final ads = FakeAdsService()..autoCompleteBanner = true;
      final (_, scroll) = await mountSliver(tester, ads, 2800);
      expect(ads.bannerRequests, isEmpty);

      scroll.jumpTo(1800);
      await tester.pumpAndSettle();
      expect(ads.bannerRequests, isEmpty);

      scroll.jumpTo(2000);
      await tester.pumpAndSettle();
      expect(ads.bannerRequests, hasLength(1));

      // 지나치거나 맨 위로 돌아가도 받은 광고를 유지하고 다시 요청하지 않음
      for (final offset in [4500.0, 0.0, 2700.0]) {
        scroll.jumpTo(offset);
        await tester.pumpAndSettle();
      }
      expect(ads.bannerRequests, hasLength(1));
      expect(ads.bannerRequests.single.handle.disposeCalls, 0);
      expect(find.byKey(const ValueKey('fake_ad_widget_1')), findsOneWidget);
    });

    testWidgets('스크롤하지 않아도 앞 내용이 짧아져 가까워지면 요청한다', (tester) async {
      final ads = FakeAdsService()..autoCompleteBanner = true;
      final (height, _) = await mountSliver(tester, ads, 2800);
      expect(ads.bannerRequests, isEmpty);
      height.value = 300;
      await tester.pumpAndSettle();
      expect(ads.bannerRequests, hasLength(1));
      expect(find.byKey(const ValueKey('fake_ad_widget_1')), findsOneWidget);
    });
  });

  testWidgets('Android 9 이하에서는 일반 320×50 배너로 요청한다', (tester) async {
    final ads = FakeAdsService()..inlineAdaptive = false;
    await mountBanner(tester, ads: ads, surface: const Size(360, 740));
    await tester.pump();
    await tester.pump();

    expect(ads.bannerRequests, hasLength(1));
    final req = ads.bannerRequests.single;
    expect(req.inlineAdaptive, isFalse);
    expect(req.width, 320);

    req.succeed(const AdBannerSize(width: 320, height: 50));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('fake_ad_widget_1'))), const Size(320, 50));
  });
}
