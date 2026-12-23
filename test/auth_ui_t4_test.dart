import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/legal_links.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/features/auth/login_screen.dart';
import 'package:fragrance_diary/features/auth/social_brand_logo.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/settings_harness.dart';

void main() {
  tearDown(() => L.current = AppLang.ko);

  const sizes = {
    'phone': Size(360, 740),
    'fold_cover': Size(372, 900),
    'fold_inner': Size(714, 832),
    'fold_ultra_inner': Size(757, 840),
    'fold_inner_landscape': Size(832, 714),
    'flip_main': Size(412, 1000),
    'flip_cover': Size(340, 330),
  };
  final hangul = RegExp(r'[가-힣]');

  Future<ProviderContainer> pumpLogin(
    WidgetTester tester, {
    required FakeAuthBackend backend,
    AppLang lang = AppLang.ko,
    bool ready = true,
    bool age14Confirmed = false,
    ThemeData? theme,
    List<Uri>? launchedUris,
  }) async {
    SharedPreferences.setMockInitialValues({
      AppLangController.storageKey: lang.name,
      if (age14Confirmed) Age14Controller.storageKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    L.current = lang;
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(backend, ready: ready),
        if (launchedUris != null)
          legalUrlLauncherProvider.overrideWithValue((uri) async {
            launchedUris.add(uri);
            return true;
          }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: theme ?? AppTheme.light(), home: const LoginScreen()),
      ),
    );
    await tester.pump();
    return container;
  }

  Future<ProviderContainer> pumpSettings(
    WidgetTester tester, {
    required FakeAuthBackend backend,
    AppLang lang = AppLang.ko,
    bool ready = true,
    ThemeData? theme,
  }) async {
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
    final prefs = await SharedPreferences.getInstance();
    L.current = lang;
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(backend, ready: ready),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: theme ?? AppTheme.light(AppPreset.values.first),
          builder: (context, child) => Material(type: MaterialType.transparency, child: child!),
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showSettingsSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return container;
  }

  group('만 14세 확인 및 게스트 흐름', () {
    testWidgets('첫 소셜 로그인에서 아니요면 signIn을 호출하지 않고, 네를 누르면 저장되어 다음부터 묻지 않는다', (tester) async {
      if (kIsWeb) return;
      final backend = FakeAuthBackend(
        supported: const [SocialProvider.google, SocialProvider.kakao],
      );
      addTearDown(backend.close);
      final container = await pumpLogin(tester, backend: backend);
      final prefs = container.read(sharedPreferencesProvider);

      // 1) 처음 소셜 로그인 탭 → 14세 확인 창 → 아니요
      await tester.tap(find.byKey(const Key('login_btn_google')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('age14_dialog')), findsOneWidget);
      expect(find.text('Aromemo는 만 14세 이상을 위한 앱이에요. 만 14세 이상인가요?'), findsOneWidget);
      expect(backend.signIns, 0);

      await tester.tap(find.byKey(const Key('age14_btn_no')));
      await tester.pumpAndSettle();
      expect(backend.signIns, 0);
      expect(container.read(authProvider).isGuest, isTrue);
      expect(container.read(age14ConfirmedProvider), isFalse);
      expect(prefs.getBool(Age14Controller.storageKey), isNull);
      expect(container.read(under14Provider), isTrue);
      expect(prefs.getBool(Under14Controller.storageKey), isTrue);
      expect(find.text('Aromemo는 만 14세 이상만 이용할 수 있어요'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // 2) 다시 탭 → 네, 만 14세 이상이에요 → signIn 호출 및 저장
      await tester.tap(find.byKey(const Key('login_btn_kakao')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('age14_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('age14_btn_yes')));
      await tester.pumpAndSettle();
      expect(backend.signIns, 1);
      expect(container.read(authProvider).account?.provider, SocialProvider.kakao);
      expect(container.read(age14ConfirmedProvider), isTrue);
      expect(prefs.getBool(Age14Controller.storageKey), isTrue);
      expect(container.read(under14Provider), isFalse);
      expect(prefs.getBool(Under14Controller.storageKey), isNull);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // 3) 로그아웃 후 다시 탭 → 14세 확인 창 없이 바로 signIn 호출
      await container.read(authProvider.notifier).signOut();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('login_btn_google')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('age14_dialog')), findsNothing);
      expect(backend.signIns, 2);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    testWidgets('게스트 둘러보기는 14세 확인 창 없이 바로 진행한다', (tester) async {
      final backend = FakeAuthBackend(supported: const [SocialProvider.google]);
      addTearDown(backend.close);
      final container = await pumpLogin(tester, backend: backend);

      await tester.tap(find.byKey(const Key('login_btn_guest')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('age14_dialog')), findsNothing);
      expect(backend.signIns, 0);
      expect(container.read(authProvider).onboardingDone, isTrue);
      expect(container.read(authProvider).isGuest, isTrue);
      expect(container.read(age14ConfirmedProvider), isFalse);
    });

    test('age14_confirmed_v1은 일기 백업 JSON에 포함되지 않는다', () async {
      SharedPreferences.setMockInitialValues({Age14Controller.storageKey: true});
      final prefs = await SharedPreferences.getInstance();
      final json = DiaryBackupData.fromPrefs(prefs).toJsonString();
      expect(json, isNot(contains(Age14Controller.storageKey)));
      expect(json, isNot(contains('age14')));
    });
  });

  group('인증 연결 전 자리 표시, 진행 중 비활성, 약관 링크, 공식 로고', () {
    testWidgets('인증 연결 전 로그인 화면에 소셜 버튼 자리 표시가 있고 게스트 버튼은 누를 수 있다', (tester) async {
      if (kIsWeb) return;
      final backend = FakeAuthBackend(
        supported: const [SocialProvider.google, SocialProvider.kakao],
      );
      addTearDown(backend.close);
      final container = await pumpLogin(tester, backend: backend, ready: false);

      expect(find.byKey(const Key('login_auth_loading')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_google')), findsNothing);
      expect(find.byKey(const Key('login_btn_kakao')), findsNothing);

      final guestBtn = tester.widget<TextButton>(find.byKey(const Key('login_btn_guest')));
      expect(guestBtn.onPressed, isNotNull);
      await tester.tap(find.byKey(const Key('login_btn_guest')));
      await tester.pump();
      expect(container.read(authProvider).onboardingDone, isTrue);
    });

    testWidgets('진행 중에는 누른 버튼에만 진행 표시가 나오고 다른 버튼과 게스트 버튼은 비활성된다', (tester) async {
      if (kIsWeb) return;
      final backend = FakeAuthBackend(
        supported: const [SocialProvider.google, SocialProvider.kakao],
      );
      backend.signInGate = Completer<void>();
      addTearDown(backend.close);
      await pumpLogin(tester, backend: backend, age14Confirmed: true);

      await tester.tap(find.byKey(const Key('login_btn_google')));
      await tester.pump();

      expect(
        find.descendant(
          of: find.byKey(const Key('login_btn_google')),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('login_btn_kakao')),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      final guestBtn = tester.widget<TextButton>(find.byKey(const Key('login_btn_guest')));
      expect(guestBtn.onPressed, isNull);

      // 진행 중 다른 소셜 버튼 탭 무시
      await tester.tap(find.byKey(const Key('login_btn_kakao')));
      await tester.pump();
      expect(backend.signIns, 1);

      backend.signInGate!.complete();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    testWidgets('개인정보처리방침·이용약관 링크가 앱 언어별 주소로 열린다', (tester) async {
      final launched = <Uri>[];
      final backend = FakeAuthBackend(supported: const [SocialProvider.google]);
      addTearDown(backend.close);

      for (final lang in AppLang.values) {
        launched.clear();
        await pumpLogin(tester, backend: backend, lang: lang, launchedUris: launched);
        await tester.ensureVisible(find.byKey(const Key('login_link_privacy')));
        await tester.tap(find.byKey(const Key('login_link_privacy')));
        await tester.pump();
        await tester.ensureVisible(find.byKey(const Key('login_link_terms')));
        await tester.tap(find.byKey(const Key('login_link_terms')));
        await tester.pump();

        expect(launched, [
          Uri.parse('https://aromemo.web.app/${lang.name}/privacy'),
          Uri.parse('https://aromemo.web.app/${lang.name}/terms'),
        ]);
        expect(
          LegalLinks.deleteAccount(lang),
          Uri.parse('https://aromemo.web.app/${lang.name}/delete-account'),
        );
      }
    });

    testWidgets('공식 브랜드 로고 에셋과 버튼 접근성(Semantics)이 적용된다', (tester) async {
      if (kIsWeb) return;
      final backend = FakeAuthBackend(
        supported: const [
          SocialProvider.google,
          SocialProvider.naver,
          SocialProvider.kakao,
          SocialProvider.line,
        ],
      );
      addTearDown(backend.close);

      // ko: Google + Naver + Kakao
      final handle = tester.ensureSemantics();
      try {
        await pumpLogin(tester, backend: backend, lang: AppLang.ko);
        expect(find.byType(SocialBrandLogo), findsNWidgets(3));
        expect(find.text('Google로 계속하기'), findsOneWidget);
        expect(find.text('네이버로 계속하기'), findsOneWidget);
        expect(find.text('카카오 로그인'), findsOneWidget);

        final googleImages = tester
            .widgetList<Image>(
              find.descendant(
                of: find.byKey(const Key('login_btn_google')),
                matching: find.byType(Image),
              ),
            )
            .toList();
        expect(googleImages, hasLength(1));
        expect(googleImages.single.semanticLabel, 'Google 로고');

        final naverImages = tester
            .widgetList<Image>(
              find.descendant(
                of: find.byKey(const Key('login_btn_naver')),
                matching: find.byType(Image),
              ),
            )
            .toList();
        expect(naverImages, hasLength(1));
        expect(naverImages.single.semanticLabel, '네이버 로고');

        final naverMaterial = tester.widget<Material>(
          find.descendant(
            of: find.byKey(const Key('login_btn_naver')),
            matching: find.byType(Material),
          ),
        );
        expect(naverMaterial.color, const Color(0xFF03A94D));

        final googleSemantics = tester.getSemantics(find.byKey(const Key('login_btn_google')));
        expect(googleSemantics.label, 'Google로 계속하기');
        expect(googleSemantics.flagsCollection.isButton, isTrue);
        expect(googleSemantics.childrenCount, 0);

        final naverSemantics = tester.getSemantics(find.byKey(const Key('login_btn_naver')));
        expect(naverSemantics.label, '네이버로 계속하기');
        expect(naverSemantics.flagsCollection.isButton, isTrue);
        expect(naverSemantics.childrenCount, 0);

        final kakaoSemantics = tester.getSemantics(find.byKey(const Key('login_btn_kakao')));
        expect(kakaoSemantics.label, '카카오 로그인');
        expect(kakaoSemantics.flagsCollection.isButton, isTrue);
        expect(kakaoSemantics.childrenCount, 0);

        // ja: Google + LINE
        await pumpLogin(tester, backend: backend, lang: AppLang.ja);
        expect(find.byType(SocialBrandLogo), findsNWidgets(2));
        expect(find.text('Googleで続ける'), findsOneWidget);
        expect(find.text('LINEでログイン'), findsOneWidget);

        final lineSemantics = tester.getSemantics(find.byKey(const Key('login_btn_line')));
        expect(lineSemantics.label, 'LINEでログイン');
        expect(lineSemantics.flagsCollection.isButton, isTrue);
        expect(lineSemantics.childrenCount, 0);
      } finally {
        handle.dispose();
      }
    });
  });

  group('설정 계정 카드 확인 중 상태, 수단별 삭제 문구 및 오류 안내', () {
    for (final lang in AppLang.values) {
      testWidgets('인증 연결 전 계정 카드가 확인 중 상태이고 버튼이 숨겨진다 (${lang.name})', (tester) async {
        final backend = FakeAuthBackend(supported: const [SocialProvider.google]);
        addTearDown(backend.close);
        await pumpSettings(tester, backend: backend, lang: lang, ready: false);

        expect(find.text(tr('확인 중…', 'Checking…', '確認中…')), findsOneWidget);
        expect(find.text(tr('로그인하지 않았어요', 'Not signed in', 'ログインしていません')), findsNothing);
        expect(find.text(tr('로그인', 'Sign in', 'ログイン')), findsNothing);
        expect(find.text(tr('로그아웃', 'Sign out', 'ログアウト')), findsNothing);
        expect(find.text(tr('계정 삭제', 'Delete account', 'アカウントを削除')), findsNothing);
        // 확인이 끝나기 전에는 카드를 눌러도 아무 창도 열리지 않습니다.
        await tester.tap(find.byKey(const Key('settings_account_card')));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(BottomSheet), findsNothing);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }

    for (final provider in const [
      SocialProvider.google,
      SocialProvider.naver,
      SocialProvider.kakao,
      SocialProvider.line,
    ]) {
      testWidgets('삭제 확인 창 문구가 수단별로 다르다 (${provider.code})', (tester) async {
        final backend = FakeAuthBackend(
          supported: const [
            SocialProvider.google,
            SocialProvider.naver,
            SocialProvider.kakao,
            SocialProvider.line,
          ],
          current: AuthAccount(uid: '${provider.code}:123', provider: provider),
        );
        addTearDown(backend.close);
        await pumpSettings(tester, backend: backend, lang: AppLang.ko);

        expect(find.byType(SocialProviderBadge), findsOneWidget);
        await openAccountSheet(tester);
        await tester.tap(find.text('계정 삭제'));
        await tester.pumpAndSettle();

        final expectedFragment = switch (provider) {
          SocialProvider.kakao => '카카오 계정과 Aromemo의 연결도 함께 끊어요',
          SocialProvider.naver => '네이버 계정과 Aromemo의 연결도 함께 끊어요',
          SocialProvider.line => 'LINE 계정과 Aromemo의 연결(권한)도 함께 해제해요',
          SocialProvider.google => 'Google 계정과 Aromemo의 연결도 함께 끊어요',
          _ => '',
        };
        expect(find.textContaining(expectedFragment), findsOneWidget);

        await tester.tap(find.text('취소'));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }

    for (final provider in const [
      SocialProvider.google,
      SocialProvider.naver,
      SocialProvider.kakao,
      SocialProvider.line,
    ]) {
      testWidgets('삭제 시 다른 계정 선택(accountMismatch)과 네트워크 실패에 전용 안내를 띄운다 (${provider.code})', (
        tester,
      ) async {
        final backend = FakeAuthBackend(
          supported: const [
            SocialProvider.google,
            SocialProvider.naver,
            SocialProvider.kakao,
            SocialProvider.line,
          ],
          current: AuthAccount(uid: '${provider.code}:123', provider: provider),
        );
        addTearDown(backend.close);
        await pumpSettings(tester, backend: backend, lang: AppLang.ko);

        // 1) accountMismatch
        backend.deleteResult = AuthOutcome.accountMismatch;
        await openAccountSheet(tester);
        await tester.tap(find.text('계정 삭제'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, '계정 삭제'));
        await tester.pumpAndSettle();
        expect(find.text('지금 로그인한 계정과 같은 계정을 선택해 주세요'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        // 2) network
        backend.deleteResult = AuthOutcome.network;
        await openAccountSheet(tester);
        await tester.tap(find.text('계정 삭제'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, '계정 삭제'));
        await tester.pumpAndSettle();
        expect(find.text('인터넷 연결을 확인하고 다시 시도해 주세요'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  });

  group('7개 화면 크기 × 3개 언어 넘침·혼입 검증 (로그인·14세 확인·설정·삭제 창)', () {
    for (final sizeEntry in sizes.entries) {
      for (final lang in AppLang.values) {
        testWidgets('${sizeEntry.key} ${lang.name}: 로그인(다크)·14세 확인·설정·삭제 창 넘침과 한글 혼입 없음', (
          tester,
        ) async {
          // setSurfaceSize는 화면 크기 정보(MediaQuery)를 바꾸지 않아 시트가 800×600 기준으로 열립니다.
          tester.view
            ..devicePixelRatio = 1
            ..physicalSize = sizeEntry.value;
          addTearDown(tester.view.reset);

          final backend = FakeAuthBackend(
            supported: const [
              SocialProvider.google,
              SocialProvider.naver,
              SocialProvider.kakao,
              SocialProvider.line,
            ],
          );
          addTearDown(backend.close);

          void assertNoHangul(String stage) {
            if (lang == AppLang.ko) return;
            for (final text in tester.widgetList<Text>(find.bySubtype<Text>())) {
              final value = text.data;
              if (value == null || value == '한국어' || value == '언어 · Language · 言語') continue;
              expect(
                hangul.hasMatch(value),
                isFalse,
                reason: '${sizeEntry.key} ${lang.name} $stage: $value',
              );
            }
          }

          // 1) 로그인 화면(다크 테마) + 14세 확인 창
          await pumpLogin(tester, backend: backend, lang: lang, theme: AppTheme.dark());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          assertNoHangul('LoginScreen(dark)');

          if (!kIsWeb) {
            await tester.ensureVisible(find.byKey(const Key('login_btn_google')));
            await tester.tap(find.byKey(const Key('login_btn_google')));
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('age14_dialog')), findsOneWidget);
            expect(tester.takeException(), isNull);
            assertNoHangul('Age14Dialog');

            await tester.tap(find.byKey(const Key('age14_btn_no')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            assertNoHangul('Age14DeclinedToast');
            await tester.pump(const Duration(seconds: 4));
            await tester.pumpAndSettle();
          }

          // 2) 설정(확인 중 상태)
          await pumpSettings(tester, backend: backend, lang: lang, ready: false);
          expect(tester.takeException(), isNull);
          assertNoHangul('SettingsChecking');
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(milliseconds: 200));

          // 3) 설정(로그인 상태) + 삭제 확인 창
          final provider = switch (lang) {
            AppLang.ko => SocialProvider.kakao,
            AppLang.ja => SocialProvider.line,
            AppLang.en => SocialProvider.google,
          };
          backend.current = AuthAccount(uid: '${provider.code}:42', provider: provider);
          await pumpSettings(tester, backend: backend, lang: lang, ready: true);
          expect(tester.takeException(), isNull);
          assertNoHangul('SettingsSignedIn');

          final deleteLabel = tr('계정 삭제', 'Delete account', 'アカウントを削除');
          await openAccountSheet(tester);
          expect(tester.takeException(), isNull);
          assertNoHangul('AccountSheet');
          await tester.ensureVisible(find.text(deleteLabel));
          await tester.pumpAndSettle();
          await tester.tap(find.text(deleteLabel));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          assertNoHangul('DeleteDialog');

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }
  });
}
