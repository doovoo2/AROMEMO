import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/crash_reporting.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/legal_links.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/core/usage/usage.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/auth/login_screen.dart';
import 'package:fragrance_diary/features/history/backup_reminder_card.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/home/wear_check_card.dart';
import 'package:fragrance_diary/features/settings/crash_reporting_setting.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/features/settings/usage_consent_sheet.dart';
import 'package:fragrance_diary/features/settings/usage_setting.dart';
import 'package:fragrance_diary/features/start/first_record_sheet.dart';
import 'package:fragrance_diary/features/start/start_flow.dart';
import 'package:fragrance_diary/state/ads_controller.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/app_toast.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 26, 11));
}

class _FakeCrash extends CrashReporting {
  _FakeCrash({this.enabled = false});

  @override
  bool enabled;

  @override
  bool get available => true;

  final List<bool> changes = <bool>[];

  @override
  Future<bool> setEnabled(bool value) async {
    changes.add(value);
    enabled = value;
    return true;
  }
}

const _smokeSizes = <(String, Size)>[
  ('phone', Size(360, 740)),
  ('fold_cover', Size(372, 900)),
  ('fold_inner', Size(714, 832)),
  ('fold_ultra_inner', Size(757, 840)),
  ('fold_inner_landscape', Size(832, 714)),
  ('flip_main', Size(412, 1000)),
  ('flip_cover', Size(340, 330)),
];

List<SprayLog> _makeLogs(int count, DateTime anchor, {String perfumeId = 'lelabo_santal33'}) => [
  for (var i = 0; i < count; i++)
    SprayLog(
      id: 'p2-log-$i',
      perfumeId: perfumeId,
      sprayedAt: anchor.subtract(Duration(days: i, hours: 2)),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
    ),
];

void main() {
  setUpAll(loadKoreanFont);
  tearDown(() => L.current = AppLang.ko);

  group('7장. 백업 권유 카드 & 설정 마지막 백업', () {
    testWidgets('기록 10개 이상일 때 실제 개수와 함께 보이고 나중에(30일)·백업 완료 시 사라진다', (tester) async {
      var now = DateTime(2026, 12, 26, 12, 0);
      final c = await bootScreen(
        tester,
        const Scaffold(body: HistoryScreen()),
        size: const Size(360, 640),
        collection: const {'lelabo_santal33'},
        overrides: [
          diaryClockProvider.overrideWith(
            (_) =>
                () => now,
          ),
        ],
      );

      // 9개일 때는 안 보임
      for (final log in _makeLogs(9, now)) {
        c.read(logsProvider.notifier).add(log);
      }
      await settle(tester, 3);
      expect(find.byType(BackupReminderCard), findsOneWidget);
      expect(find.byKey(const Key('backup_reminder_card')), findsNothing);

      // 12개가 되면 실제 수(12개)와 함께 보이고 작은 폰(360×640)에서도 넘침 없음
      for (var i = 9; i < 12; i++) {
        c
            .read(logsProvider.notifier)
            .add(
              SprayLog(
                id: 'p2-extra-$i',
                perfumeId: 'lelabo_santal33',
                sprayedAt: now.subtract(Duration(days: i)),
                occasion: Occasion.goingOut,
                points: const {BodyPart.neckL: 2},
              ),
            );
      }
      await settle(tester, 3);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('backup_reminder_card')), findsOneWidget);
      expect(shownText('기록 12개가 이 폰에만 있어요'), findsOneWidget);

      // '나중에' 누르면 닫히고 29일째까지 숨어 있다가 30일째 다시 나타남
      await tester.tap(find.byKey(const Key('backup_reminder_later')));
      await settle(tester, 2);
      expect(find.byKey(const Key('backup_reminder_card')), findsNothing);

      now = now.add(const Duration(days: 29));
      c.invalidate(diaryClockProvider);
      await settle(tester, 2);
      expect(find.byKey(const Key('backup_reminder_card')), findsNothing);

      now = now.add(const Duration(days: 1));
      c.invalidate(diaryClockProvider);
      await settle(tester, 2);
      expect(find.byKey(const Key('backup_reminder_card')), findsOneWidget);

      // 백업이 끝나면 사라짐
      await c.read(lastBackupAtProvider.notifier).record(now);
      await settle(tester, 2);
      expect(find.byKey(const Key('backup_reminder_card')), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('백업 파일 만들기 단추는 설정의 암호화 백업 비밀번호 창을 직접 연다', (tester) async {
      final now = DateTime(2026, 12, 26, 12, 0);
      final store = (await tester.runAsync(() async {
        final dir = Directory.systemTemp.createTempSync('aromemo_p2_b7_');
        final s = await DriftDiaryStore.open(
          db: DiaryDatabase(NativeDatabase.memory()),
          photoDir: dir,
        );
        s.writeLogs(_makeLogs(10, now));
        await s.flush();
        addTearDown(() async {
          await s.close();
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        });
        return s;
      }))!;
      await bootScreen(
        tester,
        const Scaffold(body: HistoryScreen()),
        collection: const {'lelabo_santal33'},
        overrides: [
          diaryStoreProvider.overrideWithValue(store),
          diaryClockProvider.overrideWithValue(() => now),
        ],
      );
      await tester.tap(find.byKey(const Key('backup_reminder_create')));
      await settle(tester, 3);

      // 기존 파일 백업 비밀번호 입력 대화상자가 직접 열림
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(shownText('12자 이상의 비밀번호를 정해 따로 보관하세요'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await settle(tester, 2);
      await closeScreen(tester);
    });

    testWidgets('설정의 내 일기 지키기 맨 위에 마지막 백업 날짜(아직 없어요 / 12월 26일 / 다른 해)가 보인다', (tester) async {
      final now = DateTime(2026, 12, 26, 15, 0);
      final c = await bootScreen(
        tester,
        opener((ctx) => showSettingsSheet(ctx, scrollToBackup: true)),
        overrides: [diaryClockProvider.overrideWithValue(() => now)],
      );
      await tester.tap(find.text('open'));
      await settle(tester, 5);
      expect(find.byKey(const Key('settings_last_backup_row')), findsOneWidget);
      expect(shownText('마지막 백업'), findsOneWidget);
      expect(shownText('아직 없어요'), findsOneWidget);

      await c.read(lastBackupAtProvider.notifier).record(DateTime(2026, 12, 26, 11, 0));
      await settle(tester, 2);
      expect(shownText('12월 26일'), findsOneWidget);

      await c.read(lastBackupAtProvider.notifier).record(DateTime(2025, 11, 3, 11, 0));
      await settle(tester, 2);
      expect(shownText('2025년 11월 3일'), findsOneWidget);
      await closeScreen(tester);
    });
  });

  group('8장. 동의 창 (AppShell 진입 · 토스트 뒤 열림 · 동등 단추 · 따로 고르기 · dismiss)', () {
    testWidgets('AppShell은 첫 기록 창과 기록했어요 토스트가 모두 끝난 뒤 동의 창을 한 번만 연다', (tester) async {
      var now = DateTime(2026, 12, 26, 12, 0);
      var elapsed = Duration.zero;
      final crash = _FakeCrash();
      final sent = <Map<String, Object>>[];
      String? saved;
      final session = UsageSession(
        platform: UsagePlatform.android,
        major: 1,
        saved: saved,
        now: () => now,
        elapsed: () => elapsed,
        save: (v) async => saved = v,
        send: (data, reserve) async {
          if (await reserve()) sent.add(data);
        },
      );
      final santal = perfumeById('lelabo_santal33')!;
      SharedPreferences.setMockInitialValues({
        AppLangController.storageKey: 'ko',
        AuthController.onboardingKey: true,
        PrefsDiaryStore.collectionKey: [santal.id],
      });
      final prefs = await SharedPreferences.getInstance();
      final auth = FakeAuthBackend();
      addTearDown(auth.close);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          weatherProvider.overrideWith(_StaticWeather.new),
          diaryClockProvider.overrideWith(
            (_) =>
                () => now,
          ),
          usageSessionProvider.overrideWithValue(session),
          usageCrashProvider.overrideWithValue(crash),
        ],
      );
      addTearDown(container.dispose);

      // 시작 직후 첫 기록 창이 대기 중인 상태
      container.read(startNextActionProvider.notifier).openFirstRecord([santal.id]);

      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const FragranceDiaryApp()),
      );
      await settle(tester, 5);
      expect(find.byType(FirstRecordSheet), findsOneWidget);
      expect(find.byType(UsageConsentSheet), findsNothing);

      // 첫 기록 저장 -> FirstRecordSheet가 닫히고 '기록했어요' 토스트가 떠 있는 동안은 동의 창이 기다림
      now = now.add(const Duration(seconds: 10));
      elapsed += const Duration(seconds: 10);
      await tester.tap(find.byKey(const Key('first_record_submit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(FirstRecordSheet), findsNothing);
      expect(activeToastCount.value, greaterThan(0));
      expect(find.byType(UsageConsentSheet), findsNothing);

      // 눌러서 기록으로 갈 수 있는 토스트가 사라진 뒤(4s + fadeout) AppShell이 동의 창을 1회 염
      await tester.pump(const Duration(milliseconds: 4300));
      await settle(tester, 4);
      expect(activeToastCount.value, 0);
      expect(find.byType(UsageConsentSheet), findsOneWidget);

      // usageSummary()와 crashReportingDetails()가 그대로 들어감
      expect(shownText(usageSummary()), findsOneWidget);
      expect(shownText(crashReportingDetails()), findsOneWidget);

      // 두 단추의 크기와 색이 완전히 같음
      final declineBtn = find.byKey(const Key('consent_decline_button'));
      final acceptBtn = find.byKey(const Key('consent_accept_button'));
      expect(tester.getSize(declineBtn), tester.getSize(acceptBtn));
      final declineStyle = tester.widget<FilledButton>(declineBtn).style!;
      final acceptStyle = tester.widget<FilledButton>(acceptBtn).style!;
      expect(
        declineStyle.backgroundColor?.resolve(const {}),
        acceptStyle.backgroundColor?.resolve(const {}),
      );

      // '자세히'를 누르면 usageDetails()가 그대로 보임
      await tester.tap(find.byKey(const Key('consent_details_button')));
      await settle(tester, 3);
      expect(shownText(usageDetails()), findsOneWidget);
      await tester.tap(find.text('확인'));
      await settle(tester, 2);

      // 밖을 눌러 닫으면 dismiss()가 호출돼 1차 보류(consent == unknown)되고 같은 실행에서 다시 안 뜸
      await tester.tapAt(const Offset(10, 10));
      await settle(tester, 4);
      expect(find.byType(UsageConsentSheet), findsNothing);
      expect(container.read(usageProvider).consent, UsageConsent.unknown);
      expect(container.read(usageConsentAskProvider), isFalse);

      // 30분 뒤 재방문으로 ask가 다시 켜져도, 한 번 켠 실행 동안 두 번 뜨지 않음
      container.read(usageProvider.notifier).pause();
      now = now.add(const Duration(minutes: 40));
      elapsed += const Duration(minutes: 40);
      container.read(usageProvider.notifier).reopen();
      await settle(tester, 4);
      expect(container.read(usageConsentAskProvider), isTrue);
      expect(find.byType(UsageConsentSheet), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('따로 고르기: 기본 꺼짐, 이미 켠 오류 보고는 켜진 채로 고정되며 끌 수 없고, 개인정보 링크가 열린다', (tester) async {
      final now = DateTime(2026, 12, 26, 12, 0);
      final crash = _FakeCrash(enabled: true);
      final links = <Uri>[];
      final session = UsageSession(
        platform: UsagePlatform.android,
        major: 1,
        saved: null,
        now: () => now,
        elapsed: () => Duration.zero,
        save: (_) async {},
        send: (_, _) async {},
      );
      final c = await bootScreen(
        tester,
        opener((ctx) => showUsageConsentSheet(ctx)),
        overrides: [
          usageSessionProvider.overrideWithValue(session),
          usageCrashProvider.overrideWithValue(crash),
          legalUrlLauncherProvider.overrideWithValue((uri) async {
            links.add(uri);
            return true;
          }),
        ],
      );
      c.read(usageProvider.notifier).logSaved();
      await tester.tap(find.text('open'));
      await settle(tester, 4);

      // 개인정보처리방침 링크 동작
      await tester.ensureVisible(find.byKey(const Key('consent_privacy_link')));
      await tester.tap(find.byKey(const Key('consent_privacy_link')));
      expect(links, [LegalLinks.privacy(AppLang.ko)]);

      // 따로 고르기 펼치기
      await tester.ensureVisible(find.byKey(const Key('consent_choose_separately')));
      await tester.tap(find.byKey(const Key('consent_choose_separately')));
      await settle(tester, 3);

      final usageSwitch = tester.widget<SwitchListTile>(
        find.byKey(const Key('consent_switch_usage')),
      );
      final crashSwitch = tester.widget<SwitchListTile>(
        find.byKey(const Key('consent_switch_crash')),
      );
      expect(usageSwitch.value, isFalse);
      expect(crashSwitch.value, isTrue);
      // 이미 켠 오류 보고는 이 창에서 끌 수 없음
      expect(crashSwitch.onChanged, isNull);

      // 사용 숫자만 켜고 저장
      await tester.tap(find.byKey(const Key('consent_switch_usage')));
      await settle(tester, 2);
      await tester.tap(find.byKey(const Key('consent_save_separate')));
      await settle(tester, 4);
      expect(find.byType(UsageConsentSheet), findsNothing);
      expect(c.read(usageProvider).consent, UsageConsent.enabled);
      expect(crash.enabled, isTrue);
      expect(crash.changes, isEmpty);
      await closeScreen(tester);
    });
  });

  group('9장. 홈 로그인 카드 (다시 묻기 질문·완료 상태 모두 겹치지 않음)', () {
    testWidgets('다시 묻기 질문·완료 상태에서는 숨고, 닫으면 나타나며 로그인 화면 열기 및 닫기 영구 저장이 된다', (tester) async {
      final now = DateTime(2026, 12, 26, 14, 0);
      final auth = FakeAuthBackend(supported: const [SocialProvider.google]);
      final c = await bootScreen(
        tester,
        const Scaffold(body: HomeScreen()),
        auth: auth,
        collection: const {'lelabo_santal33'},
        overrides: [
          weatherProvider.overrideWith(_StaticWeather.new),
          diaryClockProvider.overrideWithValue(() => now),
        ],
      );
      c
          .read(bottleSettingsProvider.notifier)
          .set('lelabo_santal33', const BottleSetting(kind: BottleKind.sample));

      // 3개 기록 + 그중 1개가 다시 묻기 대상(4시간 전)
      c.read(logsProvider.notifier)
        ..add(
          SprayLog(
            id: 'ln-1',
            perfumeId: 'lelabo_santal33',
            sprayedAt: now.subtract(const Duration(hours: 4)),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
          ),
        )
        ..add(
          SprayLog(
            id: 'ln-2',
            perfumeId: 'lelabo_santal33',
            sprayedAt: now.subtract(const Duration(days: 2)),
            occasion: Occasion.goingOut,
            points: const {BodyPart.neckL: 1},
          ),
        )
        ..add(
          SprayLog(
            id: 'ln-3',
            perfumeId: 'lelabo_santal33',
            sprayedAt: now.subtract(const Duration(days: 3)),
            occasion: Occasion.goingOut,
            points: const {BodyPart.neckL: 1},
          ),
        );
      await settle(tester, 3);

      // 다시 묻기 질문 중 -> 로그인 카드 숨김
      expect(find.byKey(const Key('wear_check_card')), findsOneWidget);
      expect(find.byKey(const Key('login_nudge_card')), findsNothing);

      // 두 답을 눌러 완료 상태로 전환 -> 여전히 로그인 카드 숨김!
      await tester.tap(find.byKey(const Key('wear_check_stay_soft')));
      await settle(tester, 1);
      await tester.tap(find.byKey(const Key('wear_check_again_yes')));
      await settle(tester, 3);
      expect(find.byType(WearCheckCard), findsOneWidget);
      expect(find.byKey(const Key('wear_check_card')), findsOneWidget);
      expect(find.byKey(const Key('login_nudge_card')), findsNothing);

      // 완료 카드를 닫으면 바로 로그인 카드 표시
      await tester.tap(find.byKey(const Key('wear_check_close')));
      await settle(tester, 3);
      expect(find.byKey(const Key('login_nudge_card')), findsOneWidget);
      expect(shownText('로그인해 두면 PRO를 다른 휴대폰에서도 이어 써요. 일기는 이 휴대폰에만 저장돼요.'), findsOneWidget);

      // 로그인 버튼 -> LoginScreen 열림
      await tester.tap(find.byKey(const Key('login_nudge_sign_in')));
      await settle(tester, 4);
      expect(find.byType(LoginScreen), findsOneWidget);
      await tester.tap(find.byTooltip('닫기'));
      await settle(tester, 4);

      // 닫기 버튼 -> loginNudgeClosedProvider가 true가 되고 숨김
      await tester.tap(find.byKey(const Key('login_nudge_close')));
      await settle(tester, 2);
      expect(c.read(loginNudgeClosedProvider), isTrue);
      expect(find.byKey(const Key('login_nudge_card')), findsNothing);
      await closeScreen(tester);
    });
  });

  group('10장. PRO 화면 & 2차 낡은 문구 & 법정 문구 골든 고정', () {
    testWidgets('청약철회·자동 결제·해지·예외 환불 법정 문구가 세 언어·세 플랜 모두 한 글자도 바뀌지 않았다', (tester) async {
      const expectedWithdrawal = {
        AppLang.ko: '결제 즉시 PRO가 시작되어 청약철회(환불)가 제한돼요. 구매 전에 무료 버전으로 미리 써 보세요.',
        AppLang.en: 'PRO starts as soon as you pay, so cancellation and refunds of the purchase are limited. Try the free version before you buy.',
        AppLang.ja: 'お支払いと同時にPROが始まるため、購入の撤回(返金)は制限されます。購入前に無料版でお試しください。',
      };
      const expectedAnnual = {
        AppLang.ko: '오늘 EUR 36,00 결제 후, 해지하지 않으면 매년 Google Play 계정으로 자동 결제돼요. 다음 결제일 24시간 전까지 Google Play 구독에서 해지하면 다음 결제부터 청구되지 않고, 이미 결제한 기간 끝까지 이용할 수 있어요(남은 기간 부분 환불 없음).',
        AppLang.en: 'EUR 36,00 is charged today and renews annually through your Google Play account unless canceled. Cancel in Google Play subscriptions at least 24 hours before the next billing date to stop future charges; you keep PRO until the end of the paid period (no partial refunds).',
        AppLang.ja: '本日EUR 36,00が請求され、解約しない限り毎年Google Playアカウントで自動更新されます。次回請求日の24時間前までにGoogle Playの定期購入から解約すると以降の請求は停止し、支払済みの期間の終了まで利用できます(残り期間の日割り返金はありません)。',
      };
      const expectedMonthly = {
        AppLang.ko: '오늘 EUR 4,00 결제 후, 해지하지 않으면 매월 Google Play 계정으로 자동 결제돼요. 다음 결제일 24시간 전까지 Google Play 구독에서 해지하면 다음 결제부터 청구되지 않고, 이미 결제한 기간 끝까지 이용할 수 있어요(남은 기간 부분 환불 없음).',
        AppLang.en: 'EUR 4,00 is charged today and renews monthly through your Google Play account unless canceled. Cancel in Google Play subscriptions at least 24 hours before the next billing date to stop future charges; you keep PRO until the end of the paid period (no partial refunds).',
        AppLang.ja: '本日EUR 4,00が請求され、解約しない限り毎月Google Playアカウントで自動更新されます。次回請求日の24時間前までにGoogle Playの定期購入から解約すると以降の請求は停止し、支払済みの期間の終了まで利用できます(残り期間の日割り返金はありません)。',
      };
      const expectedLifetime = {
        AppLang.ko: 'EUR 85,00 한 번 결제로 계속 이용할 수 있어요. 자동 갱신되지 않아요.',
        AppLang.en: 'One-time payment of EUR 85,00. No automatic renewal.',
        AppLang.ja: 'EUR 85,00の一回払いで、ずっと利用できます。自動更新はありません。',
      };
      const expectedExceptions = {
        AppLang.ko: 'PRO가 안내와 다르거나 제공되지 않은 경우, 결제 오류·중복 결제가 있으면 환불해 드려요. 미성년자가 법정대리인의 동의 없이 결제한 경우 본인 또는 법정대리인이 취소할 수 있어요. 자세한 내용은 이용약관 제4조를 확인하세요.',
        AppLang.en: "We refund purchases if PRO differs from what was described or is not provided, or if there was a billing error or duplicate charge. If a minor paid without a parent or guardian's consent, the minor or the guardian may cancel. See Section 4 of the Terms of Use.",
        AppLang.ja: 'PROが説明と異なる場合や提供されない場合、決済エラー・二重請求があった場合は返金します。未成年者が法定代理人の同意なく支払った場合、本人または法定代理人が取り消すことができます。詳しくは利用規約第4条をご確認ください。',
      };

      for (final lang in AppLang.values) {
        final billing = FakeBilling();
        await bootScreen(
          tester,
          opener((ctx) => showPaywallSheet(ctx)),
          lang: lang,
          billing: billing,
          pro: free,
        );
        await tester.tap(find.text('open'));
        await settle(tester, 5);

        String readKey(String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data!;

        expect(readKey('paywall-legal-withdrawal'), expectedWithdrawal[lang], reason: lang.name);
        expect(readKey('paywall-legal-plan'), expectedAnnual[lang], reason: 'annual ${lang.name}');
        expect(readKey('paywall-legal-exceptions'), expectedExceptions[lang], reason: lang.name);

        // 월간 선택
        await tester.ensureVisible(find.text(ProPlan.monthly.label));
        await tester.tap(find.text(ProPlan.monthly.label));
        await settle(tester, 2);
        expect(
          readKey('paywall-legal-plan'),
          expectedMonthly[lang],
          reason: 'monthly ${lang.name}',
        );

        // 평생 소장 선택
        await tester.ensureVisible(find.text(ProPlan.lifetime.label));
        await tester.tap(find.text(ProPlan.lifetime.label));
        await settle(tester, 2);
        expect(
          readKey('paywall-legal-plan'),
          expectedLifetime[lang],
          reason: 'lifetime ${lang.name}',
        );
        await closeScreen(tester);
      }
    });

    testWidgets('미열람 결과는 작은 종이에 새어 나가지 않고 예시를 보이며, 열람 결과와 산 값 기록이 있으면 실제 값을 보인다', (tester) async {
      final now = DateTime(2026, 12, 26, 12, 0);
      final santal = perfumeById('lelabo_santal33')!;
      final delina = perfumeById('pdm_delina')!;
      final billing = FakeBilling();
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
        opener((ctx) => showPaywallSheet(ctx)),
        billing: billing,
        pro: free,
        collection: {santal.id, delina.id},
        overrides: [
          diaryClockProvider.overrideWithValue(() => now),
          usageSessionProvider.overrideWithValue(session),
        ],
      );
      await c.read(usageProvider.notifier).answer(usage: true, crash: false);

      // santal은 3번 답이 모였지만 아직 openedVerdicts에 없음!
      c
          .read(bottleSettingsProvider.notifier)
          .set(santal.id, const BottleSetting(kind: BottleKind.sample));
      for (var i = 0; i < 3; i++) {
        c
            .read(logsProvider.notifier)
            .add(
              SprayLog(
                id: 'unopened-$i',
                perfumeId: santal.id,
                sprayedAt: now.subtract(Duration(days: i + 1, hours: 5)),
                occasion: Occasion.beforeWork,
                points: const {BodyPart.wristL: 1},
                check: WearCheck(
                  stay: ScentStay.strong,
                  again: WearAgain.no,
                  answeredAt: now.subtract(Duration(days: i + 1)),
                ),
              ),
            );
      }

      // 1) 미열람 상태 + 산 값 없음 -> 두 카드 모두 '예시' 표시, santal의 '손이 가지 않았어요' 누출 금지
      await tester.tap(find.text('open'));
      await settle(tester, 5);
      expect(find.byKey(const Key('paywall_preview_verdict_example')), findsOneWidget);
      expect(find.byKey(const Key('paywall_preview_cost_example')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('손이 가지 않았어요')), findsNothing);
      // adsEnabled == false -> 광고 문구 0건, 4개 혜택만
      expect(shownText('광고'), findsNothing);
      expect(find.byKey(const Key('paywall_benefit_removeAds')), findsNothing);
      // usage.mark(paywallSeen) 연결 유지
      await c.read(usageProvider.notifier).settled();
      expect(sent.where((e) => e['milestone'] == 'paywallSeen'), hasLength(1));

      await tester.tap(find.byKey(const ValueKey('paywall-close')));
      await settle(tester, 3);

      // 2) santal을 열람 목록에 넣고 delina에 산 값 + 기록을 넣으면 실제 기록이 작은 종이에 보임
      await c.read(openedVerdictsProvider.notifier).markOpened(santal.id);
      c
          .read(bottleSettingsProvider.notifier)
          .set(
            delina.id,
            const BottleSetting(
              kind: BottleKind.full,
              price: BottlePrice(amount: 200000, currency: PriceCurrency.krw),
            ),
          );
      c
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'delina-1',
              perfumeId: delina.id,
              sprayedAt: now.subtract(const Duration(hours: 2)),
              occasion: Occasion.goingOut,
              points: const {BodyPart.neckL: 1},
            ),
          );
      await tester.tap(find.text('open'));
      await settle(tester, 5);
      expect(find.byKey(const Key('paywall_preview_verdict_example')), findsNothing);
      expect(find.byKey(const Key('paywall_preview_cost_example')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('손이 가지 않았어요')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('200,000원')), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('광고 스위치가 켜졌을 때만 5번째 광고 삭제 혜택과 설정 PRO 광고 문구가 보이고, 2차 낡은 문구가 바뀌었다', (tester) async {
      // 2차 낡은 문구 확인
      L.current = AppLang.ko;
      expect(PaywallFeature.unlimitedCollection.headline, contains('5'));
      expect(PaywallFeature.unlimitedCollection.headline, contains('샘플 8개'));
      L.current = AppLang.en;
      expect(PaywallFeature.unlimitedCollection.headline, contains('5'));
      expect(PaywallFeature.unlimitedCollection.headline, contains('8 samples'));
      L.current = AppLang.ja;
      expect(PaywallFeature.unlimitedCollection.headline, contains('フルボトル5本'));
      expect(PaywallFeature.unlimitedCollection.headline, contains('サンプル8本'));
      expect(plain(PaywallFeature.verdict.headline), 'すべての香りの「買う？やめる？」が見られます');
      L.current = AppLang.ko;

      // adsEnabled == false일 때: 설정 PRO 카드에 광고 문구 없음, removeAds 트리거도 일반 제목 사용
      await bootScreen(
        tester,
        opener((ctx) => showSettingsSheet(ctx)),
        overrides: [adsEnabledProvider.overrideWithValue(false)],
      );
      await tester.tap(find.text('open'));
      await settle(tester, 5);
      expect(shownText('광고 없이'), findsNothing);
      expect(shownText('광고 제거'), findsNothing);
      await closeScreen(tester);

      await bootScreen(
        tester,
        opener((ctx) => showPaywallSheet(ctx, trigger: PaywallFeature.removeAds)),
        billing: FakeBilling(),
        pro: free,
        overrides: [adsEnabledProvider.overrideWithValue(false)],
      );
      await tester.tap(find.text('open'));
      await settle(tester, 5);
      expect(find.text(PaywallFeature.removeAds.headline), findsNothing);
      expect(find.text(PaywallFeature.general.headline), findsOneWidget);
      expect(find.byKey(const Key('paywall_benefit_removeAds')), findsNothing);
      await closeScreen(tester);

      // adsEnabled == true일 때: 5번째 광고 혜택 & removeAds 제목 모두 표시
      await bootScreen(
        tester,
        opener((ctx) => showPaywallSheet(ctx, trigger: PaywallFeature.removeAds)),
        billing: FakeBilling(),
        pro: free,
        overrides: [adsEnabledProvider.overrideWithValue(true)],
      );
      await tester.tap(find.text('open'));
      await settle(tester, 5);
      expect(find.text(PaywallFeature.removeAds.headline), findsOneWidget);
      expect(find.byKey(const Key('paywall_benefit_removeAds')), findsOneWidget);
      await closeScreen(tester);
    });
  });

  group('7개 크기 × 밝음·어두움 × 3개 언어 넘침·혼입 0건 및 글자 200% 탭 가능', () {
    for (final (sizeName, size) in _smokeSizes) {
      for (final lang in AppLang.values) {
        for (final dark in const [false, true]) {
          testWidgets('$sizeName ${lang.name} ${dark ? 'dark' : 'light'}: 2차 4화면 넘침·한글혼입·現品 0건', (
            tester,
          ) async {
            final now = DateTime(2026, 12, 26, 14, 0);
            Future<void> check(String tag, Widget screen, {bool sheet = false}) async {
              L.current = lang;
              SharedPreferences.setMockInitialValues({
                AppLangController.storageKey: lang.name,
                AuthController.onboardingKey: true,
                PrefsDiaryStore.collectionKey: const ['lelabo_santal33'],
              });
              final prefs = await SharedPreferences.getInstance();
              final auth = FakeAuthBackend();
              addTearDown(auth.close);
              final billing = FakeBilling();
              final session = UsageSession(
                platform: UsagePlatform.android,
                major: 1,
                saved: null,
                now: () => now,
                elapsed: () => Duration.zero,
                save: (_) async {},
                send: (_, _) async {},
              );
              final container = ProviderContainer(
                overrides: [
                  sharedPreferencesProvider.overrideWithValue(prefs),
                  ...authTestOverrides(auth),
                  billingServiceProvider.overrideWithValue(billing),
                  billingIdSourceProvider.overrideWithValue((_) async => null),
                  proOverride(free),
                  weatherProvider.overrideWith(_StaticWeather.new),
                  diaryClockProvider.overrideWithValue(() => now),
                  usageSessionProvider.overrideWithValue(session),
                  usageCrashProvider.overrideWithValue(_FakeCrash()),
                ],
              );
              addTearDown(container.dispose);
              for (final log in _makeLogs(10, now)) {
                container.read(logsProvider.notifier).add(log);
              }
              container.read(usageProvider.notifier).logSaved();

              tester.view
                ..devicePixelRatio = 1
                ..physicalSize = size;
              addTearDown(tester.view.reset);
              tester.platformDispatcher.platformBrightnessTestValue = dark
                  ? Brightness.dark
                  : Brightness.light;
              addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

              await tester.pumpWidget(
                UncontrolledProviderScope(
                  container: container,
                  child: MaterialApp(
                    theme: AppTheme.light(AppPreset.floral),
                    darkTheme: AppTheme.dark(AppPreset.floral),
                    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                    builder: (_, child) => Material(type: MaterialType.transparency, child: child),
                    home: screen,
                  ),
                ),
              );
              await settle(tester, 4);
              if (sheet) {
                await tester.tap(find.text('open'));
                await settle(tester, 5);
              }
              expect(tester.takeException(), isNull, reason: '$tag $sizeName ${lang.name}');
              if (lang != AppLang.ko) {
                final texts = tester
                    .widgetList<RichText>(find.byType(RichText))
                    .map((w) => plain(w.text.toPlainText()))
                    .toList();
                final hangul = texts.where((t) => RegExp(r'[가-힣]').hasMatch(t)).toList();
                expect(hangul, isEmpty, reason: 'Hangul in ${lang.name} ($tag): $hangul');
              }
              if (lang == AppLang.ja) {
                final texts = tester
                    .widgetList<RichText>(find.byType(RichText))
                    .map((w) => plain(w.text.toPlainText()))
                    .toList();
                expect(texts.where((t) => t.contains('現品')), isEmpty, reason: '現品 in ja ($tag)');
              }
              await closeScreen(tester);
            }

            await check('history_backup', const Scaffold(body: HistoryScreen()));
            await check('home_login_nudge', const Scaffold(body: HomeScreen()));
            await check('consent', opener((ctx) => showUsageConsentSheet(ctx)), sheet: true);
            await check('paywall', opener((ctx) => showPaywallSheet(ctx)), sheet: true);
          });
        }
      }
    }

    for (final lang in AppLang.values) {
      testWidgets('글자 200% (${lang.name}): 백업 권유·동의 창·로그인 카드·PRO 단추 모두 탭 가능', (tester) async {
        final now = DateTime(2026, 12, 26, 14, 0);
        // 1) 백업 권유
        final c1 = await bootScreen(
          tester,
          const Scaffold(body: HistoryScreen()),
          lang: lang,
          text: 2.0,
          collection: const {'lelabo_santal33'},
          overrides: [diaryClockProvider.overrideWithValue(() => now)],
        );
        for (final log in _makeLogs(10, now)) {
          c1.read(logsProvider.notifier).add(log);
        }
        await settle(tester, 3);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const Key('backup_reminder_later')));
        await tester.tap(find.byKey(const Key('backup_reminder_later')));
        await settle(tester, 2);
        expect(find.byKey(const Key('backup_reminder_card')), findsNothing);
        await closeScreen(tester);

        // 2) 동의 창
        final session = UsageSession(
          platform: UsagePlatform.android,
          major: 1,
          saved: null,
          now: () => now,
          elapsed: () => Duration.zero,
          save: (_) async {},
          send: (_, _) async {},
        );
        final c2 = await bootScreen(
          tester,
          opener((ctx) => showUsageConsentSheet(ctx)),
          lang: lang,
          text: 2.0,
          overrides: [
            usageSessionProvider.overrideWithValue(session),
            usageCrashProvider.overrideWithValue(_FakeCrash()),
          ],
        );
        c2.read(usageProvider.notifier).logSaved();
        await tester.tap(find.text('open'));
        await settle(tester, 4);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const Key('consent_decline_button')));
        await tester.tap(find.byKey(const Key('consent_decline_button')));
        await settle(tester, 3);
        expect(find.byType(UsageConsentSheet), findsNothing);
        await closeScreen(tester);

        // 3) 홈 로그인 카드
        final c3 = await bootScreen(
          tester,
          const Scaffold(body: HomeScreen()),
          lang: lang,
          text: 2.0,
          collection: const {'lelabo_santal33'},
          overrides: [
            weatherProvider.overrideWith(_StaticWeather.new),
            diaryClockProvider.overrideWithValue(() => now),
          ],
        );
        for (final log in _makeLogs(3, now)) {
          c3.read(logsProvider.notifier).add(log);
        }
        await settle(tester, 3);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const Key('login_nudge_close')));
        await tester.tap(find.byKey(const Key('login_nudge_close')));
        await settle(tester, 2);
        expect(find.byKey(const Key('login_nudge_card')), findsNothing);
        await closeScreen(tester);

        // 4) PRO 화면
        await bootScreen(
          tester,
          opener((ctx) => showPaywallSheet(ctx)),
          lang: lang,
          text: 2.0,
          billing: FakeBilling(),
          pro: free,
          overrides: [diaryClockProvider.overrideWithValue(() => now)],
        );
        await tester.tap(find.text('open'));
        await settle(tester, 5);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const ValueKey('billing-purchase')));
        expect(find.byKey(const ValueKey('billing-purchase')), findsOneWidget);
        await closeScreen(tester);
      });
    }
  });
}
