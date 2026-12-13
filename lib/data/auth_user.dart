import '../core/i18n.dart';

/// 지원하는 소셜 로그인 제공자.
enum SocialProvider {
  google('google', 'Google', 'Google', 'Google'),
  apple('apple', 'Apple', 'Apple', 'Apple'),
  naver('naver', '네이버', 'Naver', 'Naver'),
  kakao('kakao', '카카오', 'Kakao', 'Kakao'),
  line('line', 'LINE', 'LINE', 'LINE');

  const SocialProvider(this.code, this.labelKo, this.labelEn, this.labelJa);

  final String code;
  final String labelKo;
  final String labelEn;
  final String labelJa;

  String get label => tr(labelKo, labelEn, labelJa);

  static List<SocialProvider> forLanguage(AppLang lang) => switch (lang) {
    AppLang.ko => const [google, apple, naver, kakao],
    AppLang.ja => const [google, apple, line],
    AppLang.en => const [google, apple],
  };
}

/// 앱에서 쓰는 최소한의 계정 정보. 기기 설정이나 일기 백업에 저장하지 않습니다.
class AuthAccount {
  const AuthAccount({required this.uid, required this.provider});

  final String uid;
  final SocialProvider provider;

  @override
  bool operator ==(Object other) =>
      other is AuthAccount && other.uid == uid && other.provider == provider;

  @override
  int get hashCode => Object.hash(uid, provider);
}

class AuthState {
  const AuthState({this.account, this.onboardingDone = false, this.busyProvider});

  final AuthAccount? account;
  final bool onboardingDone;
  final SocialProvider? busyProvider;

  bool get isSignedIn => account != null;
  bool get isGuest => account == null;
}
