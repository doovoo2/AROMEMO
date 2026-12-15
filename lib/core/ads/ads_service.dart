import 'package:flutter/widgets.dart';

import 'ads_service_stub.dart' if (dart.library.io) 'ads_service_io.dart' as platform;

/// 플랫폼에서 반환한 배너 광고 크기(논리 픽셀).
class AdBannerSize {
  const AdBannerSize({required this.width, required this.height});

  final int width;
  final int height;
}

/// 로드 중이거나 로드가 끝난 배너 광고 핸들.
abstract interface class AdBannerHandle {
  /// 로드 성공 후 실제 광고 위젯을 생성합니다.
  Widget buildWidget();

  /// 배너 리소스를 해제합니다.
  Future<void> dispose();
}

/// AdMob + UMP 플랫폼 계층 추상화.
/// PRO 사용자나 지원하지 않는 환경에서는 어떤 메서드도 호출하지 않습니다.
abstract interface class AdsService {
  bool get enabled;
  String? get bannerAdUnitId;

  /// UMP 동의 정보 갱신. 성공 시 true, 실패 시 false(오류 원문은 버립니다).
  /// [under14]는 이용자가 나이 확인 창에서 만 14세 미만이라고 답한 기기입니다.
  Future<bool> requestConsentInfoUpdate({required bool under14});

  /// 동의가 필요한 지역(EEA·영국·스위스 등)에서만 동의 창을 표시합니다.
  Future<void> loadAndShowConsentFormIfRequired();

  /// 현재 광고 요청이 가능한지 확인합니다.
  Future<bool> canRequestAds();

  /// 설정 화면에 '광고 개인정보 설정' 버튼이 필요한지 확인합니다.
  Future<bool> isPrivacyOptionsRequired();

  /// 설정 화면에서 개인정보 옵션 창을 표시합니다.
  Future<void> showPrivacyOptionsForm();

  /// 광고 초기화 전 요청 설정(`maxAdContentRating: T`)을 적용합니다.
  /// [under14]면 모든 광고 요청에 아동 보호 설정을 붙입니다.
  Future<void> updateRequestConfiguration({required bool under14});

  /// MobileAds SDK를 초기화합니다.
  Future<void> initialize();

  /// Android 10(API 29) 이상이면 true(인라인 적응형), 9 이하면 false(일반 320×50).
  Future<bool> supportsInlineAdaptiveBanner();

  /// 배너 광고를 생성하고 로드를 시작합니다. [under14]면 맞춤형이 아닌 광고만 요청합니다.
  AdBannerHandle loadBanner({
    required int width,
    required int maxHeight,
    required bool inlineAdaptive,
    required bool under14,
    required void Function(AdBannerSize size) onLoaded,
    required VoidCallback onFailed,
  });
}

/// 현재 실행 플랫폼에 맞는 기본 [AdsService]를 생성합니다.
AdsService createDefaultAdsService() => platform.createPlatformAdsService();

/// 웹·데스크톱·테스트 등 광고를 쓰지 않는 환경용 구현.
class DisabledAdsService implements AdsService {
  const DisabledAdsService();

  @override
  bool get enabled => false;

  @override
  String? get bannerAdUnitId => null;

  @override
  Future<bool> requestConsentInfoUpdate({required bool under14}) async => false;

  @override
  Future<void> loadAndShowConsentFormIfRequired() async {}

  @override
  Future<bool> canRequestAds() async => false;

  @override
  Future<bool> isPrivacyOptionsRequired() async => false;

  @override
  Future<void> showPrivacyOptionsForm() async {}

  @override
  Future<void> updateRequestConfiguration({required bool under14}) async {}

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> supportsInlineAdaptiveBanner() async => false;

  @override
  AdBannerHandle loadBanner({
    required int width,
    required int maxHeight,
    required bool inlineAdaptive,
    required bool under14,
    required void Function(AdBannerSize size) onLoaded,
    required VoidCallback onFailed,
  }) => const _DisabledBannerHandle();
}

class _DisabledBannerHandle implements AdBannerHandle {
  const _DisabledBannerHandle();

  @override
  Widget buildWidget() => const SizedBox.shrink();

  @override
  Future<void> dispose() async {}
}
