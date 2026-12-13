import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

class _GoogleAccount extends Fake implements GoogleSignInAccount {
  _GoogleAccount(this.token);

  final String? token;

  @override
  GoogleSignInAuthentication get authentication => GoogleSignInAuthentication(idToken: token);
}

class GoogleSdk extends Fake implements GoogleSignIn {
  GoogleSdk(this.calls);
  final List<String> calls;
  String? token = 'test-token';
  GoogleSignInExceptionCode? error;
  void Function()? onDisconnect;

  @override
  Future<GoogleSignInAccount> authenticate({List<String> scopeHint = const []}) async {
    calls.add('authenticate');
    if (error != null) throw GoogleSignInException(code: error!);
    return _GoogleAccount(token);
  }

  @override
  Future<void> disconnect() async {
    calls.add('disconnect');
    onDisconnect?.call();
  }

  @override
  Future<void> signOut() async => calls.add('google.signOut');
}

class _Provider extends Fake implements UserInfo {
  @override
  String get providerId => 'google.com';
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.user);

  @override
  final User user;
}

class SdkUser extends Fake implements User {
  SdkUser(this.calls, this.uid);

  final List<String> calls;
  @override
  final String uid;
  User? reauthenticatedUser;
  String? deleteError;
  @override
  List<UserInfo> get providerData => [_Provider()];

  @override
  Future<UserCredential> reauthenticateWithCredential(AuthCredential credential) async {
    calls.add('reauthenticate');
    return _Credential(reauthenticatedUser ?? this);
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
  Future<void> signOut() async {
    calls.add('firebase.signOut');
    currentUser = null;
  }
}
