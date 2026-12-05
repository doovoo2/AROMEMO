import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

/// 작은 폰(360×740)에서 주요 화면을 한 바퀴 돌며 예외·넘침(overflow)이 없는지 봅니다.
/// 한국어·영어 모두. 화면을 고칠 때마다 이 테스트가 넘치는 곳을 먼저 잡아 줍니다.
void main() {
  tearDown(() => L.current = AppLang.ko);

  for (final lang in AppLang.values) {
    testWidgets('${lang.name}: 오늘 · 향수 · 상세 · 기록 · 통계 · 뿌리기 화면이 예외 없이 열린다', (tester) async {
      SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
      final prefs = await SharedPreferences.getInstance();
      await seedDiarySamplesOnce(prefs, now: DateTime.now());
      await tester.binding.setSurfaceSize(const Size(360, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          weatherProvider.overrideWith(_StaticWeather.new),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const FragranceDiaryApp()),
      );
      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(tester.takeException(), isNull);
      }

      String t(String ko, String en) => lang == AppLang.ko ? ko : en;
      await settle();

      // 향수 탭 → 첫 향수 상세 → 뒤로
      await tester.tap(find.text(t('향수', 'Perfumes')).last);
      await settle();
      final card = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PerfumeCard');
      expect(card, findsWidgets);
      await tester.tapAt(
        tester.getTopLeft(card.first) + const Offset(40, 40),
      ); // 카드 아래쪽은 탭 바에 가릴 수 있음
      await settle();
      expect(find.byType(PerfumeDetailScreen), findsOneWidget);
      // 상세 화면을 끝까지 내려 보며 아래쪽 위젯도 그려 봅니다.
      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(PerfumeDetailScreen), const Offset(0, -600));
        await settle();
      }
      await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
      await settle();

      // 기록 탭 → 통계 시트
      await tester.tap(find.text(t('기록', 'Diary')).last);
      await settle();
      await tester.tap(find.text(t('통계', 'Stats')).first);
      await settle();
      await tester.tapAt(const Offset(180, 40)); // 시트 바깥(위쪽)을 눌러 닫기
      await settle();

      // 오늘 탭 → 뿌리기 시트
      await tester.tap(find.text(t('오늘', 'Today')).last);
      await settle();
      final sprayNow = find.text(t('지금 향수 뿌리기', 'Spray perfume now'));
      await tester.ensureVisible(sprayNow);
      await tester.tap(sprayNow);
      await settle();
      expect(find.byType(RecordSheet), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
