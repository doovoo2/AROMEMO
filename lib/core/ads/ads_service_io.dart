import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;

import 'ad_config.dart';
import 'ads_service.dart';

AdsService createPlatformAdsService() => AdMobAdsService();

/// Android용 Google Mobile Ads(AdMob) + UMP 구현.
///
/// - 광고 요청에는 위치·사용자 정보·관심사·페이지 주소를 넣지 않습니다.
/// - 광고·동의 오류 원문은 로그·충돌 보고·화면에 남기지 않습니다.
class AdMobAdsService implements AdsService {
  static const _definedBannerUnitId = String.fromEnvironment('AROMEMO_ADMOB_BANNER');
  static const _nativeChannel = MethodChannel('com.fragrancediary/native');

  Future<bool>? _inlineAdaptiveFuture;

  @override
  String? get bannerAdUnitId => resolveBannerAdUnitId(
    definedUnitId: _definedBannerUnitId,
    web: kIsWeb,
    platform: defaultTargetPlatform,
  );

  @override
  bool get enabled => !Platform.environment.containsKey('FLUTTER_TEST') && bannerAdUnitId != null;

  @override
  Future<bool> requestConsentInfoUpdate({required bool under14}) {
    final completer = Completer<bool>();
    try {
      gma.ConsentInformation.instance.requestConsentInfoUpdate(
        gma.ConsentRequestParameters(tagForUnderAgeOfConsent: under14 ? true : null),
        () {
          if (!completer.isCompleted) completer.complete(true);
        },
        (_) {
          if (!completer.isCompleted) completer.complete(false);
        },
      );
    } catch (_) {
      if (!completer.isCompleted) completer.complete(false);
    }
    return completer.future;
  }

  @override
  Future<void> loadAndShowConsentFormIfRequired() async {
    final completer = Completer<void>();
    try {
      await gma.ConsentForm.loadAndShowConsentFormIfRequired((_) {
        if (!completer.isCompleted) completer.complete();
      });
    } catch (_) {
      if (!completer.isCompleted) completer.complete();
    }
    return completer.future;
  }

  @override
  Future<bool> canRequestAds() async {
    try {
      return await gma.ConsentInformation.instance.canRequestAds();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> isPrivacyOptionsRequired() async {
    try {
      final status = await gma.ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
      return status == gma.PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> showPrivacyOptionsForm() async {
    final completer = Completer<void>();
    try {
      await gma.ConsentForm.showPrivacyOptionsForm((_) {
        if (!completer.isCompleted) completer.complete();
      });
    } catch (_) {
      if (!completer.isCompleted) completer.complete();
    }
    return completer.future;
  }

  @override
  Future<void> updateRequestConfiguration({required bool under14}) {
    // 20~30대 일기 앱(만 14세 이상 서비스, Play 대상 연령 18세 이상 예정):
    // 성인(MA) 광고를 제외합니다. 연령 설정은 14세 미만이라고 답한 기기에만 붙입니다.
    return gma.MobileAds.instance.updateRequestConfiguration(
      gma.RequestConfiguration(
        maxAdContentRating: gma.MaxAdContentRating.t,
        ageRestrictedTreatment: under14
            ? gma.AgeRestrictedTreatment.child
            : gma.AgeRestrictedTreatment.unspecified,
      ),
    );
  }

  @override
  Future<void> initialize() async {
    await gma.MobileAds.instance.initialize();
  }

  @override
  Future<bool> supportsInlineAdaptiveBanner() =>
      _inlineAdaptiveFuture ??= _readInlineAdaptiveSupport();

  Future<bool> _readInlineAdaptiveSupport() async {
    final platform = defaultTargetPlatform;
    if (kIsWeb || platform != TargetPlatform.android) {
      return supportsInlineAdaptiveForPlatform(web: kIsWeb, platform: platform);
    }
    try {
      final sdkInt = await _nativeChannel
          .invokeMethod<int>('sdkInt')
          .timeout(const Duration(seconds: 2));
      return supportsInlineAdaptiveForPlatform(
        web: kIsWeb,
        platform: platform,
        androidSdkInt: sdkInt,
      );
    } catch (_) {
      return false;
    }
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
    final unitId = bannerAdUnitId;
    if (unitId == null) {
      scheduleMicrotask(onFailed);
      return const _NoopBannerHandle();
    }
    final requestedSize = inlineAdaptive
        ? gma.AdSize.getInlineAdaptiveBannerAdSize(width, maxHeight)
        : gma.AdSize.banner;
    late final _AdMobBannerHandle handle;
    final banner = gma.BannerAd(
      adUnitId: unitId,
      size: requestedSize,
      request: under14 ? const gma.AdRequest(nonPersonalizedAds: true) : const gma.AdRequest(),
      listener: gma.BannerAdListener(
        onAdLoaded: (ad) async {
          final loaded = ad as gma.BannerAd;
          try {
            final platformSize = await loaded.getPlatformAdSize();
            if (handle.disposed) return;
            final w = platformSize?.width ?? requestedSize.width;
            final h = platformSize?.height ?? requestedSize.height;
            if (w <= 0 || h <= 0) {
              await handle.dispose();
              onFailed();
              return;
            }
            onLoaded(AdBannerSize(width: w, height: h));
          } catch (_) {
            await handle.dispose();
            onFailed();
          }
        },
        onAdFailedToLoad: (_, _) {
          unawaited(handle.dispose());
          onFailed();
        },
      ),
    );
    handle = _AdMobBannerHandle(banner);
    unawaited(
      banner.load().catchError((Object _) {
        unawaited(handle.dispose());
        onFailed();
      }),
    );
    return handle;
  }
}

class _AdMobBannerHandle implements AdBannerHandle {
  _AdMobBannerHandle(this._banner);

  final gma.BannerAd _banner;
  bool _disposed = false;

  bool get disposed => _disposed;

  @override
  Widget buildWidget() => gma.AdWidget(ad: _banner);

  @override
  Future<void> dispose() {
    if (_disposed) return Future.value();
    _disposed = true;
    return _banner.dispose().catchError((Object _) {});
  }
}

class _NoopBannerHandle implements AdBannerHandle {
  const _NoopBannerHandle();

  @override
  Widget buildWidget() => const SizedBox.shrink();

  @override
  Future<void> dispose() async {}
}
