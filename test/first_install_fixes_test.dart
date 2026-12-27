import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/remote_settings.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/start/first_record_sheet.dart';
import 'package:fragrance_diary/features/start/start_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/app_toast.dart';
import 'package:fragrance_diary/widgets/handwritten_text.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

/// 새로 설치한 아이폰(SE 크기)에서 찾은 화면 문제들(12-26 Mac 점검).
class _WeatherKey implements WeatherKeySource {
  @override
  Future<String?> openWeatherKey() async => 'abcdef0123456789abcdef0123456789';
}

void main() {
  setUpAll(loadKoreanFont);
  tearDown(() => L.current = AppLang.ko);

  group('위치 허용 창은 저절로 뜨지 않고, 까닭을 읽고 눌렀을 때만 뜬다', () {
    const native = MethodChannel('com.fragrancediary/native');
    var asked = 0;

    Future<void> bootApp(WidgetTester tester) async {
      WeatherController.autoFetch = true;
      WeatherController.latest = null;
      asked = 0;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(native, (call) async {
        if (call.method == 'hasLocationAccess') return false;
        if (call.method == 'getCoarseLocation') asked++;
        return null;
      });
      addTearDown(() {
        WeatherController.latest = null;
        messenger.setMockMethodCallHandler(native, null);
      });
      SharedPreferences.setMockInitialValues({
        AppLangController.storageKey: AppLang.ko.name,
        AuthController.onboardingKey: false,
      });
      final prefs = await SharedPreferences.getInstance();
      final backend = FakeAuthBackend();
      addTearDown(backend.close);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(backend),
          proOverride(const ProState()),
          weatherKeySourceProvider.overrideWithValue(_WeatherKey()),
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
    }

    Future<void> openFirstRecord(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('start_tile_byredo_blanche')));
      await settle(tester, 2);
      await tester.tap(find.byKey(const Key('start_submit_button')));
      await settle(tester, 5);
      expect(find.byType(FirstRecordSheet), findsOneWidget);
    }

    void leaveAndReturn(WidgetTester tester) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }

    testWidgets('첫 기록을 저장하고 홈에 와도 묻지 않고, 카드의 단추를 눌러야 묻는다', (tester) async {
      await bootApp(tester);
      await openFirstRecord(tester);
      await tester.tap(find.byKey(const Key('first_record_submit')));
      await settle(tester, 50);
      expect(find.byType(FirstRecordSheet), findsNothing);
      expect(activeToastCount.value, 0);
      leaveAndReturn(tester);
      await settle(tester, 3);
      expect(asked, 0);

      final use = find.byKey(const Key('weather_use_location'));
      expect(shownText('내 위치를 쓰면 오늘 날씨에 맞는 향수를 골라 드려요'), findsOneWidget);
      await tester.ensureVisible(use);
      await settle(tester, 2);
      await tester.tap(use);
      await settle(tester, 5);
      expect(asked, 1);
      expect(use, findsNothing);
      leaveAndReturn(tester);
      await settle(tester, 3);
      expect(asked, 1, reason: '거절한 뒤에는 저절로 다시 묻지 않는다');
      await closeScreen(tester);
    });

    testWidgets('기록하지 않고 닫거나 직접 고르기로 기록 창을 열어도 묻지 않는다', (tester) async {
      await bootApp(tester);
      await openFirstRecord(tester);
      await tester.tap(find.byKey(const Key('first_record_close')));
      await settle(tester, 4);
      expect(asked, 0);
      await closeScreen(tester);

      await bootApp(tester);
      await openFirstRecord(tester);
      await tester.tap(find.byKey(const Key('first_record_preset_custom')));
      await settle(tester, 5);
      expect(find.byType(RecordSheet), findsOneWidget);
      expect(asked, 0);
      await closeScreen(tester);
    });

    testWidgets('건너뛰거나 백업 불러오기로 들어와도 묻지 않는다', (tester) async {
      await bootApp(tester);
      await tester.tap(find.byKey(const Key('start_skip_button')));
      await settle(tester, 4);
      expect(find.byKey(const Key('weather_use_location'), skipOffstage: false), findsOneWidget);
      expect(asked, 0);
      await closeScreen(tester);

      await bootApp(tester);
      await tester.tap(find.byKey(const Key('start_restore_button')));
      await settle(tester, 6);
      expect(find.text('내 일기 지키기'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester, 6);
      expect(asked, 0);
      await closeScreen(tester);
    });
  });

  testWidgets('시작 화면을 올려도 향수 그림이 상태 표시줄 아래에서 잘린다', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    await bootScreen(tester, const StartScreen(), size: const Size(375, 667));
    final view = find.byType(CustomScrollView);
    expect(tester.getRect(view).top, greaterThanOrEqualTo(47));
    await closeScreen(tester);
  });

  for (final lang in [AppLang.en, AppLang.ja]) {
    testWidgets('시작 화면의 흔한 브랜드 이름은 작은 폰에서도 잘리지 않는다 (${lang.name})', (tester) async {
      await bootScreen(tester, const StartScreen(), lang: lang, size: const Size(375, 2400));
      for (final brand in ['Jo Malone London', 'Maison Margiela', 'Parfums de Marly']) {
        final shown = shownText(brand);
        expect(shown, findsWidgets, reason: brand);
        for (final e in shown.evaluate()) {
          expect((e.renderObject! as RenderParagraph).didExceedMaxLines, isFalse, reason: brand);
        }
      }
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });
  }

  testWidgets('홈 오늘 카드에서 오전·오후와 시각은 떨어지지 않는다', (tester) async {
    for (final lang in AppLang.values) {
      final now = DateTime.now();
      final container = await bootScreen(
        tester,
        const Scaffold(body: HomeScreen()),
        lang: lang,
        size: const Size(375, 667),
        collection: const {'byredo_blanche'},
        overrides: [diaryClockProvider.overrideWithValue(() => now)],
      );
      container
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'today',
              perfumeId: 'byredo_blanche',
              sprayedAt: DateTime(now.year, now.month, now.day, 16, 50),
              occasion: Occasion.beforeWork,
              points: const {BodyPart.wristL: 1},
            ),
          );
      await settle(tester, 4);
      final time = tr('오후 4:50', '4:50 PM', '午後 4:50');
      final line = shownText('· $time').evaluate().map((e) => e.renderObject! as RenderParagraph);
      expect(line, isNotEmpty, reason: lang.name);
      for (final p in line) {
        final raw = p.text.toPlainText().replaceAll('\u2060', '');
        expect(raw, contains(time.replaceAll(' ', '\u00A0')), reason: lang.name);
      }
      await closeScreen(tester);
    }
  });

  testWidgets('일본어 PRO 카드의 값은 윗줄과 같은 글꼴·크기로 나온다', (tester) async {
    for (final lang in AppLang.values) {
      await bootScreen(tester, opener(showPaywallSheet), lang: lang, pro: const ProState());
      await tester.tap(find.text('open'));
      await settle(tester, 5);
      final lines = tester.widgetList<HandwrittenText>(find.byType(HandwrittenText)).toList();
      expect(lines, hasLength(4), reason: lang.name);
      expect(lines.map((l) => l.useAppFont), everyElement(lang == AppLang.ja), reason: lang.name);
      expect(lines.map((l) => l.fontSize).toSet(), hasLength(1), reason: lang.name);
      await closeScreen(tester);
    }
  });

  group('일본어 손글씨', () {
    test('숫자도 일본어 글자와 같은 글꼴로 그린다', () {
      for (final text in ['3回中2回、', '1回あたり', '4時間後もほんのり残りました']) {
        final layout = debugHandwrittenLayout(text, fontSize: 18, width: 300, maxLines: 2);
        expect(layout.families, everyElement(isNot('NanumPen')), reason: text);
      }
      for (final text in ['3번 중 2번', '2 out of 3 times', '12,300원']) {
        final layout = debugHandwrittenLayout(text, fontSize: 18, width: 300, maxLines: 2);
        expect(layout.families, everyElement('NanumPen'), reason: text);
      }
    });

    test('마지막 줄에 한두 글자만 남지 않는다', () {
      for (final text in ['またつけたいと思いました', 'もうつけたくないと思いました']) {
        for (var width = 100.0; width <= 240; width += 3) {
          final lines = debugHandwrittenLayout(
            text,
            fontSize: 13.5,
            width: width,
            maxLines: 2,
          ).lines;
          expect(lines.fold(0, (a, b) => a + b), text.length);
          if (lines.length > 1) {
            expect(lines.last, greaterThanOrEqualTo(3), reason: '$text $width');
          }
        }
      }
    });
  });
}
