import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/remote_settings.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_cities.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/app_toast.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 12-22 점검에서 나온 기록·홈·기록 탭 문제(D11, 12, 16~18, 22번)의 회귀 테스트.
final _clothes = find.byWidgetPredicate(
  (w) => w.runtimeType.toString() == '_ExtraCounter' && (w as dynamic).part == BodyPart.clothes,
);

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await settle(tester, 3);
  await tester.tap(f);
  await settle(tester, 4);
}

class _SlowKey implements WeatherKeySource {
  _SlowKey(this.key);

  final Future<String?> key;

  @override
  Future<String?> openWeatherKey() => key;
}

class _ResultWeather extends WeatherController {
  _ResultWeather(this.result, {required this.live});

  final bool? result;
  final bool live;

  @override
  WeatherSnapshot build() => WeatherSnapshot(
    // 실제 조회처럼 도시 이름은 이미 앱 언어로 들어옵니다.
    locationName: live ? tr('부산', 'Busan', '釜山') : tr('서울', 'Seoul', 'ソウル'),
    tempC: 6,
    humidity: 50,
    windKmh: 6,
    kind: WeatherKind.partlyCloudy,
    isLiveLocation: live,
    fetchedAt: DateTime(2026, 12, 5, 9),
  );

  @override
  Future<bool?> refresh() async => result;
}

/// [n]개의 서로 다른 조합을 저장해 둡니다. 가장 먼저 저장한 것의 이름이 '조합 0'입니다.
void _fillCombos(ProviderContainer c, int n, {Set<String> skip = const {}}) {
  final ids = [
    for (final p in sampleCatalog)
      if (!skip.contains(p.id)) p.id,
  ];
  for (var i = 0; i < n; i++) {
    c
        .read(layeringCombosProvider.notifier)
        .save(perfumeIds: [ids[i], ids[i + 1]], name: '조합 $i', now: DateTime(2026, 12, 1, 0, i));
  }
}

void main() {
  group('D11 조합 30개 한도', () {
    test('31번째 새 조합은 저장하지 않고, 있던 조합을 지우지 않는다', () async {
      final (c, _) = await comboContainer();
      _fillCombos(c, LayeringCombo.maxCount);
      final before = c.read(layeringCombosProvider);
      expect(before, hasLength(LayeringCombo.maxCount));

      final notifier = c.read(layeringCombosProvider.notifier);
      expect(
        notifier.save(perfumeIds: const ['byredo_blanche', ownedPerfume], name: '새 조합'),
        isNull,
      );
      expect(c.read(layeringCombosProvider), before);
      expect(before.last.name, '조합 0');

      // 같은 구성을 다시 저장하는 것은 막지 않습니다.
      final again = notifier.save(perfumeIds: before.last.perfumeIds, name: '새 이름');
      expect(again?.id, before.last.id);
      expect(c.read(layeringCombosProvider), hasLength(LayeringCombo.maxCount));
      expect(c.read(layeringCombosProvider).first.name, '새 이름');

      // 하나를 지우면 다시 저장됩니다.
      notifier.remove(before.first.id);
      expect(
        notifier.save(perfumeIds: const ['byredo_blanche', ownedPerfume], name: '새 조합'),
        isNotNull,
      );
      expect(c.read(layeringCombosProvider).map((e) => e.name), contains('조합 1'));
    });

    testWidgets('기록 시트에서 31번째를 저장하려 하면 알려 주고, 적던 기록은 그대로다', (tester) async {
      final c = await bootScreen(
        tester,
        recordOpener(),
        collection: {ownedPerfume, 'byredo_blanche'},
        pro: paid,
      );
      _fillCombos(c, LayeringCombo.maxCount, skip: {ownedPerfume, 'byredo_blanche'});
      final before = c.read(layeringCombosProvider);
      await openRecordSheet(tester);
      await _tap(tester, _clothes);
      await _tap(tester, find.text('레이어링 향수 추가'));
      await tester.tap(find.byType(ListTile).first);
      await settle(tester);
      await _tap(tester, _clothes);
      await settle(tester, 12);

      await _tap(tester, find.text('조합 저장'));
      expect(shown('조합은 30개까지 저장할 수 있어요. 하나를 지운 뒤 다시 저장해 주세요'), findsOneWidget);
      // 이름을 다 적은 뒤에 막지 않도록 이름 창을 열기 전에 알려 줍니다.
      expect(find.byType(AlertDialog), findsNothing);
      expect(c.read(layeringCombosProvider), before);
      expect(find.byType(RecordSheet), findsOneWidget);
      expect(shown('저장 · 총 2회'), findsOneWidget);
      await closeScreen(tester);
    });
  });

  group('16번 어색한 영어', () {
    SprayLog log(String id, int count, DateTime at) => SprayLog(
      id: id,
      perfumeId: ownedPerfume,
      sprayedAt: at,
      // 테스트 글꼴은 영어가 실제보다 두 배 가까이 넓어, 짧은 시점(Other)을 씁니다.
      occasion: Occasion.custom,
      points: {BodyPart.chest: count},
    );

    testWidgets('첫 화면: 기본 별명이면 My fragrant day, 직접 지은 별명이면 그대로', (tester) async {
      for (final (name, lang, text) in [
        (null, AppLang.en, 'My fragrant day'),
        ('Mina', AppLang.en, "Mina's fragrant day"),
        (null, AppLang.ko, '나의 향기로운 오늘'),
        (null, AppLang.ja, 'わたしの香る今日'),
      ]) {
        final c = await bootScreen(
          tester,
          const Scaffold(body: HomeScreen()),
          lang: lang,
          collection: {ownedPerfume},
          pro: paid,
        );
        if (name != null) c.read(avatarProvider.notifier).save(Avatar(nickname: name));
        await settle(tester, 3);
        expect(shown(text), findsOneWidget, reason: '$lang $name');
        await closeScreen(tester);
      }
    });

    testWidgets('화면 읽기로 장면을 읽을 때도 기본 별명을 어색하게 읽지 않는다', (tester) async {
      final handle = tester.ensureSemantics();
      for (final (avatar, start) in [
        (const Avatar(), 'Spraying perfume at '),
        (const Avatar(nickname: 'Juno'), 'Juno spraying perfume at '),
      ]) {
        await bootScreen(
          tester,
          Center(
            child: DiarySceneView(
              log: log('a', 1, DateTime(2026, 12, 5, 9)),
              avatar: avatar,
              perfumeColor: Colors.amber,
            ),
          ),
          lang: AppLang.en,
        );
        expect(semanticsNamed(tester, RegExp('^$start')), hasLength(1), reason: start);
        await closeScreen(tester);
      }
      handle.dispose();
    });

    testWidgets('첫 화면과 기록 카드: 1회는 spray, 여러 번은 sprays', (tester) async {
      for (final (count, unit, other) in [(1, 'spray', 'sprays'), (3, 'sprays', 'spray')]) {
        final c = await bootScreen(
          tester,
          const Scaffold(body: HomeScreen()),
          lang: AppLang.en,
          collection: {ownedPerfume},
          pro: paid,
          size: const Size(390, 2400),
        );
        c.read(logsProvider.notifier).add(log('a', count, DateTime.now()));
        await settle(tester, 8);
        // 오늘 동그라미와 오늘의 기록 카드 두 곳입니다.
        expect(shown(unit), findsNWidgets(2), reason: '$count');
        expect(shown(other), findsNothing, reason: '$count');
        await closeScreen(tester);
      }
    });

    testWidgets('기록 탭과 저장 버튼: 1 page, 1 spray', (tester) async {
      final c = await bootScreen(
        tester,
        const Scaffold(body: HistoryScreen()),
        lang: AppLang.en,
        collection: {ownedPerfume},
        pro: paid,
      );
      final now = DateTime.now();
      c.read(logsProvider.notifier).add(log('a', 1, now));
      await settle(tester, 6);
      expect(shown('1d · 1 page'), findsOneWidget);
      c.read(logsProvider.notifier).add(log('b', 1, now));
      await settle(tester, 6);
      expect(shown('1d · 2 pages'), findsOneWidget);
      await closeScreen(tester);

      await bootScreen(
        tester,
        recordOpener(),
        lang: AppLang.en,
        collection: {ownedPerfume},
        pro: paid,
      );
      await openRecordSheet(tester);
      await _tap(tester, _clothes);
      expect(shown('Save · 1 spray'), findsOneWidget);
      await _tap(tester, _clothes);
      expect(shown('Save · 2 sprays'), findsOneWidget);
      await closeScreen(tester);
    });
  });

  group('17번 조합 삭제 되돌리기', () {
    Future<ProviderContainer> bootWithCombos(WidgetTester tester) async {
      final c = await bootScreen(
        tester,
        recordOpener(perfume: null),
        collection: {ownedPerfume, 'byredo_blanche'},
        pro: paid,
      );
      c
          .read(layeringCombosProvider.notifier)
          .save(
            perfumeIds: const ['byredo_blanche', ownedPerfume],
            name: '둘째',
            now: DateTime(2026, 12, 1),
          );
      c
          .read(layeringCombosProvider.notifier)
          .save(
            perfumeIds: const [ownedPerfume, 'byredo_blanche'],
            name: '데이트',
            points: const {
              ownedPerfume: {BodyPart.neckL: 2},
              'byredo_blanche': {BodyPart.wristR: 1},
            },
            now: DateTime(2026, 12, 2),
          );
      c
          .read(layeringCombosProvider.notifier)
          .save(
            perfumeIds: const [ownedPerfume, 'mm_lazy_sunday'],
            name: '첫째',
            now: DateTime(2026, 12, 3),
          );
      await openRecordSheet(tester);
      return c;
    }

    Future<void> deleteCombo(WidgetTester tester, String name) async {
      await Scrollable.ensureVisible(tester.element(shown(name)), alignment: 0.5);
      await settle(tester, 3);
      await tester.longPress(shown(name));
      await settle(tester, 5);
      await tester.tap(find.text('조합 삭제'));
      await settle(tester, 3);
    }

    List<String> names(ProviderContainer c) => [
      for (final e in c.read(layeringCombosProvider)) e.name,
    ];

    testWidgets('지운 조합을 되돌리면 이름·부위·횟수·자리가 그대로 돌아온다', (tester) async {
      final c = await bootWithCombos(tester);
      final before = c.read(layeringCombosProvider);
      expect(names(c), ['첫째', '데이트', '둘째']);
      await deleteCombo(tester, '데이트');
      expect(names(c), ['첫째', '둘째']);
      expect(shown('‘데이트’ 조합을 지웠어요'), findsOneWidget);
      await tester.tap(find.text('되돌리기'));
      await settle(tester, 3);
      expect(names(c), ['첫째', '데이트', '둘째']);
      expect(c.read(layeringCombosProvider)[1].points, before[1].points);
      expect(c.read(layeringCombosProvider)[1].id, before[1].id);
      expect(find.text('되돌리기'), findsNothing, reason: '한 번 누르면 안내가 사라짐');
      await closeScreen(tester);
    });

    testWidgets('기록 시트를 닫은 뒤에도 되돌릴 수 있고, 그냥 두면 안내가 사라진다', (tester) async {
      final c = await bootWithCombos(tester);
      await deleteCombo(tester, '데이트');
      await tester.tap(find.byTooltip('닫기'));
      await settle(tester, 6);
      expect(find.byType(RecordSheet), findsNothing);
      await tester.tap(find.text('되돌리기'));
      await settle(tester, 3);
      expect(names(c), ['첫째', '데이트', '둘째']);

      await openRecordSheet(tester);
      await deleteCombo(tester, '데이트');
      await settle(tester, 30);
      expect(find.text('되돌리기'), findsNothing);
      expect(names(c), ['첫째', '둘째']);
      await closeScreen(tester);
    });

    test('같은 구성을 이미 다시 저장했거나 30개가 찼으면 되돌리지 않는다', () async {
      final (c, _) = await comboContainer();
      _fillCombos(c, LayeringCombo.maxCount);
      final n = c.read(layeringCombosProvider.notifier);
      final gone = c.read(layeringCombosProvider)[4];
      n.remove(gone.id);
      n.save(perfumeIds: gone.perfumeIds, name: '다시');
      expect(n.restore(gone, 4), isFalse);
      expect(c.read(layeringCombosProvider), hasLength(LayeringCombo.maxCount));

      final other = c.read(layeringCombosProvider)[9];
      n.remove(other.id);
      n.save(perfumeIds: const ['byredo_blanche', ownedPerfume], name: '새 조합');
      expect(n.restore(other, 9), isFalse);
      expect(c.read(layeringCombosProvider), hasLength(LayeringCombo.maxCount));

      n.remove(c.read(layeringCombosProvider).first.id);
      expect(n.restore(other, 99), isTrue, reason: '자리가 줄었어도 맨 뒤에 넣음');
      expect(c.read(layeringCombosProvider).last.id, other.id);
    });
  });

  group('18번 날씨 새로고침 안내', () {
    test('다른 조회에 밀리면 실패(false)가 아니라 null을 돌려준다', () async {
      SharedPreferences.setMockInitialValues({});
      final key = Completer<String?>();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
          weatherKeySourceProvider.overrideWithValue(_SlowKey(key.future)),
        ],
      );
      addTearDown(c.dispose);
      final controller = c.read(weatherProvider.notifier);
      final first = controller.refresh();
      final second = controller.refresh();
      key.complete(null);
      expect(await first, isNull);
      expect(await second, isFalse, reason: '키를 못 받은 진짜 실패');
    });

    test('조회하는 사이 도시를 바꾸면 그 조회는 실패로 알리지 않는다', () async {
      SharedPreferences.setMockInitialValues({});
      final key = Completer<String?>();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
          weatherKeySourceProvider.overrideWithValue(_SlowKey(key.future)),
        ],
      );
      addTearDown(c.dispose);
      final cities = c.read(weatherCityProvider.notifier)..select(WeatherCity.seoul);
      for (final changed in [false, true]) {
        final result = await HttpOverrides.runZoned(() {
          final result = c.read(weatherProvider.notifier).refresh();
          if (changed) cities.select(WeatherCity.byId('busan'));
          if (!key.isCompleted) key.complete('0' * 32);
          return result;
        }, createHttpClient: (_) => throw const SocketException('offline'));
        expect(result, changed ? isNull : isFalse);
      }
    });

    Future<void> tapRefresh(
      WidgetTester tester, {
      required bool? result,
      AppLang lang = AppLang.ko,
      bool live = true,
    }) async {
      await bootScreen(
        tester,
        const Scaffold(body: HomeScreen()),
        lang: lang,
        collection: {ownedPerfume},
        pro: paid,
        weather: () => _ResultWeather(result, live: live),
      );
      final button = find.byTooltip(tr('날씨 새로고침', 'Refresh weather', '天気を更新'));
      await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
      await settle(tester, 3);
      await tester.tap(button);
      await settle(tester, 3);
    }

    testWidgets('밀렸을 때는 안내가 없고, 성공·실패는 전처럼 알려 준다', (tester) async {
      await tapRefresh(tester, result: null);
      expect(find.byIcon(Icons.cloud_off_rounded), findsNothing);
      expect(shownContaining('새로 고쳤어요'), findsNothing);
      expect(shownContaining('받지 못했어요'), findsNothing);
      await closeScreen(tester);

      await tapRefresh(tester, result: false);
      expect(shown('날씨를 받지 못했어요 · 잠시 후 다시 눌러 주세요'), findsOneWidget);
      await closeScreen(tester);

      await tapRefresh(tester, result: true);
      expect(shown('부산 날씨로 새로 고쳤어요'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('위치를 몰라 서울로 받았으면 그렇다고 알려 주고, 도시 이름은 앱 언어로 나온다', (tester) async {
      for (final (lang, live, text) in [
        (AppLang.ko, false, '위치를 찾지 못해 서울 날씨로 새로 고쳤어요'),
        (AppLang.en, false, 'Location not found, so this is the weather for Seoul'),
        (AppLang.ja, false, '位置が分からないため、ソウルの天気に更新しました'),
        (AppLang.en, true, 'Weather updated for Busan'),
        (AppLang.ja, true, '釜山の天気に更新しました'),
      ]) {
        await tapRefresh(tester, result: true, lang: lang, live: live);
        expect(shown(text), findsOneWidget, reason: '$lang $live');
        await closeScreen(tester);
      }
    });
  });

  group('22번 같은 이름표 오류', () {
    testWidgets('"언제?"를 아주 빠르게 오가도 오류 없이 마지막 배경이 남는다', (tester) async {
      await bootScreen(
        tester,
        recordOpener(),
        collection: {ownedPerfume},
        pro: paid,
        size: const Size(412, 915),
      );
      await openRecordSheet(tester);
      Finder chip(Occasion o) => find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_OccasionChip' && (w as dynamic).occasion == o,
      );
      Future<void> pick(Occasion o, int ms) async {
        (tester.widget(chip(o)) as dynamic).onTap();
        await tester.pump();
        await tester.pump(Duration(milliseconds: ms));
      }

      Finder backdrops() =>
          find.descendant(of: find.byType(RecordSheet), matching: find.byType(SceneBackdrop));
      await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -200));
      await settle(tester, 3);
      await pick(Occasion.afterShower, 1200);
      await pick(Occasion.beforeWork, 90);
      await pick(Occasion.afterShower, 90);
      await pick(Occasion.goingOut, 16);
      expect(tester.takeException(), isNull);
      expect(backdrops().evaluate().length, greaterThan(1), reason: '바뀌는 중에는 겹쳐 흐려짐');
      await settle(tester, 6);
      expect(tester.takeException(), isNull);
      final now = tester.widget<SceneBackdrop>(backdrops());
      await pick(Occasion.goingOut, 1200);
      expect(tester.widget<SceneBackdrop>(backdrops()).spec.key, now.spec.key);
      await closeScreen(tester);
    });

    testWidgets('부위를 아주 빠르게 번갈아 누르고 빼도(부위 이름·저장 글자) 오류가 없다', (tester) async {
      await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: paid);
      await openRecordSheet(tester);
      BodyMap map() => tester.widget<BodyMap>(find.byType(BodyMap).last);
      for (final (part, add) in [
        (BodyPart.neckL, true),
        (BodyPart.neckR, true),
        (BodyPart.neckL, true),
        (BodyPart.chest, true),
        (BodyPart.neckL, false),
        (BodyPart.chest, true),
        (BodyPart.neckL, false),
      ]) {
        add ? map().onTapPart(part) : map().onLongPressPart(part);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull, reason: '$part $add');
      }
      await settle(tester, 4);
      expect(shown('저장 · 총 3회'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('기록 탭에서 날짜를 아주 빠르게 오가도 오류가 없다', (tester) async {
      final c = await bootScreen(
        tester,
        const Scaffold(body: HistoryScreen()),
        collection: {ownedPerfume, 'byredo_blanche', 'mm_lazy_sunday'},
        pro: paid,
      );
      // 같은 주의 세 날(월·화·수)에 향이 다른 기록을 둡니다.
      for (final (i, id) in [ownedPerfume, 'byredo_blanche', 'mm_lazy_sunday'].indexed) {
        c
            .read(logsProvider.notifier)
            .add(
              SprayLog(
                id: 'd$i',
                perfumeId: id,
                sprayedAt: DateTime(2026, 12, 14 + i, 9 + i * 5),
                occasion: Occasion.values[i * 2],
                points: const {BodyPart.chest: 2},
              ),
            );
      }
      await settle(tester, 6);
      final dots = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_DayDot');
      final phrases = <String?>{};
      for (final i in [0, 1, 0, 2, 0, 1]) {
        final dot = tester.widget(dots.at(i)) as dynamic;
        phrases.add((dot.phrase as dynamic)?.text as String?);
        dot.onTap();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.takeException(), isNull, reason: '$i');
      }
      expect(phrases, hasLength(3), reason: '세 날의 한 줄이 서로 달라야 확인이 됩니다');
      await closeScreen(tester);
    });
  });

  group('안내(토스트)', () {
    testWidgets('버튼이 없는 안내는 전처럼 뒤의 버튼을 가리지 않고 2.2초 뒤 사라진다', (tester) async {
      var pressed = 0;
      late BuildContext ctx;
      await bootScreen(
        tester,
        Builder(
          builder: (context) {
            ctx = context;
            return Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: 80,
                width: double.infinity,
                child: TextButton(onPressed: () => pressed++, child: const Text('뒤')),
              ),
            );
          },
        ),
      );
      showAppToast(ctx, '안내');
      await settle(tester, 3);
      await tester.tapAt(tester.getCenter(shown('안내')));
      await tester.pump();
      expect(pressed, 1);
      await settle(tester, 11);
      expect(shown('안내'), findsNothing);

      // 버튼이 있는 안내도 알약 바깥은 가리지 않습니다.
      var undone = 0;
      showAppToast(ctx, '지움', actionLabel: '되돌리기', onAction: () => undone++);
      await settle(tester, 12);
      await tester.tapAt(const Offset(30, 40));
      await tester.pump();
      expect(pressed, 2);
      await tester.tapAt(tester.getCenter(shown('지움')));
      await tester.pump();
      expect(pressed, 2);
      final button = tester.getSize(
        find.ancestor(of: find.text('되돌리기'), matching: find.byType(TextButton)),
      );
      expect(button.height, greaterThanOrEqualTo(44));
      await tester.tap(find.text('되돌리기'));
      await tester.tap(find.text('되돌리기'), warnIfMissed: false);
      await settle(tester, 3);
      expect(undone, 1);
      expect(shown('지움'), findsNothing);
      await closeScreen(tester);
    });
  });
}
