import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/store/ios_backup_exclusion.dart';
import '../firebase_startup.dart';
import 'usage_session.dart';

Future<UsageSession?> openUsageSession() async {
  const major = int.fromEnvironment('AROMEMO_USAGE_MAJOR');
  if (!usageUiEnabled(release: kReleaseMode, web: kIsWeb, platform: defaultTargetPlatform)) {
    return null;
  }
  final canSend = usageBuildEnabled(
    release: kReleaseMode,
    web: kIsWeb,
    test:
        const bool.fromEnvironment('AROMEMO_TEST_REPORT') ||
        const bool.fromEnvironment('AROMEMO_BILLING_TEST'),
    major: major,
    platform: defaultTargetPlatform,
  );

  final started = DateTime.now();
  final clock = Stopwatch()..start();
  try {
    // iOS의 일반 설정은 기기 이전으로 복원될 수 있다. 백업 제외가 확인된 폴더만 쓴다.
    if (!await excludeIosDiaryFromBackup()) return null;
    final root = await getApplicationSupportDirectory();
    final file = File('${root.path}/${canSend ? 'usage' : 'usage-test'}-v1.json');
    final temp = File('${file.path}.tmp');
    // 중단된 쓰기가 있으면 이전 동의로 전송하지 않는다.
    if (await temp.exists()) {
      if (await file.exists()) await file.delete();
      await temp.delete();
    }
    return UsageSession(
      platform: Platform.isAndroid ? UsagePlatform.android : UsagePlatform.ios,
      major: canSend ? major : 0,
      started: started,
      now: DateTime.now,
      elapsed: () => clock.elapsed,
      saved: await file.exists() ? await file.readAsString() : null,
      save: (value) async {
        try {
          await temp.writeAsString(value, flush: true);
          await temp.rename(file.path);
        } catch (_) {
          // 철회 저장이 실패해도 다음 실행에서 옛 동의로 재개하지 않게 한다.
          if (await file.exists()) await file.delete();
          rethrow;
        }
      },
      send: _send,
    );
  } catch (_) {
    return null;
  }
}

// FirebaseFunctions.httpsCallable은 로그인·FCM 토큰을 자동으로 붙인다.
// 공식 onCall HTTPS 규격의 data만 직접 보내고 인증·쿠키·리디렉션을 사용하지 않는다.
Future<void> _send(Map<String, Object> data, Future<bool> Function() reserve) async {
  final project = (await firebaseApp).options.projectId;
  final uri = Uri.https('asia-northeast3-$project.cloudfunctions.net', '/countUsage');
  final client = HttpClient()
    ..userAgent = null
    ..connectionTimeout = const Duration(seconds: 5);
  try {
    final request = await client.postUrl(uri).timeout(const Duration(seconds: 6));
    request.followRedirects = false;
    request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
    final body = utf8.encode(jsonEncode({'data': data}));
    request.contentLength = body.length;
    if (!await reserve()) {
      request.abort();
      // abort로 완료되는 오류도 이 작업에서 받아 전역 오류 보고로 넘기지 않는다.
      await request.done;
      return;
    }
    request.add(body);
    final response = await request.close().timeout(const Duration(seconds: 12));
    await response.drain<void>().timeout(const Duration(seconds: 3));
  } finally {
    client.close(force: true);
  }
}
