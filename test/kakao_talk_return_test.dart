import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/kakao_talk_return.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';

class _Platform extends Fake implements AuthPlatform {
  final talk = Completer<String>();

  @override
  Future<String> authorizeWithTalk(
    String redirectUri,
    dynamic pkce,
    String? nonce,
    List<String>? channelPublicIds,
    List<String>? serviceTerms,
  ) => talk.future;
}

class _Api extends Fake implements AuthApi {}

final _cancelled = isA<KakaoClientException>().having(
  (error) => error.reason,
  'reason',
  ClientErrorCause.cancelled,
);

void main() {
  // 플랫폼 메시지로 보내야 실제 앱처럼 중간 상태(inactive·hidden)를 거칩니다.
  Future<void> go(WidgetTester tester, AppLifecycleState state) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.lifecycle.name,
        SystemChannels.lifecycle.codec.encodeMessage(state.toString()),
        (_) {},
      );

  Future<String> open(_Platform platform) => KakaoTalkReturnAuthCodeClient(
    api: _Api(),
    platform: platform,
  ).authorizeWithTalk(redirectUri: 'kakaotest://oauth');

  testWidgets('카카오톡에서 로그인하지 않고 돌아오면 취소로 끝나 버튼이 다시 풀린다', (tester) async {
    await go(tester, AppLifecycleState.resumed);
    Object? error;
    unawaited(open(_Platform()).then<void>((_) {}, onError: (Object e) => error = e));

    await go(tester, AppLifecycleState.paused);
    await tester.pump(const Duration(minutes: 3));
    expect(error, isNull, reason: '카카오톡에 머무는 동안은 기다린다');

    await go(tester, AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    expect(error, isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(error, _cancelled);
  });

  testWidgets('카카오톡에서 로그인하고 돌아오면 인증 코드를 그대로 넘긴다', (tester) async {
    await go(tester, AppLifecycleState.resumed);
    final platform = _Platform();
    String? code;
    unawaited(open(platform).then((value) => code = value));

    await go(tester, AppLifecycleState.paused);
    platform.talk.complete('code');
    await go(tester, AppLifecycleState.resumed);
    await tester.pump();
    expect(code, 'code');
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('돌아왔다가 바로 카카오톡으로 다시 가면 취소하지 않고 계속 기다린다', (tester) async {
    await go(tester, AppLifecycleState.resumed);
    final platform = _Platform();
    String? code;
    Object? error;
    unawaited(open(platform).then<void>((v) => code = v, onError: (Object e) => error = e));

    await go(tester, AppLifecycleState.paused);
    await go(tester, AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    await go(tester, AppLifecycleState.paused);
    await tester.pump(const Duration(minutes: 1));
    expect(error, isNull);

    platform.talk.complete('code');
    await go(tester, AppLifecycleState.resumed);
    await tester.pump();
    expect(code, 'code');
  });

  testWidgets('앱을 떠나지 않았으면(알림 창·제어 센터) 취소하지 않는다', (tester) async {
    await go(tester, AppLifecycleState.resumed);
    Object? error;
    unawaited(open(_Platform()).then<void>((_) {}, onError: (Object e) => error = e));

    await go(tester, AppLifecycleState.inactive);
    await go(tester, AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 10));
    expect(error, isNull);
  });

  testWidgets('취소로 끝난 뒤 늦게 온 결과나 오류는 조용히 버린다', (tester) async {
    await go(tester, AppLifecycleState.resumed);
    for (final finish in [
      (Completer<String> c) => c.complete('late'),
      (Completer<String> c) => c.completeError(StateError('late')),
    ]) {
      final platform = _Platform();
      Object? error;
      unawaited(open(platform).then<void>((_) {}, onError: (Object e) => error = e));
      await go(tester, AppLifecycleState.paused);
      await go(tester, AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 2));
      expect(error, _cancelled);

      finish(platform.talk);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('카카오톡을 열지 못한 오류는 그대로 넘겨 카카오계정 로그인으로 이어지게 한다', (tester) async {
    await go(tester, AppLifecycleState.resumed);
    final platform = _Platform();
    Object? error;
    unawaited(open(platform).then<void>((_) {}, onError: (Object e) => error = e));
    platform.talk.completeError(StateError('open failed'));
    await tester.pump();
    expect(error, isStateError);
  });
}
