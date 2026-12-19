import 'dart:async';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_startup.dart';

/// 권리자 요청 등으로 특정 병 그림을 앱 업데이트 없이 숨기는 원격 스위치.
///
/// Firebase Remote Config `hidden_bottles`에 향수 id나 병 그림 키(`bottleKey`)를 쉼표·공백·줄바꿈으로
/// 나눠 적으면, 해당 향수는 탑재된 병 그림 대신 기본 병 일러스트(`BottleArt`)로 보입니다.
/// 사용자가 직접 올린 '내 병 사진'은 그대로 둡니다. 절차: `docs/briefs/2026-12-19-bottle-trademark-check.md`.
abstract interface class HiddenBottleSource {
  Future<Set<String>> hiddenBottles();
}

/// 기기에 이미 활성화된 값을 바로 읽어(첫 화면에서 그림이 바뀌며 깜박이지 않게) 돌려주고,
/// 새 값은 내려받아 다음 실행부터 씁니다. 오프라인·미설정·오류면 빈 목록입니다.
class FirebaseHiddenBottleSource implements HiddenBottleSource {
  FirebaseHiddenBottleSource({
    Future<FirebaseRemoteConfig> Function()? connect,
    bool Function()? isSupported,
  }) : _connect = connect ?? _defaultConnect,
       _isSupported = isSupported ?? _defaultSupported;

  static const param = 'hidden_bottles';

  static bool _defaultSupported() => supportsNativeFirebase;

  static Future<FirebaseRemoteConfig> _defaultConnect() async {
    await firebaseApp;
    return FirebaseRemoteConfig.instance;
  }

  final Future<FirebaseRemoteConfig> Function() _connect;
  final bool Function() _isSupported;

  @override
  Future<Set<String>> hiddenBottles() async {
    if (!_isSupported()) return const {};
    try {
      final rc = await _connect();
      await rc.ensureInitialized();
      final current = parseHiddenBottles(rc.getString(param));
      unawaited(_refresh(rc));
      return current;
    } catch (_) {
      return const {};
    }
  }

  Future<void> _refresh(FirebaseRemoteConfig rc) async {
    try {
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 5),
          minimumFetchInterval: const Duration(hours: 1),
        ),
      );
      await rc.fetchAndActivate();
    } catch (_) {
      // 오프라인·시간 초과면 다음 실행 때 다시 받습니다.
    }
  }
}

final _idPattern = RegExp(r'^[a-z0-9_]{1,80}$');

/// 쉼표·공백·줄바꿈으로 나눈 id 목록을 읽습니다. 형식이 맞지 않는 값은 버리고 최대 2,000개까지만 받습니다.
Set<String> parseHiddenBottles(String? raw) {
  if (raw == null) return const {};
  final out = <String>{};
  for (final part in raw.split(RegExp(r'[\s,]+'))) {
    if (_idPattern.hasMatch(part)) out.add(part);
    if (out.length >= 2000) break;
  }
  return out;
}

/// 숨김 목록 공급자(테스트에서 override).
final hiddenBottleSourceProvider = Provider<HiddenBottleSource>(
  (ref) => FirebaseHiddenBottleSource(),
);

/// 앱 실행당 한 번 읽는 숨김 목록.
final hiddenBottlesProvider = FutureProvider<Set<String>>((ref) async {
  try {
    return await ref.read(hiddenBottleSourceProvider).hiddenBottles();
  } catch (_) {
    return const {};
  }
});
