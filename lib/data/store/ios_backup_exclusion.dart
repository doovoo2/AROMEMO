import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';

const _nativeChannel = MethodChannel('com.fragrancediary/native');

/// iOS에서 일기 SQLite(WAL·SHM 포함)와 사진 폴더를 iCloud·Finder 자동 백업에서 제외합니다.
///
/// Android(`allowBackup="false"`)와 웹에서는 추가 호출 없이 통과합니다.
/// 네이티브 채널이 연결되지 않은 테스트 환경이나 일시 오류에서는 예외를 던지지 않고 `false`를 반환합니다.
Future<bool> excludeIosDiaryFromBackup({
  bool? isIosOverride,
  MethodChannel channel = _nativeChannel,
}) async {
  final isIos = isIosOverride ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);
  if (!isIos) return true;
  try {
    final excluded = await channel.invokeMethod<bool>('excludeDiaryFromBackup');
    return excluded == true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  } catch (_) {
    return false;
  }
}
