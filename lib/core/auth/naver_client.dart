import 'package:flutter_naver_login/flutter_naver_login.dart';
import 'package:flutter_naver_login/interface/types/naver_login_status.dart';

import 'auth_backend.dart';

/// 네이버 로그인 SDK(flutter_naver_login)를 감싸는 최소 인터페이스.
///
/// 프로필 정보(`account`)는 읽거나 저장·전달하지 않고, 서버 검증용 접근 토큰만 반환합니다.
abstract class NaverClient {
  /// 로그인 성공 시 비어 있지 않은 접근 토큰을 반환합니다.
  /// 취소·오류·빈 토큰은 [AuthOutcome] 예외로 던집니다.
  Future<String> logIn();

  /// 기기에 저장된 네이버 SDK 토큰만 지웁니다(서버 폐기는 서버 함수가 수행).
  Future<void> logOut();
}

class FlutterNaverClient implements NaverClient {
  const FlutterNaverClient();

  /// 네이버 iOS SDK(5.2.0)의 `NidError.clientError(.canceledByUser)` 문자열(NidError.swift:31).
  /// `NidError`는 지역화 없이 고정 영문 문자열을 반환하므로 기기 언어(ko·en·ja)와 무관합니다.
  static const _iosCanceledMessage = 'User canceled the request.';

  /// 네이버 iOS SDK(5.2.0)의 `NidError.serverError(.networkError(NetworkError.urlSessionInternalError))`
  /// 고정 영문 접두사(NidError.swift:56, NetworkError.swift:24).
  static const _iosNetworkErrorPrefix =
      'Network error. Detailed error description: URLSession internal error.';

  /// 네이버 iOS SDK(5.2.0) 및 플러그인(2.2.0)의 설정·화면 앵커 누락 고정 영문 문자열.
  static const _iosUnavailableMessages = {
    'NidOAuth.initialize() should be called before using NidOAuth.',
    'Missing client configuration. \nPlease check your configuration.',
    'Client configuration format is invalid. \nPlease check if your configuration is in correct format.',
    'Unsupported response type.',
    'No active window scene to present the login screen on. \nPlease request login while your app is in the foreground.',
  };

  static const _iosMissingPlistPrefix =
      'Required Naver Login configuration not found in Info.plist.';

  static bool _isCanceled(String? errorMessage) => errorMessage == _iosCanceledMessage;

  /// 네이버 Android SDK(5.12.0)의 `NidOAuthErrorCode.CLIENT_ERROR_CONNECTION_ERROR`는
  /// 플러그인에서 `"errorCode:server_error, errorDesc:connection_error"` 형태로,
  /// iOS SDK(5.2.0)의 URLSession 네트워크 오류는 `_iosNetworkErrorPrefix`로 전달됩니다.
  static bool _isNetworkError(String? errorMessage) =>
      errorMessage != null &&
      (errorMessage.contains('errorDesc:connection_error') ||
          errorMessage.startsWith(_iosNetworkErrorPrefix));

  static bool _isUnavailableError(String? errorMessage) =>
      errorMessage != null &&
      (_iosUnavailableMessages.contains(errorMessage) ||
          errorMessage.startsWith(_iosMissingPlistPrefix));

  @override
  Future<String> logIn() async {
    // 패키지 2.2.0은 내부에서 /v1/nid/me를 호출해 result.account를 채우지만,
    // 앱은 프로필 정보(이름·이메일·별명 등)를 쓰지 않고 그대로 버립니다.
    final result = await FlutterNaverLogin.logIn();
    switch (result.status) {
      case NaverLoginStatus.loggedIn:
        final token = await FlutterNaverLogin.getCurrentAccessToken();
        final accessToken = token.accessToken;
        if (accessToken.isEmpty) throw AuthOutcome.unavailable;
        return accessToken;
      case NaverLoginStatus.loggedOut:
        throw AuthOutcome.canceled;
      case NaverLoginStatus.error:
        // 오류 메시지 원문은 화면·로그로 전달하지 않고 분류 코드로만 변환합니다.
        if (_isCanceled(result.errorMessage)) throw AuthOutcome.canceled;
        if (_isNetworkError(result.errorMessage)) throw AuthOutcome.network;
        if (_isUnavailableError(result.errorMessage)) throw AuthOutcome.unavailable;
        throw AuthOutcome.unknown;
    }
  }

  @override
  Future<void> logOut() async {
    await FlutterNaverLogin.logOut();
  }
}
