import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/secure_storage_codec.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/auth_user.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/remote_catalog_repository.dart';
import 'package:fragrance_diary/features/auth/login_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SecureStorageCodec (로컬 암호화 & 변조 감지)', () {
    test('encrypt/decrypt round-trip and tamper rejection', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      const secret = '{"plan":"lifetime","user":"alice@example.com"}';
      final encrypted = SecureStorageCodec.encryptString(prefs, secret);

      expect(encrypted.startsWith(SecureStorageCodec.prefix), isTrue);
      expect(encrypted.contains('lifetime'), isFalse);
      expect(encrypted.contains('alice'), isFalse);

      final decrypted = SecureStorageCodec.decryptString(prefs, encrypted);
      expect(decrypted, secret);

      // 변조된 암호문은 HMAC 검증에서 거부(null)되어야 합니다.
      final tampered = '${encrypted.substring(0, encrypted.length - 4)}AAAA';
      expect(SecureStorageCodec.decryptString(prefs, tampered), isNull);
    });

    test('transparently reads legacy plaintext JSON', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const legacy = '{"plan":"monthly"}';
      expect(SecureStorageCodec.decryptString(prefs, legacy), legacy);
    });

    test('SHA-256 matches FIPS 180-4 test vector for "abc"', () {
      expect(
        SecureStorageCodec.sha256Hex('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('different key cannot decrypt ciphertext', () {
      final k1 = Uint8List.fromList(List<int>.generate(32, (i) => i));
      final k2 = Uint8List.fromList(List<int>.generate(32, (i) => 255 - i));
      final enc = SecureStorageCodec.encryptWithKey(k1, 'hello fragrance');
      expect(SecureStorageCodec.decryptWithKey(k1, enc), 'hello fragrance');
      expect(SecureStorageCodec.decryptWithKey(k2, enc), isNull);
    });
  });

  group('RemoteCatalogRepository (암호화 로컬 캐시 & 서명 헤더)', () {
    test(
      'stores catalog & recommendation payloads encrypted and verifies signed headers',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final repo = RemoteCatalogRepository(
          config: const CatalogApiConfig(
            baseUrl: 'https://api.fragrancediary.example',
            signingKey: 'test-secret-key',
          ),
          cache: EncryptedCatalogCache(prefs),
        );

        expect(repo.isRemoteConfigured, isTrue);
        repo.writeCachedCatalog({'version': 2, 'count': 1018});
        final rawStored = prefs.getString('mfd_remote_catalog_cache_v1');
        expect(rawStored, isNotNull);
        expect(rawStored!.startsWith(SecureStorageCodec.prefix), isTrue);
        expect(rawStored.contains('1018'), isFalse);

        final loaded = repo.readCachedCatalog();
        expect(loaded?['version'], 2);
        expect(loaded?['count'], 1018);

        final headers = repo.config.buildSignedHeaders(
          method: 'GET',
          path: '/v1/catalog',
          bearerToken: 'tok_123',
        );
        expect(headers['X-MFD-Timestamp'], isNotEmpty);
        expect(headers['X-MFD-Signature'], hasLength(64));
        expect(headers['Authorization'], 'Bearer tok_123');
      },
    );
  });

  group('AuthController & LoginScreen (소셜 로그인)', () {
    test('persists encrypted social login session and supports sign-out', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(authProvider).isSignedIn, isFalse);

      container
          .read(authProvider.notifier)
          .signInWith(SocialProvider.kakao, displayName: '민지', email: 'minji@kakao.com');

      final state = container.read(authProvider);
      expect(state.isSignedIn, isTrue);
      expect(state.user?.provider, SocialProvider.kakao);
      expect(state.onboardingDone, isTrue);

      // SharedPreferences에 평문 이메일이 노출되지 않고 암호화 저장되어야 합니다.
      final raw = prefs.getString(AuthController.storageKey);
      expect(raw, isNotNull);
      expect(raw!.startsWith(SecureStorageCodec.prefix), isTrue);
      expect(raw.contains('minji@kakao.com'), isFalse);

      // 새 컨테이너에서 복호화 복원 검증
      final reloaded = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(reloaded.dispose);
      expect(reloaded.read(authProvider).user?.provider, SocialProvider.kakao);
      expect(reloaded.read(authProvider).user?.email, 'minji@kakao.com');

      reloaded.read(authProvider.notifier).signOut();
      expect(reloaded.read(authProvider).isSignedIn, isFalse);
    });

    testWidgets('LoginScreen renders Google, Apple, Naver, Kakao, and Guest buttons', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({AppLangController.storageKey: AppLang.ko.name});
      final prefs = await SharedPreferences.getInstance();
      L.current = AppLang.ko;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
        ),
      );

      expect(find.byKey(const Key('login_btn_google')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_apple')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_naver')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_kakao')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_guest')), findsOneWidget);

      await tester.tap(find.byKey(const Key('login_btn_naver')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(tester.element(find.byType(LoginScreen)));
      expect(container.read(authProvider).user?.provider, SocialProvider.naver);
    });

    testWidgets('LoginScreen adapts social providers per language (ko / ja / en)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
        ),
      );
      final container = ProviderScope.containerOf(tester.element(find.byType(LoginScreen)));

      // 한국어: Google · Apple · 네이버 · 카카오
      container.read(appLangProvider.notifier).select(AppLang.ko);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_btn_naver')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_kakao')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_line')), findsNothing);
      expect(find.byKey(const Key('login_btn_facebook')), findsNothing);

      // 일본어: Google · Apple · LINE · X
      container.read(appLangProvider.notifier).select(AppLang.ja);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_btn_line')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_x')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_naver')), findsNothing);
      expect(find.byKey(const Key('login_btn_kakao')), findsNothing);

      // 영어: Google · Apple만 (Facebook·X 없음)
      container.read(appLangProvider.notifier).select(AppLang.en);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_btn_google')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_apple')), findsOneWidget);
      expect(find.byKey(const Key('login_btn_facebook')), findsNothing);
      expect(find.byKey(const Key('login_btn_x')), findsNothing);
      expect(find.byKey(const Key('login_btn_line')), findsNothing);
      expect(find.byKey(const Key('login_btn_naver')), findsNothing);
    });
  });

  group('Japanese Localization (日本語 i18n)', () {
    tearDown(() => L.current = AppLang.ko);

    test('translates UI strings, data notes/families, dates, and PRO plans into Japanese', () {
      L.current = AppLang.ja;

      expect(tr('오늘', 'Today'), '今日');
      expect(tr('향수', 'Perfumes'), '香水');
      expect(tr('기록', 'Diary'), '記録');
      expect(tr('설정', 'Settings'), '設定');

      expect(trData('베르가못'), 'ベルガモット');
      expect(trData('샌달우드'), 'サンダルウッド');
      expect(trData('데이트'), 'デート');
      expect(trFamily('플로럴 머스크'), 'フローラルムスク');

      final sampleDate = DateTime(2026, 12, 7, 9, 30);
      expect(formatMonthDay(sampleDate), '12月7日');
      expect(formatTime(sampleDate), '午前 9:30');
      expect(formatDateLong(sampleDate), '12月7日 月曜日');

      expect(ProPlan.monthly.priceLabel, '月額 ¥490');
      expect(ProPlan.annual.priceLabel, '年額 ¥3,900');
      expect(ProPlan.lifetime.priceLabel, '¥7,900（買い切り）');
    });
  });
}
