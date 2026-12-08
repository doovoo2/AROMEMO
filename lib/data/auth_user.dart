import '../core/i18n.dart';

/// 지원하는 소셜 로그인 제공자.
enum SocialProvider {
  google('google', 'Google', 'Google', 'Google'),
  apple('apple', 'Apple', 'Apple', 'Apple'),
  naver('naver', '네이버', 'Naver', 'Naver'),
  kakao('kakao', '카카오', 'Kakao', 'Kakao'),
  line('line', 'LINE', 'LINE', 'LINE'),
  facebook('facebook', 'Facebook', 'Facebook', 'Facebook'),
  x('x', 'X', 'X', 'X'),
  guest('guest', '게스트', 'Guest', 'ゲスト');

  const SocialProvider(this.code, this.labelKo, this.labelEn, this.labelJa);

  final String code;
  final String labelKo;
  final String labelEn;
  final String labelJa;

  String get label => tr(labelKo, labelEn, labelJa);
  bool get isSocialAccount => this != SocialProvider.guest;

  /// 언어·지역별 주요 로그인 수단을 반환합니다.
  /// - 한국(`ko`): Google · Apple · 네이버 · 카카오
  /// - 일본(`ja`): Google · Apple · LINE · X
  /// - 그 밖(`en`): Google · Apple (Facebook은 쓰지 않음 — 2026-12-08 결정)
  static List<SocialProvider> forLanguage(AppLang lang) => switch (lang) {
    AppLang.ko => const [google, apple, naver, kakao],
    AppLang.ja => const [google, apple, line, x],
    AppLang.en => const [google, apple],
  };

  static SocialProvider fromCode(String? code) =>
      SocialProvider.values.where((p) => p.code == code).firstOrNull ?? SocialProvider.guest;
}

/// 로그인된 사용자 프로필(로컬에서는 암호화 저장됩니다).
class AuthUser {
  const AuthUser({
    required this.uid,
    required this.provider,
    required this.displayName,
    this.email,
    required this.signedInAt,
    this.isPreviewSession = false,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    uid: (json['uid'] as String?) ?? '',
    provider: SocialProvider.fromCode(json['provider'] as String?),
    displayName: (json['display_name'] as String?) ?? '',
    email: json['email'] as String?,
    signedInAt: json['signed_in_at'] is String
        ? (DateTime.tryParse(json['signed_in_at'] as String) ?? DateTime.now())
        : DateTime.now(),
    isPreviewSession: json['is_preview'] == true,
  );

  final String uid;
  final SocialProvider provider;
  final String displayName;
  final String? email;
  final DateTime signedInAt;

  /// OAuth 클라이언트 ID 연동 전 로컬 미리보기 세션 여부.
  final bool isPreviewSession;

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'provider': provider.code,
    'display_name': displayName,
    if (email != null) 'email': email,
    'signed_in_at': signedInAt.toIso8601String(),
    if (isPreviewSession) 'is_preview': true,
  };

  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.uid == uid &&
      other.provider == provider &&
      other.displayName == displayName &&
      other.email == email &&
      other.isPreviewSession == isPreviewSession;

  @override
  int get hashCode => Object.hash(uid, provider, displayName, email, isPreviewSession);
}

/// 앱 전역 인증 상태.
class AuthState {
  const AuthState({this.user, this.onboardingDone = false});

  factory AuthState.fromJson(Map<String, dynamic> json) => AuthState(
    user: json['user'] is Map
        ? AuthUser.fromJson(Map<String, dynamic>.from(json['user'] as Map))
        : null,
    onboardingDone: json['onboarding_done'] == true,
  );

  final AuthUser? user;
  final bool onboardingDone;

  bool get isSignedIn => user != null && user!.provider.isSocialAccount;
  bool get isGuest => user == null || user!.provider == SocialProvider.guest;

  Map<String, dynamic> toJson() => {
    if (user != null) 'user': user!.toJson(),
    'onboarding_done': onboardingDone,
  };

  @override
  bool operator ==(Object other) =>
      other is AuthState && other.user == user && other.onboardingDone == onboardingDone;

  @override
  int get hashCode => Object.hash(user, onboardingDone);
}
