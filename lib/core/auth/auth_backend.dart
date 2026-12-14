import '../../data/auth_user.dart';

export '../../data/auth_user.dart' show AuthAccount, SocialProvider;

/// SDK의 예외 본문이나 자격 증명을 화면에 전달하지 않습니다.
enum AuthOutcome {
  success,
  canceled,
  network,
  differentCredential,
  accountMismatch,
  unavailable,
  unknown,
}

abstract class AuthBackend {
  Stream<AuthAccount?> get changes;
  AuthAccount? get current;
  bool supports(SocialProvider provider);
  Future<AuthOutcome> signIn(SocialProvider provider);
  Future<void> signOut();
  Future<AuthOutcome> deleteAccount();
}
