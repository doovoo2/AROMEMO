import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/record/ask_time_sheet.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/features/record/occasion_chip.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/record/when_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 12-28: 기록 창의 빠른 부위 단추, 지난 시각으로 남기기, 홈에서 열어도 나오는 반복 카드,
/// 화면 밖에 숨지 않는 시점, 검색칸의 지우기.
const _lazy = 'mm_lazy_sunday';
const _blanche = 'byredo_blanche';

Finder _type(String name) => find.byWidgetPredicate((w) => w.runtimeType.toString() == name);
Finder _preset(String name) => find.byKey(Key('spray_preset_$name'));

Map<BodyPart, int> _counts(WidgetTester tester) =>
    tester.widget<BodyMap>(find.byType(BodyMap, skipOffstage: false).last).counts;

SprayLog _log(String id, {Map<BodyPart, int> points = const {BodyPart.chest: 1}}) => SprayLog(
  id: 'log-$id',
  perfumeId: id,
  sprayedAt: DateTime.now().subtract(const Duration(hours: 5)),
  occasion: Occasion.beforeWork,
  points: points,
);

/// 저장할 수 있는 지금 날씨.
class _LiveWeather extends WeatherController {
  @override
  WeatherSnapshot build() {
    final now = WeatherSnapshot(
      locationName: 'Seoul',
      tempC: 21,
      humidity: 50,
      windKmh: 6,
      kind: WeatherKind.clear,
      isLiveLocation: true,
      fetchedAt: DateTime.now(),
    );
    WeatherController.latest = now;
    return now;
  }

  @override
  Future<void> ensureFresh() async {}
}

Future<ProviderContainer> _open(
  WidgetTester tester, {
  String? perfume = ownedPerfume,
  List<SprayLog> logs = const [],
  AppLang lang = AppLang.ko,
  Size size = const Size(390, 844),
  double text = 1,
  bool weather = false,
}) async {
  if (weather) addTearDown(() => WeatherController.latest = null);
  final c = await bootScreen(
    tester,
    recordOpener(perfume: perfume),
    collection: const {ownedPerfume, _lazy, _blanche},
    pro: free,
    lang: lang,
    size: size,
    text: text,
    weather: weather ? _LiveWeather.new : StaticWeather.new,
  );
  for (final log in logs) {
    c.read(logsProvider.notifier).add(log);
  }
  await openRecordSheet(tester);
  return c;
}

/// 제목의 시각을 눌러 [at]으로 바꿉니다.
Future<void> _changeTime(WidgetTester tester, DateTime at) async {
  await tester.tap(find.byKey(const Key('record_change_time')));
  await settle(tester, 4);
  final sheet = tester.widget<WhenSheet>(find.byType(WhenSheet));
  Navigator.of(tester.element(find.byType(WhenSheet)))
      .pop((at: at, occasion: sheet.value.occasion));
  await settle(tester, 4);
}

void main() {
  group('빠른 부위 단추', () {
    testWidgets('향수를 고른 흔한 폰에서 밀어 올리지 않아도 손목 2번을 남길 수 있다', (tester) async {
      for (final size in const [
        Size(375, 667),
        Size(360, 740),
        Size(360, 780),
        Size(390, 844),
        Size(411, 891),
        Size(440, 956),
      ]) {
        final c = await _open(tester, size: size);
        expect(_preset('wrists').hitTestable(), findsOneWidget, reason: '$size');
        await tester.tap(_preset('wrists'));
        await settle(tester, 2);
        expect(_counts(tester), {BodyPart.wristL: 1, BodyPart.wristR: 1}, reason: '$size');
        await tester.tap(find.text('저장 · 2회'));
        await settle(tester);
        expect(c.read(logsProvider).single.points, {BodyPart.wristL: 1, BodyPart.wristR: 1});
        await closeScreen(tester);
      }
    });

    testWidgets('누를 때마다 더해지고 되돌리기 한 번에 한 단추씩 빠진다. 향수는 나중에 골라도 된다', (tester) async {
      await _open(tester, perfume: null);
      await tester.tap(_preset('wrists'));
      await tester.pump();
      await tester.tap(_preset('neck'));
      await tester.pump();
      await tester.tap(_preset('clothes'));
      await settle(tester, 2);
      expect(_counts(tester).values.fold(0, (a, b) => a + b), 5);
      await tester.tap(find.byTooltip('되돌리기'));
      await settle(tester, 2);
      expect(_counts(tester), {
        BodyPart.wristL: 1,
        BodyPart.wristR: 1,
        BodyPart.neckL: 1,
        BodyPart.neckR: 1,
      });
      await tester.tap(_type('_PerfumePick').first);
      await settle(tester, 2);
      expect(shown('저장 · 4회'), findsOneWidget);
      await closeScreen(tester);
    });
  });

  group('지난 시각으로 남기기', () {
    testWidgets('어제 밤으로 바꾸면 그 시각·시점으로, 날씨 없이 남는다', (tester) async {
      final c = await _open(tester, weather: true);
      final now = DateTime.now();
      final at = DateTime(now.year, now.month, now.day - 1, 23, 10);
      await _changeTime(tester, at);
      expect(shownContaining('오후 11:10'), findsWidgets);
      expect(find.text('지난 시각이라 날씨 없이 저장돼요', skipOffstage: false), findsOneWidget);
      // 손대지 않은 시점은 새 시각에 맞춰지고, 고른 칩이 화면 안에 있습니다.
      final chip = find.byWidgetPredicate((w) => w is OccasionChip && w.selected);
      expect(tester.widget<OccasionChip>(chip).occasion, Occasion.bedtime);
      final rect = tester.getRect(chip);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(390));

      await tester.tap(_preset('wrists'));
      await settle(tester, 2);
      await tester.tap(find.text('저장 · 2회'));
      await settle(tester);
      final log = c.read(logsProvider).single;
      expect(log.sprayedAt, at);
      expect(log.occasion, Occasion.bedtime);
      expect(log.weatherKind, isNull);
      expect(log.weatherTempC, isNull);
      expect(log.weatherPlace, isNull);
      await closeScreen(tester);
    });

    testWidgets('한 시간이 지나지 않았거나 시각을 그대로 두면 지금 날씨가 남는다', (tester) async {
      for (final ago in [null, const Duration(minutes: 40)]) {
        final c = await _open(tester, weather: true);
        final at = DateTime.now().subtract(ago ?? Duration.zero);
        if (ago != null) await _changeTime(tester, at);
        await tester.tap(_preset('neck'));
        await settle(tester, 2);
        await tester.tap(find.text('저장 · 2회'));
        await settle(tester);
        final log = c.read(logsProvider).single;
        if (ago != null) expect(log.sprayedAt, at);
        expect(log.weatherTempC, 21);
        await closeScreen(tester);
      }
    });

    testWidgets('하루가 지난 샘플 기록은 묻는 시간을 고르는 창 없이 저장된다', (tester) async {
      final c = await _open(tester, perfume: _lazy);
      c
          .read(bottleSettingsProvider.notifier)
          .set(_lazy, const BottleSetting(kind: BottleKind.sample));
      final now = DateTime.now();
      await _changeTime(tester, DateTime(now.year, now.month, now.day - 2, 9));
      await tester.tap(_preset('neck'));
      await settle(tester, 2);
      await tester.tap(find.text('저장 · 2회'));
      await settle(tester);
      expect(find.byType(AskTimeSheet), findsNothing);
      expect(c.read(logsProvider), hasLength(1));
      await closeScreen(tester);
    });

    for (final lang in AppLang.values) {
      testWidgets('${lang.name}: 새 기록의 시각 창은 시점을 빼고, 작은 화면·큰 글자에서도 넘치지 않는다', (tester) async {
        for (final (size, text) in const [
          (Size(320, 568), 1.8),
          (Size(360, 740), 1.0),
          (Size(740, 360), 1.0),
        ]) {
          await _open(tester, lang: lang, size: size, text: text);
          final time = find.byKey(const Key('record_change_time'));
          await tester.ensureVisible(time);
          await tester.tap(time);
          await settle(tester, 4);
          expect(tester.takeException(), isNull, reason: '$size');
          expect(find.byType(WhenSheet), findsOneWidget);
          expect(
            find.descendant(of: find.byType(WhenSheet), matching: find.byType(OccasionChip)),
            findsNothing,
          );
          expect(find.text(pastWeatherNote(), skipOffstage: false), findsOneWidget);
          if (lang != AppLang.ko) expect(pastWeatherNote(), isNot(contains(RegExp('[가-힣]'))));
          await closeScreen(tester);
        }
      });
    }
  });

  testWidgets('홈에서 지난번 향수를 골라 둔 채 열면 빠른 단추로 지난번을 그대로 채운다', (tester) async {
    final last = _log(ownedPerfume, points: const {BodyPart.neckL: 2});
    await _open(tester, logs: [last]);
    // 카드 대신 단추 한 칸이라 몸 그림이 밀리지 않습니다.
    expect(_type('_RepeatCard'), findsNothing);
    final before = tester.getTopLeft(find.byType(BodyMap));
    await tester.tap(_preset('repeat'));
    await settle(tester, 3);
    expect(_counts(tester), {BodyPart.neckL: 2});
    expect(tester.getTopLeft(find.byType(BodyMap)), before);
    await tester.tap(find.byTooltip('되돌리기'));
    await settle(tester, 2);
    expect(_counts(tester), isEmpty);
    await closeScreen(tester);

    // 지난번과 다른 향수를 골랐거나 기록이 없으면 나오지 않습니다.
    await _open(tester, logs: [last], perfume: _lazy);
    expect(_preset('repeat'), findsNothing);
    expect(_preset('wrists'), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('기록할 향수를 고를 때는 줄 어디를 눌러도 고르고, 그냥 향수를 담을 때는 상세를 연다', (tester) async {
    final row = find.ancestor(of: shown('레이지 선데이 모닝'), matching: _type('_ResultRow'));
    Future<void> search(String query) async {
      await tester.enterText(find.byType(TextField), query);
      await settle(tester, 3);
    }

    final c = await bootScreen(tester, recordOpener(perfume: null), pro: free);
    await tester.tap(find.text('open'));
    await settle(tester, 4);
    expect(find.byType(AddPerfumeScreen), findsOneWidget);
    await search('레이지 선데이');
    // 단추가 아니라 병 그림 쪽을 누른다.
    await tester.tapAt(tester.getTopLeft(row.first) + const Offset(30, 30));
    await settle(tester);
    expect(find.byType(PerfumeDetailScreen), findsNothing);
    expect(find.text('어떻게 담을까요?'), findsOneWidget);
    expect(find.byType(RecordSheet), findsNothing);
    expect(c.read(collectionProvider), isEmpty);
    await tester.tap(find.text('본품'));
    await settle(tester);
    expect(find.byType(RecordSheet), findsOneWidget);
    expect(c.read(collectionProvider), {_lazy});
    await closeScreen(tester);

    await bootScreen(tester, const AddPerfumeScreen(), pro: free);
    await search('레이지 선데이');
    await tester.tapAt(tester.getTopLeft(row.first) + const Offset(30, 30));
    await settle(tester);
    expect(find.byType(PerfumeDetailScreen), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('향수 찾기 칸마다 ×를 누르면 적은 글자와 결과가 처음으로 돌아간다', (tester) async {
    Future<void> check(String where, Finder field) async {
      expect(find.byTooltip('지우기'), findsNothing, reason: where);
      await tester.enterText(field, 'zzqq없는향수');
      await settle(tester, 2);
      await tester.tap(find.byTooltip('지우기'));
      await settle(tester, 2);
      expect(tester.widget<TextField>(field).controller!.text, isEmpty, reason: where);
      expect(find.byTooltip('지우기'), findsNothing, reason: where);
    }

    await bootScreen(tester, const CatalogScreen(), collection: const {ownedPerfume}, pro: free);
    await check('향수 탭', find.byType(TextField));
    await closeScreen(tester);

    await bootScreen(tester, const AddPerfumeScreen(), pro: free);
    await check('향수 추가', find.byType(TextField));
    expect(find.textContaining('검색 결과'), findsNothing);
    await closeScreen(tester);

    await _open(tester);
    await tester.tap(find.text('찾기'));
    await settle(tester, 3);
    final inSheet = find.descendant(
      of: find.byType(RecordSheet),
      matching: find.byWidgetPredicate((w) => w is TextField && w.decoration?.prefixIcon != null),
    );
    await check('기록 창', inSheet.first);
    expect(_type('_PerfumePick'), findsWidgets);
    await closeScreen(tester);
  });
}
