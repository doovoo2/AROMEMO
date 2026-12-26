import 'package:flutter/rendering.dart' show RenderSliver;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/ads/ads_service.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/tokens.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/state/ads_controller.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/ad_banner.dart';
import 'package:fragrance_diary/widgets/brand_disclaimer.dart';
import 'package:fragrance_diary/widgets/surface_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_ads.dart';
import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

const _sizes = {
  'phone': Size(360, 740),
  'fold_cover': Size(372, 900),
  'fold_inner': Size(714, 832),
  'fold_ultra_inner': Size(757, 840),
  'fold_inner_landscape': Size(832, 714),
  'flip_main': Size(412, 1000),
  'flip_cover': Size(340, 330),
};

void main() {
  tearDown(() => L.current = AppLang.ko);

  group('광고 자리 계산', () {
    test('첫 그룹이 길면 꽉 찬 3줄 뒤에 둔다', () {
      expect(catalogAdSlot([100], columns: 2, rows: 3), (group: 0, items: 6));
      expect(catalogAdSlot([100], columns: 4, rows: 3), (group: 0, items: 12));
    });

    test('짧은 그룹이 이어지면 줄 수를 더해 그룹 끝이나 다음 그룹 안에 둔다', () {
      // 3개(2줄) + 1줄
      expect(catalogAdSlot([3, 10], columns: 2, rows: 3), (group: 1, items: 2));
      // 정확히 3줄에서 그룹이 끝나면 그 뒤
      expect(catalogAdSlot([5, 10], columns: 2, rows: 3), (group: 0, items: 5));
    });

    test('뒤에 이어질 향수가 없으면 맨 끝(null)', () {
      expect(catalogAdSlot([], columns: 2, rows: 3), isNull);
      expect(catalogAdSlot([5], columns: 2, rows: 3), isNull);
      expect(catalogAdSlot([6], columns: 2, rows: 3), isNull);
      expect(catalogAdSlot([7], columns: 2, rows: 3), (group: 0, items: 6));
    });
  });

  Future<FakeAdsService> mount(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    bool listView = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      AuthController.onboardingKey: true,
      'catalog_list_view_v1': listView,
    });
    final prefs = await SharedPreferences.getInstance();
    // 열 수는 MediaQuery 폭으로 계산하므로 setSurfaceSize 대신 실제 화면 크기를 바꿉니다.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final auth = FakeAuthBackend();
    final billing = FakeBilling()..enabled = false;
    addTearDown(auth.close);
    addTearDown(billing.updates.close);
    final ads = FakeAdsService()
      ..autoCompleteBanner = true
      ..autoBannerSize = _adSize(size.width);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(auth),
        billingServiceProvider.overrideWithValue(billing),
        adsEnabledProvider.overrideWithValue(true),
        adsServiceProvider.overrideWithValue(ads),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: CatalogScreen())),
      ),
    );
    await _settle(tester);
    return ads;
  }

  for (final entry in _sizes.entries) {
    testWidgets('${entry.key}: 광고 앞 줄이 빈칸 없이 꽉 차고 두 번째 화면 안에서 광고가 보인다', (tester) async {
      await mount(tester, size: entry.value);
      final before = _adOffset(tester);
      _position(tester).jumpTo(before - entry.value.height * 0.6);
      await _settle(tester);
      expect(find.byKey(const ValueKey('ad_banner_remove_ads')), findsOneWidget);

      // 광고 바로 앞 그리드의 마지막 카드가 줄의 맨 오른쪽에 닿는다.
      final grid = find.byType(SliverGrid).first;
      final cards = find.descendant(of: grid, matching: find.byType(SurfaceCard));
      final columns = catalogColumns(entry.value.width);
      expect(tester.widget<SliverGrid>(grid).delegate.estimatedChildCount, columns * 3);
      final right = [
        for (final e in cards.evaluate()) tester.getRect(find.byWidget(e.widget)).right,
      ].reduce((a, b) => a > b ? a : b);
      expect(right, closeTo(entry.value.width - AppSpace.screen, 1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('목록 보기에서는 6줄 뒤에 둔다', (tester) async {
    await mount(tester, listView: true);
    final list = tester.widget<SliverList>(find.byType(SliverList).first);
    // separated는 항목 6개와 사이 간격 5개를 합쳐 11칸
    expect(list.delegate.estimatedChildCount, 11);
  });

  testWidgets('검색과 정렬로 자리가 옮겨져도 받은 광고를 그대로 쓰고, 결과가 적으면 맨 끝에 둔다', (tester) async {
    final ads = await mount(tester);
    _position(tester).jumpTo(_adOffset(tester) - 300);
    await _settle(tester);
    expect(ads.bannerRequests, hasLength(1));
    _position(tester).jumpTo(0);
    await _settle(tester);

    for (final query in ['블', '블루', '블루 드 샤', '없는향수이름', '']) {
      await tester.enterText(find.byType(TextField).first, query);
      await _settle(tester);
      expect(find.byType(SliverAdBanner, skipOffstage: false), findsOneWidget, reason: query);
    }
    await tester.enterText(find.byType(TextField).first, '없는향수이름');
    await _settle(tester);
    // 결과가 없으면 브랜드 안내 문구보다 아래(맨 끝)
    final disclaimer = find.byType(BrandDisclaimer, skipOffstage: false);
    expect(
      _adOffset(tester),
      greaterThan(_sliverOf(tester, disclaimer).constraints.precedingScrollExtent),
    );
    expect(ads.bannerRequests, hasLength(1));
    expect(ads.bannerRequests.single.handle.disposeCalls, 0);
    expect(tester.takeException(), isNull);
  });
}

AdBannerSize _adSize(double screen) =>
    AdBannerSize(width: (screen - AppSpace.screen * 2).floor(), height: 60);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first,
    )
    .position;

RenderSliver _sliverOf(WidgetTester tester, Finder child) => tester.renderObject(
  find.ancestor(of: child, matching: find.byType(SliverToBoxAdapter, skipOffstage: false)),
) as RenderSliver;

double _adOffset(WidgetTester tester) {
  final sliver = tester.renderObject(
    find.descendant(
      of: find.byType(SliverAdBanner, skipOffstage: false),
      matching: find.byType(SliverToBoxAdapter, skipOffstage: false),
      skipOffstage: false,
    ),
  ) as RenderSliver;
  return sliver.constraints.precedingScrollExtent;
}
