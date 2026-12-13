import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../firebase_startup.dart';
import 'auth_backend.dart';

class FirebaseAuthBackend implements AuthBackend {
  FirebaseAuthBackend(FirebaseAuth this._auth, GoogleSignIn this._google);

  const FirebaseAuthBackend.unavailable() : _auth = null, _google = null;

  final FirebaseAuth? _auth;
  final GoogleSignIn? _google;

  // Android의 웹 OAuth 클라이언트 ID는 Google Services 플러그인이 제공합니다.
  static final _googleReady = GoogleSignIn.instance.initialize();

  static Future<FirebaseAuthBackend> connect() async {
    // iOS는 Google 리디렉션 URL 스킴을 설정한 뒤 활성화합니다.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const FirebaseAuthBackend.unavailable();
    }
    try {
      await firebaseApp;
      await _googleReady;
      final google = GoogleSignIn.instance;
      if (google.supportsAuthenticate()) {
        return FirebaseAuthBackend(FirebaseAuth.instance, google);
      }
    } catch (_) {
      // 설정이나 플러그인이 없는 환경에서도 기기의 일기는 사용할 수 있습니다.
    }
    return const FirebaseAuthBackend.unavailable();
  }

  static AuthAccount? _account(User? user) {
    if (user == null || !user.providerData.any((info) => info.providerId == 'google.com')) {
      return null;
    }
    return AuthAccount(uid: user.uid, provider: SocialProvider.google);
  }

  @override
  AuthAccount? get current => _account(_auth?.currentUser);

  @override
  Stream<AuthAccount?> get changes =>
      _auth?.authStateChanges().map(_account) ?? const Stream.empty();

  @override
  bool supports(SocialProvider provider) => _auth != null && provider == SocialProvider.google;

  Future<AuthCredential> _googleCredential() async {
    final account = await _google!.authenticate();
    final token = account.authentication.idToken;
    if (token == null || token.isEmpty) throw AuthOutcome.unavailable;
    return GoogleAuthProvider.credential(idToken: token);
  }

  @override
  Future<AuthOutcome> signIn(SocialProvider provider) async {
    if (!supports(provider)) return AuthOutcome.unavailable;
    try {
      final credential = await _googleCredential();
      await _auth!.signInWithCredential(credential);
      return AuthOutcome.success;
    } catch (error) {
      return _outcome(error);
    }
  }

  @override
  Future<void> signOut() async {
    await _auth?.signOut();
    try {
      await _google?.signOut();
    } catch (_) {
      // 이미 종료한 Firebase 세션을 Google SDK 정리 실패로 되돌릴 수 없습니다.
    }
  }

  Future<void> _reauthenticateGoogle(User user) async {
    final credential = await _googleCredential();
    // 다른 계정을 선택해도 세션을 교체하거나 새 계정을 만들지 않습니다.
    if (_auth!.currentUser?.uid != user.uid) throw AuthOutcome.unknown;
    final result = await user.reauthenticateWithCredential(credential);
    if (result.user?.uid != user.uid || _auth.currentUser?.uid != user.uid) {
      throw AuthOutcome.unknown;
    }
  }

  Future<void> _disconnectGoogle() async {
    try {
      await _google!.disconnect();
    } catch (_) {
      // 계정은 이미 삭제됐으므로 연결 취소 실패를 삭제 실패로 알리지 않습니다.
    }
  }

  // T3에서 서버의 deleteMyAccount 호출로 교체합니다.
  Future<void> _deleteUser(User user) async {
    if (_auth!.currentUser?.uid != user.uid) throw AuthOutcome.unknown;
    await user.delete();
  }

  @override
  Future<AuthOutcome> deleteAccount() async {
    final user = _auth?.currentUser;
    if (user == null || _account(user)?.provider != SocialProvider.google) {
      return AuthOutcome.unavailable;
    }
    try {
      await _reauthenticateGoogle(user);
      await _deleteUser(user);
    } catch (error) {
      return _outcome(error);
    }
    // 삭제가 끝난 뒤에 끊어야 삭제 실패 시 Google 연결만 끊긴 계정이 남지 않습니다.
    await _disconnectGoogle();
    // Firebase 삭제 성공 후 세션 정리 오류를 삭제 실패로 알리지 않습니다.
    try {
      final active = _auth!.currentUser;
      if (active == null || active.uid == user.uid) await signOut();
    } catch (_) {}
    return AuthOutcome.success;
  }

  static AuthOutcome _outcome(Object error) => switch (error) {
    AuthOutcome outcome => outcome,
    GoogleSignInException(:final code) => switch (code) {
      GoogleSignInExceptionCode.canceled => AuthOutcome.canceled,
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError => AuthOutcome.unavailable,
      _ => AuthOutcome.unknown,
    },
    FirebaseAuthException(:final code) => switch (code) {
      'network-request-failed' => AuthOutcome.network,
      'account-exists-with-different-credential' => AuthOutcome.differentCredential,
      'operation-not-allowed' ||
      'app-not-authorized' ||
      'invalid-api-key' ||
      'configuration-not-found' => AuthOutcome.unavailable,
      _ => AuthOutcome.unknown,
    },
    TimeoutException() => AuthOutcome.network,
    _ => AuthOutcome.unknown,
  };
}
