import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/state/providers.dart';

/// 테스트에서 가짜 인증 백엔드와 준비 완료 상태를 함께 주입하는 도우미.
List<Override> authTestOverrides(AuthBackend backend, {bool ready = true}) => [
  authBackendProvider.overrideWithValue(backend),
  authReadyProvider.overrideWithValue(ready),
];

class FakeAuthBackend implements AuthBackend {
  FakeAuthBackend({this.supported = const [SocialProvider.google], this.current});

  final List<SocialProvider> supported;
  final _updates = StreamController<AuthAccount?>.broadcast(sync: true);
  AuthOutcome signInResult = AuthOutcome.success;
  AuthOutcome deleteResult = AuthOutcome.success;
  Completer<void>? signInGate;
  int signIns = 0;
  int deleteAttempts = 0;

  @override
  AuthAccount? current;

  @override
  Stream<AuthAccount?> get changes => _updates.stream;

  void emit(AuthAccount? account) {
    current = account;
    _updates.add(account);
  }

  @override
  bool supports(SocialProvider provider) => supported.contains(provider);

  @override
  Future<AuthOutcome> signIn(SocialProvider provider) async {
    signIns++;
    await signInGate?.future;
    if (signInResult == AuthOutcome.success) {
      emit(AuthAccount(uid: 'test-user', provider: provider));
    }
    return signInResult;
  }

  @override
  Future<void> signOut() async => emit(null);

  @override
  Future<AuthOutcome> deleteAccount() async {
    deleteAttempts++;
    if (deleteResult == AuthOutcome.success) emit(null);
    return deleteResult;
  }

  Future<void> close() => _updates.close();
}
