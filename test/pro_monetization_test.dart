import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/state/ads_controller.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/ad_banner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_ads.dart';
import 'support/fake_billing.dart';

void main() {
  group('Aromemo PRO 수익화 정책', () {
    test('무료와 PRO의 권한 규칙이 정확하다', () {
      expect(kFreeCollectionLimit, 5);

      const free = ProState();
      expect(free.isPro, isFalse);
      // 무료는 1주일만 허용, 이번 달·3개월·전체는 잠금
      expect(free.isStatsLocked(StatsRange.lastWeek), isFalse);
      expect(free.isStatsLocked(StatsRange.thisMonth), isTrue);
      expect(free.isStatsLocked(StatsRange.last3Months), isTrue);
      expect(free.isStatsLocked(StatsRange.allTime), isTrue);

      // 무료는 내 컬렉션 5개까지 허용, 6번째부터 차단
      final five = {'a', 'b', 'c', 'd', 'e'};
      expect(free.canAddToCollection({'a', 'b', 'c', 'd'}, 'e'), isTrue);
      expect(free.canAddToCollection(five, 'a'), isTrue); // 이미 보유 중
      expect(free.canAddToCollection(five, 'f'), isFalse); // 6번째 차단

      const pro = paid;
      expect(pro.isPro, isTrue);
      for (final r in StatsRange.values) {
        expect(pro.isStatsLocked(r), isFalse);
      }
      expect(pro.canAddToCollection(five, 'f'), isTrue);
    });

    testWidgets('PRO 활성화 시 광고 배너(AdBanner)가 즉시 사라진다', (tester) async {
      SharedPreferences.setMockInitialValues({AuthController.onboardingKey: true});
      final prefs = await SharedPreferences.getInstance();
      final ads = FakeAdsService()..autoCompleteBanner = true;
      final billing = FakeBilling()..enabled = false;
      addTearDown(billing.updates.close);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authReadyProvider.overrideWithValue(true),
          billingServiceProvider.overrideWithValue(billing),
          proOverride(free),
          adsEnabledProvider.overrideWithValue(true),
          adsServiceProvider.overrideWithValue(ads),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: AdBanner())),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('fake_ad_widget_1')), findsOneWidget);

      container.updateOverrides([
        sharedPreferencesProvider.overrideWithValue(prefs),
        authReadyProvider.overrideWithValue(true),
        billingServiceProvider.overrideWithValue(billing),
        proOverride(),
        adsEnabledProvider.overrideWithValue(true),
        adsServiceProvider.overrideWithValue(ads),
      ]);
      await tester.pump();
      expect(find.byKey(const ValueKey('fake_ad_widget_1')), findsNothing);
      expect(ads.bannerRequests.single.handle.disposeCalls, 1);
    });
  });
}
