import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/auth_user.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

/// PRO가 끝나면 가장 최근에 담은 5개만 컬렉션에 남는다(12-17 확정).
class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

void main() {
  late SharedPreferences prefs;
  late FakeBilling billing;
  late FakeAuthBackend auth;
  final ids = [for (final p in sampleCatalog.take(8)) p.id];

  Future<void> flush() async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<ProviderContainer> start({bool settle = true}) async {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(auth),
        billingServiceProvider.overrideWithValue(billing),
        billingIdSourceProvider.overrideWithValue((_) async => 'am_${'a' * 32}'),
        weatherProvider.overrideWith(_StaticWeather.new),
      ],
    );
    addTearDown(c.dispose);
    c.listen(collectionLimitProvider, (_, _) {});
    if (settle) await flush();
    return c;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      AppLangController.storageKey: 'ko',
      AuthController.onboardingKey: true,
    });
    prefs = await SharedPreferences.getInstance();
    billing = FakeBilling()..current = paid;
    auth = FakeAuthBackend();
    addTearDown(auth.close);
    addTearDown(billing.updates.close);
  });
  tearDown(() => L.current = AppLang.ko);

  Future<void> sync(ProviderContainer c) async {
    await c.read(billingProvider.notifier).refresh();
    await flush();
  }

  test('구독이 끝나면 최근에 담은 5개만 남고 기록은 그대로이며, 다시 PRO가 되면 순서대로 돌아온다', () async {
    prefs.setStringList(PrefsDiaryStore.collectionKey, ids.take(7).toList());
    final c = await start();
    expect(c.read(isProProvider), isTrue);
    c.read(collectionProvider.notifier).add(ids[7]);
    c
        .read(logsProvider.notifier)
        .add(
          SprayLog(
            id: 'l',
            perfumeId: ids.first,
            sprayedAt: DateTime(2026, 12, 1),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.neckL: 1},
          ),
        );
    expect(c.read(collectionProvider), hasLength(8));

    billing.current = free;
    await sync(c);
    expect(c.read(collectionProvider).toList(), ids.sublist(3));
    expect(PrefsDiaryStore(prefs).readCollection(), ids.sublist(3).toSet());
    expect(c.read(releasedNoticeProvider), 3);
    expect(c.read(logsProvider).single.perfumeId, ids.first);

    // 무료로 쓰는 동안 하나를 바꿔 담은 뒤 다시 구독한다.
    c.read(collectionProvider.notifier).remove(ids[3]);
    c.read(collectionProvider.notifier).add(ids[1]);
    billing.current = paid;
    await sync(c);
    expect(c.read(collectionProvider).toList(), [ids[0], ids[2], ...ids.sublist(4), ids[1]]);
    expect(CollectionController.releasedOf(prefs), isEmpty);
    expect(c.read(releasedNoticeProvider), 0);
  });

  test('본품 없이 샘플만 4~5개여도 최근에 담은 샘플 3개만 남고, 다시 PRO가 되면 돌아온다', () async {
    prefs.setStringList(PrefsDiaryStore.collectionKey, const []);
    final c = await start();
    final collection = c.read(collectionProvider.notifier);
    collection.addAll({for (final id in ids.take(5)) id: BottleKind.sample});
    billing.current = free;
    await sync(c);
    expect(c.read(collectionProvider).toList(), ids.sublist(2, 5));
    expect(c.read(releasedNoticeProvider), 2);

    billing.current = paid;
    await sync(c);
    expect(c.read(collectionProvider).toList(), ids.sublist(0, 5));
  });

  test('5개 이하인 무료 사용자의 컬렉션은 건드리지 않는다', () async {
    billing.current = free;
    prefs.setStringList(PrefsDiaryStore.collectionKey, ids.take(5).toList());
    final c = await start();
    await sync(c);
    expect(c.read(collectionProvider).toList(), ids.take(5));
    expect(c.read(releasedNoticeProvider), 0);
  });

  test('오프라인이거나 만료 시각만 지났을 때는 풀지 않고, 스토어가 무료라고 확인한 뒤에만 푼다', () async {
    prefs.setStringList(PrefsDiaryStore.collectionKey, ids);
    billing.current = ProState(
      active: true,
      productId: 'aromemo_pro:monthly-autorenewing',
      expiresAt: DateTime.now().add(const Duration(milliseconds: 250)),
      // 갱신 예정이면 한 시간은 PRO로 남는다(billing_renewal_test.dart).
      willRenew: false,
      source: ProSource.store,
    );
    final c = await start();
    expect(c.read(isProProvider), isTrue);
    billing.offline = true;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await flush();
    expect(c.read(isProProvider), isFalse);
    expect(c.read(collectionProvider), hasLength(8));

    billing
      ..offline = false
      ..current = free;
    await sync(c);
    expect(c.read(collectionProvider), hasLength(5));
  });

  test('PRO 사용자가 로그아웃했다가 다시 로그인해도 컬렉션을 잃지 않는다', () async {
    auth = FakeAuthBackend(
      current: const AuthAccount(uid: 'kakao:1', provider: SocialProvider.kakao),
    );
    addTearDown(auth.close);
    prefs.setStringList(PrefsDiaryStore.collectionKey, ids);
    final c = await start();
    expect(c.read(isProProvider), isTrue);
    auth.emit(null);
    await sync(c);
    expect(c.read(collectionProvider), hasLength(5));

    auth.emit(const AuthAccount(uid: 'kakao:1', provider: SocialProvider.kakao));
    await flush();
    billing.current = paid;
    await sync(c);
    expect(c.read(collectionProvider).toList(), ids);
  });

  test('무료일 때 만든 백업에도 풀린 향수가 들어 있고, 직접 지운 향수는 돌아오지 않는다', () async {
    billing.current = free;
    prefs.setStringList(PrefsDiaryStore.collectionKey, ids);
    final c = await start();
    await flush();
    expect(c.read(collectionProvider), hasLength(5));
    final store = c.read(diaryStoreProvider);
    expect((await DiaryBackupData.fromStore(store, prefs)).collection.toList(), ids);

    c.read(collectionProvider.notifier).remove(ids.first);
    await flush();
    expect(CollectionController.releasedOf(prefs), [ids[1], ids[2]]);
  });

  for (final lang in AppLang.values) {
    testWidgets('${lang.name}: 풀린 뒤 안내가 보이고, 확인을 누르면 앱을 다시 켜도 나오지 않는다', (tester) async {
      await prefs.setString(AppLangController.storageKey, lang.name);
      L.current = lang;
      billing.current = free;
      prefs.setStringList(PrefsDiaryStore.collectionKey, ids);
      for (final size in const [Size(340, 330), Size(360, 740)]) {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = size;
        addTearDown(tester.view.reset);
        await prefs.setStringList(PrefsDiaryStore.collectionKey, ids);
        final c = await start(settle: false);
        Future<void> pump(ProviderContainer c) async {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: c,
              child: MaterialApp(
                theme: AppTheme.light(AppPreset.floral),
                builder: (_, child) => Material(type: MaterialType.transparency, child: child),
                home: const AppShell(),
              ),
            ),
          );
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 250));
          }
        }

        await pump(c);
        final notice = find.textContaining(switch (lang) {
          AppLang.ko => '풀린 3개는',
          AppLang.en => 'The other 3 come back',
          AppLang.ja => '外れた3本は',
        });
        expect(notice, findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(tr('확인', 'OK', 'OK')));
        await tester.pump();
        expect(notice, findsNothing);
        await tester.pumpWidget(const SizedBox());

        final again = await start(settle: false);
        await pump(again);
        expect(notice, findsNothing);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      }
    });
  }
}
