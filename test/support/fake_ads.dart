import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:fragrance_diary/core/ads/ad_config.dart';
import 'package:fragrance_diary/core/ads/ads_service.dart';

class FakeBannerRequest {
  FakeBannerRequest({
    required this.width,
    required this.maxHeight,
    required this.inlineAdaptive,
    required this.under14,
    required this.onLoaded,
    required this.onFailed,
    required this.handle,
  });

  final int width;
  final int maxHeight;
  final bool inlineAdaptive;
  final bool under14;
  final void Function(AdBannerSize size) onLoaded;
  final VoidCallback onFailed;
  final FakeBannerHandle handle;

  void succeed([AdBannerSize? size]) {
    onLoaded(size ?? AdBannerSize(width: width, height: inlineAdaptive ? 64 : 50));
  }

  void fail() => onFailed();
}

class FakeBannerHandle implements AdBannerHandle {
  FakeBannerHandle({required this.id});

  final int id;
  int disposeCalls = 0;

  @override
  Widget buildWidget() => ColoredBox(
    key: ValueKey('fake_ad_widget_$id'),
    color: const Color(0x22888888),
    child: const Center(child: Text('TEST AD')),
  );

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

/// 광고 컨트롤러·배너 위젯·화면 테스트용 가짜 [AdsService].
class FakeAdsService implements AdsService {
  @override
  bool enabled = true;

  @override
  String? bannerAdUnitId = kTestAndroidBannerAdUnitId;

  bool updateSucceeds = true;
  bool canRequest = true;
  bool privacyRequired = false;
  bool inlineAdaptive = true;
  bool autoCompleteBanner = false;
  bool autoFailBanner = false;
  AdBannerSize? autoBannerSize;

  Completer<bool>? updateGate;
  Completer<void>? formGate;
  Completer<void>? privacyFormGate;
  VoidCallback? onShowConsentForm;
  VoidCallback? onShowPrivacyOptionsForm;

  int consentUpdateCalls = 0;
  int consentFormCalls = 0;
  int canRequestCalls = 0;
  int privacyStatusCalls = 0;
  int privacyFormCalls = 0;
  int requestConfigCalls = 0;
  int initializeCalls = 0;
  int sdkCheckCalls = 0;
  final List<String> callLog = [];
  final List<bool> consentUnder14 = [];
  final List<bool> configUnder14 = [];
  final List<FakeBannerRequest> bannerRequests = [];

  @override
  Future<bool> requestConsentInfoUpdate({required bool under14}) async {
    consentUnder14.add(under14);
    consentUpdateCalls++;
    callLog.add('requestConsentInfoUpdate');
    if (updateGate != null) return updateGate!.future;
    return updateSucceeds;
  }

  @override
  Future<void> loadAndShowConsentFormIfRequired() async {
    consentFormCalls++;
    callLog.add('loadAndShowConsentFormIfRequired');
    onShowConsentForm?.call();
    if (formGate != null) await formGate!.future;
  }

  @override
  Future<bool> canRequestAds() async {
    canRequestCalls++;
    callLog.add('canRequestAds');
    return canRequest;
  }

  @override
  Future<bool> isPrivacyOptionsRequired() async {
    privacyStatusCalls++;
    callLog.add('isPrivacyOptionsRequired');
    return privacyRequired;
  }

  @override
  Future<void> showPrivacyOptionsForm() async {
    privacyFormCalls++;
    callLog.add('showPrivacyOptionsForm');
    onShowPrivacyOptionsForm?.call();
    if (privacyFormGate != null) await privacyFormGate!.future;
  }

  @override
  Future<void> updateRequestConfiguration({required bool under14}) async {
    configUnder14.add(under14);
    requestConfigCalls++;
    callLog.add('updateRequestConfiguration');
  }

  @override
  Future<void> initialize() async {
    initializeCalls++;
    callLog.add('initialize');
  }

  @override
  Future<bool> supportsInlineAdaptiveBanner() async {
    sdkCheckCalls++;
    callLog.add('supportsInlineAdaptiveBanner');
    return inlineAdaptive;
  }

  @override
  AdBannerHandle loadBanner({
    required int width,
    required int maxHeight,
    required bool inlineAdaptive,
    required bool under14,
    required void Function(AdBannerSize size) onLoaded,
    required VoidCallback onFailed,
  }) {
    final handle = FakeBannerHandle(id: bannerRequests.length + 1);
    final req = FakeBannerRequest(
      width: width,
      maxHeight: maxHeight,
      inlineAdaptive: inlineAdaptive,
      under14: under14,
      onLoaded: onLoaded,
      onFailed: onFailed,
      handle: handle,
    );
    bannerRequests.add(req);
    callLog.add('loadBanner');
    if (autoCompleteBanner) {
      scheduleMicrotask(() => req.succeed(autoBannerSize));
    } else if (autoFailBanner) {
      scheduleMicrotask(req.fail);
    }
    return handle;
  }
}
