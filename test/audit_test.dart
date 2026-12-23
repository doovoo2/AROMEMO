import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/core/photo_picker.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 1×1 PNG.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

Future<(ProviderContainer, SharedPreferences)> _open(Map<String, Object> initial) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  return (_reopen(prefs), prefs);
}

ProviderContainer _reopen(SharedPreferences prefs) {
  final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return c;
}

SprayLog _log(String id, {String? photo, int day = 1}) => SprayLog(
  id: id,
  perfumeId: 'creed_aventus',
  sprayedAt: DateTime(2026, 12, day, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.wristL: 1},
  photoBase64: photo,
);

List<Object?> _savedIds(SharedPreferences prefs) => [
  for (final e in jsonDecode(prefs.getString(LogsController.storageKey)!) as List) (e as Map)['id'],
];

void main() {
  group('저장본이 망가져도 기록을 잃지 않는다', () {
    test('망가진 기록 한 건만 건너뛰고 원본은 따로 보관하며, 다음 저장에서 나머지를 지킨다', () async {
      final raw = jsonEncode([
        _log('a', day: 2).toJson(),
        {'id': 'broken'}, // 향수·시각이 없는 항목
        'not a map',
        _log('b').toJson(),
      ]);
      final (c, prefs) = await _open({LogsController.storageKey: raw});
      expect(c.read(logsProvider).map((l) => l.id), ['a', 'b']);
      expect(prefs.getString(corruptBackupKey(LogsController.storageKey)), raw);

      c.read(logsProvider.notifier).add(_log('c', day: 3));
      expect(_savedIds(prefs), ['c', 'a', 'b']);
      // 보관본은 처음 것을 그대로 둡니다.
      expect(prefs.getString(corruptBackupKey(LogsController.storageKey)), raw);
    });

    test('통째로 읽을 수 없으면 원본을 보관하고, 예시 기록으로 덮어쓰지 않는다', () async {
      const raw = '[{"id": "a", 망가진 저장본';
      final (c, prefs) = await _open({LogsController.storageKey: raw});
      expect(c.read(logsProvider), isEmpty);
      expect(prefs.getString(corruptBackupKey(LogsController.storageKey)), raw);

      await seedDiarySamplesOnce(prefs);
      await seedTwoMonthDiarySamplesOnce(prefs);
      expect(prefs.getString(LogsController.storageKey), raw);
    });

    test('정상 저장본에는 예시 기록을 한 번만 더한다', () async {
      final (_, prefs) = await _open({
        LogsController.storageKey: jsonEncode([_log('mine').toJson()]),
      });
      await seedDiarySamplesOnce(prefs);
      final once = _savedIds(prefs);
      expect(once.first, 'mine');
      expect(once.length, greaterThan(1));
      await seedDiarySamplesOnce(prefs);
      expect(_savedIds(prefs), once);
    });

    test('직접 등록한 향수와 병 설정도 하나씩 읽는다', () async {
      final good = {...sampleCatalog.first.toJson(), 'id': 'custom-1', 'is_custom': true};
      final (c, prefs) = await _open({
        'custom_perfumes_v1': jsonEncode([
          good,
          {'brand': '아이디 없음'},
        ]),
        'bottle_settings_v1': jsonEncode({'creed_aventus': const BottleSetting().toJson(), 'x': 3}),
      });
      expect(c.read(customPerfumesProvider).map((p) => p.id), ['custom-1']);
      expect(prefs.getString(corruptBackupKey('custom_perfumes_v1')), isNotNull);
      expect(c.read(bottleSettingsProvider).keys, ['creed_aventus']);
    });
  });

  group('첨부 사진은 기록 목록과 따로 저장한다', () {
    test('저장하면 목록에는 사진이 없고, 다시 열면 붙고, 지우면 함께 지워진다', () async {
      final (c, prefs) = await _open({});
      final logs = c.read(logsProvider.notifier);
      logs.add(_log('p1', photo: _png));
      logs.add(_log('n1', day: 2));
      expect(prefs.getString(LogsController.storageKey), isNot(contains(_png)));
      expect(prefs.getString(PrefsDiaryStore.photoKeyFor('p1')), _png);
      expect(prefs.getString(PrefsDiaryStore.photoKeyFor('n1')), isNull);

      final restored = _reopen(prefs).read(logsProvider);
      expect(restored.firstWhere((l) => l.id == 'p1').photoBase64, _png);
      expect(restored.firstWhere((l) => l.id == 'n1').photoBase64, isNull);

      logs.remove('p1');
      expect(prefs.getString(PrefsDiaryStore.photoKeyFor('p1')), isNull);
      expect(_savedIds(prefs), ['n1']);
    });

    test('사진이 목록 안에 있던 예전 저장본은 열 때 한 번 나눠 저장한다', () async {
      final raw = jsonEncode([_log('old', photo: _png).toJson()]);
      expect(raw, contains(_png));
      final (c, prefs) = await _open({LogsController.storageKey: raw});
      expect(c.read(logsProvider).single.photoBase64, _png);
      expect(prefs.getString(LogsController.storageKey), isNot(contains(_png)));
      expect(prefs.getString(PrefsDiaryStore.photoKeyFor('old')), _png);
    });
  });

  test('같은 기록의 사진 이미지는 한 번만 만들어 이미지 캐시가 맞는다', () {
    final log = _log('x', photo: _png);
    final image = sprayPhotoImage(log);
    expect(image, isNotNull);
    expect(identical(image, sprayPhotoImage(log)), isTrue);
    expect(sprayPhotoImage(_log('y')), isNull);
  });
}
