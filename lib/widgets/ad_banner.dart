import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/ads/ad_config.dart';
import '../core/ads/ads_service.dart';
import '../core/i18n.dart';
import '../core/theme/tokens.dart';
import '../data/pro_membership.dart';
import '../state/ads_controller.dart';
import '../state/providers.dart';
import 'app_text.dart';
import 'paywall_sheet.dart';

/// 스크롤 화면에 넣는 배너 광고 자리.
///
/// 스크롤 영역은 화면 밖의 자리도 미리 배치하므로, 그대로 두면 아무도 보지 않는 광고까지 요청합니다.
/// 광고 자리가 화면 아래 [_ahead] 화면만큼 가까워졌을 때만 [AdBanner]를 만들고, 한 번 만든 뒤에는 유지합니다.
/// 향수 상세를 여러 개 열어 볼 때 광고(웹 화면)를 매번 받았다 버리지 않도록 가깝게 잡습니다(12-17 발열).
class SliverAdBanner extends StatefulWidget {
  const SliverAdBanner({super.key});

  @override
  State<SliverAdBanner> createState() => _SliverAdBannerState();
}

class _SliverAdBannerState extends State<SliverAdBanner> {
  static const _ahead = 0.25;

  ScrollPosition? _position;
  double _leading = double.infinity;
  double _viewport = 0;
  bool _near = false;

  bool get _reached {
    final position = _position;
    final pixels = position != null && position.hasPixels ? position.pixels : 0.0;
    return _leading - pixels < _viewport * (1 + _ahead);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = Scrollable.maybeOf(context)?.position;
    if (identical(next, _position)) return;
    _position?.removeListener(_onScroll);
    _position = next;
    if (!_near) _position?.addListener(_onScroll);
  }

  @override
  void dispose() {
    _position?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!mounted || _near || !_reached) return;
    setState(_markNear);
  }

  void _markNear() {
    _near = true;
    _position?.removeListener(_onScroll);
  }

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      // 검색·필터로 목록이 짧아지면 스크롤 없이도 가까워지므로 배치할 때마다 다시 확인합니다.
      _leading = constraints.precedingScrollExtent;
      _viewport = constraints.viewportMainAxisExtent;
      if (!_near && _reached) _markNear();
      return SliverToBoxAdapter(child: _near ? const AdBanner() : const SizedBox.shrink());
    },
  );
}

/// 무료 사용자에게만 노출되는 AdMob 배너 광고 위젯.
///
/// - PRO 사용자·동의 미완료·광고 비활성 환경에서는 `SizedBox.shrink()`만 반환하며
///   광고 SDK를 호출하지 않습니다.
/// - 광고를 받기 전이나 실패한 경우에는 높이 0으로 유지합니다(빈 상자 금지).
/// - Android 10(API 29) 이상은 인라인 적응형(최대 높이 100dp), 9 이하는 일반 320×50을 씁니다.
/// - 실패 시 같은 위젯 인스턴스에서 자동 재시도 루프를 돌지 않습니다.
class AdBanner extends ConsumerStatefulWidget {
  const AdBanner({super.key});

  @override
  ConsumerState<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends ConsumerState<AdBanner> {
  AdBannerHandle? _handle;
  AdBannerSize? _loadedSize;
  bool _attempted = false;
  bool _loadScheduled = false;
  int _requestToken = 0;

  /// 폴더블을 접어 화면이 좁아졌을 때 다시 받는 횟수(창 크기를 계속 바꿔도 요청이 쌓이지 않게 제한).
  static const _maxRefits = 3;
  int _refits = 0;

  @override
  void dispose() {
    _requestToken++;
    final handle = _handle;
    _handle = null;
    if (handle != null) unawaited(handle.dispose());
    super.dispose();
  }

  void _clearAd() {
    _requestToken++;
    _attempted = false;
    _loadScheduled = false;
    final old = _handle;
    _handle = null;
    if (old != null) unawaited(old.dispose());
    if (_loadedSize != null && mounted) {
      setState(() => _loadedSize = null);
    } else {
      _loadedSize = null;
    }
  }

  Future<void> _maybeLoad(double maxWidth) async {
    if (!mounted || _attempted) return;
    if (ref.read(isProProvider) || !ref.read(adsProvider).canShowAds) return;
    if (!maxWidth.isFinite || maxWidth <= 0) return;

    _attempted = true;
    final token = ++_requestToken;
    final service = ref.read(adsServiceProvider);

    bool inlineAdaptive;
    try {
      inlineAdaptive = await service.supportsInlineAdaptiveBanner();
    } catch (_) {
      inlineAdaptive = false;
    }
    if (!mounted || token != _requestToken) return;
    if (ref.read(isProProvider) || !ref.read(adsProvider).canShowAds) return;

    final int requestWidth;
    if (inlineAdaptive) {
      requestWidth = (maxWidth - AppSpace.screen * 2).floor();
      if (requestWidth <= 0) return;
    } else {
      // Android 9 이하 일반 배너(320×50)는 화면 폭이 320dp 미만이면 잘림 방지를 위해 로드하지 않습니다.
      if (maxWidth < 320) return;
      requestWidth = 320;
    }

    late final AdBannerHandle created;
    created = service.loadBanner(
      width: requestWidth,
      maxHeight: kInlineBannerMaxHeight,
      inlineAdaptive: inlineAdaptive,
      under14: ref.read(under14Provider),
      onLoaded: (size) {
        if (!mounted || token != _requestToken) {
          unawaited(created.dispose());
          return;
        }
        if (ref.read(isProProvider) || !ref.read(adsProvider).canShowAds) {
          _clearAd();
          return;
        }
        if (size.width <= 0 || size.height <= 0) {
          if (identical(_handle, created)) _handle = null;
          unawaited(created.dispose());
          return;
        }
        setState(() => _loadedSize = size);
      },
      onFailed: () {
        if (!mounted || token != _requestToken) return;
        if (identical(_handle, created)) _handle = null;
        unawaited(created.dispose());
        if (_loadedSize != null) {
          setState(() => _loadedSize = null);
        }
      },
    );

    if (!mounted || token != _requestToken) {
      unawaited(created.dispose());
      return;
    }
    _handle = created;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(isProProvider, (_, isPro) {
      if (isPro) _clearAd();
    });
    ref.listen<bool>(adsProvider.select((s) => s.canShowAds), (_, canShowAds) {
      if (!canShowAds) _clearAd();
    });

    final isPro = ref.watch(isProProvider);
    final canShowAds = ref.watch(adsProvider.select((s) => s.canShowAds));
    if (isPro || !canShowAds) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.56);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final loaded = _loadedSize;
        if (loaded != null && loaded.width > maxWidth && _refits < _maxRefits) {
          // 펼친 화면에 맞춰 받은 광고는 접은 화면에 들어가지 않으므로 버리고 새로 받습니다.
          _refits++;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && identical(_loadedSize, loaded)) _clearAd();
          });
        }
        if (!_attempted && !_loadScheduled && maxWidth > 0) {
          _loadScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _loadScheduled = false;
            if (!mounted) return;
            unawaited(_maybeLoad(maxWidth));
          });
        }

        final handle = _handle;
        final size = _loadedSize;
        final showContent =
            handle != null && size != null && size.width > 0 && size.width <= maxWidth;

        return AnimatedSize(
          duration: AppMotion.medium,
          curve: AppMotion.enter,
          alignment: Alignment.topCenter,
          child: showContent
              ? Padding(
                  // 광고 위아래 여백 12dp 이상(다른 버튼과 붙지 않게 해 실수 클릭 방지)
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: SizedBox(
                          width: size.width.toDouble(),
                          height: size.height.toDouble(),
                          child: KeyedSubtree(key: ObjectKey(handle), child: handle.buildWidget()),
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
                        child: TextButton(
                          key: const ValueKey('ad_banner_remove_ads'),
                          onPressed: () =>
                              showPaywallSheet(context, trigger: PaywallFeature.removeAds),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            tr('PRO로 광고 없애기', 'Remove ads with PRO', 'PROで広告を非表示にする'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(color: muted),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        );
      },
    );
  }
}
