import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/links.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/perfume_metadata.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/data/weather_cities.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('글로벌 위치·도시 선택 & 레이어링 & 향기 통계', () {
    test('WeatherCityController가 수동 도시 선택과 GPS 자동(null) 복귀를 저장한다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);

      expect(c.read(weatherCityProvider), isNull); // 기본은 GPS 자동
      final paris = WeatherCity.byId('paris')!;
      c.read(weatherCityProvider.notifier).select(paris);
      expect(c.read(weatherCityProvider)?.id, 'paris');
      expect(prefs.getString('weather_city_v1'), 'paris');

      c.read(weatherCityProvider.notifier).select(null);
      expect(c.read(weatherCityProvider), isNull);
      expect(prefs.getString('weather_city_v1'), isNull);
    });

    test('SprayLog 레이어링(최대 2종)이 JSON과 백업에서 무손실 저장·복원된다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefsA = await SharedPreferences.getInstance();
      final cA = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefsA)],
      );
      addTearDown(cA.dispose);

      final log = SprayLog(
        id: 'layer-log-1',
        perfumeId: 'jm_wood_sage',
        layeredPerfumeIds: const ['lelabo_another13', 'byredo_blanche'],
        sprayedAt: DateTime(2026, 12, 5, 9, 15),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.neckL: 1, BodyPart.wristR: 1},
        tags: const ['상쾌함', '출근', '카페'],
        memo: '우드세이지 + 어나더13 꿀조합',
      );
      cA.read(logsProvider.notifier).add(log);

      // JSON 중복/자기 자신 필터링 검증
      final roundTrip = SprayLog.fromJson({
        ...log.toJson(),
        'layered_perfume_ids': [
          'jm_wood_sage',
          'lelabo_another13',
          'lelabo_another13',
          'byredo_blanche',
          'creed_aventus',
        ],
      });
      expect(roundTrip.layeredPerfumeIds, ['lelabo_another13', 'byredo_blanche']);
      expect(roundTrip.isLayered, isTrue);
      expect(roundTrip.allPerfumeIds, ['jm_wood_sage', 'lelabo_another13', 'byredo_blanche']);

      // 백업 복원까지 무손실 유지 검증
      final backupJson = DiaryBackupData.fromPrefs(prefsA).toJsonString();
      SharedPreferences.setMockInitialValues({});
      final prefsB = await SharedPreferences.getInstance();
      await DiaryBackupData.parse(backupJson).restoreToPrefs(prefsB);
      final cB = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefsB)],
      );
      addTearDown(cB.dispose);

      final restored = cB.read(logsProvider).first;
      expect(restored.layeredPerfumeIds, ['lelabo_another13', 'byredo_blanche']);
    });

    test('computeScentStats가 이번 달 KPI, 레이어링 포함 Top 5, 향조 DNA, 30일 미착향 향수를 정확히 계산한다', () {
      final now = DateTime(2026, 12, 5, 15, 0);
      final byId = {for (final p in sampleCatalog) p.id: p};
      final logs = [
        SprayLog(
          id: 's1',
          perfumeId: 'dior_miss_dior_parfum',
          layeredPerfumeIds: const ['byredo_blanche'],
          sprayedAt: DateTime(2026, 12, 5, 8, 30),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.neckL: 1, BodyPart.wristR: 2},
          tags: const ['설레임', '카페'],
        ),
        SprayLog(
          id: 's2',
          perfumeId: 'dior_miss_dior_parfum',
          sprayedAt: DateTime(2026, 12, 3, 18, 0),
          occasion: Occasion.beforeDate,
          points: const {BodyPart.neckR: 2},
          tags: const ['설레임', '레스토랑'],
        ),
        // 이전 달 기록 (이번 달 집계에서 제외되어야 함)
        SprayLog(
          id: 's3',
          perfumeId: 'creed_aventus',
          sprayedAt: DateTime(2026, 10, 15, 9, 0),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.chest: 2},
        ),
      ];

      final report = computeScentStats(
        logs: logs,
        catalogById: byId,
        ownedIds: const {'dior_miss_dior_parfum', 'byredo_blanche', 'creed_aventus', 'tf_oud_wood'},
        range: StatsRange.thisMonth,
        now: now,
      );

      expect(report.totalLogs, 2);
      expect(report.totalSprays, 5);
      expect(report.activeDays, 2);
      expect(report.layeredLogs, 1);
      expect(report.uniquePerfumes, 2); // miss dior + layered blanche
      expect(report.topPerfumes.first.perfume.id, 'dior_miss_dior_parfum');
      expect(report.topPerfumes.first.wearCount, 2);
      expect(report.familyDna, isNotEmpty);
      final shareSum = report.familyDna.fold<double>(0, (s, e) => s + e.share);
      expect(shareSum, closeTo(1.0, 0.01));
      expect(report.topMoodTags.first, '설레임');
      // creed_aventus(10월 착향)와 tf_oud_wood(미착향)는 최근 30일 쉬고 있는 보유 향수
      expect(report.neglectedOwned.map((p) => p.id), containsAll(['creed_aventus', 'tf_oud_wood']));
      expect(report.neglectedOwned.map((p) => p.id), isNot(contains('byredo_blanche')));
    });

    test('StatsRange 4개 탭과 1주일 일별 날씨·해시태그 요약을 정확히 계산한다', () {
      expect(StatsRange.values, [
        StatsRange.lastWeek,
        StatsRange.thisMonth,
        StatsRange.last3Months,
        StatsRange.allTime,
      ]);

      final now = DateTime(2026, 12, 5, 16, 0);
      final byId = {for (final p in sampleCatalog) p.id: p};
      final logWithWeather = SprayLog(
        id: 'w1',
        perfumeId: 'jm_wood_sage',
        sprayedAt: DateTime(2026, 12, 5, 9, 0),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.neckL: 2},
        tags: const ['상쾌함', '카페'],
        weatherKind: WeatherKind.rain.name,
        weatherTempC: 6.0,
      );
      // JSON 왕복 보존 검증
      final decoded = SprayLog.fromJson(logWithWeather.toJson());
      expect(decoded.weatherKind, 'rain');
      expect(decoded.weatherTempC, 6.0);

      final logs = [
        logWithWeather,
        SprayLog(
          id: 'w2',
          perfumeId: 'byredo_blanche',
          sprayedAt: DateTime(2026, 12, 1, 14, 0),
          occasion: Occasion.goingOut,
          points: const {BodyPart.wristR: 1},
          tags: const ['차분함', '전시회'],
        ),
        // 8일 전 기록은 1주일 집계에서 제외
        SprayLog(
          id: 'w3',
          perfumeId: 'creed_aventus',
          sprayedAt: DateTime(2026, 11, 27, 10, 0),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.chest: 2},
          tags: const ['자신감'],
        ),
      ];

      final weekly = computeScentStats(
        logs: logs,
        catalogById: byId,
        ownedIds: const {'jm_wood_sage'},
        range: StatsRange.lastWeek,
        now: now,
      );
      expect(weekly.totalLogs, 2);
      expect(weekly.weeklyDays.length, 2);
      expect(weekly.weeklyDays.first.date, DateTime(2026, 12, 5));
      expect(weekly.weeklyDays.first.weatherKind, WeatherKind.rain);
      expect(weekly.weeklyDays.first.tempC, 6.0);
      expect(weekly.weeklyDays.first.hashtags, ['상쾌함', '카페']);
      expect(weekly.weeklyDays.last.date, DateTime(2026, 12, 1));
      expect(weekly.weeklyDays.last.weatherKind, isNull, reason: '저장된 날씨가 없으면 지어내지 않는다');
      expect(weekly.weeklyDays.last.tempC, isNull);
      expect(weekly.weeklyDays.last.hashtags, ['차분함', '전시회']);
      expect(weekly.weeklyDays.first.perfumes.first.id, 'jm_wood_sage');
    });

    test('향수 공식 성별, Main Accords 텍스처 에셋, 외부 직링크, 47개 브랜드 공식 홈페이지가 모두 유효하다', () {
      final byId = {for (final p in sampleCatalog) p.id: p};
      expect(genderOfPerfume(byId['dior_miss_dior_parfum']!), PerfumeGender.women);
      expect(genderOfPerfume(byId['dior_sauvage_edt']!), PerfumeGender.man);
      expect(genderOfPerfume(byId['jm_wood_sage']!), PerfumeGender.unisex);

      final accords = mainAccordsFor(byId['tf_oud_wood']!);
      expect(accords.length, inInclusiveRange(3, 6));
      expect(accords.first.strength, 1.0);
      for (final a in accords) {
        expect(File(a.assetPath).existsSync(), isTrue, reason: 'Missing ${a.assetPath}');
      }

      // 외부 리뷰 링크는 구글 검색이 아니라 직접 사이트로 연결
      final reviews = ratingLinksFor(byId['dior_sauvage_edt']!);
      expect(reviews.any((l) => l.uri.host.contains('fragrantica.com')), isTrue);
      expect(reviews.any((l) => l.uri.host.contains('parfumo.com')), isTrue);
      expect(reviews.any((l) => l.uri.host.contains('google.com')), isFalse);

      // 카탈로그 모든 브랜드에 공식 홈페이지 링크 존재
      for (final p in sampleCatalog) {
        final site = officialWebsiteFor(p);
        expect(site, isNotNull, reason: 'Missing official site for brand ${p.brand}');
        expect(site!.uri.scheme, 'https');
      }
    });
  });
}
