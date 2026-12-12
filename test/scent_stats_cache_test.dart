import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/scent_stats.dart';

void main() {
  test('통계 캐시 날짜는 시각이 아니라 연·월·일로 비교한다', () {
    expect(
      isSameScentStatsCacheDay(DateTime(2026, 12, 12, 0), DateTime(2026, 12, 12, 23, 59)),
      isTrue,
    );
    expect(
      isSameScentStatsCacheDay(DateTime(2026, 12, 12, 23, 59), DateTime(2026, 12, 13)),
      isFalse,
    );
    expect(isSameScentStatsCacheDay(DateTime(2026, 12, 31), DateTime(2027, 1, 1)), isFalse);
  });
}
