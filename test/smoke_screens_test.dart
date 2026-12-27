import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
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

  // 일반 폰 + 갤럭시 폴드(울트라)·플립 화면(논리 픽셀 기준 근사치).
  const sizes = {
    'phone': Size(360, 740),
    'fold_cover': Size(372, 900),
    'fold_inner': Size(714, 832),
    'fold_ultra_inner': Size(757, 840),
    'fold_inner_landscape': Size(832, 714),
    'flip_main': Size(412, 1000),
    'flip_cover': Size(340, 330),
    // 폴드8·플립8(12-27).
    'fold8_inner_landscape': Size(933, 704),
    'fold8_cover': Size(416, 657),
    'flip8_cover': Size(446, 493),
  };
  for (final entry in sizes.entries) {
    for (final lang in AppLang.values) {
      testWidgets('${entry.key} ${lang.name}: 오늘 · 향수 · 상세 · 기록 · 통계 · 뿌리기 화면이 예외 없이 열린다', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
        final prefs = await SharedPreferences.getInstance();
        await seedDiarySamplesOnce(prefs, now: DateTime.now());
        await tester.binding.setSurfaceSize(entry.value);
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

        String t(String ko, String en) => tr(ko, en);
        await settle();

        // 향수 탭 → 첫 향수 상세 → 뒤로
        await tester.tap(find.text(t('향수', 'Perfumes')).last);
        await settle();
        final card = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PerfumeCard');
        // 플립 커버처럼 아주 낮은 화면에선 카드가 아래에 있어 조금 내려서 찾습니다.
        if (card.evaluate().isEmpty) {
          for (var i = 0; i < 10 && card.evaluate().isEmpty; i++) {
            await tester.dragFrom(const Offset(170, 200), const Offset(0, -120));
            await settle();
          }
        }
        expect(card, findsWidgets);
        // 아주 낮은 화면에선 카드가 아래 탭 바에 가리지 않게 조금 더 올립니다.
        for (
          var i = 0;
          i < 6 && tester.getTopLeft(card.first).dy + 40 > entry.value.height - 110;
          i++
        ) {
          await tester.dragFrom(const Offset(170, 150), const Offset(0, -60));
          await settle();
        }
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
        await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop(); // 시트 닫기
        await settle();

        // 오늘 탭 → 뿌리기 시트
        await tester.tap(find.text(t('오늘', 'Today')).last);
        await settle();
        final sprayNow = find.text(t('지금 향수 뿌리기', 'Spray perfume now'));
        for (var i = 0; i < 10 && sprayNow.evaluate().isEmpty; i++) {
          await tester.dragFrom(const Offset(170, 200), const Offset(0, -120));
          await settle();
        }
        await tester.ensureVisible(sprayNow);
        // 위쪽 글래스 머리줄·아래 탭 바에 가리지 않는 높이로 맞춥니다(아주 낮은 화면용).
        for (var i = 0; i < 6; i++) {
          final y = tester.getCenter(sprayNow).dy;
          if (y > entry.value.height - 110) {
            await tester.dragFrom(const Offset(170, 150), const Offset(0, -60));
          } else if (y < 100) {
            await tester.dragFrom(const Offset(170, 150), const Offset(0, 60));
          } else {
            break;
          }
          await settle();
        }
        await tester.tap(sprayNow);
        await settle();
        expect(find.byType(RecordSheet), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
