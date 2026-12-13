import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/auth/firebase_auth_backend.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'support/auth_sdks.dart';

void main() {
  late List<String> calls;
  late GoogleSdk google;
  late FirebaseSdk firebase;
  late FirebaseAuthBackend backend;

  setUp(() {
    calls = [];
    google = GoogleSdk(calls);
    firebase = FirebaseSdk(calls);
    backend = FirebaseAuthBackend(firebase, google);
  });

  test('Google ID 토큰으로만 로그인하고 Firebase 상태에서 계정을 읽는다', () async {
    expect(SocialProvider.values.where(backend.supports), [SocialProvider.google]);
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

  group('Google 계정 삭제', () {
    late SdkUser user;
    setUp(() {
      user = SdkUser(calls, 'original');
      firebase.currentUser = user;
    });

    test('계정 선택을 취소하면 재인증·연결 해제·삭제를 하지 않는다', () async {
      google.error = GoogleSignInExceptionCode.canceled;
      expect(await backend.deleteAccount(), AuthOutcome.canceled);
      expect(calls, ['authenticate']);
      expect(firebase.currentUser, same(user));
    });

    test('다른 계정으로 재인증하면 연결 해제와 삭제를 막는다', () async {
      user.reauthenticatedUser = SdkUser(calls, 'other');
      expect(await backend.deleteAccount(), AuthOutcome.unknown);
      expect(calls, ['authenticate', 'reauthenticate']);
      expect(firebase.currentUser, same(user));
    });

    test('삭제 뒤 연결 해제 중에 다른 계정이 로그인되면 그 세션은 로그아웃하지 않는다', () async {
      google.onDisconnect = () => firebase.currentUser = SdkUser(calls, 'other');
      expect(await backend.deleteAccount(), AuthOutcome.success);
      expect(calls, ['authenticate', 'reauthenticate', 'delete', 'disconnect']);
      expect(backend.current!.uid, 'other');
    });

    test('삭제 요청이 실패하면 Google 연결을 끊지 않고 로그아웃하지 않는다', () async {
      user.deleteError = 'network-request-failed';
      expect(await backend.deleteAccount(), AuthOutcome.network);
      expect(calls, ['authenticate', 'reauthenticate', 'delete']);
      expect(firebase.currentUser, same(user));
    });

    for (final failDisconnect in [false, true]) {
      test('재인증 → 삭제 → 연결 해제 → 로그아웃 순서를 지킨다 (연결 해제 실패 $failDisconnect)', () async {
        if (failDisconnect) google.onDisconnect = () => throw StateError('disconnect');
        expect(await backend.deleteAccount(), AuthOutcome.success);
        expect(calls, [
          'authenticate',
          'reauthenticate',
          'delete',
          'disconnect',
          'firebase.signOut',
          'google.signOut',
        ]);
        expect(backend.current, isNull);
      });
    }
  });
}
