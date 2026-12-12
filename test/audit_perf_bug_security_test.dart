import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/local_file_image.dart';
import 'package:fragrance_diary/core/open_link.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/remote_catalog_repository.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/features/history/diary_book.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/signature_watercolor_avatar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _customPerfume = Perfume(
  id: 'custom_combo_only',
  brand: 'Studio',
  brandKo: '스튜디오',
  name: 'Amber Mist',
  nameKo: '앰버 미스트',
  concentration: Concentration.edp,
  year: 2026,
  family: '앰버',
  top: ['베르가못'],
  middle: ['앰버'],
  base: ['머스크'],
  description: '테스트',
  color: Color(0xFFC89E72),
  isCustom: true,
);

void main() {
  group('보안 검증 (URL · 원격 API · 백업 · 파일 경로)', () {
    test('isSafeExternalUri는 HTTPS + 유효 호스트만 허용하고 위험 스킴·자격증명을 거부한다', () {
      expect(isSafeExternalUri(Uri.parse('https://fragrantica.com/perfume/a')), isTrue);
      expect(isSafeExternalUri(Uri.parse('http://fragrantica.com/perfume/a')), isFalse);
      expect(isSafeExternalUri(Uri.parse('javascript:alert(1)')), isFalse);
      expect(isSafeExternalUri(Uri.parse('tel:01012345678')), isFalse);
      expect(isSafeExternalUri(Uri.parse('file:///etc/passwd')), isFalse);
      expect(isSafeExternalUri(Uri.parse('https://user:pass@example.com/a')), isFalse);
      expect(isSafeExternalUri(Uri.parse('https:///no-host')), isFalse);
    });

    test('CatalogApiConfig.isRemoteEnabled는 HTTPS 호스트만 활성화한다', () {
      expect(const CatalogApiConfig(baseUrl: 'https://api.aromemo.example').isRemoteEnabled, isTrue);
      expect(const CatalogApiConfig(baseUrl: 'http://api.aromemo.example').isRemoteEnabled, isFalse);
      expect(const CatalogApiConfig(baseUrl: '').isRemoteEnabled, isFalse);
      expect(
        const CatalogApiConfig(baseUrl: 'https://u:p@api.aromemo.example').isRemoteEnabled,
        isFalse,
      );
    });

    test('localFileImage는 빈 경로와 상위 디렉토리 이탈(..)을 거부한다', () {
      expect(localFileImage(''), isNull);
      expect(localFileImage('   '), isNull);
      expect(localFileImage('../secret.png'), isNull);
      expect(localFileImage(r'photos\..\..\secret.png'), isNull);
      expect(localFileImage('/safe/photos/log_1.img'), isNotNull);
    });

    test('DiaryBackupData.parse와 SprayLog.fromJson은 비정상 에셋·과대 입력을 차단·정규화한다', () {
      final crafted = jsonEncode({
        'schema': DiaryBackupData.schemaTag,
        'version': 1,
        'logs': [
          {
            'id': 'log-1',
            'perfume_id': 'creed_aventus',
            'sprayed_at': '2026-12-01T10:00:00.000',
            'occasion': 'before_work',
            'points': {'wrist_l': 2},
            'tags': [for (var i = 0; i < 40; i++) 'tag$i'],
            'memo': '🌸' * 30,
            'photo_asset': '../../etc/passwd',
            'photo_base64': 'A' * (SprayLog.maxPhotoBase64Chars + 10),
          },
        ],
        'collection': ['creed_aventus'],
      });
      final parsed = DiaryBackupData.parse(crafted);
      expect(parsed.logs, hasLength(1));
      final log = parsed.logs.single;
      expect(log.photoAsset, isNull, reason: '허용 목록 밖 에셋 경로는 무시');
      expect(log.photoBase64, isNull, reason: '1MB 초과 base64는 무시');
      expect(log.tags, hasLength(SprayLog.maxTags));
      expect(log.memo!.runes.length, SprayLog.memoMaxLength);
      // UTF-16 서로게이트가 깨지지 않았는지 검증
      expect(() => utf8.encode(log.memo!), returnsNormally);

      final tooManyLogs = jsonEncode({
        'schema': DiaryBackupData.schemaTag,
        'version': 1,
        'logs': List.generate(DiaryBackupData.maxLogs + 1, (_) => const <String, Object>{}),
      });
      expect(() => DiaryBackupData.parse(tooManyLogs), throwsFormatException);
    });

    test('컬렉션을 한 번도 수정하지 않은 신규 사용자의 백업도 기본 5종을 보존한다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final backup = DiaryBackupData.fromPrefs(prefs);
      expect(backup.collection, CollectionController.defaults.toSet());
    });
  });

  group('날짜 · 유니코드 · 통계 · 커스텀 향수 버그 회귀', () {
    test('formatDayHeader는 달력 날짜 기준으로 오늘·어제를 정확히 판별한다', () {
      L.current = AppLang.ko;
      final now = DateTime(2026, 3, 29, 1, 30);
      expect(formatDayHeader(DateTime(2026, 3, 29, 23, 50), now), '오늘');
      expect(formatDayHeader(DateTime(2026, 3, 28, 22, 0), now), '어제');
    });

    test('keepWords와 LayeringCombo는 이모지 서로게이트 쌍을 깨뜨리지 않는다', () {
      const sample = '향기🌸테스트 🌿메모';
      final kept = keepWords(sample);
      expect(() => utf8.encode(kept), returnsNormally);
      expect(kept.contains('🌸'), isTrue);
      expect(kept.contains('🌿'), isTrue);

      final combo = LayeringCombo.fromJson({
        'id': 'c1',
        'name': '🌸' * 25,
        'perfume_ids': ['creed_aventus', 'tf_oud_wood'],
        'created_at': '2026-12-01T00:00:00.000',
      });
      expect(combo.name.runes.length, LayeringCombo.nameMaxLength);
      expect(() => utf8.encode(combo.name), returnsNormally);
    });

    test('computeScentStats는 향수별 분사 기록이 있을 때 0회 레이어링 향수를 건너뛴다', () {
      final log = SprayLog(
        id: 'l1',
        perfumeId: 'creed_aventus',
        layeredPerfumeIds: const ['tf_oud_wood'],
        perfumePoints: const {
          'creed_aventus': {BodyPart.wristL: 2},
          'tf_oud_wood': {},
        },
        sprayedAt: DateTime(2026, 12, 10, 9),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.wristL: 2},
      );
      const p1 = Perfume(
        id: 'creed_aventus',
        brand: 'Creed',
        brandKo: '크리드',
        name: 'Aventus',
        nameKo: '어벤투스',
        concentration: Concentration.edp,
        year: 2010,
        family: '프루티',
        top: ['파인애플'],
        middle: ['자작나무'],
        base: ['머스크'],
        description: 'p1',
        color: Color(0xFF444444),
      );
      const p2 = Perfume(
        id: 'tf_oud_wood',
        brand: 'Tom Ford',
        brandKo: '톰 포드',
        name: 'Oud Wood',
        nameKo: '오드 우드',
        concentration: Concentration.edp,
        year: 2007,
        family: '우디',
        top: ['카다몸'],
        middle: ['오드'],
        base: ['샌달우드'],
        description: 'p2',
        color: Color(0xFF553322),
      );
      final report = computeScentStats(
        logs: [log],
        catalogById: const {'creed_aventus': p1, 'tf_oud_wood': p2},
        ownedIds: const {'creed_aventus', 'tf_oud_wood'},
        range: StatsRange.allTime,
        now: DateTime(2026, 12, 11),
        todayWeather: WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 11)),
      );
      expect(report.topPerfumes.map((e) => e.perfume.id), ['creed_aventus']);
    });

    test('deleteCustomPerfume는 기록이 없어도 레이어링 조합이 참조 중이면 보관(archive)한다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);

      c.read(customPerfumesProvider.notifier).add(_customPerfume);
      c
          .read(layeringCombosProvider.notifier)
          .save(perfumeIds: const ['creed_aventus', 'custom_combo_only'], name: '테스트 조합');

      deleteCustomPerfume(c.read, _customPerfume);
      expect(c.read(customPerfumesProvider), isEmpty);
      expect(c.read(archivedPerfumesProvider).map((p) => p.id), contains('custom_combo_only'));
    });

    test('아바타 O(1) 조회 인덱스가 전체 목록과 일치한다', () {
      for (final s in SignatureWatercolorLayerSet.all) {
        expect(SignatureWatercolorLayerSet.byId(s.id), same(s));
      }
      for (final p in WcStylePreset.all) {
        expect(WcStylePreset.byId(p.id), same(p));
      }
      for (final h in [...WcHairstyle.all, ...WcHairstyle.forMale]) {
        expect(WcHairstyle.byId(h.id), isNotNull);
      }
    });
  });

  group('SQLite 저장소 안전성 · 폴백 흡수', () {
    late Directory tmp;

    setUp(() => tmp = Directory.systemTemp.createTempSync('aromemo_audit_store'));
    tearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('옮긴 뒤 폴백으로 저장된 커스텀 향수·조합·병설정·병사진도 함께 흡수한다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final dbFile = File('${tmp.path}/diary.sqlite');
      final photoDir = Directory('${tmp.path}/photos');

      // 1차 마이그레이션 완료
      final first = await DriftDiaryStore.open(
        db: DiaryDatabase(NativeDatabase(dbFile)),
        photoDir: photoDir,
        legacyPrefs: prefs,
      );
      await first.close();

      // SQLite 장애 폴백 시나리오: legacy PrefsDiaryStore에 커스텀 향수·조합·병설정·병사진 기록
      final legacy = PrefsDiaryStore(prefs);
      legacy
        ..writePerfumes(const [_customPerfume], archived: false)
        ..writeCombos([
          LayeringCombo(
            id: 'combo_late',
            name: '지각 조합',
            perfumeIds: const ['creed_aventus', 'custom_combo_only'],
            createdAt: DateTime(2026, 12, 10),
          ),
        ])
        ..writeBottleSettings({'custom_combo_only': const BottleSetting(ml: 30, startLevel: 0.5)})
        ..writePerfumePhotos({'custom_combo_only': 'ZmFrZV9waG90bw=='});

      // 다음 실행에서 전부 흡수하고 예전 키 정리
      final second = await DriftDiaryStore.open(
        db: DiaryDatabase(NativeDatabase(dbFile)),
        photoDir: photoDir,
        legacyPrefs: prefs,
      );
      addTearDown(second.close);

      expect(second.readPerfumes(archived: false).map((p) => p.id), contains('custom_combo_only'));
      expect(second.readCombos().map((c) => c.id), contains('combo_late'));
      expect(second.readBottleSettings()['custom_combo_only']?.ml, 30);
      expect(second.readPerfumePhotos()['custom_combo_only'], 'ZmFrZV9waG90bw==');
      expect(prefs.getKeys().where(PrefsDiaryStore.ownsKey), isEmpty);
    });

    test('DB에 경로 이탈 사진 파일명이 들어 있어도 폴더 밖 파일을 읽지 않는다', () async {
      final secret = File('${tmp.path}/secret.img')..writeAsStringSync('TOP_SECRET');
      expect(secret.existsSync(), isTrue);
      final dbFile = File('${tmp.path}/diary.sqlite');
      final photoDir = Directory('${tmp.path}/photos');
      final db = DiaryDatabase(NativeDatabase(dbFile));
      await db.into(db.logRows).insert(
            LogRowsCompanion.insert(
              id: 'evil',
              perfumeId: 'creed_aventus',
              sprayedAt: DateTime(2026, 12, 1).millisecondsSinceEpoch,
              body: jsonEncode(
                SprayLog(
                  id: 'evil',
                  perfumeId: 'creed_aventus',
                  sprayedAt: DateTime(2026, 12, 1),
                  occasion: Occasion.beforeWork,
                  points: const {BodyPart.wristL: 1},
                ).toJson(),
              ),
              photoFile: const Value('../secret.img'),
            ),
          );
      final store = await DriftDiaryStore.open(db: db, photoDir: photoDir);
      addTearDown(store.close);

      expect(store.readLogs().single.photoFile, isNull);
      final withData = await store.readLogsWithPhotoData();
      expect(withData.single.photoBase64, isNull);
    });
  });

  group('DiaryBook 애니메이션 중 항목 축소 안전성', () {
    testWidgets('페이지 넘김 도중 itemCount가 줄어들어도 RangeError 없이 안정적으로 끝난다', (tester) async {
      var count = 3;
      var index = 2;
      late StateSetter rebuild;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(AppPreset.floral),
          home: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Scaffold(
                body: SizedBox(
                  width: 360,
                  height: 520,
                  child: DiaryBook(
                    itemCount: count,
                    index: index,
                    onIndexChanged: (next) => index = next,
                    itemBuilder: (_, i) => Center(child: Text('page-$i')),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 오른쪽으로 드래그해 페이지 넘김 애니메이션 시작
      await tester.drag(find.byType(DiaryBook), const Offset(160, 0));
      await tester.pump(const Duration(milliseconds: 50));

      // 애니메이션 도중 기록이 1건으로 줄어든 상황을 모사
      rebuild(() {
        count = 1;
        index = 0;
      });
      await tester.pumpAndSettle();

      expect(find.text('page-0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
