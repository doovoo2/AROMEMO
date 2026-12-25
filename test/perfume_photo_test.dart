import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/bottle_art.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/waiting_bottles.dart';

/// 1×1 PNG.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

const _customPerfume = Perfume(
  id: 'custom_only_bottle',
  brand: 'Atelier',
  brandKo: '아틀리에',
  name: 'Custom',
  nameKo: '커스텀 향수',
  concentration: Concentration.edp,
  year: 2026,
  family: '플로럴',
  top: ['장미'],
  middle: [],
  base: ['머스크'],
  description: '',
  color: Color(0xFFD88CA0),
  isCustom: true,
);

void main() {
  group('실제 향수병 이미지 & 내 병 사진', () {
    test('그림을 기다리는 향수 말고는 카탈로그 향수 모두 실제 투명 향수병 그림 파일이 존재한다', () {
      for (final p in sampleCatalog) {
        final asset = bottleAssetPathFor(p);
        if (waitingBottleIds.contains(p.id)) continue;
        expect(asset, isNotNull, reason: p.id);
        expect(File(asset!).existsSync(), isTrue, reason: asset);
      }
    });

    testWidgets('카탈로그 향수는 실제 병 PNG, 커스텀 향수는 일러스트, 내 사진을 넣으면 내 사진으로 바뀐다', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      final catalogPerfume = sampleCatalog.first;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            home: Row(
              children: [
                PerfumeImage(perfume: catalogPerfume, size: 100),
                const PerfumeImage(perfume: _customPerfume, size: 100),
              ],
            ),
          ),
        ),
      );
      // 카탈로그 향수는 실제 병 PNG(Image.asset), 커스텀 향수는 BottleArt
      expect(find.byType(Image), findsOneWidget);
      expect(find.byType(BottleArt), findsOneWidget);

      // 커스텀 향수에 내 병 사진 등록 → 두 향수 모두 Image로 표시되고 BottleArt는 사라짐
      c.read(perfumePhotosProvider.notifier).set(_customPerfume.id, _png);
      await tester.pump();
      expect(find.byType(BottleArt), findsNothing);
      expect(find.byType(Image), findsNWidgets(2));
      expect(prefs.getString(PerfumePhotosController.storageKey), contains(_customPerfume.id));

      // 앱을 다시 열어도 유지됩니다.
      final reopened = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(reopened.dispose);
      expect(reopened.read(perfumePhotoBytesProvider(_customPerfume.id)), isNotNull);
      expect(reopened.read(perfumePhotoBytesProvider(catalogPerfume.id)), isNull);

      // 사진 삭제 → 커스텀 향수는 다시 BottleArt로 복귀
      c.read(perfumePhotosProvider.notifier).set(_customPerfume.id, null);
      await tester.pump();
      expect(find.byType(BottleArt), findsOneWidget);
      expect(
        prefs.getString(PerfumePhotosController.storageKey),
        isNot(contains(_customPerfume.id)),
      );
    });

    test('깨진 사진 값과 망가진 저장본은 무시하고 기본 이미지로', () async {
      SharedPreferences.setMockInitialValues({
        PerfumePhotosController.storageKey: '{"a": 3, "b": "%%%"}',
      });
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      expect(c.read(perfumePhotosProvider).keys, ['b']);
      expect(c.read(perfumePhotoBytesProvider('a')), isNull);
      expect(c.read(perfumePhotoBytesProvider('b')), isNull);
      await prefs.setString(PerfumePhotosController.storageKey, 'not json');
      final c2 = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c2.dispose);
      expect(c2.read(perfumePhotosProvider), isEmpty);
    });
  });
}
