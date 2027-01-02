import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/character/scent_character_screen.dart';
import 'package:fragrance_diary/features/character/taste_survey_screen.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/features/settings/usage_consent_sheet.dart';
import 'package:fragrance_diary/features/start/first_record_sheet.dart';
import 'package:fragrance_diary/features/start/start_screen.dart';
import 'package:fragrance_diary/features/verdict/sample_verdict_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_billing.dart';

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

  testWidgets('N2 1차 새 화면도 열어 둔 채 20초가 지나면 다시 그리지 않는다', (tester) async {
    final now = DateTime(2026, 12, 26, 14, 0);
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        weatherProvider.overrideWith(_StaticWeather.new),
        diaryClockProvider.overrideWithValue(() => now),
        authReadyProvider.overrideWithValue(true),
      ],
    );
    addTearDown(container.dispose);

    final santal = perfumeById('lelabo_santal33')!;
    container.read(collectionProvider.notifier).addAs(santal.id, BottleKind.sample);
    container
        .read(logsProvider.notifier)
        .add(
          SprayLog(
            id: 'idle-wear-check',
            perfumeId: santal.id,
            sprayedAt: now.subtract(const Duration(hours: 4)),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.wristL: 1},
          ),
        );
    for (var i = 0; i < 3; i++) {
      container
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'idle-verdict-$i',
              perfumeId: santal.id,
              sprayedAt: now.subtract(Duration(days: i + 1, hours: 4)),
              occasion: Occasion.beforeWork,
              points: const {BodyPart.wristL: 1},
              check: WearCheck(
                stay: ScentStay.soft,
                again: WearAgain.yes,
                answeredAt: now.subtract(Duration(days: i + 1)),
              ),
            ),
          );
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const FragranceDiaryApp()),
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

    // 다시 묻기 카드가 있는 홈
    await expectIdle('홈(다시 묻기 카드)');
    // 시작 화면
    nav().push(MaterialPageRoute<void>(builder: (_) => const StartScreen()));
    await expectIdle('시작 화면');
    await close();
    // 첫 기록 창
    showFirstRecordSheet(nav().overlay!.context, perfumeIds: [santal.id]);
    await expectIdle('첫 기록 창');
    await close();
    // 살까 말까 결과 화면
    nav().push(SampleVerdictScreen.route(santal));
    await expectIdle('살까 말까 결과');
    await close();
    // 내 병이 있는 향수 상세
    nav().push(perfumeDetailRoute(santal));
    await expectIdle('향수 상세(내 병)');
    await close();

    // N2 2차 새 화면: 동의 창 · 로그인 카드가 있는 홈 · 백업 권유 카드가 있는 기록 · PRO 화면
    showUsageConsentSheet(nav().overlay!.context);
    await expectIdle('동의 창');
    await close();

    // 10개 기록 추가 + 다시 묻기 닫기 -> 홈에 로그인 카드, 기록 탭에 백업 권유 카드
    container.read(wearCheckDismissedProvider.notifier).dismiss('idle-wear-check');
    for (var i = 0; i < 8; i++) {
      container
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'idle-extra-$i',
              perfumeId: santal.id,
              sprayedAt: now.subtract(Duration(days: i + 5)),
              occasion: Occasion.goingOut,
              points: const {BodyPart.neckL: 1},
            ),
          );
    }
    await expectIdle('홈(로그인 권유 카드)');

    await tester.tap(find.text('기록').last, warnIfMissed: false);
    await expectIdle('기록(백업 권유 카드)');

    showPaywallSheet(nav().overlay!.context);
    await expectIdle('PRO 안내(작은 종이)');
    await close();

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('향기 캐릭터 결과(병까지 스크롤)와 취향 카드도 20초 뒤 다시 그리지 않는다', (tester) async {
    final now = DateTime(2027, 2, 5, 14, 0);
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        weatherProvider.overrideWith(_StaticWeather.new),
        diaryClockProvider.overrideWithValue(() => now),
        authReadyProvider.overrideWithValue(true),
        proOverride(
          const ProState(active: true, productId: 'aromemo_pro_lifetime', source: ProSource.store),
        ),
      ],
    );
    addTearDown(container.dispose);

    final santal = perfumeById('lelabo_santal33')!;
    for (var i = 0; i < 20; i++) {
      container
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'char-idle-$i',
              perfumeId: santal.id,
              sprayedAt: DateTime(2026, 12, 1 + i, 18),
              occasion: Occasion.beforeWork,
              points: const {BodyPart.wristL: 1},
              tags: [if (i.isEven) '차분함' else '설레임', '카페'],
              memo: i == 0 ? '조용한 오후' : null,
            ),
          );
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const FragranceDiaryApp()),
    );
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(ScentCharacterScreen.route());
    await _framesIn(tester, const Duration(seconds: 2));
    // 병(ScentGlobe)이 보이는 자리까지 내린 뒤 20초가 지나면 완전히 멈춰야 합니다.
    await tester.ensureVisible(find.byKey(const Key('character_bottle')));
    await _framesIn(tester, const Duration(seconds: 20));
    expect(await _framesIn(tester, const Duration(seconds: 3)), 0, reason: '향기 캐릭터(병)');
    expect(tester.takeException(), isNull, reason: '향기 캐릭터(병)');

    nav.push(TasteSurveyScreen.route());
    await _framesIn(tester, const Duration(seconds: 20));
    expect(await _framesIn(tester, const Duration(seconds: 3)), 0, reason: '취향 카드');
    expect(tester.takeException(), isNull, reason: '취향 카드');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
