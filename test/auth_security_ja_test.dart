import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/secure_storage_codec.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/remote_catalog_repository.dart';
import 'package:fragrance_diary/features/auth/login_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';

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
    tearDown(() => L.current = AppLang.ko);

    Future<ProviderContainer> openLogin(WidgetTester tester, FakeAuthBackend backend) async {
      SharedPreferences.setMockInitialValues({
        AppLangController.storageKey: AppLang.ko.name,
        Age14Controller.storageKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      addTearDown(backend.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            ...authTestOverrides(backend),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
        ),
      );
      return ProviderScope.containerOf(tester.element(find.byType(LoginScreen)));
    }

    if (kIsWeb) {
      testWidgets('웹에서는 로그인 버튼 없이 앱 안내와 게스트만 표시한다', (tester) async {
        final container = await openLogin(
          tester,
          FakeAuthBackend(supported: SocialProvider.values),
        );
        for (final lang in AppLang.values) {
          L.current = lang;
          container.read(appLangProvider.notifier).select(lang);
          await tester.pumpAndSettle();
          expect(find.text(loginInAppMessage), findsOneWidget);
          expect(find.byKey(const Key('login_btn_guest')), findsOneWidget);
          for (final provider in SocialProvider.values) {
            expect(find.byKey(Key('login_btn_${provider.code}')), findsNothing);
          }
        }
      });
      return;
    }

    testWidgets('Google만 지원하면 언어와 관계없이 Google과 게스트만 표시한다', (tester) async {
      final container = await openLogin(tester, FakeAuthBackend());
      for (final lang in AppLang.values) {
        container.read(appLangProvider.notifier).select(lang);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('login_btn_guest')), findsOneWidget);
        for (final provider in SocialProvider.values) {
          expect(
            find.byKey(Key('login_btn_${provider.code}')),
            provider == SocialProvider.google ? findsOneWidget : findsNothing,
          );
        }
      }
      await tester.tap(find.byKey(const Key('login_btn_google')));
      await tester.pumpAndSettle();
      expect(container.read(authProvider).account?.provider, SocialProvider.google);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    testWidgets('언어별 로그인 수단과 순서가 확정 목록과 일치한다', (tester) async {
      final container = await openLogin(tester, FakeAuthBackend(supported: SocialProvider.values));
      for (final entry in const {
        AppLang.ko: ['google', 'apple', 'naver', 'kakao'],
        AppLang.ja: ['google', 'apple', 'line'],
        AppLang.en: ['google', 'apple'],
      }.entries) {
        container.read(appLangProvider.notifier).select(entry.key);
        await tester.pumpAndSettle();
        expect(SocialProvider.forLanguage(entry.key).map((p) => p.code), entry.value);
        final buttons = find.byWidgetPredicate((widget) {
          final key = widget.key;
          return key is ValueKey<String> && key.value.startsWith('login_btn_');
        });
        expect(
          tester.widgetList(buttons).map((w) => w.key),
          [...entry.value, 'guest'].map((code) => Key('login_btn_$code')),
        );
      }
    });

    testWidgets('로그인 취소는 조용히 처리하고 실패 종류에 맞는 알림만 표시한다', (tester) async {
      final backend = FakeAuthBackend();
      final container = await openLogin(tester, backend);
      for (final entry in const {
        AuthOutcome.canceled: null,
        AuthOutcome.network: '인터넷 연결',
        AuthOutcome.differentCredential: '처음 사용한 방법',
        AuthOutcome.unavailable: '사용할 수 없어요',
        AuthOutcome.unknown: '로그인하지 못했어요',
      }.entries) {
        backend.signInResult = entry.key;
        await tester.tap(find.byKey(const Key('login_btn_google')));
        await tester.pumpAndSettle();
        expect(container.read(authProvider).isGuest, isTrue);
        expect(container.read(authProvider).onboardingDone, isFalse);
        expect(container.read(authProvider).busyProvider, isNull);
        if (entry.value == null) {
          expect(find.byIcon(Icons.error_outline_rounded), findsNothing);
        } else {
          expect(find.textContaining(entry.value!), findsOneWidget);
        }
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
      }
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
