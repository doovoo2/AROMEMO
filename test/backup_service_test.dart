import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('DiaryBackupData (JSON 백업 · 복원)', () {
    test('기록·첨부사진·컬렉션·병설정·직접등록향수·아바타·테마를 무손실로 내보내고 복원한다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefsA = await SharedPreferences.getInstance();
      final cA = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefsA)]);
      addTearDown(cA.dispose);

      // 1) 원본 기기 데이터 구성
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
      cA.read(bottleSettingsProvider.notifier).set(
        'custom_test_1',
        const BottleSetting(ml: 50, startLevel: 0.75),
      );
      cA.read(perfumePhotosProvider.notifier).set('custom_test_1', 'ZmFrZV9ib3R0bGVfcGhvdG8=');
      cA.read(avatarProvider.notifier).save(
        const Avatar(
          nickname: '테스터',
          wcStyleId: 'male_cas_cargo',
          wcHairId: 'high_ponytail',
          topColor: 5,
          bottomColor: 7,
        ),
      );
      cA.read(appPresetProvider.notifier).select(AppPreset.woody);
      cA.read(logsProvider.notifier).add(
        SprayLog(
          id: 'log-backup-1',
          perfumeId: 'custom_test_1',
          sprayedAt: DateTime(2026, 12, 5, 10, 30),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.neckL: 1, BodyPart.wristR: 2},
          tags: const ['설레임', '한강·야경'],
          memo: '백업 테스트 기록',
          photoBase64: 'ZmFrZV9sb2dfcGhvdG8=',
        ),
      );

      final jsonStr = DiaryBackupData.fromPrefs(prefsA).toJsonString();

      // 2) 새 기기(빈 SharedPreferences)로 복원
      SharedPreferences.setMockInitialValues({});
      final prefsB = await SharedPreferences.getInstance();
      final parsed = DiaryBackupData.parse(jsonStr);
      await parsed.restoreToPrefs(prefsB);

      final cB = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefsB)]);
      addTearDown(cB.dispose);

      final logsB = cB.read(logsProvider);
      expect(logsB, hasLength(1));
      expect(logsB.first.id, 'log-backup-1');
      expect(logsB.first.memo, '백업 테스트 기록');
      expect(logsB.first.photoBase64, 'ZmFrZV9sb2dfcGhvdG8=');
      expect(cB.read(collectionProvider), contains('custom_test_1'));
      expect(cB.read(bottleSettingsProvider)['custom_test_1']?.ml, 50);
      expect(cB.read(bottleSettingsProvider)['custom_test_1']?.startLevel, 0.75);
      expect(cB.read(customPerfumesProvider).map((p) => p.id), contains('custom_test_1'));
      expect(cB.read(perfumePhotosProvider)['custom_test_1'], 'ZmFrZV9ib3R0bGVfcGhvdG8=');
      expect(cB.read(avatarProvider)?.nickname, '테스터');
      expect(cB.read(avatarProvider)?.wcStyleId, 'male_cas_cargo');
      expect(cB.read(appPresetProvider), AppPreset.woody);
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
