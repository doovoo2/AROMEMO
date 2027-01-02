import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/character_letters.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/state/next_wish_provider.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('DiaryBackupData (JSON 백업 · 복원)', () {
    test('다음 달 쪽지를 검증해 복원하고 값이 없는 백업은 기기의 쪽지를 남긴다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      const key = NextWishController.storageKey;
      final old = DiaryBackupData.fromPrefs(prefs).toJsonString();
      final editor = c.read(nextWishProvider.notifier);
      expect(await editor.put(1, '힐링'), isTrue);
      expect(await editor.put(2, kWishNew), isTrue);
      final raw = DiaryBackupData.fromPrefs(prefs).toJsonString();
      expect(jsonDecode(raw)['version'], 1);
      final backup = DiaryBackupData.parse(raw);
      expect(jsonDecode(backup.extras[key]!), {'1': '힐링', '2': kWishNew});
      await editor.put(1, null);
      await editor.put(2, null);
      expect(prefs.containsKey(key), isFalse);
      await restoreDiary(c, backup);
      expect(c.read(nextWishProvider), {1: '힐링', 2: kWishNew});
      await restoreDiary(c, DiaryBackupData.parse(old));
      expect(c.read(nextWishProvider), {1: '힐링', 2: kWishNew});
      for (final broken in ['{', '[]', '{}', '{"0":"힐링","2":"?"}', ' ' * 8001]) {
        backup.extras[key] = broken;
        expect(backup.settings.containsKey(key), isFalse);
        await restoreDiary(c, DiaryBackupData.parse(backup.toJsonString()));
        expect(c.read(nextWishProvider), {1: '힐링', 2: kWishNew});
      }
      backup.extras[key] = '{"0":"힐링","2":"?","3":"행복함","4":4}';
      await restoreDiary(c, DiaryBackupData.parse(backup.toJsonString()));
      expect(c.read(nextWishProvider), {3: '행복함'});
      expect(jsonDecode(prefs.getString(key)!), {'3': '행복함'});
    });

    test('기록·첨부사진·컬렉션·병설정·직접등록향수·아바타·테마를 무손실로 내보내고 복원한다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefsA = await SharedPreferences.getInstance();
      final cA = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefsA)],
      );
      addTearDown(cA.dispose);

      // 1) 원본 기기 데이터 구성
      CollectionController.startEmpty(cA.read(diaryStoreProvider));
      const custom = Perfume(
        id: 'custom_test_1',
        brand: 'Atelier Test',
        brandKo: '아뜰리에 테스트',
        name: 'Morning Dew',
        nameKo: '모닝 듀',
        concentration: Concentration.edp,
        year: 2026,
        family: '플로럴 머스크',
        top: ['베르가못'],
        middle: ['자스민'],
        base: ['머스크'],
        color: Color(0xFF9C72D6),
        description: '테스트 커스텀 향수',
        isCustom: true,
      );
      cA.read(customPerfumesProvider.notifier).add(custom);
      cA.read(collectionProvider.notifier).add('custom_test_1');
      cA
          .read(bottleSettingsProvider.notifier)
          .set('custom_test_1', const BottleSetting(ml: 50, startLevel: 0.75));
      cA.read(perfumePhotosProvider.notifier).set('custom_test_1', 'ZmFrZV9ib3R0bGVfcGhvdG8=');
      cA
          .read(avatarProvider.notifier)
          .save(
            const Avatar(
              nickname: '테스터',
              lookId: 'male_cas_cargo',
              hairId: 'high_ponytail',
              topColor: 5,
              bottomColor: 7,
            ),
          );
      cA.read(appPresetProvider.notifier).select(AppPreset.woody);
      cA
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'log-backup-1',
              perfumeId: 'custom_test_1',
              sprayedAt: DateTime(2026, 12, 5, 10, 30),
              occasion: Occasion.beforeWork,
              points: const {BodyPart.neckL: 1, BodyPart.wristR: 2},
              tags: const ['설레임', '한강·야경'],
              memo: '백업 테스트 기록',
              photoBase64: 'ZmFrZV9sb2dfcGhvdG8=',
              avatar: const Avatar(nickname: '그날'),
            ),
          );

      final jsonStr = DiaryBackupData.fromPrefs(prefsA).toJsonString();

      // 2) 새 기기(빈 SharedPreferences)로 복원
      SharedPreferences.setMockInitialValues({});
      final prefsB = await SharedPreferences.getInstance();
      final parsed = DiaryBackupData.parse(jsonStr);
      await parsed.restoreToPrefs(prefsB);

      final cB = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefsB)],
      );
      addTearDown(cB.dispose);

      final logsB = cB.read(logsProvider);
      expect(logsB, hasLength(1));
      expect(logsB.first.id, 'log-backup-1');
      expect(logsB.first.memo, '백업 테스트 기록');
      expect(logsB.first.photoBase64, 'ZmFrZV9sb2dfcGhvdG8=');
      expect(logsB.first.avatar, const Avatar(nickname: '그날'));
      expect(cB.read(collectionProvider), contains('custom_test_1'));
      expect(cB.read(bottleSettingsProvider)['custom_test_1']?.ml, 50);
      expect(cB.read(bottleSettingsProvider)['custom_test_1']?.startLevel, 0.75);
      expect(cB.read(customPerfumesProvider).map((p) => p.id), contains('custom_test_1'));
      expect(cB.read(perfumePhotosProvider)['custom_test_1'], 'ZmFrZV9ib3R0bGVfcGhvdG8=');
      expect(cB.read(avatarProvider)?.nickname, '테스터');
      expect(cB.read(avatarProvider)?.lookId, 'male_cas_cargo');
      expect(cB.read(appPresetProvider), AppPreset.woody);
    });

    test('1MB를 넘는 기록·병 사진은 복원을 막지 않고 제외 수를 센다', () {
      final oversized = base64Encode(Uint8List(SprayLog.maxPhotoBytes + 1));
      final log = SprayLog(
        id: 'too-large',
        perfumeId: 'creed_aventus',
        sprayedAt: DateTime(2026, 12, 12),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.neckL: 1},
        tags: const [],
        memo: null,
        photoBase64: oversized,
      );
      final data = <String, Object?>{
        'schema': DiaryBackupData.schemaTag,
        'version': DiaryBackupData.currentVersion,
        'exported_at': DateTime(2026, 12, 12).toIso8601String(),
        'logs': [log.toJson()],
        'collection': <String>[],
        'bottle_settings': <String, Object?>{},
        'custom_perfumes': <Object?>[],
        'archived_perfumes': <Object?>[],
        'perfume_photos': {'custom_test_1': oversized},
      };

      final parsed = DiaryBackupData.parse(jsonEncode(data));

      expect(parsed.logs, hasLength(1));
      expect(parsed.logs.single.photoBase64, isNull);
      expect(parsed.perfumePhotos, isEmpty);
      expect(parsed.excludedPhotoCount, 2);
    });
    test('깨진 기록·빈 병 사진을 제외하고 기록을 보존하며 제외 수를 센다', () async {
      final log = SprayLog(
        id: 'bad-photo-log',
        perfumeId: 'creed_aventus',
        sprayedAt: DateTime(2026, 12, 12),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.neckL: 1},
        tags: const [],
        memo: null,
      ).toJson();
      log['photo_base64'] = '%%%bad%%%';
      final healthy = SprayLog(
        id: 'healthy-log',
        perfumeId: 'tf_oud_wood',
        sprayedAt: DateTime(2026, 12, 11),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.neckL: 1},
        tags: const [],
        memo: null,
      ).toJson();
      final parsed = DiaryBackupData.parse(
        jsonEncode({
          'schema': DiaryBackupData.schemaTag,
          'version': DiaryBackupData.currentVersion,
          'exported_at': DateTime(2026, 12, 12).toIso8601String(),
          'logs': [log, healthy],
          'collection': <String>[],
          'bottle_settings': <String, Object?>{},
          'custom_perfumes': <Object?>[],
          'archived_perfumes': <Object?>[],
          'perfume_photos': {'custom_test_1': ''},
        }),
      );

      expect(parsed.logs.map((entry) => entry.id), ['bad-photo-log', 'healthy-log']);
      expect(parsed.logs.first.photoBase64, isNull);
      expect(parsed.perfumePhotos, isEmpty);
      expect(parsed.excludedPhotoCount, 2);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await parsed.restoreToPrefs(prefs);
      expect(PrefsDiaryStore(prefs).readLogs().map((entry) => entry.id), [
        'bad-photo-log',
        'healthy-log',
      ]);
    });

    test('직접 등록한 향수와 병 사진이 500개를 넘어도 백업할 수 있다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = PrefsDiaryStore(prefs)
        ..writePerfumes([
          for (var i = 0; i < 1500; i++)
            Perfume.fromJson({...sampleCatalog.first.toJson(), 'id': 'custom-$i'}),
        ], archived: false);
      final data = DiaryBackupData.fileSnapshot(store, prefs, const []);
      expect(DiaryBackupData.parse(data.toJsonString()).customPerfumes, hasLength(1500));
      expect(DiaryBackupData.maxPerfumePhotos, greaterThanOrEqualTo(2000));
    });

    test('사용자 향수·보관 향수·병 사진·병 설정 한도 초과 백업을 거부한다', () {
      final base = <String, Object?>{
        'schema': DiaryBackupData.schemaTag,
        'version': DiaryBackupData.currentVersion,
        'exported_at': DateTime(2026, 12, 12).toIso8601String(),
        'logs': <Object?>[],
        'collection': <String>[],
        'bottle_settings': <String, Object?>{},
        'custom_perfumes': <Object?>[],
        'archived_perfumes': <Object?>[],
      };
      final oversizedInputs = <(String, Object)>[
        ('custom_perfumes', List<Object?>.filled(DiaryBackupData.maxCustomPerfumes + 1, {})),
        ('archived_perfumes', List<Object?>.filled(DiaryBackupData.maxCustomPerfumes + 1, {})),
        (
          'perfume_photos',
          {for (var i = 0; i <= DiaryBackupData.maxPerfumePhotos; i++) '$i': 'ZmFrZQ=='},
        ),
        (
          'bottle_settings',
          {for (var i = 0; i <= DiaryBackupData.maxCollection; i++) '$i': <String, Object?>{}},
        ),
      ];
      for (final (key, value) in oversizedInputs) {
        expect(
          () => DiaryBackupData.parse(jsonEncode({...base, key: value})),
          throwsFormatException,
          reason: key,
        );
      }
    });

    test('잘못된 JSON이나 다른 스키마 문자열은 FormatException으로 안전하게 거부한다', () {
      expect(() => DiaryBackupData.parse(''), throwsFormatException);
      expect(() => DiaryBackupData.parse('not json'), throwsFormatException);
      expect(() => DiaryBackupData.parse('{"schema":"other","version":1}'), throwsFormatException);
      expect(
        () => DiaryBackupData.parse('{"schema":"fragrance_diary_backup","version":99}'),
        throwsFormatException,
      );
    });
  });
}
