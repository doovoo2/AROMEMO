import 'package:flutter/foundation.dart';

/// Google 공식 Android 적응형 배너 테스트 광고 단위 ID(설계 V8·G-c).
/// 테스트 빌드(디버그·일반 테스트 APK·-BillingTest)에서는 항상 이 값만 사용합니다.
const kTestAndroidBannerAdUnitId = 'ca-app-pub-3940256099942544/9214589741';

/// 인라인 적응형 배너 최대 높이(dp).
const kInlineBannerMaxHeight = 100;

/// 공식 문서 권장 기준: 인라인 적응형 배너는 Android 10(API 29) 이상에서 사용합니다.
const kInlineAdaptiveMinAndroidSdk = 29;

final _adUnitIdPattern = RegExp(r'^ca-app-pub-\d{16}/\d{10}$');

/// 플랫폼과 `--dart-define=AROMEMO_ADMOB_BANNER` 값으로 사용할 배너 광고 단위 ID를 정합니다.
/// - 웹·데스크톱·iOS(4단계 예정)에서는 null(광고 비활성).
/// - `definedUnitId`가 비어 있으면 Google 테스트 배너 단위를 사용합니다.
/// - `definedUnitId`가 비어 있지 않은데 형식이 틀리면 null을 반환해 광고를 쓰지 않습니다.
String? resolveBannerAdUnitId({
  required String definedUnitId,
  required bool web,
  required TargetPlatform platform,
}) {
  if (web || platform != TargetPlatform.android) return null;
  if (definedUnitId.isEmpty) return kTestAndroidBannerAdUnitId;
  if (!_adUnitIdPattern.hasMatch(definedUnitId)) return null;
  return definedUnitId;
}

/// Android API 레벨이 인라인 적응형 배너 권장 버전(Android 10 / API 29) 이상인지 판단합니다.
bool supportsInlineAdaptiveForSdk(int? sdkInt) =>
    sdkInt != null && sdkInt >= kInlineAdaptiveMinAndroidSdk;

/// 플랫폼과 Android API 레벨로 인라인 적응형 배너 사용 여부를 판단합니다.
/// - iOS: 최소 지원 버전(iOS 15.0) 이상에서 인라인 적응형 배너를 지원하므로 Android `sdkInt` 검사를 건너뜁니다.
/// - Android: API 29(Android 10) 이상에서만 사용합니다.
/// - 웹·데스크톱: false.
bool supportsInlineAdaptiveForPlatform({
  required bool web,
  required TargetPlatform platform,
  int? androidSdkInt,
}) {
  if (web) return false;
  if (platform == TargetPlatform.iOS) return true;
  if (platform == TargetPlatform.android) return supportsInlineAdaptiveForSdk(androidSdkInt);
  return false;
}
