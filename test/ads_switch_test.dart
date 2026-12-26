import 'dart:async';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/remote_settings.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/state/ads_controller.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/ad_banner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_ads.dart';
import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';
import 'support/record_harness.dart';

class _Flag extends Fake implements RemoteConfigValue {
  _Flag(this.value);
  final bool value;
  @override
  ValueSource get source => ValueSource.valueRemote;
  @override
  bool asBool() => value;
}

class _Config extends Fake implements FirebaseRemoteConfig {
  _Config(this.value, {this.offline = false, this.cached = false});
  final bool value;
  final bool offline;
  final bool cached;
  Map<String, dynamic>? defaults;
  @override
  Future<void> ensureInitialized() async {}
  @override
  Future<void> setConfigSettings(RemoteConfigSettings settings) async {}
  @override
  Future<void> setDefaults(Map<String, dynamic> values) async {
    defaults = values;
  }

  @override
  Future<bool> fetchAndActivate() async {
    if (offline) throw StateError('offline');
    return false;
  }

  @override
  DateTime get lastFetchTime => cached ? DateTime(2025) : DateTime.now();
  @override
  RemoteConfigValue getValue(String key) => _Flag(key == 'ads_enabled' && value);
}

void main() {
  test('원격 기본값은 false이고 이번 실행에 확인한 true만 허용한다', () async {
    for (final rc in [
      _Config(false),
      _Config(true, offline: true),
      _Config(true, cached: true),
      _Config(true),
    ]) {
      expect(
        await fetchAdsEnabled(connect: () async => rc, isSupported: () => true),
        rc.value && !rc.offline && !rc.cached,
      );
      expect(rc.defaults?['ads_enabled'], isFalse);
    }
  });

  for (final screen in [const HomeScreen(), PerfumeDetailScreen(perfume: sampleCatalog.first)]) {
    testWidgets('광고 꺼짐 · ${screen.runtimeType}에 배너 자리와 서비스 생성이 없다', (tester) async {
      final c = await bootScreen(
        tester,
        Scaffold(body: screen),
        pro: free,
        overrides: [
          remoteAdsEnabledProvider.overrideWith((_) async => false),
          adsServiceProvider.overrideWith((_) => fail('광고 서비스가 생성됨')),
        ],
      );
      c.listen(adsProvider, (_, _) {});
      await settle(tester);
      expect(c.read(adsProvider).canShowAds, isFalse);
      expect(find.byType(SliverAdBanner, skipOffstage: false), findsNothing);
      await closeScreen(tester);
    });
  }

  for (final mode in ['기본', '확인 중', '오프라인', 'false', 'true']) {
    testWidgets('광고 스위치 $mode · 동의·SDK·요청과 카탈로그 자리 확인', (tester) async {
      SharedPreferences.setMockInitialValues({AuthController.onboardingKey: true});
      final prefs = await SharedPreferences.getInstance();
      final auth = FakeAuthBackend();
      addTearDown(auth.close);
      final service = FakeAdsService()..autoCompleteBanner = true;
      final billing = FakeBilling()..enabled = false;
      addTearDown(billing.updates.close);
      final gate = Completer<bool>();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          proOverride(free),
          billingServiceProvider.overrideWithValue(billing),
          adsServiceProvider.overrideWithValue(service),
          if (mode != '기본')
            remoteAdsEnabledProvider.overrideWith((_) async {
              if (mode == '확인 중') return gate.future;
              return fetchAdsEnabled(
                connect: () async => _Config(mode != 'false', offline: mode == '오프라인'),
                isSupported: () => true,
              );
            }),
        ],
      );
      addTearDown(c.dispose);
      c.listen(adsProvider, (_, _) {});
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(home: Scaffold(body: CatalogScreen())),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      if (mode == 'true') {
        expect(service.initializeCalls, 1);
        expect(find.byType(SliverAdBanner, skipOffstage: false), findsOneWidget);
      } else {
        await c.read(adsProvider.notifier).showPrivacyOptionsForm();
        expect(c.read(adsProvider).canShowAds, isFalse);
        expect(service.callLog, isEmpty);
        expect(service.bannerRequests, isEmpty);
        expect(find.byType(SliverAdBanner, skipOffstage: false), findsNothing);
      }
      gate.complete(false);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
