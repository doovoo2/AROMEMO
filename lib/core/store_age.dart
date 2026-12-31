import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

const _nativeChannel = MethodChannel('com.fragrancediary/native');

/// App Store·Google Play가 알려 주는 나이대로 만 14세 미만인지 봅니다(미국 텍사스·캘리포니아 법).
///
/// 네이티브 쪽은 법이 적용되는 사람에게만 묻습니다. 적용되지 않는 곳, 나이를 알리지 않은 사람,
/// 스토어 밖에서 설치한 앱, 오류는 모두 null(모름)이고, 그때는 지금처럼 로그인할 때 본인에게 묻습니다.
/// 받은 나이대는 여기서 판단에만 쓰고 저장하거나 보내지 않습니다(텍사스 법 121.055, Google 약관).
Future<bool?> readStoreUnder14() async {
  try {
    final range = await _nativeChannel.invokeMapMethod<String, int>('storeAgeRange');
    return range == null ? null : storeUnder14(range['lower'], range['upper']);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

/// 두 스토어 모두 양 끝을 포함하는 나이입니다. 가장 어린 칸은 아래 끝이 없거나 0입니다.
/// 13~15세처럼 14세가 섞인 칸은 미만이라고 단정하지 않습니다.
@visibleForTesting
bool? storeUnder14(int? lower, int? upper) {
  if (lower == null && upper == null) return null;
  return lower == null || (upper != null && upper < 14);
}
