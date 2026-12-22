import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_line_sdk/flutter_line_sdk.dart';
import 'package:flutter_naver_login/flutter_naver_login_platform_interface.dart';
import 'package:flutter_naver_login/interface/types/naver_account_result.dart';
import 'package:flutter_naver_login/interface/types/naver_login_result.dart';
import 'package:flutter_naver_login/interface/types/naver_login_status.dart';
import 'package:flutter_naver_login/interface/types/naver_token.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/naver_client.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart' as kakao;

class _GoogleAuthClient extends Fake implements GoogleSignInAuthorizationClient {
  _GoogleAuthClient(this.calls, this.accessToken, this.authzError);

  final List<String> calls;
  final String? accessToken;
  final Object? authzError;

  @override
  Future<GoogleSignInClientAuthorization?> authorizationForScopes(List<String> scopes) async {
    calls.add('google.authorizationForScopes(${scopes.join(',')})');
    if (authzError != null) throw authzError!;
    if (accessToken == null) return null;
    return GoogleSignInClientAuthorization(accessToken: accessToken!);
  }
}

class _GoogleAccount extends Fake implements GoogleSignInAccount {
  _GoogleAccount(this.calls, this.token, {this.accessToken, this.authzError});

  final List<String> calls;
  final String? token;
  final String? accessToken;
  final Object? authzError;

  @override
  GoogleSignInAuthentication get authentication => GoogleSignInAuthentication(idToken: token);

  @override
  GoogleSignInAuthorizationClient get authorizationClient =>
      _GoogleAuthClient(calls, accessToken, authzError);
}

class GoogleSdk extends Fake implements GoogleSignIn {
  GoogleSdk(this.calls);
  final List<String> calls;
  String? token = 'test-token';
  String? accessToken = 'test-access-token';
  GoogleSignInExceptionCode? error;
  Object? rawError;
  Object? authzError;
  void Function()? onDisconnect;

  @override
  Future<GoogleSignInAccount> authenticate({List<String> scopeHint = const []}) async {
    calls.add('authenticate');
    if (rawError != null) throw rawError!;
    if (error != null) throw GoogleSignInException(code: error!);
    return _GoogleAccount(calls, token, accessToken: accessToken, authzError: authzError);
  }

  @override
  Future<void> disconnect() async {
    calls.add('disconnect');
    onDisconnect?.call();
  }

  @override
  Future<void> signOut() async => calls.add('google.signOut');
}

class KakaoSdkFake extends Fake implements kakao.UserApi {
  KakaoSdkFake(this.calls);

  final List<String> calls;
  bool talkInstalled = true;
  String talkToken = 'kakao-talk-token';
  String accountToken = 'kakao-account-token';
  Object? talkError;
  Object? accountError;
  Object? logoutError;

  Future<bool> isTalkInstalled() async {
    calls.add('kakao.isTalkInstalled');
    return talkInstalled;
  }

  kakao.OAuthToken _oauth(String token) =>
      kakao.OAuthToken(token, DateTime(2027), null, null, null);

  @override
  Future<kakao.OAuthToken> loginWithKakaoTalk({
    List<String>? channelPublicIds,
    List<String>? serviceTerms,
    String? nonce,
  }) async {
    calls.add('kakao.loginWithTalk');
    if (talkError != null) throw talkError!;
    return _oauth(talkToken);
  }

  @override
  Future<kakao.OAuthToken> loginWithKakaoAccount({
    List<kakao.Prompt>? prompts,
    String? loginHint,
    List<String>? channelPublicIds,
    List<String>? serviceTerms,
    String? nonce,
  }) async {
    calls.add('kakao.loginWithAccount');
    if (accountError != null) throw accountError!;
    return _oauth(accountToken);
  }

  @override
  Future<kakao.UserIdResponse> logout() async {
    calls.add('kakao.logout');
    if (logoutError != null) throw logoutError!;
    return kakao.UserIdResponse(12345);
  }
}

class _LineAccessToken extends Fake implements AccessToken {
  _LineAccessToken({required this.value, required this.idTokenRaw});

  @override
  final String value;

  @override
  final String? idTokenRaw;
}

class _LineLoginResult extends Fake implements LoginResult {
  _LineLoginResult({required this.accessToken, required this.idTokenNonce});

  @override
  final AccessToken accessToken;

  @override
  final String? idTokenNonce;
}

class LineSdkFake extends Fake implements LineSDK {
  LineSdkFake(this.calls);

  final List<String> calls;
  String? idTokenRaw = 'hdr.payload.sig';
  String? idTokenNonce = 'line-nonce-123';
  String accessTokenValue = 'line-access-token';
  Object? loginError;
  Object? logoutError;
  List<String>? lastScopes;

  @override
  Future<LoginResult> login({List<String> scopes = const ['profile'], LoginOption? option}) async {
    calls.add('line.login');
    lastScopes = List<String>.of(scopes);
    if (loginError != null) throw loginError!;
    return _LineLoginResult(
      accessToken: _LineAccessToken(value: accessTokenValue, idTokenRaw: idTokenRaw),
      idTokenNonce: idTokenNonce,
    );
  }

  @override
  Future<void> logout() async {
    calls.add('line.logout');
    if (logoutError != null) throw logoutError!;
  }
}

class NaverSdkFake implements NaverClient {
  NaverSdkFake(this.calls);

  final List<String> calls;
  String accessToken = 'naver-access-token';
  Object? loginError;
  Object? logoutError;

  @override
  Future<String> logIn() async {
    calls.add('naver.logIn');
    if (loginError != null) throw loginError!;
    return accessToken;
  }

  @override
  Future<void> logOut() async {
    calls.add('naver.logOut');
    if (logoutError != null) throw logoutError!;
  }
}

class FakeNaverLoginPlatform extends FlutterNaverLoginPlatform {
  FakeNaverLoginPlatform(this.calls);

  final List<String> calls;
  NaverLoginResult loginResult = NaverLoginResult(
    status: NaverLoginStatus.loggedIn,
    account: const NaverAccountResult(
      id: 'naver-id-123',
      name: '홍길동',
      email: 'hong@naver.com',
      nickname: '향수러버',
    ),
  );
  NaverToken tokenResult = const NaverToken(
    accessToken: 'naver-platform-access-token',
    refreshToken: 'naver-platform-refresh-token',
    expiresAt: '2027-01-01T00:00:00Z',
    tokenType: 'bearer',
  );
  Object? logoutError;

  @override
  Future<NaverLoginResult> logIn() async {
    calls.add('naverPlatform.logIn');
    return loginResult;
  }

  @override
  Future<NaverLoginResult> logOut() async {
    calls.add('naverPlatform.logOut');
    if (logoutError != null) throw logoutError!;
    return NaverLoginResult(status: NaverLoginStatus.loggedOut);
  }

  @override
  Future<NaverLoginResult> logOutAndDeleteToken() async {
    calls.add('naverPlatform.logOutAndDeleteToken');
    return NaverLoginResult(status: NaverLoginStatus.loggedOut);
  }

  @override
  Future<NaverAccountResult> getCurrentAccount() async {
    calls.add('naverPlatform.getCurrentAccount');
    return const NaverAccountResult();
  }

  @override
  Future<NaverToken> getCurrentAccessToken() async {
    calls.add('naverPlatform.getCurrentAccessToken');
    return tokenResult;
  }

  @override
  Future<NaverToken> refreshAccessTokenWithRefreshToken() async {
    calls.add('naverPlatform.refreshAccessToken');
    return tokenResult;
  }
}

class _CallableResult<T> extends Fake implements HttpsCallableResult<T> {
  _CallableResult(this.data);

  @override
  final T data;
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this._functions, this._name);

  final FunctionsSdk _functions;
  final String _name;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    _functions.calls.add('functions.$_name');
    _functions.lastName = _name;
    _functions.lastParameters = parameters;
    final error = _functions.errors[_name];
    if (error != null) throw error;
    final reply = _functions.replies[_name];
    return _CallableResult<T>(reply as T);
  }
}

class FunctionsSdk extends Fake implements FirebaseFunctions {
  FunctionsSdk(this.calls);

  final List<String> calls;
  final Map<String, Object?> replies = {
    'exchangeSocialToken': 'custom-token-from-server',
    'deleteMyAccount': const {'deleted': true},
  };
  final Map<String, Object?> errors = {};
  String? lastName;
  Object? lastParameters;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Callable(this, name);
}

class _Provider extends Fake implements UserInfo {
  _Provider(this.providerId);

  @override
  final String providerId;
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.user);

  @override
  final User user;
}

class SdkUser extends Fake implements User {
  SdkUser(this.calls, this.uid, {this.providerIds = const ['google.com']});

  final List<String> calls;
  @override
  final String uid;
  final List<String> providerIds;
  User? reauthenticatedUser;
  String? reauthenticateError;
  String? deleteError;
  bool? lastForceRefresh;

  @override
  List<UserInfo> get providerData => [for (final id in providerIds) _Provider(id)];

  @override
  Future<UserCredential> reauthenticateWithCredential(AuthCredential credential) async {
    calls.add('reauthenticate');
    if (reauthenticateError != null) throw FirebaseAuthException(code: reauthenticateError!);
    return _Credential(reauthenticatedUser ?? this);
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    calls.add('getIdToken($forceRefresh)');
    lastForceRefresh = forceRefresh;
    return 'refreshed-id-token';
  }

  @override
  Future<void> delete() async {
    calls.add('delete');
    if (deleteError != null) throw FirebaseAuthException(code: deleteError!);
  }
}

class FirebaseSdk extends Fake implements FirebaseAuth {
  FirebaseSdk(this.calls);
  final List<String> calls;
  String? error;
  AuthCredential? submitted;
  String? submittedCustomToken;
  String nextCustomUid = 'kakao:12345678901';

  @override
  SdkUser? currentUser;

  @override
  Stream<User?> authStateChanges() => Stream.value(currentUser);

  @override
  Future<UserCredential> signInWithCredential(AuthCredential credential) async {
    calls.add('signIn');
    submitted = credential;
    if (error != null) throw FirebaseAuthException(code: error!);
    currentUser = SdkUser(calls, 'test-user');
    return _Credential(currentUser!);
  }

  @override
  Future<UserCredential> signInWithCustomToken(String token) async {
    calls.add('signInWithCustomToken');
    submittedCustomToken = token;
    if (error != null) throw FirebaseAuthException(code: error!);
    currentUser = SdkUser(calls, nextCustomUid, providerIds: const []);
    return _Credential(currentUser!);
  }

  @override
  Future<void> signOut() async {
    calls.add('firebase.signOut');
    currentUser = null;
  }
}

class TestFunctionsException extends FirebaseFunctionsException {
  TestFunctionsException(String code, {super.message = 'error'}) : super(code: code);
}
