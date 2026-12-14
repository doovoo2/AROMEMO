import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/auth/firebase_auth_backend.dart';
import 'package:fragrance_diary/core/auth/provider_keys.dart';
import 'package:fragrance_diary/core/secure_storage_codec.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const legacyKey = 'auth_session_v1';
  const account = AuthAccount(uid: 'test-user', provider: SocialProvider.google);
  late SharedPreferences prefs;
  late FakeAuthBackend backend;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    backend = FakeAuthBackend();
    addTearDown(backend.close);
  });

  ProviderContainer open({AuthBackend? auth}) {
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(auth ?? backend),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('로그인과 재시작은 인증 SDK를 따르고 설정에는 온보딩만 저장한다', () async {
    final container = open();
    final controller = container.read(authProvider.notifier);
    expect(container.read(authProvider).isGuest, isTrue);
    expect(await controller.signIn(SocialProvider.google), AuthOutcome.success);
    expect(container.read(authProvider).account, account);
    expect(container.read(authProvider).onboardingDone, isTrue);
    expect(prefs.getKeys(), {AuthController.onboardingKey});
    expect(prefs.getBool(AuthController.onboardingKey), isTrue);
    final reopened = open();
    expect(reopened.read(authProvider).account, account);
    backend.emit(null);
    expect(container.read(authProvider).isGuest, isTrue);
    expect(reopened.read(authProvider).isGuest, isTrue);
    expect(reopened.read(authProvider).onboardingDone, isTrue);
  });

  test('늦게 복원된 계정도 반영하고 로그아웃 후 일기는 그대로 남긴다', () async {
    final container = open();
    final controller = container.read(authProvider.notifier);
    backend.emit(account);
    expect(container.read(authProvider).account, account);
    expect(prefs.getBool(AuthController.onboardingKey), isTrue);
    container.read(logsProvider.notifier).addDemoData();
    final saved = prefs.getString(LogsController.storageKey);
    expect(saved, isNotEmpty);
    expect(await controller.signOut(), AuthOutcome.success);
    expect(container.read(authProvider).isGuest, isTrue);
    expect(prefs.getString(LogsController.storageKey), saved);
    expect(open().read(logsProvider), isNotEmpty);
  });

  test('진행 중 중복 요청과 게스트 전환을 막고 취소하면 다시 시도할 수 있다', () async {
    final container = open();
    final controller = container.read(authProvider.notifier);
    backend.signInGate = Completer<void>();
    backend.signInResult = AuthOutcome.canceled;
    final pending = controller.signIn(SocialProvider.google);
    expect(container.read(authProvider).busyProvider, SocialProvider.google);
    expect(await controller.signIn(SocialProvider.google), AuthOutcome.canceled);
    controller.continueAsGuest();
    expect(backend.signIns, 1);
    backend.signInGate!.complete();
    expect(await pending, AuthOutcome.canceled);
    expect(container.read(authProvider).busyProvider, isNull);
    expect(container.read(authProvider).isGuest, isTrue);
    expect(prefs.getKeys(), isEmpty);
    backend.signInResult = AuthOutcome.success;
    expect(await controller.signIn(SocialProvider.google), AuthOutcome.success);
  });

  test('Firebase 설정이 없으면 지원 수단 없이 게스트로 시작한다', () async {
    final unavailable = await FirebaseAuthBackend.connect();
    expect(SocialProvider.values.where(unavailable.supports), isEmpty);
    final container = open(auth: unavailable);
    final controller = container.read(authProvider.notifier);
    expect(await controller.signIn(SocialProvider.google), AuthOutcome.unavailable);
    controller.continueAsGuest();
    expect(container.read(authProvider).isGuest, isTrue);
    expect(prefs.getKeys(), {AuthController.onboardingKey});
    expect(open(auth: unavailable).read(authProvider).onboardingDone, isTrue);
  });

  for (final kind in ['평문', '암호문', '잠김']) {
    test('기존 세션을 복원하지 않고 온보딩만 남긴다 ($kind)', () async {
      const old = '{"user":{"provider":"google","uid":"old-user"}}';
      final raw = kind == '평문' ? old : SecureStorageCodec.encryptString(prefs, old);
      await prefs.setString(legacyKey, raw);
      if (kind == '잠김') {
        await SecureStorageCodec.protectDeviceKey(
          prefs,
          read: () async => throw StateError('locked'),
          write: (_) async {},
        );
        expect(SecureStorageCodec.locked(prefs), isTrue);
      }
      final container = open();
      expect(container.read(authProvider).onboardingDone, isTrue);
      expect(container.read(authProvider).isGuest, isTrue);
      await container.pump();
      expect(prefs.containsKey(legacyKey), isFalse);
      expect(prefs.getBool(AuthController.onboardingKey), isTrue);
      expect(open().read(authProvider).onboardingDone, isTrue);
    });
  }

  test('출시 코드에 미리보기 로그인과 별도 세션 저장 경로가 없다', () {
    final legacyUses = <String>[];
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      for (final forbidden in [
        'signInWith(',
        'isPreviewSession',
        'Facebook',
        'SocialProvider.x',
        'setUserIdentifier',
        'FakeAuthBackend',
      ]) {
        expect(source, isNot(contains(forbidden)), reason: file.path);
      }
      for (final line in source.split('\n').where((line) => line.contains(legacyKey))) {
        legacyUses.add('${file.path.replaceAll('\\', '/')}: ${line.trim()}');
      }
    }
    expect(legacyUses, ["lib/state/providers.dart: static const _legacyKey = '$legacyKey';"]);
  });

  test('앱 코드·Android·호스팅에 소셜 비밀값이 없고 카카오·네이버 설정이 일치한다', () {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      for (final forbidden in [
        'KAKAO_ADMIN_KEY',
        'LINE_CHANNEL_SECRET',
        'NAVER_CLIENT_SECRET',
        'KakaoAK',
        'client_secret',
        'kakaoAdminKey',
        'lineChannelSecret',
        'naverClientSecret',
        'naver.clientSecret',
        'firebase_app_check',
      ]) {
        expect(source, isNot(contains(forbidden)), reason: file.path);
      }
    }

    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(
      gradle,
      contains('manifestPlaceholders["kakaoNativeAppKey"] = "${ProviderKeys.kakaoNativeAppKey}"'),
    );
    expect(
      gradle,
      contains('resValue("string", "naver_client_id", "${ProviderKeys.naverClientId}")'),
    );
    expect(gradle, contains('resValue("string", "naver_client_secret", naverClientSecret)'));
    expect(gradle, contains('resValue("string", "naver_client_name", "Aromemo")'));
    expect(gradle, contains('localProperties.getProperty("naver.clientSecret")'));

    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('com.kakao.sdk.flutter.auth.AuthCodeHandlerActivity'));
    expect(manifest, contains(r'android:scheme="kakao${kakaoNativeAppKey}"'));
    expect(manifest, contains('android:name="com.kakao.talk"'));
    expect(manifest, contains('android:name="com.naver.sdk.clientId"'));
    expect(manifest, contains('android:value="@string/naver_client_id"'));
    expect(manifest, contains('android:name="com.naver.sdk.clientSecret"'));
    expect(manifest, contains('android:value="@string/naver_client_secret"'));
    expect(manifest, contains('android:name="com.naver.sdk.clientName"'));
    expect(manifest, contains('android:value="@string/naver_client_name"'));

    // 저장소의 Android 리소스(res/values*/)에는 naver_client_secret 자리가 없어야 한다.
    final resDir = Directory('android/app/src/main/res');
    for (final entity in resDir.listSync(recursive: true).whereType<File>()) {
      final norm = entity.path.replaceAll('\\', '/');
      if (!norm.contains('/values')) continue;
      final content = entity.readAsStringSync();
      expect(content, isNot(contains('naver_client_secret')), reason: norm);
      expect(content, isNot(contains('client_secret')), reason: norm);
    }

    // android/(빌드 산출물·local.properties 제외)에서 naver.clientSecret 경유는 build.gradle.kts뿐이다.
    final androidSecretRefs = <String>[];
    for (final entity in Directory('android').listSync(recursive: true).whereType<File>()) {
      final norm = entity.path.replaceAll('\\', '/');
      if (norm.contains('/build/') ||
          norm.contains('/.gradle/') ||
          norm == 'android/local.properties' ||
          norm == 'android/key.properties' ||
          norm.endsWith('.jar') ||
          norm.endsWith('.png') ||
          norm.endsWith('.webp')) {
        continue;
      }
      final text = entity.readAsStringSync();
      if (text.contains('naver.clientSecret') || text.contains('naver_client_secret')) {
        androidSecretRefs.add(norm);
      }
      expect(text, isNot(contains('NAVER_CLIENT_SECRET')), reason: norm);
    }
    expect(
      androidSecretRefs,
      unorderedEquals(['android/app/build.gradle.kts', 'android/app/src/main/AndroidManifest.xml']),
    );

    // 호스팅 페이지에도 Client Secret 문자열이 없어야 한다.
    for (final file in Directory('hosting/public').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.html') &&
          !file.path.endsWith('.css') &&
          !file.path.endsWith('.js')) {
        continue;
      }
      final text = file.readAsStringSync();
      for (final forbidden in [
        'NAVER_CLIENT_SECRET',
        'naver.clientSecret',
        'naver_client_secret',
        'KAKAO_ADMIN_KEY',
        'LINE_CHANNEL_SECRET',
      ]) {
        expect(text, isNot(contains(forbidden)), reason: file.path);
      }
    }

    final buildScript = File('tool/build_release.ps1').readAsStringSync();
    expect(buildScript, contains(r'naver\.clientSecret'));
  });
}
