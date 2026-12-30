import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/crash_reporting.dart';
import 'package:fragrance_diary/core/hidden_bottles.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/usage/usage.dart';
import 'package:fragrance_diary/data/auth_user.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/sample_verdict.dart';
import 'package:fragrance_diary/data/starter_perfumes.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/auth/login_screen.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/custom_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/my_bottle_card.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/home/wear_check_card.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/features/start/first_record_sheet.dart';
import 'package:fragrance_diary/features/start/start_screen.dart';
import 'package:fragrance_diary/features/verdict/sample_verdict_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/bottle_art.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';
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

class _FixedHidden implements HiddenBottleSource {
  const _FixedHidden(this.ids);
  final Set<String> ids;
  @override
  Future<Set<String>> hiddenBottles() async => ids;
}

class _FakeCrash extends CrashReporting {
  @override
  bool enabled = false;
  @override
  bool get available => true;
  @override
  Future<bool> setEnabled(bool value) async {
    enabled = value;
    return true;
  }
}

/// 12-17·12-19에 카탈로그에서 뺀 향수 목록(`test/removed_perfume_test.dart`와 같음).
const _removedPerfumeIds = {
  'miumiu_twist',
  'lancome_idole_aura',
  'lancome_idole_nectar',
  'tamburins_haystacks',
  'tamburins_wood_salt_beach',
  'tamburins_holy_metal',
  'tamburins_unknown_oud',
  'smn_iris',
  'smn_bizzarria',
  'smn_acqua_della_regina',
  'smn_rosa_novella',
  'smn_pot_pourri',
  'prada_infusion_de_mandarine',
  'armaf_club_de_nuit_intense_man_limited_edition_parfum',
  'bvlgari_au_the_vert',
  'bvlgari_au_the_blanc',
};

/// 12-19 상표 점검에서 모양 등록이 확인된 병 그림 키(시작 화면에서 피합니다).
const _trademarkShapeKeys = {
  'b17_chanel_classic',
  'b24_chanel_leau',
  'b24_coco_edp',
  'b24_coco_mad',
  'b24_coco_noir',
  'b9_mj_daisy',
  'b21_jpg_classique',
  'b24_jado_edp',
};

void main() {
  setUpAll(loadKoreanFont);
  tearDown(() => L.current = AppLang.ko);

  group('1. 시작 화면 인기 향수 24개 데이터', () {
    test('3개 언어 모두 24개 같은 향수이고, 카탈로그·병 그림이 실존하며 첫 9칸 브랜드가 겹치지 않는다', () {
      final byId = {for (final p in sampleCatalog) p.id: p};
      final koSet = starterPerfumeIds[AppLang.ko]!.toSet();
      expect(koSet, hasLength(24));

      for (final lang in AppLang.values) {
        final ids = starterPerfumeIds[lang]!;
        expect(ids, hasLength(24), reason: lang.name);
        expect(ids.toSet(), koSet, reason: '${lang.name}도 같은 24종이어야 함');

        final resolved = starterPerfumesFor(lang, sampleCatalog);
        expect(resolved, hasLength(24), reason: lang.name);

        for (final p in resolved) {
          expect(byId.containsKey(p.id), isTrue, reason: p.id);
          expect(_removedPerfumeIds.contains(p.id), isFalse, reason: p.id);
          expect(replacedPerfumeIds.containsKey(p.id), isFalse, reason: p.id);
          final asset = bottleAssetPathFor(p);
          expect(asset, isNotNull, reason: '${p.id} 병 그림 누락');
          expect(File(asset!).existsSync(), isTrue, reason: '$asset 파일 없음');
          expect(_trademarkShapeKeys.contains(p.bottleKey ?? p.id), isFalse, reason: p.id);
        }

        // 첫 아홉 칸에 같은 브랜드가 두 번 나오지 않음
        final firstNineBrands = resolved.take(9).map((p) => p.brand).toSet();
        expect(firstNineBrands, hasLength(9), reason: '${lang.name} 첫 9칸 브랜드 중복');
      }

      // 언어마다 순서가 다름
      expect(starterPerfumeIds[AppLang.ko], isNot(starterPerfumeIds[AppLang.en]));
      expect(starterPerfumeIds[AppLang.ko], isNot(starterPerfumeIds[AppLang.ja]));
      expect(starterPerfumeIds[AppLang.en], isNot(starterPerfumeIds[AppLang.ja]));
    });

    testWidgets('원격 숨김 목록(hidden_bottles)에 든 향수는 기본 병 일러스트로 보인다', (tester) async {
      final firstId = starterPerfumeIds[AppLang.ko]!.first;
      await bootScreen(
        tester,
        const StartScreen(),
        pro: free,
        overrides: [
          hiddenBottleSourceProvider.overrideWithValue(_FixedHidden({firstId})),
        ],
      );
      final tile = find.byKey(Key('start_tile_$firstId'));
      expect(find.descendant(of: tile, matching: find.byType(BottleArt)), findsOneWidget);
      await closeScreen(tester);
    });
  });

  group('1·2. 시작 화면 → 첫 기록 3번 탭 흐름 및 기존 사용자 보호', () {
    Future<ProviderContainer> bootApp(
      WidgetTester tester, {
      required bool onboardingDone,
      FakeAuthBackend? auth,
      Set<String> collection = const {},
      List<SprayLog> logs = const [],
      List<dynamic> extraOverrides = const [],
      AppLang lang = AppLang.ko,
      DateTime? clock,
    }) async {
      L.current = lang;
      SharedPreferences.setMockInitialValues({
        AppLangController.storageKey: lang.name,
        AuthController.onboardingKey: onboardingDone,
        PrefsDiaryStore.collectionKey: collection.toList(),
        if (logs.isNotEmpty)
          LogsController.storageKey: jsonEncode([for (final l in logs) l.toJson()]),
      });
      final prefs = await SharedPreferences.getInstance();
      final backend = auth ?? FakeAuthBackend();
      addTearDown(backend.close);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(backend),
          proOverride(free),
          weatherProvider.overrideWith(_StaticWeather.new),
          if (clock != null) diaryClockProvider.overrideWithValue(() => clock),
          ...extraOverrides.cast(),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const FragranceDiaryApp(showStartOverride: true),
        ),
      );
      await settle(tester, 5);
      return container;
    }

    testWidgets('이미 쓰던 사람(onboardingDone == true)에게는 시작 화면이 나오지 않고 기록·컬렉션이 남는다', (tester) async {
      final log = SprayLog(
        id: 'existing-1',
        perfumeId: 'byredo_blanche',
        sprayedAt: DateTime(2026, 12, 25, 10),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.wristL: 1},
      );
      final c = await bootApp(
        tester,
        onboardingDone: true,
        collection: const {'byredo_blanche'},
        logs: [log],
      );
      expect(find.byType(StartScreen), findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
      expect(c.read(collectionProvider), {'byredo_blanche'});
      expect(c.read(logsProvider).single.id, 'existing-1');
      await closeScreen(tester);
    });

    testWidgets('시작 화면 → 병 고르기(1) → 시작하기(2) → 기록하기(3), 세 번이면 첫 기록이 저장된다', (tester) async {
      final sent = <Map<String, Object>>[];
      var now = DateTime(2026, 12, 26, 11, 38);
      var elapsed = Duration.zero;
      final session = UsageSession(
        platform: UsagePlatform.android,
        major: 1,
        saved: null,
        now: () => now,
        elapsed: () => elapsed,
        save: (_) async {},
        send: (data, reserve) async {
          if (await reserve()) sent.add(data);
        },
      );
      final c = await bootApp(
        tester,
        onboardingDone: false,
        clock: now,
        extraOverrides: [
          usageSessionProvider.overrideWithValue(session),
          usageCrashProvider.overrideWithValue(_FakeCrash()),
        ],
      );
      expect(find.byType(StartScreen), findsOneWidget);

      // 0개일 때는 시작 단추가 비활성
      final submitBefore = tester.widget<FilledButton>(
        find.byKey(const Key('start_submit_button')),
      );
      expect(submitBefore.onPressed, isNull);

      // 1번째 탭: 블랑쉬 고르기
      await tester.tap(find.byKey(const Key('start_tile_byredo_blanche')));
      await settle(tester, 2);
      expect(find.text('1개 담고 시작하기'), findsOneWidget);

      // 2번째 탭: 시작하기 -> 컬렉션 저장 + 앱 진입 + 첫 기록 창 자동 열림
      await tester.tap(find.byKey(const Key('start_submit_button')));
      await settle(tester, 5);
      expect(c.read(authProvider).onboardingDone, isTrue);
      expect(c.read(collectionProvider), {'byredo_blanche'});
      expect(find.byType(AppShell), findsOneWidget);
      expect(find.byType(FirstRecordSheet), findsOneWidget);
      expect(find.text('첫 기록을 남겨 볼까요?'), findsOneWidget);

      // 3번째 탭: 기록하기 -> 손목 2번(왼·오른 손목 1번씩)으로 저장 (20초 경과 시뮬레이션)
      now = now.add(const Duration(seconds: 20));
      elapsed = const Duration(seconds: 20);
      await tester.tap(find.byKey(const Key('first_record_submit')));
      await settle(tester, 5);
      expect(find.byType(FirstRecordSheet), findsNothing);
      final logs = c.read(logsProvider);
      expect(logs, hasLength(1));
      expect(logs.single.perfumeId, 'byredo_blanche');
      expect(logs.single.points, const {BodyPart.wristL: 1, BodyPart.wristR: 1});
      expect(shownText('기록했어요'), findsOneWidget);

      // 숫자 집계(firstLogDay0 / firstLogFast)가 afterLogWrite로 기록되었는지 확인
      await c.read(usageProvider.notifier).answer(usage: true, crash: false);
      await c.read(usageProvider.notifier).settled();
      expect(sent.map((e) => e['milestone']), containsAll(['firstLogDay0', 'firstLogFast']));
      await closeScreen(tester);
    });

    testWidgets('오른쪽 위 로그인으로 로그인하면 시작 화면으로 돌아오지 않고 앱으로 들어간다', (tester) async {
      final auth = FakeAuthBackend(supported: const [SocialProvider.google]);
      SharedPreferences.setMockInitialValues({
        AppLangController.storageKey: 'ko',
        Age14Controller.storageKey: true,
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

      await tester.tap(find.byKey(const Key('start_login_button')));
      await settle(tester, 4);
      expect(find.byType(LoginScreen), findsOneWidget);

      await tester.tap(find.byKey(const Key('login_btn_google')));
      await settle(tester, 5);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(StartScreen), findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
      expect(container.read(authProvider).onboardingDone, isTrue);
      await closeScreen(tester);
    });

    testWidgets('본품/샘플 전환, 본품이 차면 샘플로 고르고 알림(페이월 없음), 찾기·선택 유지, 직접 등록이 동작한다', (tester) async {
      final c = await bootScreen(tester, const StartScreen(), pro: free);
      final koIds = starterPerfumeIds[AppLang.ko]!;

      // 5개 본품 선택
      for (var i = 0; i < freeLimitFor(BottleKind.full); i++) {
        await tester.tap(find.byKey(Key('start_tile_${koIds[i]}')));
        await settle(tester, 1);
      }
      expect(find.text('5개 담고 시작하기'), findsOneWidget);
      expect(find.byKey(const Key('start_limit_notice')), findsNothing);

      // 6번째는 본품 자리가 없으므로 결제 화면 없이 샘플로 고르고 한 줄로 알립니다.
      await tester.tap(find.byKey(Key('start_tile_${koIds[5]}')));
      await settle(tester, 2);
      expect(find.text('본품 5병이 다 차서 샘플로 골랐어요'), findsOneWidget);
      expect(find.text('6개 담고 시작하기'), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PaywallSheet'),
        findsNothing,
      );

      // 다시 눌러 빼고 첫 번째를 샘플로 바꾸면 본품 자리가 1개 생겨 6번째도 본품으로 담김
      await tester.tap(find.byKey(Key('start_tile_${koIds[5]}')));
      await settle(tester, 1);
      expect(find.text('5개 담고 시작하기'), findsOneWidget);
      await tester.tap(find.byKey(Key('start_kind_sample_${koIds[0]}')));
      await settle(tester, 1);
      await tester.tap(find.byKey(Key('start_tile_${koIds[5]}')));
      await settle(tester, 1);
      expect(find.byKey(const Key('start_limit_notice')), findsNothing);
      expect(find.text('6개 담고 시작하기'), findsOneWidget);

      // 검색 후 지워도 선택이 유지됨
      await tester.enterText(find.byKey(const Key('start_search_field')), '크리드 어벤투스');
      await settle(tester, 2);
      expect(find.byKey(const Key('start_tile_creed_aventus')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('start_search_field')), '없는향수xyz999');
      await settle(tester, 2);
      expect(find.textContaining('직접 등록하기'), findsOneWidget);

      // 직접 등록 화면을 열어도 페이월 없이 돌아오고 선택에 담김(본품이 찼으므로 샘플로 또는 안내)
      await tester.tap(find.textContaining('직접 등록하기'));
      await settle(tester, 3);
      expect(find.byType(CustomPerfumeScreen), findsOneWidget);
      await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
      await settle(tester, 2);

      // 검색 지워도 6개 선택 유지
      await tester.enterText(find.byKey(const Key('start_search_field')), '');
      await settle(tester, 2);
      expect(find.text('6개 담고 시작하기'), findsOneWidget);
      expect(c.read(collectionProvider), isEmpty); // 아직 시작하기 누르기 전

      // 본품 5·샘플 3이 모두 차면 더 고르지 않고 안내만 합니다.
      for (final id in koIds.skip(6).take(3)) {
        await tester.ensureVisible(find.byKey(Key('start_tile_$id')));
        await tester.tap(find.byKey(Key('start_tile_$id')));
        await settle(tester, 1);
      }
      expect(find.text('8개 담고 시작하기'), findsOneWidget);
      expect(find.textContaining('샘플로 골랐어요'), findsNothing);
      expect(find.byKey(const Key('start_limit_notice')), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('백업 불러오기를 누르면 앱으로 들어가 설정의 백업 자리를 연다', (tester) async {
      await bootApp(tester, onboardingDone: false);
      expect(find.byType(StartScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('start_restore_button')));
      await settle(tester, 6);
      expect(find.byType(AppShell), findsOneWidget);
      expect(find.text('내 일기 지키기'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('첫 기록 창: 목 2번 · 옷 1번 · 직접 고르기 · 닫기 후 재표시 없음', (tester) async {
      final c = await bootScreen(
        tester,
        opener(
          (ctx) =>
              showFirstRecordSheet(ctx, perfumeIds: const ['byredo_blanche', 'lelabo_santal33']),
        ),
        collection: const {'byredo_blanche', 'lelabo_santal33'},
        pro: free,
      );

      // 목 2번 저장
      await tester.tap(find.text('open'));
      await settle(tester, 4);
      await tester.tap(find.byKey(const Key('first_record_bottle_lelabo_santal33')));
      await settle(tester, 1);
      await tester.tap(find.byKey(const Key('first_record_preset_neck')));
      await settle(tester, 1);
      await tester.tap(find.byKey(const Key('first_record_submit')));
      await settle(tester, 4);
      expect(c.read(logsProvider).single.perfumeId, 'lelabo_santal33');
      expect(c.read(logsProvider).single.points, const {BodyPart.neckL: 1, BodyPart.neckR: 1});

      // 직접 고르기 -> RecordSheet가 그 향수로 열림
      await tester.tap(find.text('open'));
      await settle(tester, 4);
      await tester.tap(find.byKey(const Key('first_record_preset_custom')));
      await settle(tester, 4);
      expect(find.byType(FirstRecordSheet), findsNothing);
      expect(find.byType(RecordSheet), findsOneWidget);
      final sheet = tester.widget<RecordSheet>(find.byType(RecordSheet));
      expect(sheet.initial?.id, 'byredo_blanche');
      await closeScreen(tester);
    });
  });

  group('3. 홈 다시 묻기 카드', () {
    testWidgets('샘플 2~24시간 기록에만 보이고, 한 답만 고르고 닫으면 저장하지 않으며, 두 답 저장 시 조용히 다음 상태로 바뀐다', (
      tester,
    ) async {
      final now = DateTime(2026, 12, 26, 14, 0);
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
          diaryClockProvider.overrideWithValue(() => now),
          usageSessionProvider.overrideWithValue(session),
          usageCrashProvider.overrideWithValue(_FakeCrash()),
        ],
      );
      await c.read(usageProvider.notifier).answer(usage: true, crash: false);
      c
          .read(bottleSettingsProvider.notifier)
          .set('lelabo_santal33', const BottleSetting(kind: BottleKind.sample));

      // 기록 없을 때는 카드 없음
      await settle(tester, 2);
      expect(find.byType(WearCheckCard, skipOffstage: false), findsOneWidget);
      expect(find.byKey(const Key('wear_check_card')), findsNothing);

      // 4시간 전 단독 샘플 기록 1건 추가
      final firstLog = SprayLog(
        id: 'wear-1',
        perfumeId: 'lelabo_santal33',
        sprayedAt: now.subtract(const Duration(hours: 4)),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
      );
      c.read(logsProvider.notifier).add(firstLog);
      await settle(tester, 3);
      expect(find.byKey(const Key('wear_check_card')), findsOneWidget);
      expect(find.text('아까 그 향, 지금 어때요?'), findsOneWidget);

      // 답 하나만 누르고 닫기 -> 저장되지 않음
      await tester.tap(find.byKey(const Key('wear_check_stay_soft')));
      await settle(tester, 1);
      await tester.tap(find.byKey(const Key('wear_check_close')));
      await settle(tester, 2);
      expect(find.byKey(const Key('wear_check_card')), findsNothing);
      expect(c.read(logsProvider).single.check, isNull);

      // 새 기록 3개째(이전 2개는 이미 답변 있음) 추가 -> 두 질문 답하면 "결과 보기"로 조용히 전환
      final prev1 = SprayLog(
        id: 'prev-1',
        perfumeId: 'lelabo_santal33',
        sprayedAt: now.subtract(const Duration(days: 3)),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.wristL: 1},
        check: WearCheck(
          stay: ScentStay.soft,
          again: WearAgain.yes,
          answeredAt: now.subtract(const Duration(days: 3) - const Duration(hours: 4)),
        ),
      );
      final prev2 = SprayLog(
        id: 'prev-2',
        perfumeId: 'lelabo_santal33',
        sprayedAt: now.subtract(const Duration(days: 2)),
        occasion: Occasion.goingOut,
        points: const {BodyPart.wristL: 1},
        check: WearCheck(
          stay: ScentStay.strong,
          again: WearAgain.maybe,
          answeredAt: now.subtract(const Duration(days: 2) - const Duration(hours: 3)),
        ),
      );
      final third = SprayLog(
        id: 'wear-3',
        perfumeId: 'lelabo_santal33',
        sprayedAt: now.subtract(const Duration(hours: 3)),
        occasion: Occasion.beforeDate,
        points: const {BodyPart.neckL: 2},
      );
      c.read(logsProvider.notifier)
        ..add(prev1)
        ..add(prev2)
        ..add(third);
      await settle(tester, 3);
      expect(find.byKey(const Key('wear_check_card')), findsOneWidget);

      await tester.tap(find.byKey(const Key('wear_check_stay_soft')));
      await settle(tester, 1);
      await tester.tap(find.byKey(const Key('wear_check_again_yes')));
      await settle(tester, 4);

      expect(find.textContaining('고마워요'), findsNothing);
      expect(find.byKey(const Key('wear_check_verdict_button')), findsOneWidget);
      await c.read(usageProvider.notifier).settled();
      expect(sent.map((e) => e['milestone']), contains('sampleRechecked'));

      // 결과 보기 탭 -> 결과 화면 열리고 카드 사라짐
      await tester.tap(find.byKey(const Key('wear_check_verdict_button')));
      await settle(tester, 4);
      expect(find.byType(SampleVerdictScreen), findsOneWidget);
      expect(c.read(openedVerdictsProvider), contains('lelabo_santal33'));
      await c.read(usageProvider.notifier).settled();
      expect(sent.map((e) => e['milestone']), contains('verdictOpened'));
      await closeScreen(tester);
    });
  });

  group('4. 살까 말까 결과 화면 & 공유 카드', () {
    test('한국어 10까지 한글 수사 및 모든 분기 문장이 정확하다', () {
      SprayLog mk(int i, ScentStay stay, WearAgain again, {int hours = 4}) => SprayLog(
        id: 'l$i',
        perfumeId: 'lelabo_santal33',
        sprayedAt: DateTime(2026, 12, 1 + i, 10),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.wristL: 1},
        check: WearCheck(
          stay: stay,
          again: again,
          answeredAt: DateTime(2026, 12, 1 + i, 10 + hours),
        ),
      );

      L.current = AppLang.ko;
      // 3번 중 2번 yes
      final vYes = sampleVerdictFor('lelabo_santal33', [
        mk(0, ScentStay.soft, WearAgain.yes),
        mk(1, ScentStay.soft, WearAgain.yes),
        mk(2, ScentStay.gone, WearAgain.maybe),
      ]);
      expect(verdictHeadline(vYes), '세 번 중 두 번,\n또 뿌리고 싶었어요');
      expect(verdictLongevityLine(vYes), '4시간 뒤에도 은은하게 남았어요');

      // 3번 중 2번 no + 향 남지 않음
      final vNo = sampleVerdictFor('lelabo_santal33', [
        mk(0, ScentStay.gone, WearAgain.no),
        mk(1, ScentStay.gone, WearAgain.no),
        mk(2, ScentStay.gone, WearAgain.maybe),
      ]);
      expect(verdictHeadline(vNo), '세 번 중 두 번은\n손이 가지 않았어요');
      expect(verdictLongevityLine(vNo), '다시 물었을 때는 향이 남지 않았어요');

      // 반반
      final vSplit = sampleVerdictFor('lelabo_santal33', [
        mk(0, ScentStay.soft, WearAgain.yes),
        mk(1, ScentStay.soft, WearAgain.no),
        mk(2, ScentStay.soft, WearAgain.maybe),
      ]);
      expect(verdictHeadline(vSplit), '아직은 마음이\n반반이에요');

      // 5번 중 4번
      final vFive = sampleVerdictFor('lelabo_santal33', [
        for (var i = 0; i < 4; i++) mk(i, ScentStay.strong, WearAgain.yes, hours: 5),
        mk(4, ScentStay.soft, WearAgain.maybe),
      ]);
      expect(verdictHeadline(vFive), '다섯 번 중 네 번,\n또 뿌리고 싶었어요');
    });

    testWidgets('최근 5개·이전 기록 더 보기, 결정 저장·변경, 3번째 향수 페이월, 공유 카드에 가격 미노출', (tester) async {
      final santal = perfumeById('lelabo_santal33')!;
      final logs = [
        for (var i = 0; i < 6; i++)
          SprayLog(
            id: 'v-$i',
            perfumeId: santal.id,
            sprayedAt: DateTime(2026, 12, 10 + i, 9),
            occasion: Occasion.values[i % 4],
            weatherTempC: 4.0 + i,
            points: const {BodyPart.wristL: 1},
            check: WearCheck(
              stay: ScentStay.soft,
              again: i < 4 ? WearAgain.yes : WearAgain.maybe,
              answeredAt: DateTime(2026, 12, 10 + i, 13),
            ),
          ),
      ];
      final c = await bootScreen(
        tester,
        SampleVerdictScreen(perfume: santal),
        pro: free,
        collection: {santal.id},
      );
      c
          .read(bottleSettingsProvider.notifier)
          .set(
            santal.id,
            const BottleSetting(
              kind: BottleKind.sample,
              price: BottlePrice(amount: 320000, currency: PriceCurrency.krw),
            ),
          );
      for (final l in logs) {
        c.read(logsProvider.notifier).add(l);
      }
      await settle(tester, 4);

      // 최근 5개만 먼저 보이고, "이전 기록 더 보기"로 6번째(12/10)가 열림
      expect(find.text('12/10'), findsNothing);
      expect(find.text('12/15'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('verdict_show_more')));
      await tester.tap(find.byKey(const Key('verdict_show_more')));
      await settle(tester, 2);
      expect(find.text('12/10'), findsOneWidget);

      // 결정 저장 & 변경
      await tester.ensureVisible(find.byKey(const Key('verdict_decision_buy')));
      await tester.tap(find.byKey(const Key('verdict_decision_buy')));
      await settle(tester, 2);
      expect(c.read(bottleSettingsProvider)[santal.id]?.decision, BottleDecision.buy);

      await tester.ensureVisible(find.byKey(const Key('verdict_decision_sampleEnough')));
      await tester.tap(find.byKey(const Key('verdict_decision_sampleEnough')));
      await settle(tester, 2);
      expect(c.read(bottleSettingsProvider)[santal.id]?.decision, BottleDecision.sampleEnough);

      // 공유 아이콘 -> 9:16 공유 카드에 AROMEMO 로고 있고 산 값(320,000)은 절대 나오지 않음
      await tester.tap(find.byKey(const Key('verdict_share_button')));
      await settle(tester, 4);
      expect(shownText('AROMEMO'), findsOneWidget);
      expect(shownText('320,000'), findsNothing);
      expect(shownText('한 번 쓸 때'), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('무료는 처음 2개 향수까지만 결과를 열고 3번째는 페이월을 띄운다', (tester) async {
      final p3 = perfumeById('pdm_delina')!;
      final c = await bootScreen(
        tester,
        Consumer(
          builder: (context, ref, _) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => openSampleVerdict(context, ref, p3),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        pro: free,
        collection: {p3.id},
      );
      await c.read(openedVerdictsProvider.notifier).markOpened('lelabo_santal33');
      await c.read(openedVerdictsProvider.notifier).markOpened('byredo_blanche');
      await tester.tap(find.text('open'));
      await settle(tester, 4);
      expect(find.byType(SampleVerdictScreen), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PaywallSheet'),
        findsOneWidget,
      );
      await closeScreen(tester);
    });
  });

  group('5. 향수 상세 내 병 & 산 값·공유 카드 비노출', () {
    for (final lang in [AppLang.ko, AppLang.en]) {
      testWidgets('다 쓰는 때의 "약 N개월 후"가 두 줄로 갈라지지 않는다 (${lang.name})', (tester) async {
        final now = DateTime(2026, 12, 27, 12);
        final delina = perfumeById('pdm_delina')!;
        final c = await bootScreen(
          tester,
          PerfumeDetailScreen(perfume: delina),
          lang: lang,
          size: const Size(340, 2400),
          collection: {delina.id},
          overrides: [diaryClockProvider.overrideWithValue(() => now)],
        );
        for (var i = 0; i < 6; i++) {
          c
              .read(logsProvider.notifier)
              .add(
                SprayLog(
                  id: 'run-$i',
                  perfumeId: delina.id,
                  sprayedAt: now.subtract(Duration(days: i * 7)),
                  occasion: Occasion.beforeWork,
                  points: const {BodyPart.neckL: 7},
                ),
              );
        }
        await settle(tester, 3);
        final head = lang == AppLang.ko ? '약' : 'in';
        final line = find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text
                  .toPlainText()
                  .replaceAll('\u2060', '')
                  .contains(lang == AppLang.ko ? '속도면' : 'At this pace'),
        );
        expect(line, findsOneWidget);
        for (var width = 340.0; width <= 440; width += 4) {
          tester.view.physicalSize = Size(width, 2400);
          await settle(tester, 1);
          final paragraph = tester.renderObject<RenderParagraph>(line);
          final text = paragraph.text.toPlainText();
          final from = text.indexOf(head, text.lastIndexOf('·'));
          final tops = {
            for (final box in paragraph.getBoxesForSelection(
              TextSelection(baseOffset: from, extentOffset: text.length),
            ))
              box.top.round(),
          };
          expect(tops, hasLength(1), reason: '$width $text');
        }
      });
    }

    testWidgets('컬렉션에 담은 본품: 산 값 입력·1회당 값·지난달 대비 손글씨·재구매·잘못된 값 거부', (tester) async {
      final delina = perfumeById('pdm_delina')!;
      final now = DateTime(2026, 12, 26, 14);
      final c = await bootScreen(
        tester,
        PerfumeDetailScreen(perfume: delina),
        pro: free,
        size: const Size(390, 2400),
        collection: {delina.id},
        overrides: [diaryClockProvider.overrideWithValue(() => now)],
      );
      // 지난달 1회 + 이번 달 1회 = 총 2회 (지난달보다 내려감)
      c.read(logsProvider.notifier)
        ..add(
          SprayLog(
            id: 'nov-1',
            perfumeId: delina.id,
            sprayedAt: DateTime(2026, 11, 20, 9),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.neckL: 2},
          ),
        )
        ..add(
          SprayLog(
            id: 'dec-1',
            perfumeId: delina.id,
            sprayedAt: DateTime(2026, 12, 10, 9),
            occasion: Occasion.goingOut,
            points: const {BodyPart.wristL: 2},
          ),
        );
      await settle(tester, 3);

      expect(find.byType(MyBottleCard), findsOneWidget);
      expect(shownText('산 값을 적으면 한 번 쓸 때 값을 볼 수 있어요'), findsOneWidget);
      expect(shownText('산 값은 공유 카드에 나오지 않아요.'), findsOneWidget);
      expect(find.byKey(const Key('my_bottle_rebuy_yes')), findsOneWidget);

      // 산 값 입력: 잘못된 값(0)은 저장 안 됨
      await tester.ensureVisible(find.byKey(const Key('my_bottle_price_row')));
      await tester.tap(find.byKey(const Key('my_bottle_price_row')));
      await settle(tester, 3);
      await tester.enterText(find.byKey(const Key('price_input_field')), '0');
      await settle(tester, 1);
      final saveDisabled = tester.widget<FilledButton>(find.byKey(const Key('price_save_button')));
      expect(saveDisabled.onPressed, isNull);

      // 정상 값 320000 저장 -> 한 번 쓸 때 ₩160,000 + 지난달보다 ₩160,000 내려갔어요
      await tester.enterText(find.byKey(const Key('price_input_field')), '320000');
      await settle(tester, 1);
      await tester.tap(find.byKey(const Key('price_save_button')));
      await settle(tester, 3);
      expect(
        c.read(bottleSettingsProvider)[delina.id]?.price,
        const BottlePrice(amount: 320000, currency: PriceCurrency.krw),
      );
      expect(shownText('한 번 쓸 때 160,000원'), findsOneWidget);
      expect(find.bySemanticsLabel('지난달보다 160,000원 내려갔어요'), findsOneWidget);

      // 다 쓰면 또 살까요? -> 또 살래요
      await tester.ensureVisible(find.byKey(const Key('my_bottle_rebuy_yes')));
      await tester.tap(find.byKey(const Key('my_bottle_rebuy_yes')));
      await settle(tester, 2);
      expect(c.read(bottleSettingsProvider)[delina.id]?.rebuy, isTrue);

      // 샘플로 바꾸면 "다 쓰면 또 살까요?" 숨김 + 샘플 결과 진행 표시
      await tester.ensureVisible(find.byKey(const Key('my_bottle_kind_row')));
      await tester.tap(find.byKey(const Key('my_bottle_kind_row')));
      await settle(tester, 2);
      await tester.tap(find.text('샘플').last);
      await settle(tester, 3);
      expect(c.read(bottleSettingsProvider)[delina.id]?.kind, BottleKind.sample);
      expect(find.byKey(const Key('my_bottle_rebuy_yes')), findsNothing);
      expect(shownText('살까 말까'), findsOneWidget);

      // 기록 공유 카드에 산 값이 나오지 않음을 검증
      await closeScreen(tester);
      final log = SprayLog(
        id: 'share-price',
        perfumeId: delina.id,
        sprayedAt: now,
        occasion: Occasion.beforeWork,
        points: const {BodyPart.neckL: 1},
      );
      final c2 = await bootScreen(
        tester,
        opener((ctx) => showLogShareCardSheet(ctx, log: log)),
        collection: {delina.id},
      );
      c2
          .read(bottleSettingsProvider.notifier)
          .set(
            delina.id,
            const BottleSetting(price: BottlePrice(amount: 320000, currency: PriceCurrency.krw)),
          );
      await tester.tap(find.text('open'));
      await settle(tester, 5);
      expect(shownText('320,000'), findsNothing);
      expect(shownText('160,000'), findsNothing);
      await closeScreen(tester);
    });
  });

  group('6. 컬렉션 표시(샘플·사고 싶어요·개수) & 일본어 フルボトル/サンプル', () {
    testWidgets('내 컬렉션에 본품·샘플 개수(무료/PRO)와 샘플·사고 싶어요 표시가 나온다', (tester) async {
      final c = await bootScreen(
        tester,
        const CatalogScreen(),
        pro: free,
        collection: const {'byredo_blanche', 'lelabo_santal33', 'pdm_delina'},
      );
      c
          .read(bottleSettingsProvider.notifier)
          .set(
            'lelabo_santal33',
            const BottleSetting(kind: BottleKind.sample, decision: BottleDecision.buy),
          );
      await settle(tester, 2);

      // 내 컬렉션 탭으로 이동
      await tester.tap(find.text('내 컬렉션').first);
      await settle(tester, 3);
      expect(find.byKey(const Key('collection_count_bar')), findsOneWidget);
      expect(shownText('본품 2/5 · 샘플 1/3'), findsOneWidget);
      expect(shownText('샘플'), findsWidgets);
      expect(shownText('사고 싶어요'), findsWidgets);
      await closeScreen(tester);

      // PRO는 "/5" "/3" 없이 개수만
      final cPro = await bootScreen(
        tester,
        const CatalogScreen(),
        pro: paid,
        collection: const {'byredo_blanche', 'lelabo_santal33'},
      );
      cPro
          .read(bottleSettingsProvider.notifier)
          .set('lelabo_santal33', const BottleSetting(kind: BottleKind.sample));
      await settle(tester, 2);
      await tester.tap(find.text('내 컬렉션').first);
      await settle(tester, 3);
      expect(shownText('본품 1 · 샘플 1'), findsOneWidget);
      expect(shownText('/5'), findsNothing);
      await closeScreen(tester);

      // 일본어: フルボトル · サンプル 사용, 現品 없음
      final cJa = await bootScreen(
        tester,
        const CatalogScreen(),
        lang: AppLang.ja,
        pro: free,
        collection: const {'byredo_blanche', 'lelabo_santal33'},
      );
      cJa
          .read(bottleSettingsProvider.notifier)
          .set(
            'lelabo_santal33',
            const BottleSetting(kind: BottleKind.sample, decision: BottleDecision.buy),
          );
      await settle(tester, 2);
      await tester.tap(find.text('マイコレクション').first);
      await settle(tester, 3);
      expect(shownText('フルボトル 1/5 · サンプル 1/3'), findsOneWidget);
      expect(shownText('現品'), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('기록 창에서도 샘플과 사고 싶어요 표시가 보인다', (tester) async {
      final c = await bootScreen(
        tester,
        RecordSheet(initial: perfumeById('lelabo_santal33')),
        pro: free,
        collection: const {'lelabo_santal33', 'byredo_blanche'},
      );
      c
          .read(bottleSettingsProvider.notifier)
          .set(
            'lelabo_santal33',
            const BottleSetting(kind: BottleKind.sample, decision: BottleDecision.buy),
          );
      await settle(tester, 3);
      expect(shownText('샘플'), findsWidgets);
      expect(shownText('사고 싶어요'), findsWidgets);
      await closeScreen(tester);
    });
  });
}
