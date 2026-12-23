import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/spray_guide.dart';
import 'package:fragrance_diary/data/store/diary_store.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/screen_boot.dart';

/// 12-24 점검에서 찾은 세 가지: 새 병을 열어도 '다 썼어요'에서 벗어나지 못하던 남은 양,
/// '담배'의 '배'를 과일 배로 읽던 날씨 추천, 횟수가 그대로인데 '줄였어요'라고 하던 분사 가이드.
void main() {
  setUpAll(loadKoreanFont);
  tearDown(() => L.current = AppLang.ko);

  final aventus = perfumeById('creed_aventus')!;

  group('날씨 추천', () {
    String hotTag(String id) => recommendTop3ByWeather(
      [perfumeById(id)!],
      WeatherSnapshot(
        locationName: '서울',
        tempC: 30,
        humidity: 50,
        windKmh: 5,
        kind: WeatherKind.clear,
        isLiveLocation: true,
        fetchedAt: DateTime(2026, 7, 20, 14),
      ),
    ).single.tag;

    test('담배·여배우·배어나는·상인의 배는 과일 배가 아니라서 더운 날 상쾌한 향으로 고르지 않는다', () {
      for (final id in [
        'celine_nightclubbing',
        'eldo_jasmin_cigarette',
        'tamburins_brown',
        'buly_al_kassir',
        'amouage_journey_woman_edp',
        'calvin_klein_ck_one_shock_for_him_edt',
      ]) {
        expect(hotTag(id), isNot('청량 상쾌'), reason: id);
      }
    });

    test('배 노트가 있는 향수는 그대로 상쾌한 향이다', () {
      for (final id in [
        'jm_pear_freesia', // 서양배
        'bdk_bouquet_hongrie', // 배
        'gucci_flora_gardenia', // 배꽃
        'ariana_grande_ari_edp', // 아삭한 배
        'clean_reserve_radiant_nectar_edp', // 배 과즙
      ]) {
        expect(hotTag(id), '청량 상쾌', reason: id);
      }
    });
  });

  group('여름 분사 가이드', () {
    Perfume of(Concentration c, {bool citrus = false}) => sampleCatalog.firstWhere(
      (p) => p.concentration == c && p.family.contains('시트러스') == citrus,
    );
    final summer = DateTime(2026, 7, 1);

    test('이미 1회인 진한 향수에 줄였다고 하지 않는다', () {
      for (final c in [Concentration.extrait, Concentration.parfum]) {
        final guide = sprayGuideFor(of(c), summer);
        expect(guide.rangeLabel, '1회', reason: c.name);
        expect(guide.note, '여름엔 향이 크게 퍼지니 1회면 충분해요.', reason: c.name);
      }
      L.current = AppLang.en;
      expect(
        sprayGuideFor(of(Concentration.extrait), summer).note,
        'Scent spreads more in summer, so one spray is enough.',
      );
      L.current = AppLang.ja;
      expect(sprayGuideFor(of(Concentration.extrait), summer).note, '夏は香りが広がりやすいので、1回で十分です。');
    });

    test('실제로 줄어드는 농도는 줄였다고 하고, 말과 횟수가 맞는다', () {
      for (final c in [Concentration.edp, Concentration.edt, Concentration.edc]) {
        final spring = sprayGuideFor(of(c, citrus: c == Concentration.edc), DateTime(2026, 4, 1));
        final guide = sprayGuideFor(of(c, citrus: c == Concentration.edc), summer);
        expect((guide.min, guide.max), (spring.min - 1, spring.max - 1), reason: c.name);
        expect(guide.note, startsWith('여름엔 향이 크게 퍼져 1회 줄였어요.'), reason: c.name);
      }
    });
  });

  group('새 병', () {
    var seq = 0;
    SprayLog log(DateTime at, int sprays) => SprayLog(
      id: 'log-${seq++}',
      perfumeId: aventus.id,
      sprayedAt: at,
      occasion: Occasion.beforeWork,
      points: {BodyPart.neckL: sprays},
    );
    BottleSupply supply(ProviderContainer c) => c.read(bottleSupplyProvider(aventus.id));

    Future<void> scrollTo(WidgetTester tester, Finder item) async {
      await tester.scrollUntilVisible(item, 120, scrollable: find.byType(Scrollable).first);
      await settle(tester, 3);
    }

    test('연 때부터의 기록만 빼고, 속도는 지난 기록까지 본다', () {
      final now = DateTime(2026, 12, 24, 12);
      final opened = const BottleSetting(ml: 50, startLevel: 0.25).newBottle(now);
      expect((opened.ml, opened.startLevel, opened.openedAt), (50, 1.0, now));
      final logs = [
        log(now.subtract(const Duration(days: 20)), 600),
        log(now.subtract(const Duration(minutes: 1)), 7),
        log(now, 4),
        log(now.add(const Duration(hours: 2)), 5),
      ];
      final s = bottleSupplyFor(aventus.id, logs, opened, now.add(const Duration(hours: 3)));
      expect((s.used, s.remaining, s.logCount, s.openedAt), (9, 491, 4, now));
      expect(s.perDay, greaterThan(20));
      expect(s.runOutAt, isNotNull);
      // 용량·남은 양을 바꿔도 연 때는 남고, 처음 기록부터 세면 예전처럼 모두 셉니다.
      expect(opened.copyWith(ml: 100, startLevel: 0.5).openedAt, now);
      expect(bottleSupplyFor(aventus.id, logs, opened.countingAllLogs(), now).used, 616);
    });

    test('연 때가 저장되고, 예전 저장본·깨진 값·앞날의 시각은 모든 기록을 센다', () {
      final now = DateTime(2026, 12, 24, 12, 30);
      final opened = const BottleSetting(ml: 30).newBottle(now);
      expect(decodeBottleSettings(jsonEncode({'a': opened.toJson()})), {'a': opened});
      // 새 병을 연 적이 없으면 저장 모양이 예전과 같습니다.
      expect(const BottleSetting(ml: 30).toJson(), {'ml': 30, 'start': 1.0});
      for (final bad in [null, 3, '', '어제', <String, Object?>{}]) {
        final read = BottleSetting.fromJson({'ml': 30, 'start': 1.0, 'opened': bad});
        expect(read, const BottleSetting(ml: 30), reason: '$bad');
      }
      final ahead = const BottleSetting(ml: 30).newBottle(DateTime(2031));
      final s = bottleSupplyFor(aventus.id, [log(now, 5)], ahead, now);
      expect((s.used, s.openedAt), (5, null));
    });

    test('백업하고 되돌려도 연 때가 남는다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final opened = const BottleSetting(ml: 30).newBottle(DateTime(2026, 12, 24, 9, 5));
      PrefsDiaryStore(prefs).writeBottleSettings({aventus.id: opened});
      expect(PrefsDiaryStore(prefs).readBottleSettings(), {aventus.id: opened});
      final text = DiaryBackupData.fromPrefs(prefs).toJsonString();
      expect(DiaryBackupData.parse(text).bottleSettings, {aventus.id: opened});
    });

    testWidgets('아직 남은 병도 접힌 칸에서 새 병을 열고, 처음 기록부터 세기로 돌아간다', (tester) async {
      for (final (size, text) in const [(Size(320, 640), 1.0), (Size(320, 640), 1.6)]) {
        final c = await bootScreen(
          tester,
          PerfumeDetailScreen(perfume: aventus),
          size: size,
          text: text,
          lang: AppLang.en,
          collection: {aventus.id},
        );
        c
            .read(logsProvider.notifier)
            .add(log(DateTime.now().subtract(const Duration(days: 2)), 30));
        await settle(tester, 3);
        expect(supply(c).remaining, 970);
        expect(shownText('I opened a new bottle'), findsNothing);
        await scrollTo(tester, shownText('Change bottle size'));
        await tester.tap(shownText('Change bottle size'));
        await settle(tester, 4);
        await scrollTo(tester, shownText('I opened a new bottle'));
        await tester.tap(shownText('I opened a new bottle'));
        await settle(tester, 2);
        expect(supply(c).remaining, 1000);
        expect(shownText('since opening this bottle on'), findsOneWidget);
        await settle(tester, 28); // 알림이 저절로 사라질 때까지(큰 글자에서는 화면 위쪽을 덮음)
        await scrollTo(tester, shownText('Count from my first log'));
        await tester.tap(shownText('Count from my first log'));
        await settle(tester, 2);
        expect(supply(c).remaining, 970);
        // 되돌리면 새 병을 연 상태로 돌아갑니다.
        await tester.tap(shownText('Undo'));
        await settle(tester, 2);
        expect(supply(c).remaining, 1000);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      }
    });

    for (final (lang, open, undo, usedUp) in const [
      (AppLang.ko, '새 병 열었어요', '되돌리기', '기록상으로는 다 썼어요!'),
      (AppLang.en, 'I opened a new bottle', 'Undo', "it's used up!"),
      (AppLang.ja, '新しいボトルを開けました', '元に戻す', '記録上は使い切りました！'),
    ]) {
      testWidgets('다 쓴 병은 새 병을 열면 가득 찬 양부터 다시 세고, 되돌릴 수 있다(${lang.name})', (tester) async {
        final c = await bootScreen(
          tester,
          PerfumeDetailScreen(perfume: aventus),
          size: const Size(320, 700),
          lang: lang,
          collection: {aventus.id},
        );
        const before = BottleSetting(ml: 5, startLevel: 0.5);
        c.read(bottleSettingsProvider.notifier).set(aventus.id, before);
        c
            .read(logsProvider.notifier)
            .add(log(DateTime.now().subtract(const Duration(days: 3)), 30));
        await settle(tester, 3);
        expect(supply(c).remaining, 0);

        await scrollTo(tester, shownText(open));
        expect(shownText(usedUp), findsOneWidget);
        await tester.tap(shownText(open));
        await settle(tester, 2);
        // 용량은 그대로 두고, 새 병(가득 참)부터 셉니다. 지난 기록은 지우지 않습니다.
        expect(supply(c).total, 50);
        expect(supply(c).remaining, 50);
        expect(c.read(logsProvider), hasLength(1));
        expect(shownText(usedUp), findsNothing);

        c.read(logsProvider.notifier).add(log(DateTime.now(), 3));
        expect(supply(c).remaining, 47);

        await tester.tap(shownText(undo));
        await settle(tester, 2);
        expect(c.read(bottleSettingsProvider)[aventus.id], before);
        expect(supply(c).remaining, 0);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
    }
  });
}
