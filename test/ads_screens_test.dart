import 'package:flutter/rendering.dart' show RenderSliver;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/ads/ads_service.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/ads_controller.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/ad_banner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_ads.dart';
import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

void main() {
  tearDown(() => L.current = AppLang.ko);

  const sizes = {
    'phone': Size(360, 740),
    'fold_cover': Size(372, 900),
    'fold_inner': Size(714, 832),
    'fold_ultra_inner': Size(757, 840),
    'fold_inner_landscape': Size(832, 714),
    'flip_main': Size(412, 1000),
    'flip_cover': Size(340, 330),
  };

  group('설정 화면 — 광고 개인정보 설정 버튼', () {
    Future<void> openSettings(
      WidgetTester tester, {
      required FakeAdsService ads,
      ProState pro = free,
      AppLang lang = AppLang.ko,
    }) async {
      L.current = lang;
      SharedPreferences.setMockInitialValues({
        AppLangController.storageKey: lang.name,
        AuthController.onboardingKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final auth = FakeAuthBackend();
      final billing = FakeBilling()..enabled = false;
      addTearDown(auth.close);
      addTearDown(billing.updates.close);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          billingServiceProvider.overrideWithValue(billing),
          proOverride(pro),
          adsEnabledProvider.overrideWithValue(true),
          adsServiceProvider.overrideWithValue(ads),
        ],
      );
      addTearDown(container.dispose);
      container.listen(adsProvider, (_, _) {});

      await tester.pumpWidget(
        UncontrolledProviderScope(
          key: UniqueKey(),
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.values.first),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showSettingsSheet(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }

    testWidgets('privacyOptionsRequired가 true이고 무료일 때만 버튼이 보이고 누르면 옵션 창을 연다', (tester) async {
      final ads = FakeAdsService()..privacyRequired = true;
      await openSettings(tester, ads: ads);

      final button = find.byKey(const ValueKey('settings_ad_privacy_options'));
      expect(button, findsOneWidget);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      expect(ads.privacyFormCalls, 1);
    });

    testWidgets('privacyOptionsRequired가 false이면 버튼이 보이지 않는다', (tester) async {
      final ads = FakeAdsService()..privacyRequired = false;
      await openSettings(tester, ads: ads);

      expect(find.byKey(const ValueKey('settings_ad_privacy_options')), findsNothing);
    });

    testWidgets('PRO 사용자는 privacyRequired가 true여도 버튼이 보이지 않고 SDK 호출 0회다', (tester) async {
      final ads = FakeAdsService()..privacyRequired = true;
      await openSettings(tester, ads: ads, pro: paid);

      expect(find.byKey(const ValueKey('settings_ad_privacy_options')), findsNothing);
      expect(ads.consentUpdateCalls, 0);
      expect(ads.initializeCalls, 0);
    });
  });

  group('7개 크기 × 3개 언어 — 광고 로드됨·빈 상태 넘침 및 번역 검증', () {
    for (final entry in sizes.entries) {
      for (final lang in AppLang.values) {
        for (final filled in [true, false]) {
          testWidgets(
            '${entry.key} ${lang.name} (${filled ? '광고 표시' : '광고 비움'}): 홈·카탈로그·향수 상세·설정 넘침 없음',
            (tester) async {
              L.current = lang;
              SharedPreferences.setMockInitialValues({
                AppLangController.storageKey: lang.name,
                AuthController.onboardingKey: true,
              });
              final prefs = await SharedPreferences.getInstance();
              await seedDiarySamplesOnce(prefs, now: DateTime.now());
              await tester.binding.setSurfaceSize(entry.value);
              addTearDown(() => tester.binding.setSurfaceSize(null));

              final auth = FakeAuthBackend();
              final billing = FakeBilling()..enabled = false;
              addTearDown(auth.close);
              addTearDown(billing.updates.close);

              final ads = FakeAdsService()
                ..privacyRequired = filled
                ..autoCompleteBanner = filled
                ..autoFailBanner = !filled
                ..autoBannerSize = AdBannerSize(
                  width: (entry.value.width - 40).floor(),
                  height: 60,
                );

              final container = ProviderContainer(
                overrides: [
                  sharedPreferencesProvider.overrideWithValue(prefs),
                  ...authTestOverrides(auth),
                  billingServiceProvider.overrideWithValue(billing),
                  weatherProvider.overrideWith(_StaticWeather.new),
                  adsEnabledProvider.overrideWithValue(true),
                  adsServiceProvider.overrideWithValue(ads),
                ],
              );
              addTearDown(container.dispose);

              await tester.pumpWidget(
                UncontrolledProviderScope(
                  key: UniqueKey(),
                  container: container,
                  child: const FragranceDiaryApp(),
                ),
              );

              Future<void> settle() async {
                for (var i = 0; i < 6; i++) {
                  await tester.pump(const Duration(milliseconds: 250));
                }
                expect(tester.takeException(), isNull);
              }

              Future<void> scrollToBottom(Finder scrollableFinder) async {
                final scrollableState = tester.state<ScrollableState>(scrollableFinder);
                final pos = scrollableState.position;
                pos.jumpTo(pos.maxScrollExtent);
                await settle();
                // AnimatedSize로 높이가 커진 뒤 한 번 더 끝으로 이동해 잘림/넘침 확인
                pos.jumpTo(pos.maxScrollExtent);
                await settle();
              }

              await settle();

              // 1. 홈(오늘) 하단 AdBanner까지 스크롤해 확인
              await scrollToBottom(
                find
                    .descendant(
                      of: find.byType(CustomScrollView).first,
                      matching: find.byType(Scrollable),
                    )
                    .first,
              );
              if (filled) {
                expect(find.byKey(const ValueKey('ad_banner_remove_ads')), findsWidgets);
                if (lang != AppLang.ko) {
                  final linkText = tester.widget<Text>(
                    find.descendant(
                      of: find.byKey(const ValueKey('ad_banner_remove_ads')).first,
                      matching: find.bySubtype<Text>(),
                    ),
                  );
                  expect(RegExp('[가-힣]').hasMatch(linkText.data ?? ''), isFalse);
                }
              } else {
                expect(find.byKey(const ValueKey('ad_banner_remove_ads')), findsNothing);
              }

              // 2. 카탈로그 탭 AdBanner까지 스크롤해 확인
              await tester.tap(find.text(tr('향수', 'Perfumes')).last, warnIfMissed: false);
              await settle();
              expect(find.byType(CatalogScreen), findsOneWidget);
              final catalogScroll = find
                  .descendant(of: find.byType(CatalogScreen), matching: find.byType(Scrollable))
                  .first;
              // 광고는 향수 3줄 뒤에 있으므로 그 자리까지 내려 확인합니다.
              final adSliver = find.descendant(
                of: find.byType(CatalogScreen),
                matching: find.byType(SliverAdBanner, skipOffstage: false),
                skipOffstage: false,
              );
              expect(adSliver, findsOneWidget);
              for (var i = 0; i < 2; i++) {
                final ro = tester.renderObject(
                  find.descendant(
                    of: adSliver,
                    matching: find.byType(SliverToBoxAdapter, skipOffstage: false),
                    skipOffstage: false,
                  ),
                ) as RenderSliver;
                tester
                    .state<ScrollableState>(catalogScroll)
                    .position
                    .jumpTo(ro.constraints.precedingScrollExtent - 120);
                await settle();
              }
              if (filled) {
                expect(
                  find.descendant(
                    of: find.byType(CatalogScreen),
                    matching: find.byKey(const ValueKey('ad_banner_remove_ads')),
                  ),
                  findsOneWidget,
                );
              }
              await scrollToBottom(catalogScroll);

              // 3. 향수 상세 화면 하단 AdBanner까지 스크롤해 확인
              final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
              nav.push(perfumeDetailRoute(sampleCatalog.first));
              await settle();
              await scrollToBottom(
                find
                    .descendant(
                      of: find.byType(PerfumeDetailScreen),
                      matching: find.byType(Scrollable),
                    )
                    .first,
              );
              if (filled) {
                expect(
                  find.descendant(
                    of: find.byType(PerfumeDetailScreen),
                    matching: find.byKey(const ValueKey('ad_banner_remove_ads')),
                  ),
                  findsOneWidget,
                );
              }
              await nav.maybePop();
              await settle();

              // 4. 설정 시트(개인정보 옵션 버튼 표시/숨김 확인 + 넘침 없음)
              showSettingsSheet(nav.context);
              await settle();
              final privacyBtn = find.byKey(const ValueKey('settings_ad_privacy_options'));
              expect(privacyBtn, filled ? findsOneWidget : findsNothing);
              if (filled) {
                await tester.ensureVisible(privacyBtn);
                await settle();
                if (lang != AppLang.ko) {
                  final label = tester.widget<Text>(
                    find.descendant(of: privacyBtn, matching: find.bySubtype<Text>()),
                  );
                  expect(RegExp('[가-힣]').hasMatch(label.data ?? ''), isFalse);
                }
              }

              await tester.pumpWidget(const SizedBox());
              await tester.pump(const Duration(seconds: 5));
            },
          );
        }
      }
    }
  });
}
