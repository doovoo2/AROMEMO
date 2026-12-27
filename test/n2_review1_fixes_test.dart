import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/legal_links.dart';
import 'package:fragrance_diary/core/usage/usage.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/sample_verdict.dart';
import 'package:fragrance_diary/data/starter_perfumes.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/auth/login_screen.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/home/wear_check_card.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/features/start/first_record_sheet.dart';
import 'package:fragrance_diary/features/start/start_screen.dart';
import 'package:fragrance_diary/features/verdict/sample_verdict_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/bottle_badges.dart';
import 'package:fragrance_diary/widgets/scent_share_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 26, 11));
}

void main() {
  setUpAll(loadKoreanFont);
  tearDown(() => L.current = AppLang.ko);

  group('A1. 시작 화면에서 고른 향수가 로그인 후 유지되고 로그인 화면이 먼저 닫힌다', () {
    testWidgets('3개를 고르고 로그인하면 고른 향수가 담기고 로그인 화면이 닫힌 뒤 첫 기록 창이 하나만 뜬다', (tester) async {
      final auth = FakeAuthBackend(supported: const [SocialProvider.google]);
      SharedPreferences.setMockInitialValues({
        AppLangController.storageKey: 'ko',
        Age14Controller.storageKey: true,
        PrefsDiaryStore.collectionKey: const <String>[],
      });
      final prefs = await SharedPreferences.getInstance();
      addTearDown(auth.close);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          proOverride(free),
          weatherProvider.overrideWith(_StaticWeather.new),
          diaryClockProvider.overrideWithValue(() => DateTime(2026, 12, 26, 11, 38)),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const FragranceDiaryApp(showStartOverride: true),
        ),
      );
      await settle(tester, 4);
      expect(find.byType(StartScreen), findsOneWidget);

      // 3개 고르고 그중 두 번째를 샘플로 전환
      final picks = starterPerfumeIds[AppLang.ko]!.take(3).toList();
      for (final id in picks) {
        await tester.tap(find.byKey(Key('start_tile_$id')));
        await settle(tester, 1);
      }
      await tester.tap(find.byKey(Key('start_kind_sample_${picks[1]}')));
      await settle(tester, 1);

      // 오른쪽 위 로그인 열기 -> 게스트 버튼 숨김 확인
      await tester.tap(find.byKey(const Key('start_login_button')));
      await settle(tester, 4);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byKey(const Key('login_btn_guest')), findsNothing);

      // X로 닫아 돌아오면 고른 3개가 그대로 유지됨
      await tester.tap(find.byTooltip('닫기'));
      await settle(tester, 4);
      expect(find.byType(StartScreen), findsOneWidget);
      expect(find.text('3개 담고 시작하기'), findsOneWidget);

      // 다시 로그인 열어서 Google 로그인 완료
      await tester.tap(find.byKey(const Key('start_login_button')));
      await settle(tester, 4);
      await tester.tap(find.byKey(const Key('login_btn_google')));
      await settle(tester, 6);

      // 로그인 화면은 닫혀 있고, 고른 3개가 종류까지 담겨 있으며, 첫 기록 창이 정확히 1개만 열림
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(StartScreen), findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
      expect(find.byType(FirstRecordSheet), findsOneWidget);
      expect(container.read(collectionProvider), picks.toSet());
      expect(container.read(bottleSettingsProvider)[picks[1]]?.kind, BottleKind.sample);
      expect(
        container.read(bottleSettingsProvider)[picks[0]]?.kind ?? BottleKind.full,
        BottleKind.full,
      );

      // 첫 기록 창을 닫아도 로그인 화면이 뒤에 남아 있지 않음
      await tester.tap(find.byKey(const Key('first_record_close')));
      await settle(tester, 4);
      expect(find.byType(FirstRecordSheet), findsNothing);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
      await closeScreen(tester);
    });
  });

  group('A2. 본품으로 바꾼 뒤 "사고 싶어요" 숨김(결정은 유지) & 결과 화면 문구', () {
    testWidgets('샘플에서 사고 싶어요를 고른 뒤 본품으로 바꾸면 컬렉션·기록창·내병에서 숨고 결과 화면은 안내 한 줄만 보인다', (tester) async {
      final santal = perfumeById('lelabo_santal33')!;
      final logs = [
        for (var i = 0; i < 3; i++)
          SprayLog(
            id: 'a2-$i',
            perfumeId: santal.id,
            sprayedAt: DateTime(2026, 12, 20 + i, 9),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
            check: WearCheck(
              stay: ScentStay.soft,
              again: WearAgain.yes,
              answeredAt: DateTime(2026, 12, 20 + i, 13),
            ),
          ),
      ];

      // 1) 본품으로 바꾼 상태: 컬렉션·기록창·내병 어디에도 '사고 싶어요' 없음, decision은 유지됨
      final fullWithDecision = const BottleSetting(
        kind: BottleKind.full,
        decision: BottleDecision.buy,
      );
      expect(bottleStatusBadges(fullWithDecision), isEmpty);
      expect(showWantFullBadge(fullWithDecision), isFalse);

      final cCat = await bootScreen(
        tester,
        const CatalogScreen(),
        pro: free,
        collection: {santal.id},
      );
      cCat.read(bottleSettingsProvider.notifier).set(santal.id, fullWithDecision);
      await settle(tester, 2);
      await tester.tap(find.text('내 컬렉션').first);
      await settle(tester, 3);
      expect(shownText('사고 싶어요'), findsNothing);
      expect(find.text('샘플'), findsNothing);
      await closeScreen(tester);

      final cRec = await bootScreen(
        tester,
        RecordSheet(initial: santal),
        pro: free,
        collection: {santal.id},
      );
      cRec.read(bottleSettingsProvider.notifier).set(santal.id, fullWithDecision);
      await settle(tester, 3);
      expect(shownText('사고 싶어요'), findsNothing);
      await closeScreen(tester);

      final cDet = await bootScreen(
        tester,
        PerfumeDetailScreen(perfume: santal),
        pro: free,
        size: const Size(390, 2200),
        collection: {santal.id},
      );
      cDet.read(bottleSettingsProvider.notifier).set(santal.id, fullWithDecision);
      for (final l in logs) {
        cDet.read(logsProvider.notifier).add(l);
      }
      await settle(tester, 3);
      expect(shownText('사고 싶어요'), findsNothing);
      expect(cDet.read(bottleSettingsProvider)[santal.id]?.decision, BottleDecision.buy);
      await closeScreen(tester);

      // 2) 결과 화면: 컬렉션에 본품으로 담겨 있으면 세 결정 단추 대신 안내 한 줄
      final cVer = await bootScreen(
        tester,
        SampleVerdictScreen(perfume: santal),
        pro: free,
        collection: {santal.id},
      );
      cVer.read(bottleSettingsProvider.notifier).set(santal.id, fullWithDecision);
      for (final l in logs) {
        cVer.read(logsProvider.notifier).add(l);
      }
      await settle(tester, 3);
      expect(find.byKey(const Key('verdict_decision_buy')), findsNothing);
      expect(find.byKey(const Key('verdict_decision_sampleEnough')), findsNothing);
      expect(find.byKey(const Key('verdict_decision_notForMe')), findsNothing);
      expect(find.byKey(const Key('verdict_owned_full_notice')), findsOneWidget);
      expect(shownText('지금은 본품으로 함께하고 있어요.'), findsOneWidget);
      await closeScreen(tester);
    });
  });

  group('A3. 산 값 쉼표·유럽 소수점·원/엔 반올림 파서', () {
    test('parsePriceInput이 소수 통화와 원·엔을 정확히 해석한다', () {
      expect(parsePriceInput('85,50', PriceCurrency.eur), 85.5);
      expect(parsePriceInput('1,234', PriceCurrency.eur), 1234.0);
      expect(parsePriceInput('1.234,56', PriceCurrency.eur), 1234.56);
      expect(parsePriceInput('1,234.56', PriceCurrency.usd), 1234.56);
      expect(parsePriceInput('320,000', PriceCurrency.krw), 320000.0);
      expect(parsePriceInput('12.50', PriceCurrency.krw), 13.0);
      expect(parsePriceInput('12,50', PriceCurrency.jpy), 13.0);
      expect(parsePriceInput('0.40', PriceCurrency.krw), isNull);
      expect(parsePriceInput('0.40', PriceCurrency.jpy), isNull);
      expect(parsePriceInput('0.40', PriceCurrency.usd), 0.4);
      expect(parsePriceInput('0', PriceCurrency.eur), isNull);
      expect(parsePriceInput('-10', PriceCurrency.usd), isNull);
      expect(parsePriceInput('12,,34', PriceCurrency.eur), isNull);
      expect(parsePriceInput('12,3456', PriceCurrency.eur), isNull);
      expect(parsePriceInput('100000001', PriceCurrency.krw), isNull);
    });

    testWidgets('내 병 산 값 대화상자에서 85,50 유로가 85.5로 저장되고 원 전환 시 소수가 반올림된다', (tester) async {
      final delina = perfumeById('pdm_delina')!;
      final c = await bootScreen(
        tester,
        PerfumeDetailScreen(perfume: delina),
        pro: free,
        size: const Size(390, 2400),
        collection: {delina.id},
      );
      await tester.ensureVisible(find.byKey(const Key('my_bottle_price_row')));
      await tester.tap(find.byKey(const Key('my_bottle_price_row')));
      await settle(tester, 3);
      await tester.tap(find.text('€ EUR'));
      await settle(tester, 1);
      await tester.enterText(find.byKey(const Key('price_input_field')), '85,50');
      await settle(tester, 1);
      await tester.tap(find.byKey(const Key('price_save_button')));
      await settle(tester, 3);
      expect(
        c.read(bottleSettingsProvider)[delina.id]?.price,
        const BottlePrice(amount: 85.5, currency: PriceCurrency.eur),
      );
      await closeScreen(tester);
    });
  });

  group('A4. 한국어 화면 원화 표기 "12,308원", 영어·일본어는 "₩12,308"', () {
    test('formatPrice가 언어별로 원화를 바르게 표시한다', () {
      L.current = AppLang.ko;
      expect(formatPrice(12307.69, PriceCurrency.krw), '12,308원');
      expect(formatPrice(320000, PriceCurrency.krw), '320,000원');
      expect(formatPrice(12345.67, PriceCurrency.jpy), '¥12,346');
      L.current = AppLang.en;
      expect(formatPrice(12307.69, PriceCurrency.krw), '₩12,308');
      L.current = AppLang.ja;
      expect(formatPrice(12307.69, PriceCurrency.krw), '₩12,308');
    });
  });

  group('A5·A6·A13·A14. 시작 화면 브랜드 유지·이름 2줄·전환 막대·liveRegion·약관 링크', () {
    testWidgets('고른 뒤에도 브랜드가 보이고 칸 크기가 그대로이며, 전환 막대는 짧은 표기·같은 크기이고, 한도 liveRegion과 약관 링크가 있다', (
      tester,
    ) async {
      final links = <Uri>[];
      await bootScreen(
        tester,
        const StartScreen(),
        lang: AppLang.ko,
        pro: free,
        overrides: [
          legalUrlLauncherProvider.overrideWithValue((uri) async {
            links.add(uri);
            return true;
          }),
        ],
      );
      final koIds = starterPerfumeIds[AppLang.ko]!;
      final first = perfumeById(koIds.first)!;
      final brandFinder = find.descendant(
        of: find.byKey(Key('start_tile_${first.id}')),
        matching: find.text(first.brandLocal),
      );
      expect(brandFinder, findsOneWidget);
      final tileFinder = find.byKey(Key('start_tile_${first.id}'));
      final before = tester.getRect(tileFinder);

      // 고른 뒤에도 브랜드가 계속 보이고, 칸 크기는 그대로이며, 글자가 전환 막대에 가리지 않음
      await tester.tap(tileFinder);
      await settle(tester, 2);
      expect(brandFinder, findsOneWidget);
      expect(tester.getRect(tileFinder), before);
      final nameBottom = tester
          .getBottomLeft(find.descendant(of: tileFinder, matching: find.text(first.nameLocal)))
          .dy;
      expect(nameBottom, lessThanOrEqualTo(before.bottom - 31));

      // A13: 5개 본품 후 6번째 탭 -> 한도 안내에 liveRegion 설정
      for (var i = 1; i < 5; i++) {
        await tester.tap(find.byKey(Key('start_tile_${koIds[i]}')));
        await settle(tester, 1);
      }
      await tester.tap(find.byKey(Key('start_tile_${koIds[5]}')));
      await settle(tester, 2);
      final noticeFinder = find.byKey(const Key('start_limit_notice'));
      expect(noticeFinder, findsOneWidget);
      final liveNode = find.ancestor(
        of: noticeFinder,
        matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion == true),
      );
      expect(liveNode, findsOneWidget);

      // A14: 스크롤 끝에 개인정보처리방침 · 이용약관 링크
      final privacy = find.byKey(const Key('start_link_privacy'));
      final terms = find.byKey(const Key('start_link_terms'));
      final vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical);
      await tester.scrollUntilVisible(privacy, 300, scrollable: vertical.first);
      await settle(tester, 2);
      expect(privacy, findsOneWidget);
      expect(terms, findsOneWidget);
      await tester.tap(privacy);
      await tester.tap(terms);
      expect(links, [LegalLinks.privacy(AppLang.ko), LegalLinks.terms(AppLang.ko)]);
      await closeScreen(tester);

      // A6: 영어 Bottle / Sample, 일본어 ボトル / サンプル + 동일 글자 크기 >= 10 + Semantics Full bottle / フルボトル
      for (final (lang, fullShort, fullSemantic) in const [
        (AppLang.en, 'Bottle', 'Full bottle'),
        (AppLang.ja, 'ボトル', 'フルボトル'),
      ]) {
        final semantics = tester.ensureSemantics();
        try {
          await bootScreen(tester, const StartScreen(), lang: lang, pro: free);
          final id = starterPerfumeIds[lang]!.first;
          await tester.tap(find.byKey(Key('start_tile_$id')));
          await settle(tester, 2);
          final fullText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(Key('start_kind_full_$id')),
              matching: find.byWidgetPredicate((w) => w is Text),
            ),
          );
          final sampleText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(Key('start_kind_sample_$id')),
              matching: find.byWidgetPredicate((w) => w is Text),
            ),
          );
          expect(fullText.data, fullShort);
          expect(fullText.style?.fontSize, greaterThanOrEqualTo(10));
          expect(fullText.style?.fontSize, sampleText.style?.fontSize);
          expect(tappableSemantics(tester, fullSemantic), isNotEmpty);
          await closeScreen(tester);
        } finally {
          semantics.dispose();
        }
      }
    });
  });

  group('A7. 컬렉션 카드 배지 자리 분리(샘플=그림 위, 사고 싶어요=브랜드 위) & 영어 "Want it"', () {
    testWidgets('샘플은 그림 위, 사고 싶어요는 브랜드 이름 위에 있고 영어 표기가 Want it이다', (tester) async {
      final c = await bootScreen(
        tester,
        const CatalogScreen(),
        lang: AppLang.en,
        pro: free,
        size: const Size(320, 640),
        collection: const {'lelabo_santal33'},
      );
      c
          .read(bottleSettingsProvider.notifier)
          .set(
            'lelabo_santal33',
            const BottleSetting(kind: BottleKind.sample, decision: BottleDecision.buy),
          );
      await settle(tester, 2);
      await tester.tap(find.text('My collection').first);
      await settle(tester, 3);
      final sampleRect = tester.getRect(find.text('Sample').first);
      final wantRect = tester.getRect(find.text('Want it').first);
      final brandRect = tester.getRect(find.text('Le Labo').first);
      expect(wantRect.top, greaterThan(sampleRect.bottom));
      expect(wantRect.bottom, lessThanOrEqualTo(brandRect.top + 2));
      await closeScreen(tester);
    });
  });

  group('A8·A11. 다시 묻기 부위 합치기 & 답한 뒤 "다시 고르기" (24시간 경계·중복 집계 방지)', () {
    test('wearCheckPartsSummary가 좌우 같은 횟수를 합치고 일기 카드 summaryOf는 그대로 둔다', () {
      L.current = AppLang.ko;
      expect(wearCheckPartsSummary(const {BodyPart.wristL: 1, BodyPart.wristR: 1}), '손목 2번');
      expect(
        wearCheckPartsSummary(const {BodyPart.wristL: 1, BodyPart.wristR: 2}),
        '왼쪽 손목 1번 · 오른쪽 손목 2번',
      );
      expect(
        SprayLog.summaryOf(const {BodyPart.wristL: 1, BodyPart.wristR: 1}),
        '왼쪽 손목 1 · 오른쪽 손목 1',
      );
      L.current = AppLang.en;
      expect(wearCheckPartsSummary(const {BodyPart.wristL: 1, BodyPart.wristR: 1}), 'Wrists ×2');
      L.current = AppLang.ja;
      expect(wearCheckPartsSummary(const {BodyPart.wristL: 1, BodyPart.wristR: 1}), '手首 2回');
    });

    testWidgets('다시 고르는 동안 원래 답이 남고, 다시 답해도 sampleRechecked는 1번만 세고, 물은 때부터 하루가 지나면 단추가 숨는다', (
      tester,
    ) async {
      var now = DateTime(2026, 12, 26, 14, 0);
      final sent = <Map<String, Object>>[];
      final session = UsageSession(
        platform: UsagePlatform.android,
        major: 1,
        saved: null,
        now: () => now,
        elapsed: () => Duration.zero,
        save: (_) async {},
        send: (data, reserve) async {
          if (await reserve()) sent.add(data);
        },
      );
      final c = await bootScreen(
        tester,
        const Scaffold(body: HomeScreen()),
        pro: free,
        collection: const {'lelabo_santal33'},
        overrides: [
          weatherProvider.overrideWith(_StaticWeather.new),
          diaryClockProvider.overrideWith(
            (_) =>
                () => now,
          ),
          usageSessionProvider.overrideWithValue(session),
        ],
      );
      await c.read(usageProvider.notifier).answer(usage: true, crash: false);
      c
          .read(bottleSettingsProvider.notifier)
          .set('lelabo_santal33', const BottleSetting(kind: BottleKind.sample));
      c
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'repick-1',
              perfumeId: 'lelabo_santal33',
              sprayedAt: now.subtract(const Duration(hours: 4)),
              occasion: Occasion.beforeWork,
              points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
            ),
          );
      await settle(tester, 3);

      // A8: 좌우 손목 1씩 -> '손목 2번'
      expect(shownText('손목 2번'), findsOneWidget);

      // 1차 답변 -> 다시 고르기 단추 표시 + sampleRechecked 1회
      await tester.tap(find.byKey(const Key('wear_check_stay_soft')));
      await settle(tester, 1);
      await tester.tap(find.byKey(const Key('wear_check_again_no')));
      await settle(tester, 3);
      expect(find.byKey(const Key('wear_check_repick_button')), findsOneWidget);
      await c.read(usageProvider.notifier).settled();
      expect(sent.where((e) => e['milestone'] == 'sampleRechecked'), hasLength(1));

      // A11: 다시 고르기 -> 질문 카드가 다시 열리지만, 하나만 고르고 닫으면 원래 답이 그대로 남음
      final first = c.read(logsProvider).single.check!;
      await tester.tap(find.byKey(const Key('wear_check_repick_button')));
      await settle(tester, 3);
      expect(c.read(logsProvider).single.check, first);
      await tester.tap(find.byKey(const Key('wear_check_stay_strong')));
      await settle(tester, 1);
      await tester.tap(find.byKey(const Key('wear_check_close')));
      await settle(tester, 3);
      expect(c.read(logsProvider).single.check, first);
      expect(find.byKey(const Key('wear_check_stay_strong')), findsNothing);

      // 닫아도 다시 고르기는 남아 있고, 앞에서 고르다 만 것은 이어지지 않음
      await tester.tap(find.byKey(const Key('wear_check_repick_button')));
      await settle(tester, 3);
      await tester.tap(find.byKey(const Key('wear_check_again_yes')));
      await settle(tester, 1);
      expect(c.read(logsProvider).single.check, first);
      await tester.tap(find.byKey(const Key('wear_check_again_yes')));
      await settle(tester, 1);

      // 다시 답해도 sampleRechecked는 추가 전송되지 않음
      await tester.tap(find.byKey(const Key('wear_check_stay_strong')));
      await settle(tester, 1);
      await tester.tap(find.byKey(const Key('wear_check_again_yes')));
      await settle(tester, 3);
      expect(c.read(logsProvider).single.check?.again, WearAgain.yes);
      await c.read(usageProvider.notifier).settled();
      expect(sent.where((e) => e['milestone'] == 'sampleRechecked'), hasLength(1));

      // 10시에 뿌리고 12시에 물었으므로 다음 날 12시 전까지는 고칠 수 있고, 그 뒤에는 단추가 숨음
      now = DateTime(2026, 12, 27, 11, 59);
      c.invalidate(diaryClockProvider);
      await settle(tester, 2);
      expect(find.byKey(const Key('wear_check_repick_button')), findsOneWidget);
      now = DateTime(2026, 12, 27, 12);
      c.invalidate(diaryClockProvider);
      await settle(tester, 2);
      expect(find.byKey(const Key('wear_check_repick_button')), findsNothing);
      await closeScreen(tester);
    });
  });

  group('A9·A12. 내 병 머리줄 배지 단순화 & 산 날 지우기(X) 별도 Semantics·48dp', () {
    testWidgets('머리줄 배지에 남은 양 상태만 나오고 산 날 지우기 X가 별도 48dp 터치·Semantics를 가진다', (tester) async {
      final delina = perfumeById('pdm_delina')!;
      final semantics = tester.ensureSemantics();
      try {
        final c = await bootScreen(
          tester,
          PerfumeDetailScreen(perfume: delina),
          pro: free,
          size: const Size(390, 2200),
          collection: {delina.id},
        );
        c
            .read(bottleSettingsProvider.notifier)
            .set(
              delina.id,
              BottleSetting(kind: BottleKind.full, ml: 75, boughtOn: DateTime(2026, 3, 12)),
            );
        await settle(tester, 3);

        // A9: 머리줄 배지는 '새 병'만 표시('본품 · 75ml · 새 병' 아님)
        expect(find.text('본품 · 75ml · 새 병'), findsNothing);
        expect(find.text('새 병'), findsOneWidget);

        // A12: 산 날 지우기 버튼이 48dp 이상이고 excludeSemantics 밖에서 따로 읽히고 눌림
        final clearBtn = find.byKey(const Key('my_bottle_bought_on_clear'));
        expect(clearBtn, findsOneWidget);
        final clearSize = tester.getSize(clearBtn);
        expect(clearSize.width, greaterThanOrEqualTo(48));
        expect(clearSize.height, greaterThanOrEqualTo(48));
        expect(tappableSemantics(tester, '산 날 지우기'), isNotEmpty);

        await tester.tap(clearBtn);
        await settle(tester, 2);
        expect(c.read(bottleSettingsProvider)[delina.id]?.boughtOn, isNull);
        await closeScreen(tester);
      } finally {
        semantics.dispose();
      }
    });
  });

  group('A10. 살까 말까 공유 카드 종이 높이 약 70% & 일본어 5개 기록 넘침 없음', () {
    testWidgets('공유 카드에서 일기장 종이가 카드 높이의 65% 이상을 차지하고 일본어 5개 기록에서도 넘치지 않는다', (tester) async {
      final santal = perfumeById('lelabo_santal33')!;
      final logs = [
        for (var i = 0; i < 5; i++)
          SprayLog(
            id: 'sh-$i',
            perfumeId: santal.id,
            sprayedAt: DateTime(2026, 12, 10 + i, 9),
            occasion: Occasion.values[i % 4],
            weatherTempC: 4.0 + i,
            points: const {BodyPart.wristL: 1},
            check: WearCheck(
              stay: ScentStay.soft,
              again: i < 3 ? WearAgain.yes : WearAgain.maybe,
              answeredAt: DateTime(2026, 12, 10 + i, 13),
            ),
          ),
      ];
      final verdict = sampleVerdictFor(santal.id, logs);

      for (final lang in const [AppLang.ko, AppLang.ja]) {
        await bootScreen(
          tester,
          opener((ctx) => showVerdictShareCardSheet(ctx, perfume: santal, verdict: verdict)),
          lang: lang,
          collection: {santal.id},
        );
        await tester.tap(find.text('open'));
        await settle(tester, 5);
        expect(tester.takeException(), isNull, reason: 'lang=${lang.name}');

        final poster = find.byKey(const Key('verdict_share_poster'));
        final paper = find.byKey(const Key('verdict_share_paper'));
        expect(poster, findsOneWidget);
        expect(paper, findsOneWidget);
        final posterH = tester.getSize(poster).height;
        final paperH = tester.getSize(paper).height;
        expect(paperH / posterH, greaterThanOrEqualTo(0.64), reason: 'lang=${lang.name}');
        await closeScreen(tester);
      }
    });
  });
}
