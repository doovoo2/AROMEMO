import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';

/// iPhone에서 카카오톡으로 넘어갔다가 로그인하지 않고 돌아오면 카카오 SDK가 결과를 알려 주지 않아
/// (`KakaoFlutterSdkAuthPlugin.swift`는 복귀 URL이 올 때만 완료) 로그인 화면이 계속 잠깁니다.
/// Android SDK와 LINE iOS SDK처럼, 앱에 돌아왔는데 결과가 없으면 취소로 끝냅니다.
///
/// 카카오톡에서 인증 코드를 받는 단계만 감쌉니다. 코드를 받은 뒤의 토큰 발급은
/// 인터넷이 느려도 취소로 처리하지 않습니다.
class KakaoTalkReturnAuthCodeClient extends AuthCodeClient {
  KakaoTalkReturnAuthCodeClient({super.api, super.platform});

  @override
  Future<String> authorizeWithTalk({
    required String redirectUri,
    String? nonce,
    List<String>? channelPublicId,
    List<String>? serviceTerms,
    String? codeVerifier,
  }) => _cancelWhenReturnedWithoutResult(
    () => super.authorizeWithTalk(
      redirectUri: redirectUri,
      nonce: nonce,
      channelPublicId: channelPublicId,
      serviceTerms: serviceTerms,
      codeVerifier: codeVerifier,
    ),
  );
}

/// 다른 앱으로 넘어갔다가 돌아온 뒤 2초 안에 [open]의 결과가 없으면 취소 오류로 끝냅니다.
///
/// iOS는 복귀 URL을 앱이 활성화되기 전에 넘기므로 정상 로그인은 2초 안에 결과가 옵니다.
/// 앱이 화면에서 사라진 적이 없으면(알림 창, 제어 센터) 기다립니다.
Future<T> _cancelWhenReturnedWithoutResult<T>(Future<T> Function() open) async {
  final result = Completer<T>();
  Timer? timer;
  var left = false;
  final listener = AppLifecycleListener(
    onHide: () {
      left = true;
      timer?.cancel();
    },
    onResume: () {
      if (!left) return;
      timer?.cancel();
      timer = Timer(const Duration(seconds: 2), () {
        if (result.isCompleted) return;
        result.completeError(
          KakaoClientException(ClientErrorCause.cancelled, 'Returned without a result.'),
        );
      });
    },
  );
  try {
    unawaited(
      open().then(
        (value) {
          if (!result.isCompleted) result.complete(value);
        },
        onError: (Object error, StackTrace stack) {
          if (!result.isCompleted) result.completeError(error, stack);
        },
      ),
    );
    return await result.future;
  } finally {
    timer?.cancel();
    listener.dispose();
  }
}
