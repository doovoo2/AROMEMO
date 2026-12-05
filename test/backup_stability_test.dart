import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

SprayLog _log(String id, {String? photo}) => SprayLog(
  id: id,
  perfumeId: 'chanel_no5_edp',
  sprayedAt: DateTime(2026, 12, 5, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.wristL: 1},
  photoBase64: photo,
);

/// 기록 2건(사진 있음 1건) + 내 병 사진 1장이 있는 기기.
Future<(SharedPreferences, ProviderContainer)> _device() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  c.read(logsProvider.notifier)
    ..add(_log('log-a', photo: 'cGhvdG9B'))
    ..add(_log('log-b'));
  c.read(perfumePhotosProvider.notifier).set('chanel_no5_edp', 'Ym90dGxl');
  return (prefs, c);
}

void main() {
  group('백업 안정성(2026-12-05 오후)', () {
    test('클립보드 한도를 넘으면 사진을 뺀 백업으로 다시 복사하고, 그렇게 표시한다', () async {
      final (prefs, _) = await _device();
      final written = <String>[];
      // 안드로이드 클립보드처럼 사진이 든 큰 글은 거절하는 복사기.
      Future<void> write(String text) async {
        if (text.contains('photo_base64') || text.contains('Ym90dGxl')) {
          throw Exception('TransactionTooLargeException');
        }
        written.add(text);
      }

      final copied = await copyBackupToClipboard(prefs, write: write);
      expect(copied, isNotNull);
      expect(copied!.photosIncluded, isFalse);
      expect(copied.data.logs, hasLength(2));
      final json = jsonDecode(written.single) as Map<String, dynamic>;
      expect(json['photos_included'], isFalse);
      expect(DiaryBackupData.parse(written.single).photosIncluded, isFalse);
    });

    test('복사가 되면 사진까지 담고, 아예 안 되면 null(조용히 성공한 척하지 않음)', () async {
      final (prefs, _) = await _device();
      String? text;
      final ok = await copyBackupToClipboard(prefs, write: (t) async => text = t);
      expect(ok!.photosIncluded, isTrue);
      expect(text, contains('cGhvdG9B'));
      expect(DiaryBackupData.parse(text!).photosIncluded, isTrue);

      final failed = await copyBackupToClipboard(prefs, write: (_) async => throw Exception('x'));
      expect(failed, isNull);
    });

    test('사진을 뺀 백업을 복원해도 이 기기의 기록 사진·내 병 사진은 지워지지 않는다', () async {
      final (prefs, _) = await _device();
      final backup = DiaryBackupData.fromPrefs(prefs).toJsonString(includePhotos: false);
      // 백업 뒤에 기록 하나를 더 남겼고, 그 기록에도 사진이 있다고 합시다(백업에는 없는 기록).
      await prefs.setString(LogsController.photoKeyFor('log-new'), 'bmV3');

      await DiaryBackupData.parse(backup).restoreToPrefs(prefs);
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      final logs = {for (final l in c.read(logsProvider)) l.id: l};
      expect(logs.keys, unorderedEquals(['log-a', 'log-b']));
      expect(logs['log-a']!.photoBase64, 'cGhvdG9B'); // 기기 사진 유지
      expect(c.read(perfumePhotosProvider)['chanel_no5_edp'], 'Ym90dGxl');
      // 백업에 없는 기록의 사진 키는 정리합니다(주인 없는 사진이 남지 않게).
      expect(prefs.getString(LogsController.photoKeyFor('log-new')), isNull);
    });

    test('사진을 담은 백업(그리고 이 값이 없던 예전 백업)은 사진까지 백업 내용으로 바꾼다', () async {
      final (prefs, _) = await _device();
      final full = jsonDecode(DiaryBackupData.fromPrefs(prefs).toJsonString()) as Map;
      // 예전 백업에는 photos_included가 없었습니다.
      full.remove('photos_included');
      (full['logs'] as List)
          .cast<Map>()
          .firstWhere((l) => l['id'] == 'log-a')
          .remove('photo_base64');
      full['perfume_photos'] = <String, String>{};
      final legacy = DiaryBackupData.parse(jsonEncode(full));
      expect(legacy.photosIncluded, isTrue);

      await legacy.restoreToPrefs(prefs);
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      expect(c.read(logsProvider).firstWhere((l) => l.id == 'log-a').photoBase64, isNull);
      expect(c.read(perfumePhotosProvider), isEmpty);
    });
  });
}
