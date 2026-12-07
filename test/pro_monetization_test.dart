import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/ad_placeholder.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('My Fragrance Diary PRO 수익화 정책', () {
    test('요금제 가격(월 4,900 / 연 39,000 / 평생 79,000)과 권한 규칙이 정확하다', () {
      expect(ProPlan.monthly.priceKrw, 4900);
      expect(ProPlan.annual.priceKrw, 39000);
      expect(ProPlan.lifetime.priceKrw, 79000);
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

      const pro = ProState(plan: ProPlan.annual);
      expect(pro.isPro, isTrue);
      for (final r in StatsRange.values) {
        expect(pro.isStatsLocked(r), isFalse);
      }
      expect(pro.canAddToCollection(five, 'f'), isTrue);
    });

    test('PRO 구독 상태가 SharedPreferences에 저장·복원된다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c1 = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c1.dispose);

      expect(c1.read(isProProvider), isFalse);
      c1.read(proProvider.notifier).activate(ProPlan.lifetime);
      expect(c1.read(isProProvider), isTrue);
      expect(c1.read(proProvider).plan, ProPlan.lifetime);

      final c2 = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c2.dispose);
      expect(c2.read(isProProvider), isTrue);
      expect(c2.read(proProvider).plan, ProPlan.lifetime);
    });

    testWidgets('PRO 활성화 시 광고 배너(AdPlaceholder)가 즉시 사라진다', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: AdPlaceholder())),
        ),
      );
      expect(find.byIcon(Icons.campaign_outlined), findsOneWidget);

      container.read(proProvider.notifier).activate(ProPlan.monthly);
      await tester.pump();
      expect(find.byIcon(Icons.campaign_outlined), findsNothing);
    });
  });
}
