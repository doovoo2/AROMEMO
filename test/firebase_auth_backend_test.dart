import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_naver_login/flutter_naver_login_platform_interface.dart';
import 'package:flutter_naver_login/interface/types/naver_account_result.dart';
import 'package:flutter_naver_login/interface/types/naver_login_result.dart';
import 'package:flutter_naver_login/interface/types/naver_login_status.dart';
import 'package:flutter_naver_login/interface/types/naver_token.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/auth/firebase_auth_backend.dart';
import 'package:fragrance_diary/core/auth/naver_client.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/features/auth/login_screen.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart' as kakao_sdk;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/auth_sdks.dart';
import 'support/fake_auth_backend.dart';

void main() {
  late List<String> calls;
  late GoogleSdk google;
  late KakaoSdkFake kakao;
  late LineSdkFake line;
  late NaverSdkFake naver;
  late FunctionsSdk functions;
  late FirebaseSdk firebase;
  late FirebaseAuthBackend backend;

  setUp(() {
    calls = [];
    google = GoogleSdk(calls);
    kakao = KakaoSdkFake(calls);
    line = LineSdkFake(calls);
    naver = NaverSdkFake(calls);
    functions = FunctionsSdk(calls);
    firebase = FirebaseSdk(calls);
    backend = FirebaseAuthBackend(
      firebase,
      functions: functions,
      google: google,
      kakao: kakao,
      isKakaoTalkInstalled: kakao.isTalkInstalled,
      line: line,
      naver: naver,
    );
  });

  tearDown(() => L.current = AppLang.ko);

  group('지원 수단과 계정 판별', () {
    test('Android 연결 시 Google·네이버·카카오·LINE을 지원하고 Apple은 숨긴다', () {
      expect(SocialProvider.values.where(backend.supports), [
        SocialProvider.google,
        SocialProvider.naver,
        SocialProvider.kakao,
        SocialProvider.line,
      ]);
      expect(SocialProvider.forLanguage(AppLang.ko).where(backend.supports), [
        SocialProvider.google,
        SocialProvider.naver,
        SocialProvider.kakao,
      ]);
      expect(SocialProvider.forLanguage(AppLang.ja).where(backend.supports), [
        SocialProvider.google,
        SocialProvider.line,
      ]);
      expect(SocialProvider.forLanguage(AppLang.en).where(backend.supports), [
        SocialProvider.google,
      ]);
    });

    test('SDK가 부분 초기화되면 성공한 수단만 지원한다', () {
      final googleOnly = FirebaseAuthBackend(firebase, functions: functions, google: google);
      expect(SocialProvider.values.where(googleOnly.supports), [SocialProvider.google]);
      final kakaoOnly = FirebaseAuthBackend(
        firebase,
        functions: functions,
        kakao: kakao,
        isKakaoTalkInstalled: kakao.isTalkInstalled,
      );
      expect(SocialProvider.values.where(kakaoOnly.supports), [SocialProvider.kakao]);
      final naverOnly = FirebaseAuthBackend(firebase, functions: functions, naver: naver);
      expect(SocialProvider.values.where(naverOnly.supports), [SocialProvider.naver]);
    });

    test('uid 접두사와 providerData로 계정의 로그인 수단을 판별한다', () {
      firebase.currentUser = SdkUser(calls, 'kakao:12345', providerIds: const []);
      expect(
        backend.current,
        const AuthAccount(uid: 'kakao:12345', provider: SocialProvider.kakao),
      );

      firebase.currentUser = SdkUser(calls, 'naver:AbC_123+/=', providerIds: const []);
      expect(
        backend.current,
        const AuthAccount(uid: 'naver:AbC_123+/=', provider: SocialProvider.naver),
      );

      firebase.currentUser = SdkUser(
        calls,
        'line:U0123456789abcdef0123456789abcdef',
        providerIds: const [],
      );
      expect(
        backend.current,
        const AuthAccount(
          uid: 'line:U0123456789abcdef0123456789abcdef',
          provider: SocialProvider.line,
        ),
      );

      firebase.currentUser = SdkUser(calls, 'google-uid', providerIds: const ['google.com']);
      expect(
        backend.current,
        const AuthAccount(uid: 'google-uid', provider: SocialProvider.google),
      );

      for (final unknown in [
        SdkUser(calls, 'naver:', providerIds: const []),
        SdkUser(calls, 'kakao:', providerIds: const []),
        SdkUser(calls, 'line:', providerIds: const []),
        SdkUser(calls, 'anonymous-uid', providerIds: const []),
      ]) {
        firebase.currentUser = unknown;
        expect(backend.current, isNull);
      }
    });
  });

  group('Google 로그인', () {
    test('Google ID 토큰으로만 로그인하고 Firebase 상태에서 계정을 읽는다', () async {
      expect(await backend.signIn(SocialProvider.apple), AuthOutcome.unavailable);
      expect(await backend.signIn(SocialProvider.google), AuthOutcome.success);
      expect((firebase.submitted as OAuthCredential).idToken, google.token);
      expect(firebase.submitted!.providerId, 'google.com');
      expect(backend.current, const AuthAccount(uid: 'test-user', provider: SocialProvider.google));
      expect(await backend.changes.first, backend.current);
      await backend.signOut();
      expect(calls, ['authenticate', 'signIn', 'firebase.signOut', 'google.signOut']);
      expect(backend.current, isNull);
    });

    test('ID 토큰이 없거나 Google 설정이 잘못되면 Firebase 로그인 요청을 보내지 않는다', () async {
      google.token = null;
      expect(await backend.signIn(SocialProvider.google), AuthOutcome.unavailable);
      google.error = GoogleSignInExceptionCode.clientConfigurationError;
      expect(await backend.signIn(SocialProvider.google), AuthOutcome.unavailable);
      expect(calls, ['authenticate', 'authenticate']);
    });

    test('Firebase 오류를 종류별 결과로 변환한다', () async {
      for (final entry in const {
        'network-request-failed': AuthOutcome.network,
        'account-exists-with-different-credential': AuthOutcome.differentCredential,
        'operation-not-allowed': AuthOutcome.unavailable,
        'unexpected': AuthOutcome.unknown,
      }.entries) {
        firebase.error = entry.key;
        expect(await backend.signIn(SocialProvider.google), entry.value);
        expect(backend.current, isNull);
      }
    });
  });

  group('카카오 로그인', () {
    test('카카오톡이 있으면 톡으로 로그인하고 맞춤 토큰으로 Firebase 세션을 연다', () async {
      kakao.talkInstalled = true;
      firebase.nextCustomUid = 'kakao:987654321';
      expect(await backend.signIn(SocialProvider.kakao), AuthOutcome.success);
      expect(calls, [
        'kakao.isTalkInstalled',
        'kakao.loginWithTalk',
        'functions.exchangeSocialToken',
        'signInWithCustomToken',
      ]);
      expect(functions.lastParameters, {'provider': 'kakao', 'token': kakao.talkToken});
      expect(firebase.submittedCustomToken, 'custom-token-from-server');
      expect(
        backend.current,
        const AuthAccount(uid: 'kakao:987654321', provider: SocialProvider.kakao),
      );
      expect(await backend.changes.first, backend.current);

      await backend.signOut();
      expect(calls.sublist(4), ['firebase.signOut', 'kakao.logout']);
      expect(backend.current, isNull);
    });

    test('카카오톡이 없으면 바로 카카오계정으로 로그인한다', () async {
      kakao.talkInstalled = false;
      firebase.nextCustomUid = 'kakao:22222';
      expect(await backend.signIn(SocialProvider.kakao), AuthOutcome.success);
      expect(calls, [
        'kakao.isTalkInstalled',
        'kakao.loginWithAccount',
        'functions.exchangeSocialToken',
        'signInWithCustomToken',
      ]);
      expect(functions.lastParameters, {'provider': 'kakao', 'token': kakao.accountToken});
      expect(
        backend.current,
        const AuthAccount(uid: 'kakao:22222', provider: SocialProvider.kakao),
      );
    });

    for (final cancelError in <Object>[
      PlatformException(code: 'CANCELED'),
      kakao_sdk.KakaoClientException(kakao_sdk.ClientErrorCause.cancelled, 'User canceled'),
      kakao_sdk.KakaoAuthException(kakao_sdk.AuthErrorCause.accessDenied, 'Denied'),
    ]) {
      test('카카오톡 로그인을 사용자가 취소하면 계정 로그인으로 넘기지 않는다 (${cancelError.runtimeType})', () async {
        kakao.talkInstalled = true;
        kakao.talkError = cancelError;
        expect(await backend.signIn(SocialProvider.kakao), AuthOutcome.canceled);
        expect(calls, ['kakao.isTalkInstalled', 'kakao.loginWithTalk']);
        expect(backend.current, isNull);
      });
    }

    test('카카오톡 로그인에서 취소 외 오류가 나면 카카오계정 로그인으로 한 번 더 시도한다', () async {
      kakao.talkInstalled = true;
      kakao.talkError = PlatformException(code: 'NotSupportError', message: 'not logged in');
      firebase.nextCustomUid = 'kakao:33333';
      expect(await backend.signIn(SocialProvider.kakao), AuthOutcome.success);
      expect(calls, [
        'kakao.isTalkInstalled',
        'kakao.loginWithTalk',
        'kakao.loginWithAccount',
        'functions.exchangeSocialToken',
        'signInWithCustomToken',
      ]);
      expect(functions.lastParameters, {'provider': 'kakao', 'token': kakao.accountToken});
      expect(
        backend.current,
        const AuthAccount(uid: 'kakao:33333', provider: SocialProvider.kakao),
      );
    });

    test('카카오톡 실패 후 카카오계정 로그인을 취소하면 canceled를 반환한다', () async {
      kakao.talkInstalled = true;
      kakao.talkError = PlatformException(code: 'NotSupportError');
      kakao.accountError = PlatformException(code: 'CANCELED');
      expect(await backend.signIn(SocialProvider.kakao), AuthOutcome.canceled);
      expect(calls, ['kakao.isTalkInstalled', 'kakao.loginWithTalk', 'kakao.loginWithAccount']);
      expect(backend.current, isNull);
    });
  });

  group('LINE 로그인', () {
    test('openid 범위만으로 로그인해 ID 토큰 원문과 nonce를 서버에 보낸다', () async {
      firebase.nextCustomUid = 'line:Uabcdef0123456789abcdef0123456789';
      expect(await backend.signIn(SocialProvider.line), AuthOutcome.success);
      expect(line.lastScopes, ['openid']);
      expect(calls, ['line.login', 'functions.exchangeSocialToken', 'signInWithCustomToken']);
      expect(functions.lastParameters, {
        'provider': 'line',
        'token': line.idTokenRaw,
        'nonce': line.idTokenNonce,
      });
      expect(
        backend.current,
        const AuthAccount(
          uid: 'line:Uabcdef0123456789abcdef0123456789',
          provider: SocialProvider.line,
        ),
      );

      await backend.signOut();
      expect(calls.sublist(3), ['firebase.signOut', 'line.logout']);
      expect(backend.current, isNull);
    });

    for (final code in ['CANCEL']) {
      test('LINE 로그인 취소($code)는 서버 호출 없이 canceled를 반환한다', () async {
        line.loginError = PlatformException(code: code);
        expect(await backend.signIn(SocialProvider.line), AuthOutcome.canceled);
        expect(calls, ['line.login']);
        expect(backend.current, isNull);
      });
    }

    test('LINE nonce가 없거나 비어 있으면 서버에 보내지 않고 unavailable을 반환한다', () async {
      line.idTokenNonce = null;
      expect(await backend.signIn(SocialProvider.line), AuthOutcome.unavailable);
      line.idTokenNonce = '';
      expect(await backend.signIn(SocialProvider.line), AuthOutcome.unavailable);
      expect(calls, ['line.login', 'line.login']);
      expect(backend.current, isNull);
    });

    test('LINE ID 토큰 원문이 없으면 서버에 보내지 않는다', () async {
      line.idTokenRaw = '';
      expect(await backend.signIn(SocialProvider.line), AuthOutcome.unavailable);
      expect(calls, ['line.login']);
    });

    test('LINE 네트워크 오류를 network로 변환한다', () async {
      line.loginError = PlatformException(code: 'NETWORK_ERROR');
      expect(await backend.signIn(SocialProvider.line), AuthOutcome.network);
    });
  });

  group('네이버 로그인', () {
    test('네이버 접근 토큰으로 맞춤 토큰을 받아 로그인하고 로그아웃 시 SDK logOut을 호출한다', () async {
      firebase.nextCustomUid = 'naver:AbC_12345+/=';
      expect(await backend.signIn(SocialProvider.naver), AuthOutcome.success);
      expect(calls, ['naver.logIn', 'functions.exchangeSocialToken', 'signInWithCustomToken']);
      expect(functions.lastParameters, {'provider': 'naver', 'token': naver.accessToken});
      expect(firebase.submittedCustomToken, 'custom-token-from-server');
      expect(
        backend.current,
        const AuthAccount(uid: 'naver:AbC_12345+/=', provider: SocialProvider.naver),
      );
      expect(await backend.changes.first, backend.current);

      await backend.signOut();
      expect(calls.sublist(3), ['firebase.signOut', 'naver.logOut']);
      expect(backend.current, isNull);
    });

    test('네이버 로그인 취소·오류·빈 토큰은 서버 호출 없이 해당 결과를 반환한다', () async {
      naver.loginError = AuthOutcome.canceled;
      expect(await backend.signIn(SocialProvider.naver), AuthOutcome.canceled);

      naver.loginError = AuthOutcome.network;
      expect(await backend.signIn(SocialProvider.naver), AuthOutcome.network);

      naver.loginError = AuthOutcome.unknown;
      expect(await backend.signIn(SocialProvider.naver), AuthOutcome.unknown);

      naver.loginError = null;
      naver.accessToken = '';
      expect(await backend.signIn(SocialProvider.naver), AuthOutcome.unavailable);

      expect(calls, ['naver.logIn', 'naver.logIn', 'naver.logIn', 'naver.logIn']);
      expect(backend.current, isNull);
    });

    test('FlutterNaverClient는 login.account 프로필을 버리고 getCurrentAccessToken의 토큰만 넘긴다', () async {
      final originalPlatform = FlutterNaverLoginPlatform.instance;
      final fakePlatform = FakeNaverLoginPlatform(calls);
      FlutterNaverLoginPlatform.instance = fakePlatform;
      addTearDown(() => FlutterNaverLoginPlatform.instance = originalPlatform);

      final realNaverBackend = FirebaseAuthBackend(
        firebase,
        functions: functions,
        naver: const FlutterNaverClient(),
      );
      firebase.nextCustomUid = 'naver:verified-id';
      fakePlatform.loginResult = NaverLoginResult(
        status: NaverLoginStatus.loggedIn,
        account: const NaverAccountResult(
          id: 'raw-account-id',
          name: '홍길동',
          email: 'secret@naver.com',
          nickname: '별명',
        ),
      );
      expect(await realNaverBackend.signIn(SocialProvider.naver), AuthOutcome.success);
      expect(calls, [
        'naverPlatform.logIn',
        'naverPlatform.getCurrentAccessToken',
        'functions.exchangeSocialToken',
        'signInWithCustomToken',
      ]);
      // 서버에 보낸 값과 앱 계정 상태 어디에도 login.account 프로필 필드가 포함되지 않는다.
      expect(functions.lastParameters, {
        'provider': 'naver',
        'token': fakePlatform.tokenResult.accessToken,
      });
      expect(
        realNaverBackend.current,
        const AuthAccount(uid: 'naver:verified-id', provider: SocialProvider.naver),
      );

      // loggedOut → canceled
      fakePlatform.loginResult = NaverLoginResult(status: NaverLoginStatus.loggedOut);
      expect(await realNaverBackend.signIn(SocialProvider.naver), AuthOutcome.canceled);

      // error(connection_error) → network
      fakePlatform.loginResult = NaverLoginResult(
        status: NaverLoginStatus.error,
        errorMessage: 'errorCode:server_error, errorDesc:connection_error',
      );
      expect(await realNaverBackend.signIn(SocialProvider.naver), AuthOutcome.network);

      // error(기타) → unknown
      fakePlatform.loginResult = NaverLoginResult(
        status: NaverLoginStatus.error,
        errorMessage: 'errorCode:invalid_request, errorDesc:bad_param',
      );
      expect(await realNaverBackend.signIn(SocialProvider.naver), AuthOutcome.unknown);

      // loggedIn이지만 accessToken이 빈 값 → unavailable
      fakePlatform.loginResult = NaverLoginResult(status: NaverLoginStatus.loggedIn);
      fakePlatform.tokenResult = NaverToken.empty();
      expect(await realNaverBackend.signIn(SocialProvider.naver), AuthOutcome.unavailable);

      // logOut은 기기 토큰만 지우고 logOutAndDeleteToken은 호출하지 않는다.
      await realNaverBackend.signOut();
      expect(calls, contains('naverPlatform.logOut'));
      expect(calls, isNot(contains('naverPlatform.logOutAndDeleteToken')));
    });
  });

  group('서버 함수 오류 변환', () {
    test('Cloud Functions 오류 코드를 AuthOutcome으로 변환한다', () async {
      for (final entry in const {
        'unavailable': AuthOutcome.network,
        'deadline-exceeded': AuthOutcome.network,
        'unimplemented': AuthOutcome.unavailable,
        'failed-precondition': AuthOutcome.unavailable,
        'permission-denied': AuthOutcome.unknown,
        'unauthenticated': AuthOutcome.unknown,
        'invalid-argument': AuthOutcome.unknown,
        'internal': AuthOutcome.unknown,
      }.entries) {
        functions.errors['exchangeSocialToken'] = TestFunctionsException(entry.key);
        expect(await backend.signIn(SocialProvider.kakao), entry.value, reason: entry.key);
        expect(backend.current, isNull);
      }
      functions.errors['exchangeSocialToken'] = TimeoutException('timeout');
      expect(await backend.signIn(SocialProvider.kakao), AuthOutcome.network);
    });
  });

  group('Apple 로그인(iPhone에서만)', () {
    FirebaseAuthBackend appleBackend({
      bool apple = true,
      TargetPlatform platform = TargetPlatform.iOS,
    }) => FirebaseAuthBackend(
      firebase,
      functions: functions,
      google: google,
      apple: apple,
      platform: platform,
    );

    test('가입이 끝나 켠 iPhone에서만 지원하고 Android에서는 켜도 숨긴다', () {
      expect(appleBackend().supports(SocialProvider.apple), isTrue);
      expect(appleBackend(apple: false).supports(SocialProvider.apple), isFalse);
      expect(
        appleBackend(platform: TargetPlatform.android).supports(SocialProvider.apple),
        isFalse,
      );
      for (final lang in AppLang.values) {
        expect(
          SocialProvider.forLanguage(lang).where(appleBackend().supports),
          contains(SocialProvider.apple),
          reason: lang.name,
        );
      }
    });

    test('이름과 이메일을 요청하지 않고 로그인하며, 로그아웃은 Firebase 세션만 끝낸다', () async {
      final backend = appleBackend();
      expect(await backend.signIn(SocialProvider.apple), AuthOutcome.success);
      final provider = firebase.submittedProvider! as AppleAuthProvider;
      expect(provider.scopes, isEmpty);
      expect(provider.parameters, isEmpty);
      expect(backend.current, const AuthAccount(uid: 'apple-user', provider: SocialProvider.apple));
      await backend.signOut();
      expect(calls, ['signIn.apple.com', 'firebase.signOut']);
      expect(backend.current, isNull);
    });

    test('창을 닫으면 취소, 연결·설정 문제는 각각 구분해서 알린다', () async {
      for (final entry in {
        'canceled': AuthOutcome.canceled,
        'network-request-failed': AuthOutcome.network,
        'operation-not-allowed': AuthOutcome.unavailable,
        'account-exists-with-different-credential': AuthOutcome.differentCredential,
        'failed': AuthOutcome.unknown,
        'unknown': AuthOutcome.unknown,
      }.entries) {
        firebase.error = entry.key;
        expect(await appleBackend().signIn(SocialProvider.apple), entry.value, reason: entry.key);
        expect(backend.current, isNull);
      }
    });

    group('탈퇴', () {
      late SdkUser user;
      setUp(() {
        user = SdkUser(calls, 'apple-user', providerIds: const ['apple.com']);
        firebase.currentUser = user;
      });

      test('다시 로그인 → 토큰 취소 → 서버 삭제 → 로그아웃 순서를 지킨다', () async {
        expect(await appleBackend().deleteAccount(), AuthOutcome.success);
        expect(calls, [
          'reauthenticate.apple.com',
          'getIdToken(true)',
          'revokeToken',
          'functions.deleteMyAccount',
          'firebase.signOut',
        ]);
        expect((user.submittedProvider! as AppleAuthProvider).scopes, isEmpty);
        expect(firebase.revokedCode, 'apple-code');
        // 일회용 인증 코드는 Apple로만 보내고 우리 서버에는 보내지 않는다.
        expect(functions.lastParameters, const <String, String>{});
        expect(firebase.currentUser, isNull);
      });

      test('창을 닫거나 다른 Apple 계정이면 아무것도 지우지 않는다', () async {
        user.reauthenticateError = 'canceled';
        expect(await appleBackend().deleteAccount(), AuthOutcome.canceled);
        user.reauthenticateError = 'user-mismatch';
        expect(await appleBackend().deleteAccount(), AuthOutcome.accountMismatch);
        user
          ..reauthenticateError = null
          ..reauthenticatedUser = SdkUser(calls, 'other');
        expect(await appleBackend().deleteAccount(), AuthOutcome.accountMismatch);
        expect(calls, List.filled(3, 'reauthenticate.apple.com'));
        expect(firebase.currentUser, same(user));
      });

      test('인증 코드가 없거나 토큰 취소에 실패하면 계정을 그대로 두고 다시 시도하게 한다', () async {
        user.authorizationCode = null;
        expect(await appleBackend().deleteAccount(), AuthOutcome.unknown);
        user.authorizationCode = 'apple-code';
        firebase.revokeError = 'network-request-failed';
        expect(await appleBackend().deleteAccount(), AuthOutcome.network);
        expect(calls, isNot(contains('functions.deleteMyAccount')));
        expect(firebase.currentUser, same(user));

        firebase.revokeError = null;
        expect(await appleBackend().deleteAccount(), AuthOutcome.success);
      });

      test('그사이 로그아웃되면 끝나지 않는 토큰 취소를 부르지 않는다', () async {
        user.onGetIdToken = () => firebase.currentUser = null;
        expect(await appleBackend().deleteAccount(), AuthOutcome.accountMismatch);
        expect(calls, isNot(contains('revokeToken')));
      });

      test('Apple 로그인이 꺼진 빌드에서는 탈퇴를 시작하지 않는다', () async {
        expect(await appleBackend(apple: false).deleteAccount(), AuthOutcome.unavailable);
        expect(calls, isEmpty);
      });
    });
  });

  group('Google 계정 삭제(서버 함수 경로)', () {
    late SdkUser user;
    setUp(() {
      user = SdkUser(calls, 'original');
      firebase.currentUser = user;
    });

    test('계정 선택을 취소하면 재인증·서버 삭제·연결 해제를 하지 않는다', () async {
      google.error = GoogleSignInExceptionCode.canceled;
      expect(await backend.deleteAccount(), AuthOutcome.canceled);
      expect(calls, ['authenticate']);
      expect(firebase.currentUser, same(user));
    });

    test('다른 계정으로 재인증하면 서버 삭제와 연결 해제를 막고 accountMismatch를 반환한다', () async {
      user.reauthenticatedUser = SdkUser(calls, 'other');
      expect(await backend.deleteAccount(), AuthOutcome.accountMismatch);
      expect(calls, ['authenticate', 'reauthenticate']);
      expect(firebase.currentUser, same(user));
    });

    test('재인증 중 FirebaseAuthException user-mismatch가 나면 accountMismatch를 반환한다', () async {
      user.reauthenticateError = 'user-mismatch';
      expect(await backend.deleteAccount(), AuthOutcome.accountMismatch);
      expect(calls, ['authenticate', 'reauthenticate']);
      expect(firebase.currentUser, same(user));
    });

    test('서버 삭제 실패 시 Google 연결을 끊지 않고 Firebase 세션을 유지한다', () async {
      functions.errors['deleteMyAccount'] = TestFunctionsException('unavailable');
      expect(await backend.deleteAccount(), AuthOutcome.network);
      expect(calls, [
        'authenticate',
        'reauthenticate',
        'getIdToken(true)',
        'functions.deleteMyAccount',
      ]);
      expect(firebase.currentUser, same(user));
    });

    test('삭제 뒤 연결 해제 중에 다른 계정이 로그인되면 그 세션은 로그아웃하지 않는다', () async {
      google.onDisconnect = () => firebase.currentUser = SdkUser(calls, 'other');
      expect(await backend.deleteAccount(), AuthOutcome.success);
      expect(calls, [
        'authenticate',
        'reauthenticate',
        'getIdToken(true)',
        'functions.deleteMyAccount',
        'disconnect',
      ]);
      expect(backend.current!.uid, 'other');
    });

    for (final failDisconnect in [false, true]) {
      test('재인증 → 토큰 갱신 → 서버 삭제 → 연결 해제 → 로그아웃 순서를 지킨다 (연결 해제 실패 $failDisconnect)', () async {
        if (failDisconnect) google.onDisconnect = () => throw StateError('disconnect');
        expect(await backend.deleteAccount(), AuthOutcome.success);
        expect(functions.lastParameters, const <String, String>{});
        expect(calls, [
          'authenticate',
          'reauthenticate',
          'getIdToken(true)',
          'functions.deleteMyAccount',
          'disconnect',
          'firebase.signOut',
          'google.signOut',
        ]);
        expect(backend.current, isNull);
      });
    }
  });

  group('카카오 계정 삭제', () {
    late SdkUser user;
    setUp(() {
      user = SdkUser(calls, 'kakao:12345678901', providerIds: const []);
      firebase.currentUser = user;
    });

    test('재로그인 취소 시 서버 삭제와 로그아웃을 하지 않고 세션을 유지한다', () async {
      kakao.talkError = PlatformException(code: 'CANCELED');
      expect(await backend.deleteAccount(), AuthOutcome.canceled);
      expect(calls, ['kakao.isTalkInstalled', 'kakao.loginWithTalk']);
      expect(firebase.currentUser, same(user));
    });

    test('서버가 permission-denied(다른 계정 선택)를 주면 세션을 바꾸지 않고 accountMismatch를 반환한다', () async {
      functions.errors['deleteMyAccount'] = TestFunctionsException('permission-denied');
      expect(await backend.deleteAccount(), AuthOutcome.accountMismatch);
      expect(calls, ['kakao.isTalkInstalled', 'kakao.loginWithTalk', 'functions.deleteMyAccount']);
      expect(firebase.currentUser, same(user));
    });

    test('서버 실패 시 SDK 정리와 로그아웃을 하지 않고 세션을 유지한다', () async {
      functions.errors['deleteMyAccount'] = TestFunctionsException('unavailable');
      expect(await backend.deleteAccount(), AuthOutcome.network);
      expect(calls, ['kakao.isTalkInstalled', 'kakao.loginWithTalk', 'functions.deleteMyAccount']);
      expect(firebase.currentUser, same(user));
    });

    for (final failLogout in [false, true]) {
      test('토큰 재확인 → 서버 삭제 → 카카오 로그아웃 → Firebase 로그아웃 순서를 지킨다 (SDK 정리 실패 $failLogout)', () async {
        if (failLogout) kakao.logoutError = StateError('already unlinked');
        expect(await backend.deleteAccount(), AuthOutcome.success);
        expect(functions.lastParameters, {'provider': 'kakao', 'token': kakao.talkToken});
        expect(calls, [
          'kakao.isTalkInstalled',
          'kakao.loginWithTalk',
          'functions.deleteMyAccount',
          'kakao.logout',
          'firebase.signOut',
        ]);
        expect(calls, isNot(contains('signInWithCustomToken')));
        expect(backend.current, isNull);
      });
    }
  });

  group('네이버 계정 삭제', () {
    late SdkUser user;
    setUp(() {
      user = SdkUser(calls, 'naver:AbC_12345+/=', providerIds: const []);
      firebase.currentUser = user;
    });

    test('재로그인 취소 시 서버 삭제와 로그아웃을 하지 않고 세션을 유지한다', () async {
      naver.loginError = AuthOutcome.canceled;
      expect(await backend.deleteAccount(), AuthOutcome.canceled);
      expect(calls, ['naver.logIn']);
      expect(firebase.currentUser, same(user));
    });

    for (final failLogout in [false, true]) {
      test('서버가 permission-denied(다른 계정 선택)를 주면 Firebase 세션은 두고 '
          '다른 계정의 네이버 기기 토큰만 지운다 (SDK 정리 실패 $failLogout)', () async {
        if (failLogout) naver.logoutError = StateError('already logged out');
        functions.errors['deleteMyAccount'] = TestFunctionsException('permission-denied');
        expect(await backend.deleteAccount(), AuthOutcome.accountMismatch);
        expect(calls, ['naver.logIn', 'functions.deleteMyAccount', 'naver.logOut']);
        expect(firebase.currentUser, same(user));
      });
    }

    test('서버 실패 시 SDK 정리와 로그아웃을 하지 않고 세션을 유지한다', () async {
      functions.errors['deleteMyAccount'] = TestFunctionsException('unavailable');
      expect(await backend.deleteAccount(), AuthOutcome.network);
      expect(calls, ['naver.logIn', 'functions.deleteMyAccount']);
      expect(firebase.currentUser, same(user));
    });

    for (final failLogout in [false, true]) {
      test(
        '토큰 재확인 → 서버 삭제 → 네이버 SDK logOut → Firebase 로그아웃 순서를 지킨다 (SDK 정리 실패 $failLogout)',
        () async {
          if (failLogout) naver.logoutError = StateError('already logged out');
          expect(await backend.deleteAccount(), AuthOutcome.success);
          expect(functions.lastParameters, {'provider': 'naver', 'token': naver.accessToken});
          expect(calls, [
            'naver.logIn',
            'functions.deleteMyAccount',
            'naver.logOut',
            'firebase.signOut',
          ]);
          expect(
            calls.indexOf('naver.logOut'),
            greaterThan(calls.indexOf('functions.deleteMyAccount')),
          );
          expect(calls, isNot(contains('signInWithCustomToken')));
          expect(backend.current, isNull);
        },
      );
    }
  });

  group('LINE 계정 삭제', () {
    late SdkUser user;
    setUp(() {
      user = SdkUser(calls, 'line:Uabcdef0123456789abcdef0123456789', providerIds: const []);
      firebase.currentUser = user;
    });

    test('재로그인 취소 시 서버 삭제와 로그아웃을 하지 않고 세션을 유지한다', () async {
      line.loginError = PlatformException(code: 'CANCEL');
      expect(await backend.deleteAccount(), AuthOutcome.canceled);
      expect(calls, ['line.login']);
      expect(firebase.currentUser, same(user));
    });

    test('서버가 permission-denied(다른 계정 선택)를 주면 세션을 바꾸지 않고 accountMismatch를 반환한다', () async {
      functions.errors['deleteMyAccount'] = TestFunctionsException('permission-denied');
      expect(await backend.deleteAccount(), AuthOutcome.accountMismatch);
      expect(calls, ['line.login', 'functions.deleteMyAccount']);
      expect(firebase.currentUser, same(user));
    });

    test('서버 실패 시 LINE 로그아웃을 하지 않고 Firebase 세션을 유지한다', () async {
      functions.errors['deleteMyAccount'] = TestFunctionsException('deadline-exceeded');
      expect(await backend.deleteAccount(), AuthOutcome.network);
      expect(calls, ['line.login', 'functions.deleteMyAccount']);
      expect(firebase.currentUser, same(user));
    });

    for (final failLogout in [false, true]) {
      test('LINE SDK logout은 서버 deleteMyAccount 성공 뒤에 실행된다 (SDK 정리 실패 $failLogout)', () async {
        if (failLogout) line.logoutError = PlatformException(code: 'ALREADY_REVOKED');
        expect(await backend.deleteAccount(), AuthOutcome.success);
        expect(line.lastScopes, ['openid']);
        expect(functions.lastParameters, {
          'provider': 'line',
          'token': line.idTokenRaw,
          'nonce': line.idTokenNonce,
          'accessToken': line.accessTokenValue,
        });
        expect(calls, [
          'line.login',
          'functions.deleteMyAccount',
          'line.logout',
          'firebase.signOut',
        ]);
        expect(
          calls.indexOf('line.logout'),
          greaterThan(calls.indexOf('functions.deleteMyAccount')),
        );
        expect(calls, isNot(contains('signInWithCustomToken')));
        expect(backend.current, isNull);
      });
    }
  });

  group('로그인·설정 화면 다국어 및 7개 화면 크기 검증', () {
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

    testWidgets('Android 지원 수단(Google·네이버·카카오·LINE)으로 언어별 버튼이 정확히 표시된다', (tester) async {
      SharedPreferences.setMockInitialValues({AppLangController.storageKey: AppLang.ko.name});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(backend),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
        ),
      );

      for (final entry in const {
        AppLang.ko: ['google', 'naver', 'kakao', 'guest'],
        AppLang.ja: ['google', 'line', 'guest'],
        AppLang.en: ['google', 'guest'],
      }.entries) {
        container.read(appLangProvider.notifier).select(entry.key);
        await tester.pumpAndSettle();
        final buttons = find.byWidgetPredicate((widget) {
          final key = widget.key;
          return key is ValueKey<String> && key.value.startsWith('login_btn_');
        });
        expect(
          tester.widgetList(buttons).map((w) => w.key),
          entry.value.map((code) => Key('login_btn_$code')),
          reason: entry.key.name,
        );
      }
    });

    for (final sizeEntry in sizes.entries) {
      for (final lang in AppLang.values) {
        testWidgets('${sizeEntry.key} ${lang.name}: 로그인·설정 화면에 넘침과 타언어 혼입이 없다', (tester) async {
          SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
          final prefs = await SharedPreferences.getInstance();
          L.current = lang;
          await tester.binding.setSurfaceSize(sizeEntry.value);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          // 1) 로그인 화면 검증
          final loginContainer = ProviderContainer(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              ...authTestOverrides(backend),
            ],
          );
          addTearDown(loginContainer.dispose);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: loginContainer,
              child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          if (lang != AppLang.ko) {
            for (final text in tester.widgetList<Text>(find.bySubtype<Text>())) {
              final value = text.data;
              // 상단 언어 빠른 전환 버튼의 '한국어' 라벨은 의도적 표기입니다.
              if (value == null || value == '한국어') continue;
              expect(
                hangul.hasMatch(value),
                isFalse,
                reason: '${sizeEntry.key} ${lang.name} LoginScreen: $value',
              );
            }
          }

          // 2) 설정 화면(네이버·LINE 로그인 상태) 검증
          firebase.currentUser = lang == AppLang.ja
              ? SdkUser(calls, 'line:Uabcdef0123456789abcdef0123456789', providerIds: const [])
              : SdkUser(calls, 'naver:AbC_12345+/=', providerIds: const []);
          final settingsContainer = ProviderContainer(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              ...authTestOverrides(backend),
            ],
          );
          addTearDown(settingsContainer.dispose);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: settingsContainer,
              child: MaterialApp(
                theme: AppTheme.light(AppPreset.values.first),
                builder: (context, child) =>
                    Material(type: MaterialType.transparency, child: child!),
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
          expect(tester.takeException(), isNull);

          if (lang != AppLang.ko) {
            for (final text in tester.widgetList<Text>(find.bySubtype<Text>())) {
              final value = text.data;
              // 언어 선택 라벨('언어 · Language · 言語', '한국어')은 모든 언어에서 표시합니다.
              if (value == null || value == '한국어' || value == '언어 · Language · 言語') continue;
              expect(
                hangul.hasMatch(value),
                isFalse,
                reason: '${sizeEntry.key} ${lang.name} SettingsSheet: $value',
              );
            }
          }

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }
  });

  group('iOS 취소·오류 코드 변환 및 카카오톡→계정 전환', () {
    test('LINE iOS 사용자 취소(3003)는 로그인·탈퇴 모두 조용히 canceled를 반환한다', () async {
      line.loginError = PlatformException(code: '3003', message: 'User cancelled');
      expect(await backend.signIn(SocialProvider.line), AuthOutcome.canceled);
      expect(calls, ['line.login']);
      expect(backend.current, isNull);

      final user = SdkUser(calls, 'line:Uabcdef0123456789abcdef0123456789', providerIds: const []);
      firebase.currentUser = user;
      expect(await backend.deleteAccount(), AuthOutcome.canceled);
      expect(calls, ['line.login', 'line.login']);
      expect(firebase.currentUser, same(user));
    });

    test('LINE iOS 네트워크 오류(2001)와 설정·키체인 오류(3001·3002·3005·3012·3014)를 구분한다', () async {
      line.loginError = PlatformException(code: '2001', message: 'URLSessionError');
      expect(await backend.signIn(SocialProvider.line), AuthOutcome.network);

      for (final code in ['3001', '3002', '3005', '3012', '3014']) {
        line.loginError = PlatformException(code: code);
        expect(await backend.signIn(SocialProvider.line), AuthOutcome.unavailable, reason: code);
      }
    });

    test('Google iOS AppAuth/NSURLError 네트워크 오류, presenter 누락, userMismatch를 변환한다', () async {
      for (final code in [
        'org.openid.appauth.general: -5',
        'NSURLErrorDomain: -1001',
        'NSURLErrorDomain: -1003',
        'NSURLErrorDomain: -1004',
        'NSURLErrorDomain: -1005',
        'NSURLErrorDomain: -1006',
        'NSURLErrorDomain: -1009',
        'NSURLErrorDomain: -1020',
      ]) {
        google.error = null;
        google.rawError = PlatformException(code: code);
        expect(await backend.signIn(SocialProvider.google), AuthOutcome.network, reason: code);
      }

      google.rawError = PlatformException(code: 'google_sign_in: 0');
      expect(await backend.signIn(SocialProvider.google), AuthOutcome.unavailable);

      google.rawError = null;
      google.error = GoogleSignInExceptionCode.userMismatch;
      expect(await backend.signIn(SocialProvider.google), AuthOutcome.accountMismatch);

      google.error = null;
      firebase.error = 'keychain-error';
      expect(await backend.signIn(SocialProvider.google), AuthOutcome.unavailable);
    });

    test('iOS 카카오톡 실행 실패(OPEN_URL_ERROR)는 카카오계정으로 전환하고, 취소는 전환하지 않는다', () async {
      kakao.talkInstalled = true;
      kakao.talkError = PlatformException(code: 'OPEN_URL_ERROR', message: 'Failed to open');
      firebase.nextCustomUid = 'kakao:44444';
      expect(await backend.signIn(SocialProvider.kakao), AuthOutcome.success);
      expect(calls, [
        'kakao.isTalkInstalled',
        'kakao.loginWithTalk',
        'kakao.loginWithAccount',
        'functions.exchangeSocialToken',
        'signInWithCustomToken',
      ]);

      calls.clear();
      kakao.talkError = kakao_sdk.KakaoAuthException(
        kakao_sdk.AuthErrorCause.accessDenied,
        'User denied access',
      );
      expect(await backend.signIn(SocialProvider.kakao), AuthOutcome.canceled);
      expect(calls, ['kakao.isTalkInstalled', 'kakao.loginWithTalk']);
    });
  });

  group('iOS 로그인(Google·네이버·카카오·LINE), 설정 가드, 화면·로그아웃·탈퇴', () {
    late FirebaseAuthBackend iosBackend;

    setUp(() {
      iosBackend = FirebaseAuthBackend(
        firebase,
        functions: functions,
        google: google,
        kakao: kakao,
        isKakaoTalkInstalled: kakao.isTalkInstalled,
        line: line,
        naver: naver,
        platform: TargetPlatform.iOS,
      );
    });

    test('iOS 지원 수단은 Google·네이버·카카오·LINE이고 Apple은 false다', () {
      expect(SocialProvider.values.where(iosBackend.supports), [
        SocialProvider.google,
        SocialProvider.naver,
        SocialProvider.kakao,
        SocialProvider.line,
      ]);
      expect(iosBackend.supports(SocialProvider.apple), isFalse);
      expect(SocialProvider.forLanguage(AppLang.ko).where(iosBackend.supports), [
        SocialProvider.google,
        SocialProvider.naver,
        SocialProvider.kakao,
      ]);
      expect(SocialProvider.forLanguage(AppLang.ja).where(iosBackend.supports), [
        SocialProvider.google,
        SocialProvider.line,
      ]);
      expect(SocialProvider.forLanguage(AppLang.en).where(iosBackend.supports), [
        SocialProvider.google,
      ]);

      // iOS Debug에서 네이버 비밀값 파일이 없을 때는 네이버만 숨고 나머지는 유지된다.
      final withoutNaver = FirebaseAuthBackend(
        firebase,
        functions: functions,
        google: google,
        kakao: kakao,
        isKakaoTalkInstalled: kakao.isTalkInstalled,
        line: line,
        platform: TargetPlatform.iOS,
      );
      expect(SocialProvider.forLanguage(AppLang.ko).where(withoutNaver.supports), [
        SocialProvider.google,
        SocialProvider.kakao,
      ]);
      expect(SocialProvider.forLanguage(AppLang.ja).where(withoutNaver.supports), [
        SocialProvider.google,
        SocialProvider.line,
      ]);
      expect(SocialProvider.forLanguage(AppLang.en).where(withoutNaver.supports), [
        SocialProvider.google,
      ]);
    });

    test('iOS Google 번들 설정이 없으면 initialize·authenticate를 호출하지 않고 null을 반환한다', () async {
      var initialized = false;
      final disabled = await FirebaseAuthBackend.connectGoogleForTesting(
        platform: TargetPlatform.iOS,
        isIosGoogleConfigured: () async => false,
        initialize: () async => initialized = true,
        supportsAuthenticate: () => true,
      );
      expect(disabled, isNull);
      expect(initialized, isFalse);

      final debugWithoutGoogle = FirebaseAuthBackend(
        firebase,
        functions: functions,
        kakao: kakao,
        isKakaoTalkInstalled: kakao.isTalkInstalled,
        line: line,
        platform: TargetPlatform.iOS,
      );
      expect(debugWithoutGoogle.supports(SocialProvider.google), isFalse);
      expect(debugWithoutGoogle.supports(SocialProvider.kakao), isTrue);
      expect(debugWithoutGoogle.supports(SocialProvider.line), isTrue);
      expect(await debugWithoutGoogle.signIn(SocialProvider.google), AuthOutcome.unavailable);
      expect(calls, isEmpty);

      final enabled = await FirebaseAuthBackend.connectGoogleForTesting(
        platform: TargetPlatform.iOS,
        isIosGoogleConfigured: () async => true,
        initialize: () async => initialized = true,
        supportsAuthenticate: () => true,
      );
      expect(enabled, isNotNull);
      expect(initialized, isTrue);
    });

    test('iOS Google 로그인은 추가 권한 요청 없이 accessToken을 함께 전달하고 실패 시 idToken만으로 이어간다', () async {
      expect(await iosBackend.signIn(SocialProvider.google), AuthOutcome.success);
      final cred = firebase.submitted as OAuthCredential;
      expect(cred.idToken, google.token);
      expect(cred.accessToken, google.accessToken);
      expect(calls, ['authenticate', 'google.authorizationForScopes()', 'signIn']);

      // authorizationForScopes 실패 시에도 idToken만으로 로그인을 이어간다.
      calls.clear();
      google.authzError = StateError('unavailable');
      expect(await iosBackend.signIn(SocialProvider.google), AuthOutcome.success);
      final fallbackCred = firebase.submitted as OAuthCredential;
      expect(fallbackCred.idToken, google.token);
      expect(fallbackCred.accessToken, isNull);

      // Android 백엔드는 기존과 동일하게 authorizationForScopes를 호출하지 않는다.
      calls.clear();
      google.authzError = null;
      expect(await backend.signIn(SocialProvider.google), AuthOutcome.success);
      expect(calls, ['authenticate', 'signIn']);
      expect((firebase.submitted as OAuthCredential).accessToken, isNull);
    });

    test('iOS에서도 로그아웃·탈퇴가 Google·카카오·LINE 모두 같은 흐름으로 동작한다', () async {
      // Google 로그인 → 로그아웃 → 탈퇴
      expect(await iosBackend.signIn(SocialProvider.google), AuthOutcome.success);
      await iosBackend.signOut();
      expect(calls.sublist(3), ['firebase.signOut', 'google.signOut']);

      calls.clear();
      firebase.currentUser = SdkUser(calls, 'ios-google-uid');
      expect(await iosBackend.deleteAccount(), AuthOutcome.success);
      expect(calls, [
        'authenticate',
        'google.authorizationForScopes()',
        'reauthenticate',
        'getIdToken(true)',
        'functions.deleteMyAccount',
        'disconnect',
        'firebase.signOut',
        'google.signOut',
      ]);

      // 카카오 로그인 → 로그아웃 → 탈퇴
      calls.clear();
      kakao.talkInstalled = false;
      firebase.nextCustomUid = 'kakao:77777';
      expect(await iosBackend.signIn(SocialProvider.kakao), AuthOutcome.success);
      await iosBackend.signOut();
      expect(calls.last, 'kakao.logout');

      calls.clear();
      firebase.currentUser = SdkUser(calls, 'kakao:77777', providerIds: const []);
      expect(await iosBackend.deleteAccount(), AuthOutcome.success);
      expect(calls, [
        'kakao.isTalkInstalled',
        'kakao.loginWithAccount',
        'functions.deleteMyAccount',
        'kakao.logout',
        'firebase.signOut',
      ]);

      // 네이버 로그인 → 로그아웃 → 탈퇴(불일치 시 기기 토큰 정리 포함)
      calls.clear();
      firebase.nextCustomUid = 'naver:ios-naver-user';
      expect(await iosBackend.signIn(SocialProvider.naver), AuthOutcome.success);
      expect(functions.lastParameters, {'provider': 'naver', 'token': naver.accessToken});
      await iosBackend.signOut();
      expect(calls.last, 'naver.logOut');

      calls.clear();
      firebase.currentUser = SdkUser(calls, 'naver:ios-naver-user', providerIds: const []);
      functions.errors['deleteMyAccount'] = TestFunctionsException('permission-denied');
      expect(await iosBackend.deleteAccount(), AuthOutcome.accountMismatch);
      expect(calls, ['naver.logIn', 'functions.deleteMyAccount', 'naver.logOut']);
      expect(firebase.currentUser?.uid, 'naver:ios-naver-user');

      calls.clear();
      functions.errors.remove('deleteMyAccount');
      expect(await iosBackend.deleteAccount(), AuthOutcome.success);
      expect(calls, [
        'naver.logIn',
        'functions.deleteMyAccount',
        'naver.logOut',
        'firebase.signOut',
      ]);

      // LINE 로그인(openid만) → 로그아웃 → 탈퇴
      calls.clear();
      firebase.nextCustomUid = 'line:U11111111111111111111111111111111';
      expect(await iosBackend.signIn(SocialProvider.line), AuthOutcome.success);
      expect(line.lastScopes, ['openid']);
      await iosBackend.signOut();
      expect(calls.last, 'line.logout');

      calls.clear();
      firebase.currentUser = SdkUser(
        calls,
        'line:U11111111111111111111111111111111',
        providerIds: const [],
      );
      expect(await iosBackend.deleteAccount(), AuthOutcome.success);
      expect(line.lastScopes, ['openid']);
      expect(calls, ['line.login', 'functions.deleteMyAccount', 'line.logout', 'firebase.signOut']);
    });

    testWidgets(
      'iOS 언어별 버튼은 ko Google·네이버·카카오 / ja Google·LINE / en Google만 표시되고 14세 확인이 SDK 로그인 전에 한 번 뜬다',
      (tester) async {
        SharedPreferences.setMockInitialValues({AppLangController.storageKey: AppLang.ko.name});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            ...authTestOverrides(iosBackend),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
          ),
        );

        for (final entry in const {
          AppLang.ko: ['google', 'naver', 'kakao', 'guest'],
          AppLang.ja: ['google', 'line', 'guest'],
          AppLang.en: ['google', 'guest'],
        }.entries) {
          container.read(appLangProvider.notifier).select(entry.key);
          await tester.pumpAndSettle();
          final buttons = find.byWidgetPredicate((widget) {
            final key = widget.key;
            return key is ValueKey<String> && key.value.startsWith('login_btn_');
          });
          expect(
            tester.widgetList(buttons).map((w) => w.key),
            entry.value.map((code) => Key('login_btn_$code')),
            reason: entry.key.name,
          );
        }

        // 14세 확인 창이 SDK 로그인 전에 뜨고, 거절하면 SDK를 부르지 않는다.
        container.read(appLangProvider.notifier).select(AppLang.ko);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('login_btn_kakao')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('age14_dialog')), findsOneWidget);
        expect(calls, isEmpty);
        await tester.tap(find.byKey(const Key('age14_btn_no')));
        await tester.pumpAndSettle();
        expect(calls, isEmpty);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        // 네를 누르면 확인이 저장되고 SDK가 호출된다.
        kakao.talkInstalled = false;
        kakao.accountError = PlatformException(code: 'CANCELED');
        await tester.tap(find.byKey(const Key('login_btn_kakao')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('age14_btn_yes')));
        await tester.pumpAndSettle();
        expect(calls, ['kakao.isTalkInstalled', 'kakao.loginWithAccount']);

        // 다음 탭부터는 14세 확인 창 없이 바로 SDK 호출.
        calls.clear();
        await tester.tap(find.byKey(const Key('login_btn_kakao')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('age14_dialog')), findsNothing);
        expect(calls, ['kakao.isTalkInstalled', 'kakao.loginWithAccount']);
      },
    );

    const iosSizes = {
      'iphone_se_1st': Size(320, 568),
      'iphone_se': Size(375, 667),
      'ipad_landscape': Size(1024, 768),
    };
    final hangul = RegExp(r'[가-힣]');

    for (final sizeEntry in iosSizes.entries) {
      for (final lang in AppLang.values) {
        testWidgets('${sizeEntry.key} ${lang.name}: iOS 로그인·설정 화면에 넘침과 한국어 혼입이 없다', (tester) async {
          SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
          final prefs = await SharedPreferences.getInstance();
          L.current = lang;
          await tester.binding.setSurfaceSize(sizeEntry.value);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final loginContainer = ProviderContainer(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              ...authTestOverrides(iosBackend),
            ],
          );
          addTearDown(loginContainer.dispose);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: loginContainer,
              child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          if (lang != AppLang.ko) {
            for (final text in tester.widgetList<Text>(find.bySubtype<Text>())) {
              final value = text.data;
              if (value == null || value == '한국어') continue;
              expect(
                hangul.hasMatch(value),
                isFalse,
                reason: '${sizeEntry.key} ${lang.name} LoginScreen: $value',
              );
            }
          }

          firebase.currentUser = switch (lang) {
            AppLang.ko => SdkUser(calls, 'kakao:12345', providerIds: const []),
            AppLang.ja => SdkUser(
              calls,
              'line:Uabcdef0123456789abcdef0123456789',
              providerIds: const [],
            ),
            AppLang.en => SdkUser(calls, 'google-uid'),
          };
          final settingsContainer = ProviderContainer(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              ...authTestOverrides(iosBackend),
            ],
          );
          addTearDown(settingsContainer.dispose);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: settingsContainer,
              child: MaterialApp(
                theme: AppTheme.light(AppPreset.values.first),
                builder: (context, child) =>
                    Material(type: MaterialType.transparency, child: child!),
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
          expect(tester.takeException(), isNull);

          if (lang != AppLang.ko) {
            for (final text in tester.widgetList<Text>(find.bySubtype<Text>())) {
              final value = text.data;
              if (value == null || value == '한국어' || value == '언어 · Language · 言語') continue;
              expect(
                hangul.hasMatch(value),
                isFalse,
                reason: '${sizeEntry.key} ${lang.name} SettingsSheet: $value',
              );
            }
          }

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }
  });
}
