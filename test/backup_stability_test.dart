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
  final base = {
    'schema': DiaryBackupData.schemaTag,
    'version': 1,
    'collection': ['a'],
  };
  test('기록 목록이 누락되거나 목록 형식이 아니면 빈 다이어리로 복원하지 않는다', () {
    for (final input in [
      base,
      {...base, 'logs': null},
      {...base, 'logs': {}},
    ]) {
      expect(() => DiaryBackupData.parse(jsonEncode(input)), throwsFormatException);
    }
  });

  test('중복 기록 ID가 있는 백업은 조용히 한 건을 덮어쓰지 않는다', () {
    final log = _log('same').toJson();
    final raw = jsonEncode({
      ...base,
      'logs': [
        log,
        {...log, 'memo': 'different'},
      ],
    });
    expect(() => DiaryBackupData.parse(raw), throwsFormatException);
  });

  for (final key in ['custom_perfumes', 'archived_perfumes', 'layering_combos']) {
    test('같은 표에서 ID가 겹쳐 복원 뒤 한 항목이 사라지는 백업은 거부한다 ($key)', () {
      final item = {
        'id': 'same',
        'perfume_ids': ['a', 'b'],
      };
      final raw = jsonEncode({
        ...base,
        'logs': [],
        key: [
          item,
          {...item, 'name': 'second'},
        ],
      });
      expect(() => DiaryBackupData.parse(raw), throwsFormatException);
    });
  }

  test('기기에 중복 ID가 있으면 복원할 수 없는 백업을 복사하지 않는다', () async {
    final (prefs, _) = await _device();
    PrefsDiaryStore(prefs).writeLogs([_log('dup'), _log('dup')]);
    final written = <String>[];
    final result = await copyBackupToClipboard(prefs, write: (s) async => written.add(s));
    expect(result, isNull);
    expect(written, isEmpty);
  });

  test('사진 포함 여부가 잘못된 백업은 기존 사진을 지울 수 없게 거부한다', () {
    final raw = jsonEncode({...base, 'logs': [], 'photos_included': 'false'});
    expect(() => DiaryBackupData.parse(raw), throwsFormatException);
  });

  test('사진 제외 백업의 인라인 사진은 기기 사진을 덮어쓸 수 없다', () async {
    final (prefs, _) = await _device();
    final raw = jsonEncode({
      ...base,
      'logs': [_log('log-a', photo: 'YWJj').toJson()],
      'photos_included': false,
      'perfume_photos': {'a': 'YWJj'},
    });
    final parsed = DiaryBackupData.parse(raw);
    await parsed.restoreToPrefs(prefs);
    expect(PrefsDiaryStore(prefs).readLogs().single.photoBase64, 'cGhvdG9B');
    expect(parsed.perfumePhotos, isEmpty);
    expect(parsed.excludedPhotoCount, 2);
    expect(jsonDecode(parsed.toJsonString())['photos_included'], isFalse);
  });

  test('기온 숫자가 범위를 벗어나도 기록과 메모는 다시 저장할 수 있다', () {
    final raw = jsonEncode({
      ...base,
      'logs': [
        {..._log('temp').toJson(), 'memo': 'keep', 'weather_temp_c': 'huge'},
      ],
    }).replaceFirst('"huge"', '1e400');
    final parsed = DiaryBackupData.parse(raw);
    expect(parsed.logs.single.weatherTempC, isNull);
    expect(DiaryBackupData.parse(parsed.toJsonString()).logs.single.memo, 'keep');
  });

  test('복원 한도를 넘는 사진 모음은 클립보드에 보내기 전에 뺀다', () async {
    final (prefs, _) = await _device();
    final photo = 'YWFh' * (SprayLog.maxPhotoBytes ~/ 3);
    final store = PrefsDiaryStore(prefs);
    store.writePerfumePhotos({for (var i = 0; i < 12; i++) 'p$i': photo});
    final written = <String>[];
    final copy = await copyBackupToClipboard(
      prefs,
      store: store,
      write: (s) async => written.add(s),
    );
    expect(copy?.photosIncluded, isFalse);
    expect(DiaryBackupData.parse(written.single).logs, hasLength(2));
  });

  test('복원 한도를 넘는 컬렉션은 복사 성공으로 알리지 않는다', () async {
    final (prefs, _) = await _device();
    final store = PrefsDiaryStore(prefs);
    store.writeCollection({for (var i = 0; i <= DiaryBackupData.maxCollection; i++) 'p$i'});
    final written = <String>[];
    final copy = await copyBackupToClipboard(
      prefs,
      store: store,
      write: (s) async => written.add(s),
    );
    expect(copy, isNull);
    expect(written, isEmpty);
  });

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
      await prefs.setString(PrefsDiaryStore.photoKeyFor('log-new'), 'bmV3');

      await DiaryBackupData.parse(backup).restoreToPrefs(prefs);
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      final logs = {for (final l in c.read(logsProvider)) l.id: l};
      expect(logs.keys, unorderedEquals(['log-a', 'log-b']));
      expect(logs['log-a']!.photoBase64, 'cGhvdG9B'); // 기기 사진 유지
      expect(c.read(perfumePhotosProvider)['chanel_no5_edp'], 'Ym90dGxl');
      // 백업에 없는 기록의 사진 키는 정리합니다(주인 없는 사진이 남지 않게).
      expect(prefs.getString(PrefsDiaryStore.photoKeyFor('log-new')), isNull);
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
