import 'dart:async';

import 'package:fragrance_diary/core/auth/auth_backend.dart';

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
