import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/scent_stats.dart';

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
  });
}
