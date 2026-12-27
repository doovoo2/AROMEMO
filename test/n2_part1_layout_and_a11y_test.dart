import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/starter_perfumes.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/start/first_record_sheet.dart';
import 'package:fragrance_diary/features/start/start_screen.dart';
import 'package:fragrance_diary/features/verdict/sample_verdict_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 26, 11));
}

final _hangul = RegExp(r'[가-힣]');

const _smokeSizes = <String, Size>{
  'phone': Size(360, 740),
  'fold_cover': Size(372, 900),
  'fold_inner': Size(714, 832),
  'fold_ultra_inner': Size(757, 840),
  'fold_inner_landscape': Size(832, 714),
  'flip_main': Size(412, 1000),
  'flip_cover': Size(340, 330),
};

void main() {
  setUpAll(loadKoreanFont);
  tearDown(() => L.current = AppLang.ko);

  final santal = perfumeById('lelabo_santal33')!;
  final delina = perfumeById('pdm_delina')!;
  final now = DateTime(2026, 12, 26, 14, 0);

  List<SprayLog> sampleLogs() => [
    SprayLog(
      id: 's1',
      perfumeId: santal.id,
      sprayedAt: DateTime(2026, 12, 19, 9),
      occasion: Occasion.beforeWork,
      weatherTempC: 6,
      points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
      check: WearCheck(
        stay: ScentStay.soft,
        again: WearAgain.maybe,
        answeredAt: DateTime(2026, 12, 19, 13),
      ),
    ),
    SprayLog(
      id: 's2',
      perfumeId: santal.id,
      sprayedAt: DateTime(2026, 12, 24, 11),
      occasion: Occasion.goingOut,
      weatherTempC: 4,
      points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
      check: WearCheck(
        stay: ScentStay.soft,
        again: WearAgain.yes,
        answeredAt: DateTime(2026, 12, 24, 15),
      ),
    ),
    SprayLog(
      id: 's3',
      perfumeId: santal.id,
      sprayedAt: DateTime(2026, 12, 25, 18),
      occasion: Occasion.beforeDate,
      weatherTempC: 8,
      points: const {BodyPart.neckL: 1, BodyPart.neckR: 1},
      check: WearCheck(
        stay: ScentStay.strong,
        again: WearAgain.yes,
        answeredAt: DateTime(2026, 12, 25, 22),
      ),
    ),
    // 다시 묻기 카드용 4시간 전 미답변 샘플 기록(상탈은 세 번 답했으므로 더 묻지 않음)
    SprayLog(
      id: 's-pending',
      perfumeId: 'byredo_blanche',
      sprayedAt: now.subtract(const Duration(hours: 4)),
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
    ),
    // 델리나 본품 지난달·이번 달 기록
    SprayLog(
      id: 'd-nov',
      perfumeId: delina.id,
      sprayedAt: DateTime(2026, 11, 20, 9),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.neckL: 2},
    ),
    SprayLog(
      id: 'd-dec',
      perfumeId: delina.id,
      sprayedAt: DateTime(2026, 12, 20, 9),
      occasion: Occasion.goingOut,
      points: const {BodyPart.neckL: 2},
    ),
  ];

  Future<ProviderContainer> mountWidget(
    WidgetTester tester,
    Widget child, {
    required Size size,
    required AppLang lang,
    required Brightness brightness,
    double textScale = 1.0,
    bool seedData = true,
  }) async {
    L.current = lang;
    SharedPreferences.setMockInitialValues({
      AppLangController.storageKey: lang.name,
      AuthController.onboardingKey: true,
      PrefsDiaryStore.collectionKey: [santal.id, delina.id, 'byredo_blanche'],
    });
    final prefs = await SharedPreferences.getInstance();
    final backend = FakeAuthBackend();
    addTearDown(backend.close);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(backend),
        proOverride(free),
        weatherProvider.overrideWith(_StaticWeather.new),
        diaryClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    if (seedData) {
      container
          .read(bottleSettingsProvider.notifier)
          .set(
            santal.id,
            const BottleSetting(kind: BottleKind.sample, decision: BottleDecision.buy),
          );
      container
          .read(bottleSettingsProvider.notifier)
          .set('byredo_blanche', const BottleSetting(kind: BottleKind.sample));
      container
          .read(bottleSettingsProvider.notifier)
          .set(
            delina.id,
            BottleSetting(
              kind: BottleKind.full,
              ml: 100,
              price: const BottlePrice(amount: 320000, currency: PriceCurrency.krw),
              boughtOn: DateTime(2026, 5, 20),
              rebuy: true,
            ),
          );
      for (final l in sampleLogs()) {
        container.read(logsProvider.notifier).add(l);
      }
    }
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: brightness == Brightness.dark
              ? AppTheme.dark(AppPreset.floral)
              : AppTheme.light(AppPreset.floral),
          builder: (_, c) => Material(type: MaterialType.transparency, child: c),
          home: child,
        ),
      ),
    );
    await settle(tester, 4);
    return container;
  }

  void checkNoHangulOrGenpin(WidgetTester tester, AppLang lang, String label) {
    if (lang == AppLang.ko) return;
    for (final w in tester.widgetList<RichText>(find.byType(RichText))) {
      final t = plain(w.text.toPlainText());
      if (t.isEmpty || t == '한국어' || t == '언어 · Language · 言語') continue;
      expect(_hangul.hasMatch(t), isFalse, reason: '$label 한글 혼입: $t');
      if (lang == AppLang.ja) {
        expect(t.contains('現品'), isFalse, reason: '$label 現品 사용 금지: $t');
      }
    }
  }

  group('7개 크기 × 밝음·어두움 × 3개 언어 넘침·혼입 0건', () {
    for (final entry in _smokeSizes.entries) {
      for (final lang in AppLang.values) {
        for (final brightness in Brightness.values) {
          testWidgets('${entry.key} ${lang.name} ${brightness.name}: 시작·첫기록·다시묻기·결과·내병·컬렉션 넘침 0건', (
            tester,
          ) async {
            final tag = '${entry.key} ${lang.name} ${brightness.name}';

            // 1) 시작 화면
            await mountWidget(
              tester,
              const StartScreen(),
              size: entry.value,
              lang: lang,
              brightness: brightness,
              seedData: false,
            );
            expect(tester.takeException(), isNull, reason: '$tag StartScreen');
            checkNoHangulOrGenpin(tester, lang, '$tag StartScreen');
            await closeScreen(tester);

            // 2) 첫 기록 창
            await mountWidget(
              tester,
              Scaffold(
                body: Builder(
                  builder: (ctx) => TextButton(
                    onPressed: () => showFirstRecordSheet(
                      ctx,
                      perfumeIds: const ['byredo_blanche', 'lelabo_santal33', 'pdm_delina'],
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
              size: entry.value,
              lang: lang,
              brightness: brightness,
            );
            await tester.tap(find.text('open'));
            await settle(tester, 4);
            expect(tester.takeException(), isNull, reason: '$tag FirstRecordSheet');
            checkNoHangulOrGenpin(tester, lang, '$tag FirstRecordSheet');
            await closeScreen(tester);

            // 3) 홈 다시 묻기 카드
            await mountWidget(
              tester,
              const Scaffold(body: HomeScreen()),
              size: entry.value,
              lang: lang,
              brightness: brightness,
            );
            expect(tester.takeException(), isNull, reason: '$tag Home+WearCheck');
            checkNoHangulOrGenpin(tester, lang, '$tag Home+WearCheck');
            await closeScreen(tester);

            // 4) 살까 말까 결과 화면
            await mountWidget(
              tester,
              SampleVerdictScreen(perfume: santal),
              size: entry.value,
              lang: lang,
              brightness: brightness,
            );
            expect(tester.takeException(), isNull, reason: '$tag SampleVerdictScreen');
            checkNoHangulOrGenpin(tester, lang, '$tag SampleVerdictScreen');
            await closeScreen(tester);

            // 5) 향수 상세 내 병
            await mountWidget(
              tester,
              PerfumeDetailScreen(perfume: delina),
              size: entry.value,
              lang: lang,
              brightness: brightness,
            );
            expect(tester.takeException(), isNull, reason: '$tag MyBottleDetail');
            checkNoHangulOrGenpin(tester, lang, '$tag MyBottleDetail');
            await closeScreen(tester);

            // 6) 컬렉션 표시
            await mountWidget(
              tester,
              const Scaffold(body: CatalogScreen()),
              size: entry.value,
              lang: lang,
              brightness: brightness,
            );
            await tester.tap(find.text(tr('내 컬렉션', 'My collection')).first);
            await settle(tester, 3);
            expect(tester.takeException(), isNull, reason: '$tag CatalogMyCollection');
            checkNoHangulOrGenpin(tester, lang, '$tag CatalogMyCollection');
            await closeScreen(tester);
          });
        }
      }
    }
  });

  group('글자 200%에서도 넘침 없이 모든 단추를 누를 수 있고 화면 읽기 이름표가 있다', () {
    for (final lang in AppLang.values) {
      testWidgets('글자 200% (${lang.name}): 시작·첫기록·다시묻기·결과·내병 단추 탭 가능', (tester) async {
        // 1) 시작 화면
        await mountWidget(
          tester,
          const StartScreen(),
          size: const Size(360, 740),
          lang: lang,
          brightness: Brightness.light,
          textScale: 2.0,
          seedData: false,
        );
        expect(tester.takeException(), isNull);
        final firstId = starterPerfumeIds[lang]!.first;
        final tile = find.byKey(Key('start_tile_$firstId'));
        await tester.ensureVisible(tile);
        await settle(tester, 2);
        await tester.tap(tile);
        await settle(tester, 2);
        expect(find.byKey(const Key('start_submit_button')).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);

        // 2) 첫 기록 창
        await mountWidget(
          tester,
          Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showFirstRecordSheet(
                  ctx,
                  perfumeIds: const ['byredo_blanche', 'lelabo_santal33'],
                ),
                child: const Text('open'),
              ),
            ),
          ),
          size: const Size(360, 740),
          lang: lang,
          brightness: Brightness.light,
          textScale: 2.0,
        );
        await tester.tap(find.text('open'));
        await settle(tester, 4);
        final submit = find.byKey(const Key('first_record_submit'));
        await tester.ensureVisible(submit);
        await settle(tester, 2);
        expect(submit.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);

        // 3) 홈 다시 묻기 카드
        await mountWidget(
          tester,
          const Scaffold(body: HomeScreen()),
          size: const Size(360, 740),
          lang: lang,
          brightness: Brightness.light,
          textScale: 2.0,
        );
        final stayBtn = find.byKey(const Key('wear_check_stay_soft'));
        await tester.scrollUntilVisible(stayBtn, 150, scrollable: find.byType(Scrollable).first);
        await settle(tester, 2);
        expect(stayBtn.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);

        // 4) 살까 말까 결과 화면
        await mountWidget(
          tester,
          SampleVerdictScreen(perfume: santal),
          size: const Size(360, 740),
          lang: lang,
          brightness: Brightness.light,
          textScale: 2.0,
        );
        final buyBtn = find.byKey(const Key('verdict_decision_buy'));
        await tester.scrollUntilVisible(buyBtn, 150, scrollable: find.byType(Scrollable).first);
        await settle(tester, 2);
        expect(buyBtn.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);

        // 5) 향수 상세 내 병
        await mountWidget(
          tester,
          PerfumeDetailScreen(perfume: delina),
          size: const Size(360, 740),
          lang: lang,
          brightness: Brightness.light,
          textScale: 2.0,
        );
        final priceRow = find.byKey(const Key('my_bottle_price_row'));
        await tester.scrollUntilVisible(priceRow, 200, scrollable: find.byType(Scrollable).first);
        await settle(tester, 2);
        expect(priceRow.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
    }

    testWidgets('화면 읽기 이름표(Semantics)와 48dp 터치 영역을 지킨다', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await mountWidget(
          tester,
          const StartScreen(),
          size: const Size(360, 740),
          lang: AppLang.ko,
          brightness: Brightness.light,
          seedData: false,
        );
        expect(
          tester.getSize(find.byKey(const Key('start_login_button'))).height,
          greaterThanOrEqualTo(48),
        );
        expect(
          tester.getSize(find.byKey(const Key('start_submit_button'))).height,
          greaterThanOrEqualTo(48),
        );
        expect(
          tester.getSize(find.byKey(const Key('start_skip_button'))).height,
          greaterThanOrEqualTo(48),
        );
        expect(
          tester.getSize(find.byKey(const Key('start_restore_button'))).height,
          greaterThanOrEqualTo(48),
        );
        expect(tappableSemantics(tester, '로그인'), isNotEmpty);
        expect(tappableSemantics(tester, '지금은 건너뛰기'), isNotEmpty);
        expect(tappableSemantics(tester, '백업 불러오기'), isNotEmpty);

        final firstId = starterPerfumeIds[AppLang.ko]!.first;
        await tester.tap(find.byKey(Key('start_tile_$firstId')));
        await settle(tester, 2);
        expect(
          tester.getSize(find.byKey(Key('start_kind_sample_$firstId'))).height,
          greaterThanOrEqualTo(48),
        );
        expect(tappableSemantics(tester, '샘플'), isNotEmpty);
        await closeScreen(tester);

        await mountWidget(
          tester,
          SampleVerdictScreen(perfume: santal),
          size: const Size(360, 740),
          lang: AppLang.ko,
          brightness: Brightness.light,
        );
        expect(tappableSemantics(tester, '공유'), isNotEmpty);
        expect(tappableSemantics(tester, '본품으로 사고 싶어요'), isNotEmpty);
        expect(tappableSemantics(tester, '샘플로 충분해요'), isNotEmpty);
        expect(tappableSemantics(tester, '안 맞아요'), isNotEmpty);
        await closeScreen(tester);
      } finally {
        semantics.dispose();
      }
    });
  });
}
