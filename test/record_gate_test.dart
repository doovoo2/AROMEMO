import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/collection_toggle.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_billing.dart';

/// 무료 버전은 내 컬렉션에 담은 향수만 기록한다(12-16 확정).
class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

const _owned = 'creed_aventus';

void main() {
  late SharedPreferences prefs;
  final free4 = [
    for (final p in sampleCatalog)
      if (!_five.contains(p.id)) p,
  ].take(4).toList();
  final other = free4.first;
  final three = {for (final p in free4.skip(1)) p.id};

  void asSamples(ProviderContainer c, Iterable<String> ids) {
    for (final id in ids) {
      c.read(bottleSettingsProvider.notifier).set(id, const BottleSetting(kind: BottleKind.sample));
    }
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    prefs = await SharedPreferences.getInstance();
  });
  tearDown(() => L.current = AppLang.ko);

  ProviderContainer scope(Set<String> collection, {bool pro = false}) {
    prefs.setStringList(PrefsDiaryStore.collectionKey, collection.toList());
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        proOverride(pro ? paid : free),
        weatherProvider.overrideWith(_StaticWeather.new),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> pump(WidgetTester tester, ProviderContainer c, Widget home, {Size? size}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size ?? const Size(390, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.floral),
          builder: (_, child) => Material(type: MaterialType.transparency, child: child),
          home: home,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Widget opener(Perfume? p) => Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => showRecordSheet(context, initial: p),
        child: const Text('open'),
      ),
    ),
  );

  testWidgets('추천에서 바로 뿌리기: 담지 않은 향수는 먼저 담을지 묻고, 담으면 기록 시트가 열린다', (tester) async {
    final c = scope({_owned});
    await pump(tester, c, opener(other));
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('어떻게 담을까요?'), findsOneWidget);
    expect(find.text('무료 버전은 내 컬렉션에 담은 향수만 기록할 수 있어요.'), findsOneWidget);
    expect(find.byType(RecordSheet), findsNothing);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(c.read(collectionProvider), {_owned});
    expect(find.byType(RecordSheet), findsNothing);

    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.tap(find.text('본품'));
    await settle(tester);
    expect(c.read(collectionProvider), {_owned, other.id});
    expect(find.byType(RecordSheet), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('본품이 가득 차도 다시 담는 샘플은 샘플 칸으로 안내하고 기록한다', (tester) async {
    final c = scope(_five);
    c
        .read(bottleSettingsProvider.notifier)
        .set(other.id, const BottleSetting(kind: BottleKind.sample));
    await pump(tester, c, opener(other));
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('가득 참 · PRO'), findsOneWidget);
    await tester.tap(find.text('샘플'));
    await settle(tester);
    expect(c.read(collectionProvider), {..._five, other.id});
    expect(c.read(bottleSettingsProvider)[other.id]!.kind, BottleKind.sample);
    expect(find.byType(RecordSheet), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('본품만 가득 차면 샘플로 담을지 묻고, 고르면 샘플로 담아 기록한다', (tester) async {
    final c = scope(_five);
    await pump(tester, c, opener(other));
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('가득 참 · PRO'), findsOneWidget);
    expect(find.text('샘플'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(c.read(collectionProvider), _five);
    expect(find.byType(RecordSheet), findsNothing);

    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.tap(find.text('샘플'));
    await settle(tester);
    expect(c.read(collectionProvider), {..._five, other.id});
    expect(c.read(bottleSettingsProvider)[other.id]!.kind, BottleKind.sample);
    expect(find.byType(RecordSheet), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('샘플만 가득 차면 본품으로 담을지 묻는다', (tester) async {
    final c = scope({_owned, ...three});
    asSamples(c, [...three, other.id]);
    await pump(tester, c, opener(other));
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('가득 참 · PRO'), findsOneWidget);
    await tester.tap(find.text('본품'));
    await settle(tester);
    expect(c.read(collectionProvider), contains(other.id));
    expect(c.read(bottleSettingsProvider)[other.id]!.kind, BottleKind.full);
    expect(find.byType(RecordSheet), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('북마크와 상세의 담기 버튼도 PRO 창보다 먼저 샘플로 담을지 묻는다', (tester) async {
    for (final button in ['북마크', '큰 버튼']) {
      final c = scope(_five);
      await pump(
        tester,
        c,
        button == '북마크'
            ? Builder(
                builder: (context) => TextButton(
                  onPressed: () => toggleCollection(context, other),
                  child: const Text('open'),
                ),
              )
            : PerfumeDetailScreen(perfume: other),
      );
      await tester.tap(find.text(button == '북마크' ? 'open' : '컬렉션에 담기'));
      await settle(tester);
      expect(
        find.text(button == '북마크' ? '본품 5병이 다 찼어요' : '가득 참 · PRO'),
        findsOneWidget,
        reason: button,
      );
      expect(find.text(PaywallFeature.unlimitedCollection.headline), findsNothing);
      await tester.tap(find.text(button == '북마크' ? '샘플로 담기' : '샘플'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(c.read(collectionProvider), contains(other.id), reason: button);
      expect(c.read(bottleSettingsProvider)[other.id]!.kind, BottleKind.sample);
      expect(find.textContaining('샘플로 담았어요'), findsOneWidget, reason: button);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
      await prefs.clear(); // 샘플로 정한 설정이 다음 경우에 남지 않게
    }
  });

  testWidgets('향수 추가 화면에서도 묻고, PRO 알아보기를 누르면 PRO 창이 열린다', (tester) async {
    final c = scope(_five);
    await pump(tester, c, const AddPerfumeScreen());
    await tester.enterText(find.byType(TextField), '${other.brand} ${other.name}');
    await settle(tester);
    await tester.tap(find.text('담기').first);
    await settle(tester);
    expect(find.text('가득 참 · PRO'), findsOneWidget);
    await tester.tap(find.text('본품'));
    await settle(tester);
    expect(find.text(PaywallFeature.unlimitedCollection.headline), findsOneWidget);
    expect(c.read(collectionProvider), _five);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('본품과 샘플이 다 차면 기록 시트 대신 PRO를 안내하고, 하나를 빼면 다시 담을 수 있다', (tester) async {
    final c = scope({..._five, ...three});
    asSamples(c, three);
    await pump(tester, c, opener(other));
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('내 컬렉션이 가득 찼어요'), findsOneWidget);
    await tester.tap(find.text('PRO 알아보기'));
    await settle(tester);
    expect(find.text(PaywallFeature.unlimitedCollection.headline), findsOneWidget);
    expect(find.byType(RecordSheet), findsNothing);
    expect(c.read(collectionProvider), {..._five, ...three});

    await tester.pumpWidget(const SizedBox());
    c.read(collectionProvider.notifier).remove(_owned);
    await pump(tester, c, opener(other));
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('어떻게 담을까요?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('담은 향수와 PRO 사용자는 묻지 않고 바로 기록 시트를 연다', (tester) async {
    for (final (pro, id) in [(false, _owned), (true, other.id)]) {
      final c = scope({_owned}, pro: pro);
      await pump(tester, c, opener(sampleCatalog.firstWhere((p) => p.id == id)));
      await tester.tap(find.text('open'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(RecordSheet), findsOneWidget);
      expect(c.read(collectionProvider), {_owned});
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }
  });

  testWidgets('시트를 연 뒤 자격이 없어져도 저장 직전에 막고, 담으면 저장된다', (tester) async {
    final c = scope({_owned});
    final perfume = sampleCatalog.firstWhere((p) => p.id == _owned);
    await pump(tester, c, opener(perfume));
    await tester.tap(find.text('open'));
    await settle(tester);
    final clothes = find.text('옷');
    await tester.ensureVisible(clothes);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(clothes);
    await settle(tester);
    c.read(collectionProvider.notifier).remove(_owned);
    await tester.pump();
    await tester.tap(find.text('저장 · 1회'));
    await settle(tester);
    expect(c.read(logsProvider), isEmpty);
    expect(find.text('어떻게 담을까요?'), findsOneWidget);
    await tester.tap(find.text('본품'));
    await settle(tester);
    expect(c.read(logsProvider).single.perfumeId, _owned);

    // 컬렉션에서 빼도 지난 기록은 남는다.
    c.read(collectionProvider.notifier).remove(_owned);
    expect(c.read(logsProvider), hasLength(1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('홈의 뿌리기: 마지막 향수를 컬렉션에서 뺐으면 묻지 않고 빈 시트로 연다', (tester) async {
    final c = scope({_owned});
    c
        .read(logsProvider.notifier)
        .add(
          SprayLog(
            id: 'l',
            perfumeId: other.id,
            sprayedAt: DateTime.now(),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.neckL: 1},
          ),
        );
    await pump(tester, c, const HomeScreen());
    await tester.tap(find.text('지금 향수 뿌리기'));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.widget<RecordSheet>(find.byType(RecordSheet)).initial, isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  group('새 설치', () {
    test('빈 컬렉션으로 시작하고, 쓰던 기기는 그대로 둔다', () {
      final store = PrefsDiaryStore(prefs);
      CollectionController.startEmpty(store);
      expect(store.readCollection(), isEmpty);

      store.writeCollection({_owned});
      CollectionController.startEmpty(store);
      expect(store.readCollection(), {_owned});
    });

    test('기록이 있는 예전 기기와 일기를 열지 못한 실행은 건드리지 않는다', () async {
      final fallback = PrefsDiaryStore(prefs, isFallback: true);
      CollectionController.startEmpty(fallback);
      expect(fallback.readCollection(), isNull);

      final store = PrefsDiaryStore(prefs)
        ..writeLogs([
          SprayLog(
            id: 'l',
            perfumeId: _owned,
            sprayedAt: DateTime(2026, 12, 1),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.neckL: 1},
          ),
        ]);
      CollectionController.startEmpty(store);
      expect(store.readCollection(), isNull);
    });
  });

  for (final lang in AppLang.values) {
    testWidgets('${lang.name}: 안내 창과 빈 홈이 작은 화면·큰 글자에서 넘치지 않고 번역돼 있다', (tester) async {
      L.current = lang;
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      void check(String where) {
        expect(tester.takeException(), isNull, reason: where);
        if (lang == AppLang.ko) return;
        expect(
          find.descendant(
            of: find.byWidgetPredicate((w) => w is AlertDialog || w is BottomSheet),
            matching: find.byWidgetPredicate(
              (w) => w is Text && RegExp('[가-힣]').hasMatch(w.data ?? ''),
            ),
          ),
          findsNothing,
          reason: where,
        );
      }

      for (final size in const [Size(340, 330), Size(360, 740), Size(832, 714)]) {
        for (final (collection, samples) in [
          (<String>{}, <String>{}),
          (_five, <String>{}),
          ({_owned, ...three}, {...three, other.id}),
          ({..._five, ...three}, three),
        ]) {
          final c = scope(collection);
          asSamples(c, samples);
          await pump(tester, c, opener(other), size: size);
          await tester.tap(find.text('open'));
          await settle(tester);
          if (collection.length == 8) {
            expect(find.byType(AlertDialog), findsOneWidget);
          } else {
            expect(find.byType(BottomSheet), findsOneWidget);
            expect(
              find.text(tr('가득 참 · PRO', 'Limit reached · PRO', '上限 · PRO')),
              collection.isEmpty ? findsNothing : findsOneWidget,
            );
          }
          check('$size ${collection.length}');
          // 설정은 저장소에 남으므로 다음 경우를 위해 비웁니다.
          await prefs.clear();
          await tester.pumpWidget(const SizedBox());
        }
        if (size.height > 700) {
          await pump(tester, scope({}), const HomeScreen(), size: size);
          await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
          await settle(tester);
          check('홈 $size');
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  }
}

const _five = {
  _owned,
  'mfk_br540_extrait',
  'dior_miss_dior_parfum',
  'byredo_blanche',
  'tf_oud_wood',
};
