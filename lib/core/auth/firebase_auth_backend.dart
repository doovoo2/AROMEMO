import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_line_sdk/flutter_line_sdk.dart';
import 'package:flutter_naver_login/flutter_naver_login.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart' as kakao_sdk;

import '../firebase_startup.dart';
import 'auth_backend.dart';
import 'kakao_talk_return.dart';
import 'naver_client.dart';
import 'provider_keys.dart';

typedef _LineTokens = ({String idToken, String nonce, String accessToken});

class FirebaseAuthBackend implements AuthBackend {
  FirebaseAuthBackend(
    FirebaseAuth this._auth, {
    required FirebaseFunctions this._functions,
    this._google,
    this._kakao,
    Future<bool> Function()? isKakaoTalkInstalled,
    this._line,
    this._naver,
    this._apple = appleSignInReady,
    TargetPlatform? platform,
  }) : _isKakaoTalkInstalled = isKakaoTalkInstalled ?? kakao_sdk.isKakaoTalkInstalled,
       _platform = platform ?? defaultTargetPlatform;

  const FirebaseAuthBackend.unavailable()
    : _auth = null,
      _functions = null,
      _google = null,
      _kakao = null,
      _isKakaoTalkInstalled = null,
      _line = null,
      _naver = null,
      _apple = false,
      _platform = null;

  /// Apple 개발자 가입이 승인되면 true로 바꾸고, 같은 커밋에서 `Runner.entitlements`에
  /// `com.apple.developer.applesignin` 권한을 넣습니다. 한쪽만 켜면
  /// `test/ios_release_features_test.dart`와 출시 빌드 검사가 막습니다.
  static const appleSignInReady = false;

  static const _functionsRegion = 'asia-northeast3';
  static const _nativeChannel = MethodChannel('com.fragrancediary/native');
  static const _iosNetworkErrorCodes = {
    // AppAuth-iOS OIDErrorCodeNetworkError (OIDError.m:21, OIDError.h:111)
    'org.openid.appauth.general: -5',
    // Foundation NSURLErrorDomain 연결·시간초과·오프라인 오류 (GoogleSignInPlugin.swift:58-63)
    'NSURLErrorDomain: -1001',
    'NSURLErrorDomain: -1003',
    'NSURLErrorDomain: -1004',
    'NSURLErrorDomain: -1005',
    'NSURLErrorDomain: -1006',
    'NSURLErrorDomain: -1009',
    'NSURLErrorDomain: -1020',
  };

  final FirebaseAuth? _auth;
  final FirebaseFunctions? _functions;
  final GoogleSignIn? _google;
  final kakao_sdk.UserApi? _kakao;
  final Future<bool> Function()? _isKakaoTalkInstalled;
  final LineSDK? _line;
  final NaverClient? _naver;
  final bool _apple;
  final TargetPlatform? _platform;

  // Android는 Google Services 플러그인이 웹 클라이언트 ID를, iOS는 GoogleService-Info.plist의
  // CLIENT_ID와 빌드 때 주입된 Info.plist(GIDClientID·REVERSED_CLIENT_ID)를 사용합니다.
  static Future<void>? _googleInit;
  static Future<void>? _kakaoInit;
  static Future<void>? _lineInit;

  static Future<bool> _isIosGoogleSignInConfigured() async {
    try {
      return await _nativeChannel.invokeMethod<bool>('isGoogleSignInConfigured') == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _isIosNaverLoginConfigured() async {
    try {
      return await _nativeChannel.invokeMethod<bool>('isNaverLoginConfigured') == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _configureIosNaverLoginBehavior(String loginBehavior) async {
    final raw = await FlutterNaverLogin.channel.invokeMethod<Object?>('initSdk', {
      'loginBehavior': loginBehavior,
    });
    if (raw is! Map || raw['status']?.toString().toLowerCase() == 'error') {
      throw StateError('Naver iOS initSdk failed');
    }
  }

  @visibleForTesting
  static Future<GoogleSignIn?> connectGoogleForTesting({
    required TargetPlatform platform,
    Future<bool> Function()? isIosGoogleConfigured,
    Future<void> Function()? initialize,
    bool Function()? supportsAuthenticate,
  }) => _connectGoogle(
    platform: platform,
    isIosGoogleConfigured: isIosGoogleConfigured,
    initialize: initialize,
    supportsAuthenticate: supportsAuthenticate,
  );

  static Future<GoogleSignIn?> _connectGoogle({
    required TargetPlatform platform,
    Future<bool> Function()? isIosGoogleConfigured,
    Future<void> Function()? initialize,
    bool Function()? supportsAuthenticate,
  }) async {
    if (platform == TargetPlatform.iOS) {
      // GIDSignIn은 클라이언트 ID나 REVERSED_CLIENT_ID URL 스킴이 없으면 authenticate 시
      // NSInvalidArgumentException으로 앱을 종료시키므로 초기화 전에 번들 구성을 확인합니다.
      final configured = await (isIosGoogleConfigured ?? _isIosGoogleSignInConfigured)();
      if (!configured) return null;
    }
    try {
      if (initialize != null) {
        await initialize();
      } else {
        await (_googleInit ??= GoogleSignIn.instance.initialize());
      }
      final google = GoogleSignIn.instance;
      final supported = supportsAuthenticate?.call() ?? google.supportsAuthenticate();
      if (supported) return google;
    } catch (_) {
      if (initialize == null) _googleInit = null;
    }
    return null;
  }

  static Future<kakao_sdk.UserApi?> _connectKakao({required TargetPlatform platform}) async {
    try {
      await (_kakaoInit ??= kakao_sdk.KakaoSdk.init(nativeAppKey: ProviderKeys.kakaoNativeAppKey));
      // iOS SDK는 카카오톡에서 그냥 돌아온 것을 알려 주지 않으므로 취소로 끝내는 클라이언트를 씁니다.
      return platform == TargetPlatform.iOS
          ? kakao_sdk.UserApi(authCodeClient: KakaoTalkReturnAuthCodeClient())
          : kakao_sdk.UserApi.instance;
    } catch (_) {
      _kakaoInit = null;
    }
    return null;
  }

  static Future<LineSDK?> _connectLine() async {
    try {
      await (_lineInit ??= LineSDK.instance.setup(ProviderKeys.lineChannelId));
      return LineSDK.instance;
    } catch (_) {
      _lineInit = null;
    }
    return null;
  }

  @visibleForTesting
  static Future<NaverClient?> connectNaverForTesting({
    required TargetPlatform platform,
    Future<bool> Function()? isIosNaverConfigured,
    Future<void> Function(String loginBehavior)? configureIosLoginBehavior,
    Future<bool> Function()? isLoggedIn,
  }) => _connectNaver(
    platform: platform,
    isIosNaverConfigured: isIosNaverConfigured,
    configureIosLoginBehavior: configureIosLoginBehavior,
    isLoggedIn: isLoggedIn,
  );

  static Future<NaverClient?> _connectNaver({
    required TargetPlatform platform,
    Future<bool> Function()? isIosNaverConfigured,
    Future<void> Function(String loginBehavior)? configureIosLoginBehavior,
    Future<bool> Function()? isLoggedIn,
  }) async {
    if (platform == TargetPlatform.iOS) {
      // 번들에 네이버 필수 4개 값과 URL 스킴이 모두 준비되지 않았으면 SDK를 호출하지 않습니다.
      final configured = await (isIosNaverConfigured ?? _isIosNaverLoginConfigured)();
      if (!configured) return null;
    }
    try {
      if (platform == TargetPlatform.iOS) {
        // 네이버 iOS SDK(5.2.0)는 네이버 앱 전환 후 로그인 없이 돌아와도 취소를 알리지 않아
        // 플러그인의 pendingResult가 남아 이후 요청이 모두 막히므로 iOS에서는 인앱 브라우저만 씁니다.
        // 같은 이유로 Info.plist의 조회 스킴에도 naversearchthirdlogin을 넣지 않습니다.
        await (configureIosLoginBehavior ?? _configureIosNaverLoginBehavior)('web');
      }
      // Android 플러그인은 등록 시 AndroidManifest 메타데이터로 SDK를 초기화합니다.
      await (isLoggedIn ?? FlutterNaverLogin.isLoggedIn)();
      return const FlutterNaverClient();
    } catch (_) {
      return null;
    }
  }

  static Future<FirebaseAuthBackend> connect() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return const FirebaseAuthBackend.unavailable();
    }
    final platform = defaultTargetPlatform;
    try {
      await firebaseApp;
      final auth = FirebaseAuth.instance;
      final functions = FirebaseFunctions.instanceFor(region: _functionsRegion);
      final (google, kakao, line, naver) = await (
        _connectGoogle(platform: platform),
        _connectKakao(platform: platform),
        _connectLine(),
        _connectNaver(platform: platform),
      ).wait;
      return FirebaseAuthBackend(
        auth,
        functions: functions,
        google: google,
        kakao: kakao,
        line: line,
        naver: naver,
        platform: platform,
      );
    } catch (_) {
      // 설정이나 플러그인이 없는 환경에서도 기기의 일기는 사용할 수 있습니다.
    }
    return const FirebaseAuthBackend.unavailable();
  }

  static AuthAccount? _account(User? user) {
    if (user == null) return null;
    if (user.uid.startsWith('kakao:') && user.uid.length > 'kakao:'.length) {
      return AuthAccount(uid: user.uid, provider: SocialProvider.kakao);
    }
    if (user.uid.startsWith('naver:') && user.uid.length > 'naver:'.length) {
      return AuthAccount(uid: user.uid, provider: SocialProvider.naver);
    }
    if (user.uid.startsWith('line:') && user.uid.length > 'line:'.length) {
      return AuthAccount(uid: user.uid, provider: SocialProvider.line);
    }
    if (user.providerData.any((info) => info.providerId == 'google.com')) {
      return AuthAccount(uid: user.uid, provider: SocialProvider.google);
    }
    if (user.providerData.any((info) => info.providerId == 'apple.com')) {
      return AuthAccount(uid: user.uid, provider: SocialProvider.apple);
    }
    return null;
  }

  @override
  AuthAccount? get current => _account(_auth?.currentUser);

  @override
  Stream<AuthAccount?> get changes =>
      _auth?.authStateChanges().map(_account) ?? const Stream.empty();

  @override
  bool supports(SocialProvider provider) {
    if (_auth == null || _functions == null) return false;
    return switch (provider) {
      SocialProvider.google => _google != null,
      SocialProvider.kakao => _kakao != null,
      SocialProvider.line => _line != null,
      SocialProvider.naver => _naver != null,
      // Android에서는 Apple이 인증 코드를 주지 않아 탈퇴할 때 토큰을 취소할 수 없습니다(설계 D2).
      SocialProvider.apple => _apple && _platform == TargetPlatform.iOS,
    };
  }

  Future<AuthCredential> _googleCredential() async {
    final google = _google;
    if (google == null) throw AuthOutcome.unavailable;
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null || token.isEmpty) throw AuthOutcome.unavailable;
    String? accessToken;
    if (_platform == TargetPlatform.iOS) {
      // firebase_auth iOS 플러그인(7.2.0)은 accessToken이 null이면 빈 문자열("")로 넘기므로,
      // iOS에서 이미 발급된 accessToken을 추가 UI·권한 요청 없이 함께 전달합니다.
      try {
        final authorization = await account.authorizationClient.authorizationForScopes(const []);
        if (authorization != null && authorization.accessToken.isNotEmpty) {
          accessToken = authorization.accessToken;
        }
      } catch (_) {
        // accessToken 조회 실패 시 idToken만으로 로그인을 이어갑니다.
      }
    }
    return GoogleAuthProvider.credential(idToken: token, accessToken: accessToken);
  }

  static bool _isKakaoCanceled(Object error) => switch (error) {
    PlatformException(:final code) => code == 'CANCELED',
    kakao_sdk.KakaoClientException(:final reason) => reason == kakao_sdk.ClientErrorCause.cancelled,
    kakao_sdk.KakaoAuthException(:final error) => error == kakao_sdk.AuthErrorCause.accessDenied,
    _ => false,
  };

  Future<String> _kakaoAccessToken() async {
    final kakao = _kakao;
    final checkTalk = _isKakaoTalkInstalled;
    if (kakao == null || checkTalk == null) throw AuthOutcome.unavailable;

    var talkInstalled = false;
    try {
      talkInstalled = await checkTalk();
    } catch (_) {
      talkInstalled = false;
    }

    final token = talkInstalled
        ? await _loginKakaoTalkOrAccount(kakao)
        : await kakao.loginWithKakaoAccount();

    if (token.accessToken.isEmpty) throw AuthOutcome.unavailable;
    return token.accessToken;
  }

  Future<kakao_sdk.OAuthToken> _loginKakaoTalkOrAccount(kakao_sdk.UserApi kakao) async {
    try {
      return await kakao.loginWithKakaoTalk();
    } catch (error) {
      if (_isKakaoCanceled(error)) throw AuthOutcome.canceled;
      // 카카오톡 미로그인 등 취소 외 오류는 카카오계정 로그인으로 한 번 더 시도합니다.
      return kakao.loginWithKakaoAccount();
    }
  }

  Future<_LineTokens> _lineTokens() async {
    final line = _line;
    if (line == null) throw AuthOutcome.unavailable;
    // 식별자(sub)만 받기 위해 profile 없이 openid 범위만 요청합니다.
    final result = await line.login(scopes: const ['openid']);
    final idToken = result.accessToken.idTokenRaw;
    final nonce = result.idTokenNonce;
    final accessToken = result.accessToken.value;
    if (idToken == null ||
        idToken.isEmpty ||
        nonce == null ||
        nonce.isEmpty ||
        accessToken.isEmpty) {
      throw AuthOutcome.unavailable;
    }
    return (idToken: idToken, nonce: nonce, accessToken: accessToken);
  }

  Future<String> _naverAccessToken() async {
    final naver = _naver;
    if (naver == null) throw AuthOutcome.unavailable;
    final accessToken = await naver.logIn();
    if (accessToken.isEmpty) throw AuthOutcome.unavailable;
    return accessToken;
  }

  Future<String> _exchangeSocialToken(Map<String, String> payload) async {
    final functions = _functions;
    if (functions == null) throw AuthOutcome.unavailable;
    final result = await functions.httpsCallable('exchangeSocialToken').call<Object?>(payload);
    final customToken = result.data;
    if (customToken is! String || customToken.isEmpty) throw AuthOutcome.unknown;
    return customToken;
  }

  @override
  Future<AuthOutcome> signIn(SocialProvider provider) async {
    if (!supports(provider)) return AuthOutcome.unavailable;
    try {
      switch (provider) {
        case SocialProvider.google:
          final credential = await _googleCredential();
          await _auth!.signInWithCredential(credential);
        case SocialProvider.kakao:
          final accessToken = await _kakaoAccessToken();
          final customToken = await _exchangeSocialToken({
            'provider': 'kakao',
            'token': accessToken,
          });
          await _auth!.signInWithCustomToken(customToken);
        case SocialProvider.line:
          final tokens = await _lineTokens();
          final customToken = await _exchangeSocialToken({
            'provider': 'line',
            'token': tokens.idToken,
            'nonce': tokens.nonce,
          });
          await _auth!.signInWithCustomToken(customToken);
        case SocialProvider.naver:
          final accessToken = await _naverAccessToken();
          final customToken = await _exchangeSocialToken({
            'provider': 'naver',
            'token': accessToken,
          });
          await _auth!.signInWithCustomToken(customToken);
        case SocialProvider.apple:
          // 범위를 넣지 않아 이름과 이메일은 묻지도 받지도 않습니다.
          await _auth!.signInWithProvider(AppleAuthProvider());
      }
      return AuthOutcome.success;
    } catch (error) {
      return _outcome(error);
    }
  }

  Future<void> _signOutProvider(SocialProvider? provider) async {
    try {
      switch (provider) {
        case SocialProvider.google:
          await _google?.signOut();
        case SocialProvider.kakao:
          await _kakao?.logout();
        case SocialProvider.line:
          await _line?.logout();
        case SocialProvider.naver:
          await _naver?.logOut();
        case SocialProvider.apple:
          break; // iPhone에 따로 남는 Apple 로그인 세션이 없습니다.
        case null:
          await _google?.signOut();
      }
    } catch (_) {
      // 이미 종료한 Firebase 세션을 소셜 SDK 정리 실패로 되돌릴 수 없습니다.
    }
  }

  @override
  Future<void> signOut() async {
    final provider = current?.provider;
    await _auth?.signOut();
    await _signOutProvider(provider);
  }

  Future<void> _reauthenticateGoogle(User user) async {
    final credential = await _googleCredential();
    // 다른 계정을 선택해도 세션을 교체하거나 새 계정을 만들지 않습니다.
    if (_auth!.currentUser?.uid != user.uid) throw AuthOutcome.accountMismatch;
    final result = await user.reauthenticateWithCredential(credential);
    if (result.user?.uid != user.uid || _auth.currentUser?.uid != user.uid) {
      throw AuthOutcome.accountMismatch;
    }
    // 서버가 갱신된 auth_time을 받도록 ID 토큰을 즉시 새로 받습니다.
    await user.getIdToken(true);
  }

  /// Apple은 탈퇴할 때 로그인 토큰도 취소하라고 요구합니다. iOS SDK가 지금 로그인한 사용자의
  /// ID 토큰으로 취소를 요청하므로 계정을 지우기 전에 해야 합니다.
  Future<void> _reauthenticateAppleAndRevoke(User user) async {
    final result = await user.reauthenticateWithProvider(AppleAuthProvider());
    if (result.user?.uid != user.uid) throw AuthOutcome.accountMismatch;
    final code = result.additionalUserInfo?.authorizationCode;
    if (code == null || code.isEmpty) throw AuthOutcome.unknown;
    await user.getIdToken(true);
    // 로그인한 사용자가 없으면 SDK가 끝났다고 알려 주지 않아 화면이 계속 기다리게 됩니다.
    if (_auth!.currentUser?.uid != user.uid) throw AuthOutcome.accountMismatch;
    await _auth.revokeTokenWithAuthorizationCode(code).timeout(const Duration(seconds: 30));
  }

  Future<void> _callDeleteMyAccount(User user, Map<String, String> payload) async {
    final functions = _functions;
    if (functions == null) throw AuthOutcome.unavailable;
    if (_auth?.currentUser?.uid != user.uid) throw AuthOutcome.unknown;
    final HttpsCallableResult<Object?> result;
    try {
      result = await functions.httpsCallable('deleteMyAccount').call<Object?>(payload);
    } on FirebaseFunctionsException catch (error) {
      if (error.code == 'permission-denied') throw AuthOutcome.accountMismatch;
      rethrow;
    }
    final data = result.data;
    if (data is! Map || data['deleted'] != true) throw AuthOutcome.unknown;
  }

  Future<void> _cleanupProviderAfterDelete(SocialProvider provider) async {
    try {
      switch (provider) {
        case SocialProvider.google:
          await _google?.disconnect();
        case SocialProvider.kakao:
          await _kakao?.logout();
        case SocialProvider.line:
          // 서버 권한 해제가 끝난 뒤에야 로컬 액세스 토큰을 폐기합니다.
          await _line?.logout();
        case SocialProvider.naver:
          // 서버에서 네이버 토큰을 폐기한 뒤에 기기 저장 토큰만 지웁니다.
          await _naver?.logOut();
        case SocialProvider.apple:
          break; // 계정을 지우기 전에 Apple 토큰을 이미 취소했습니다.
      }
    } catch (_) {
      // 계정은 이미 삭제됐으므로 SDK 정리 실패를 삭제 실패로 알리지 않습니다.
    }
  }

  @override
  Future<AuthOutcome> deleteAccount() async {
    final user = _auth?.currentUser;
    final account = _account(user);
    if (user == null || account == null || !supports(account.provider)) {
      return AuthOutcome.unavailable;
    }
    try {
      switch (account.provider) {
        case SocialProvider.google:
          await _reauthenticateGoogle(user);
          await _callDeleteMyAccount(user, const {});
        case SocialProvider.kakao:
          final accessToken = await _kakaoAccessToken();
          await _callDeleteMyAccount(user, {'provider': 'kakao', 'token': accessToken});
        case SocialProvider.line:
          final tokens = await _lineTokens();
          await _callDeleteMyAccount(user, {
            'provider': 'line',
            'token': tokens.idToken,
            'nonce': tokens.nonce,
            'accessToken': tokens.accessToken,
          });
        case SocialProvider.naver:
          final accessToken = await _naverAccessToken();
          await _callDeleteMyAccount(user, {'provider': 'naver', 'token': accessToken});
        case SocialProvider.apple:
          await _reauthenticateAppleAndRevoke(user);
          await _callDeleteMyAccount(user, const {});
      }
    } catch (error) {
      final outcome = _outcome(error);
      if (outcome == AuthOutcome.accountMismatch && account.provider == SocialProvider.naver) {
        // 네이버 SDK는 저장된 토큰이 있으면 로그인 창 없이 갱신합니다. 다른 계정의 토큰이
        // 남으면 다음 탈퇴 시도도 계속 불일치하므로, Firebase 세션은 두고 기기 토큰만 지웁니다.
        try {
          await _naver?.logOut();
        } catch (_) {}
      }
      return outcome;
    }

    // 서버 삭제가 끝난 뒤에 SDK 연결·세션을 정리합니다.
    await _cleanupProviderAfterDelete(account.provider);
    try {
      final active = _auth!.currentUser;
      if (active == null || active.uid == user.uid) {
        await _auth.signOut();
        if (account.provider == SocialProvider.google) {
          await _signOutProvider(SocialProvider.google);
        }
      }
    } catch (_) {
      // Firebase 삭제 성공 후 세션 정리 오류를 삭제 실패로 알리지 않습니다.
    }
    return AuthOutcome.success;
  }

  static AuthOutcome _outcome(Object error) => switch (error) {
    AuthOutcome outcome => outcome,
    GoogleSignInException(:final code) => switch (code) {
      GoogleSignInExceptionCode.canceled => AuthOutcome.canceled,
      GoogleSignInExceptionCode.userMismatch => AuthOutcome.accountMismatch,
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError => AuthOutcome.unavailable,
      _ => AuthOutcome.unknown,
    },
    FirebaseFunctionsException(:final code) => switch (code) {
      'unavailable' || 'deadline-exceeded' => AuthOutcome.network,
      'unimplemented' || 'failed-precondition' => AuthOutcome.unavailable,
      _ => AuthOutcome.unknown,
    },
    FirebaseAuthException(:final code) => switch (code) {
      // Apple 로그인 창을 닫음(ASAuthorizationError.canceled)
      'canceled' => AuthOutcome.canceled,
      'network-request-failed' => AuthOutcome.network,
      'account-exists-with-different-credential' => AuthOutcome.differentCredential,
      'user-mismatch' => AuthOutcome.accountMismatch,
      'operation-not-allowed' ||
      'app-not-authorized' ||
      'invalid-api-key' ||
      'configuration-not-found' ||
      'keychain-error' => AuthOutcome.unavailable,
      _ => AuthOutcome.unknown,
    },
    kakao_sdk.KakaoClientException(:final reason) => switch (reason) {
      kakao_sdk.ClientErrorCause.cancelled => AuthOutcome.canceled,
      kakao_sdk.ClientErrorCause.notSupported => AuthOutcome.unavailable,
      _ => AuthOutcome.unknown,
    },
    kakao_sdk.KakaoAuthException(:final error) => switch (error) {
      kakao_sdk.AuthErrorCause.accessDenied => AuthOutcome.canceled,
      kakao_sdk.AuthErrorCause.invalidClient ||
      kakao_sdk.AuthErrorCause.misconfigured ||
      kakao_sdk.AuthErrorCause.unauthorized => AuthOutcome.unavailable,
      _ => AuthOutcome.unknown,
    },
    PlatformException(:final code) => switch (code) {
      // Android: CANCELED(카카오), CANCEL(LINE) / iOS: CANCELED(카카오), 3003(LINE userCancelled)
      'CANCELED' || 'CANCEL' || '3003' => AuthOutcome.canceled,
      // Android: NETWORK_ERROR(LINE) / iOS: 2001(LINE URLSessionError)
      'NETWORK_ERROR' || '2001' => AuthOutcome.network,
      // iOS: LINE 설정·화면·키체인 오류(3001·3002·3005·3012·3014), Google presenter 누락(google_sign_in: 0)
      '3001' ||
      '3002' ||
      '3005' ||
      '3012' ||
      '3014' ||
      'google_sign_in: 0' => AuthOutcome.unavailable,
      _ when _iosNetworkErrorCodes.contains(code) => AuthOutcome.network,
      _ => AuthOutcome.unknown,
    },
    TimeoutException() => AuthOutcome.network,
    _ => AuthOutcome.unknown,
  };
}
