import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

/// 120Hz 화면에서 [time] 동안 새로 그린 횟수.
Future<int> _framesIn(WidgetTester tester, Duration time) async {
  var frames = 0;
  for (var us = 0; us < time.inMicroseconds; us += 8333) {
    await tester.binding.delayed(const Duration(microseconds: 8333));
    if (!tester.binding.hasScheduledFrame) continue;
    frames++;
    await tester.pump();
  }
  return frames;
}

/// 화면을 열어 두고 가만히 있으면 더는 그리지 않아야 합니다(2026-12-18 전체 점검).
///
/// 끝나지 않는 애니메이션이 하나라도 있으면 화면이 초당 60~120번 계속 그려져 폰이 따뜻해지고
/// 배터리가 닳습니다. 새 화면이나 장식을 넣을 때 이 테스트가 먼저 잡아 줍니다.
void main() {
  testWidgets('주요 화면은 열어 둔 채 20초가 지나면 다시 그리지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    final prefs = await SharedPreferences.getInstance();
    await seedDiarySamplesOnce(prefs, now: DateTime.now());
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          weatherProvider.overrideWith(_StaticWeather.new),
          // 테스트에는 Firebase가 없어 로그인 확인이 끝나지 않고, 설정의 '확인 중' 표시가 계속 돕니다.
          authReadyProvider.overrideWithValue(true),
        ],
        child: const FragranceDiaryApp(),
      ),
    );

    Future<void> expectIdle(String screen) async {
      await _framesIn(tester, const Duration(seconds: 20));
      expect(await _framesIn(tester, const Duration(seconds: 3)), 0, reason: screen);
      expect(tester.takeException(), isNull, reason: screen);
    }

    NavigatorState nav() => tester.state<NavigatorState>(find.byType(Navigator).first);
    Future<void> close() async {
      nav().pop();
      await tester.pump(const Duration(seconds: 1));
    }

    await expectIdle('오늘');
    await tester.tap(find.text('향수').last);
    await expectIdle('향수 목록');
    nav().push(perfumeDetailRoute(perfumeById('creed_aventus')!));
    await expectIdle('향수 상세');
    await close();
    await tester.tap(find.text('기록').last, warnIfMissed: false);
    await expectIdle('기록');
    showScentStatsSheet(nav().overlay!.context);
    await expectIdle('통계');
    await close();
    showRecordSheet(nav().overlay!.context, initial: perfumeById('creed_aventus'));
    await expectIdle('뿌리기');
    await close();
    showSettingsSheet(nav().overlay!.context);
    await expectIdle('설정');
    await close();
    showPaywallSheet(nav().overlay!.context);
    await expectIdle('PRO 안내');
    await close();
    nav().push(AvatarEditorScreen.route());
    await expectIdle('아바타 꾸미기');
    await close();

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
