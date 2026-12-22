import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_naver_login/flutter_naver_login.dart';
import 'package:flutter_naver_login/flutter_naver_login_method_channel.dart';
import 'package:flutter_naver_login/flutter_naver_login_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/auth/firebase_auth_backend.dart';
import 'package:fragrance_diary/core/auth/naver_client.dart';

/// `flutter_naver_login-2.2.0`의 `FlutterNaverLoginPlugin.swift`와
/// `naveridlogin-sdk-ios-swift 5.2.0`의 동작을 그대로 본뜬 테스트 채널.
///
/// - 기본 로그인 방식은 `appPreferredWithInAppBrowserFallback`.
/// - 네이버 앱이 설치된 상태에서 앱 전환 후 콜백 URL 없이 돌아오면
///   SDK가 콜백을 부르지 않아 플러그인의 `pendingResult`가 해제되지 않고,
///   이후의 모든 호출이 `"Another request is in progress. Please wait"`로 실패한다.
class _FakeIosNaverPluginChannel {
  final List<String> methods = [];
  String loginBehavior = 'appPreferredWithInAppBrowserFallback';
  bool naverAppInstalled = true;
  bool _pendingResult = false;
  bool nextWebLoginCancels = true;
  String? nextWebErrorMessage;
  String accessToken = 'ios-naver-access-token';
  Completer<Object?>? stuckAppSwitch;

  Future<Object?> handle(MethodCall call) async {
    methods.add(call.method);
    if (_pendingResult) {
      return <String, Object?>{
        'status': 'error',
        'errorMessage': 'Another request is in progress. Please wait',
      };
    }

    switch (call.method) {
      case 'initSdk':
        final args = call.arguments as Map<Object?, Object?>?;
        final behavior = args?['loginBehavior'] as String?;
        if (behavior != null) loginBehavior = behavior.toLowerCase();
        return <String, Object?>{'status': 'loggedout'};
      case 'isLoggedIn':
        return <String, Object?>{'status': 'loggedout'};
      case 'logIn':
        final behavior = loginBehavior.toLowerCase();
        final usesApp =
            behavior == 'app' ||
            (behavior == 'apppreferredwithinappbrowserfallback' && naverAppInstalled);
        if (usesApp) {
          // PerformAppLogin은 콜백 URL이 오지 않으면 완료되지 않아 pendingResult가 계속 남는다.
          _pendingResult = true;
          stuckAppSwitch = Completer<Object?>();
          return stuckAppSwitch!.future;
        }
        if (nextWebErrorMessage != null) {
          return <String, Object?>{'status': 'error', 'errorMessage': nextWebErrorMessage};
        }
        if (nextWebLoginCancels) {
          return <String, Object?>{'status': 'error', 'errorMessage': 'User canceled the request.'};
        }
        return <String, Object?>{
          'status': 'loggedIn',
          'accessToken': <String, Object?>{
            'accessToken': accessToken,
            'refreshToken': 'ios-naver-refresh-token',
            'tokenType': 'bearer',
            'expiresAt': '2027-01-01T00:00:00Z',
          },
          'account': <String, Object?>{
            'id': 'naver-raw-id',
            'name': '홍길동',
            'email': 'secret@naver.com',
          },
        };
      case 'getCurrentAccessToken':
        return <String, Object?>{
          'status': 'loggedIn',
          'accessToken': <String, Object?>{
            'accessToken': accessToken,
            'refreshToken': 'ios-naver-refresh-token',
            'tokenType': 'bearer',
            'expiresAt': '2027-01-01T00:00:00Z',
          },
        };
      case 'logOut':
        return <String, Object?>{'status': 'loggedout'};
      default:
        throw MissingPluginException(call.method);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeIosNaverPluginChannel plugin;
  late FlutterNaverLoginPlatform originalPlatform;

  setUp(() {
    plugin = _FakeIosNaverPluginChannel();
    originalPlatform = FlutterNaverLoginPlatform.instance;
    FlutterNaverLoginPlatform.instance = MethodChannelFlutterNaverLogin();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      FlutterNaverLogin.channel,
      plugin.handle,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      FlutterNaverLogin.channel,
      null,
    );
    FlutterNaverLoginPlatform.instance = originalPlatform;
  });

  test('위험 1 재현: 기본값(앱 우선)에서 네이버 앱 미복귀 시 pendingResult가 남아 이후 요청이 모두 막힌다', () async {
    const client = FlutterNaverClient();

    // 네이버 앱이 설치된 iOS에서 loginBehavior를 바꾸지 않으면 앱 전환 후 응답이 오지 않는다.
    var firstCompleted = false;
    unawaited(
      client.logIn().then((_) => firstCompleted = true, onError: (_) => firstCompleted = true),
    );
    await Future<void>.delayed(Duration.zero);
    expect(firstCompleted, isFalse);
    expect(plugin.stuckAppSwitch, isNotNull);

    // pendingResult가 남아 있어 다음 로그인과 로그아웃까지 "Another request is in progress"로 실패한다.
    final secondLogin = await FlutterNaverLogin.logIn();
    expect(secondLogin.errorMessage, 'Another request is in progress. Please wait');
    final logoutAfterHang = await FlutterNaverLogin.logOut();
    expect(logoutAfterHang.errorMessage, 'Another request is in progress. Please wait');
  });

  test('위험 1 해결: iOS 네이버 연결은 인앱 브라우저(web)를 설정해 네이버 앱이 있어도 취소 후 다시 로그인·로그아웃할 수 있다', () async {
    plugin.naverAppInstalled = true;
    final client = await FirebaseAuthBackend.connectNaverForTesting(
      platform: TargetPlatform.iOS,
      isIosNaverConfigured: () async => true,
    );
    expect(client, isNotNull);
    expect(plugin.loginBehavior, 'web');
    expect(plugin.methods, ['initSdk', 'isLoggedIn']);

    // 1차 로그인 취소 → 앱을 떠나지 않아 pendingResult가 남지 않고 canceled로 끝난다.
    plugin.nextWebLoginCancels = true;
    await expectLater(
      client!.logIn().timeout(const Duration(milliseconds: 200)),
      throwsA(AuthOutcome.canceled),
    );

    // 2차 로그인 재시도 → "Another request is in progress" 없이 정상 성공한다.
    plugin.nextWebLoginCancels = false;
    expect(await client.logIn(), plugin.accessToken);

    // 로그아웃도 정상 동작한다.
    await client.logOut();
    expect(plugin.methods.last, 'logOut');
  });

  test('iOS 네이버 설정이 없으면 SDK를 부르지 않고 null을 반환하며, Android는 initSdk를 부르지 않는다', () async {
    final disabled = await FirebaseAuthBackend.connectNaverForTesting(
      platform: TargetPlatform.iOS,
      isIosNaverConfigured: () async => false,
    );
    expect(disabled, isNull);
    expect(plugin.methods, isEmpty);

    // Android는 기존과 동일하게 isNaverLoginConfigured·initSdk 없이 isLoggedIn만 호출한다.
    var iosGuardCalled = false;
    final androidClient = await FirebaseAuthBackend.connectNaverForTesting(
      platform: TargetPlatform.android,
      isIosNaverConfigured: () async {
        iosGuardCalled = true;
        return false;
      },
    );
    expect(androidClient, isNotNull);
    expect(iosGuardCalled, isFalse);
    expect(plugin.methods, ['isLoggedIn']);
  });

  test('iOS initSdk가 error 상태를 반환하면 네이버 연결을 비활성화한다', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      FlutterNaverLogin.channel,
      (call) async {
        plugin.methods.add(call.method);
        return <String, Object?>{
          'status': 'error',
          'errorMessage': 'Required Naver Login configuration not found in Info.plist.',
        };
      },
    );
    final client = await FirebaseAuthBackend.connectNaverForTesting(
      platform: TargetPlatform.iOS,
      isIosNaverConfigured: () async => true,
    );
    expect(client, isNull);
    expect(plugin.methods, ['initSdk']);
  });

  test('iOS 네이버 오류 문자열(취소·네트워크·설정 오류)을 AuthOutcome으로 변환한다', () async {
    plugin.loginBehavior = 'web';
    const client = FlutterNaverClient();

    // 취소 (NidError.clientError(.canceledByUser))
    plugin.nextWebLoginCancels = true;
    await expectLater(client.logIn(), throwsA(AuthOutcome.canceled));

    // 네트워크 오류 (NidError.serverError(.networkError(NetworkError.urlSessionInternalError)))
    for (final localizedInner in [
      'The Internet connection appears to be offline.',
      '인터넷 연결이 오프라인 상태인 것 같습니다.',
      'インターネット接続がオフラインのようです。',
    ]) {
      plugin.nextWebErrorMessage =
          'Network error. Detailed error description: URLSession internal error. \n'
          'Detailed error description: Error Domain=NSURLErrorDomain Code=-1009 "$localizedInner"';
      await expectLater(client.logIn(), throwsA(AuthOutcome.network));
    }

    // 설정·화면 앵커 오류 → unavailable
    for (final msg in [
      'NidOAuth.initialize() should be called before using NidOAuth.',
      'Missing client configuration. \nPlease check your configuration.',
      'Client configuration format is invalid. \nPlease check if your configuration is in correct format.',
      'Unsupported response type.',
      'No active window scene to present the login screen on. \nPlease request login while your app is in the foreground.',
      'Required Naver Login configuration not found in Info.plist. Please check NidClientID, NidClientSecret, NidAppName, and NidUrlScheme values.',
    ]) {
      plugin.nextWebErrorMessage = msg;
      await expectLater(client.logIn(), throwsA(AuthOutcome.unavailable));
    }

    // 응답 디코딩 실패·서버 authError → unknown (네트워크로 오분류하지 않음)
    for (final msg in [
      'Network error. Detailed error description: Decoding to IssueAccessTokenResponse failed.',
      'NID given Error. Error Code: invalid_request. \nError Description: bad_param',
      'Another request is in progress. Please wait',
    ]) {
      plugin.nextWebErrorMessage = msg;
      await expectLater(client.logIn(), throwsA(AuthOutcome.unknown));
    }
  });
}
