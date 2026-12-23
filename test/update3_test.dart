import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(ProviderContainer, SharedPreferences)> _setup() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return (c, prefs);
}

void main() {
  group('컬러 프리셋', () {
    test('기본은 플로럴이고, 고른 프리셋은 저장했다가 그대로 복원된다', () async {
      final (c, prefs) = await _setup();
      expect(c.read(appPresetProvider), AppPreset.floral);
      c.read(appPresetProvider.notifier).select(AppPreset.musk);
      expect(c.read(appPresetProvider), AppPreset.musk);
      expect(prefs.getString('app_preset_v1'), 'musk');
      final again = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(again.dispose);
      expect(again.read(appPresetProvider), AppPreset.musk);
    });

    test('4종 모두 향조 이름을 갖고, 라이트·다크 강조색이 서로 다르다', () {
      expect([for (final p in AppPreset.values) p.label], ['플로럴', '시트러스', '우디', '머스크']);
      final light = {for (final p in AppPreset.values) AppTheme.light(p).colorScheme.primary};
      final dark = {for (final p in AppPreset.values) AppTheme.dark(p).colorScheme.primary};
      expect(light.length, 4);
      expect(dark.length, 4);
      for (final p in AppPreset.values) {
        expect(
          AppTheme.light(p).extension<AppPalette>()?.accent,
          p.palette(Brightness.light).accent,
        );
        expect(AppTheme.dark(p).extension<AppPalette>()?.paper, p.palette(Brightness.dark).paper);
      }
      final mid = AppPreset.floral
          .palette(Brightness.light)
          .lerp(AppPreset.citrus.palette(Brightness.light), 0.5);
      expect(mid.blobs.length, 4);
      expect(mid.tapes.length, 3);
    });
  });

  group('예시 다이어리', () {
    test('처음 한 번만 사진이 있는 예시 기록 4건이 들어간다', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await seedDiarySamplesOnce(prefs, now: DateTime(2026, 12, 3, 12));
      await seedDiarySamplesOnce(prefs, now: DateTime(2026, 12, 3, 12));
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      final logs = c.read(logsProvider);
      expect(logs.length, 4);
      expect(logs.every((l) => l.photoAsset != null), isTrue);
      expect(logs.every((l) => (l.memo?.length ?? 99) <= SprayLog.memoMaxLength), isTrue);
      final byId = c.read(catalogByIdProvider);
      expect(logs.every((l) => byId.containsKey(l.perfumeId)), isTrue);
      const places = ['카페', '공원', '바다'];
      expect(logs.where((l) => !l.tags.any(places.contains)).length, 1);
    });

    test('예시 사진 파일이 모두 있고 photo_asset이 JSON으로 저장·복원된다', () {
      for (final l in diarySampleLogs(DateTime(2026, 12, 3))) {
        expect(File(l.photoAsset!).existsSync(), isTrue, reason: l.photoAsset);
        final back = SprayLog.fromJson(jsonDecode(jsonEncode(l.toJson())) as Map<String, dynamic>);
        expect(back.photoAsset, l.photoAsset);
        expect(back.tags, l.tags);
        expect(back.memo, l.memo);
      }
    });
  });

  group('기록 다이어리 화면', () {
    testWidgets('예시 기록 4건이 한 장씩 넘기는 다이어리로 보이고, 가장 최근 장부터 펼친다', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await seedDiarySamplesOnce(prefs, now: DateTime.now());
      await tester.binding.setSurfaceSize(const Size(420, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.floral),
            home: const Scaffold(body: HistoryScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byType(DiaryEntryCard), findsOneWidget);
      // 예시 기록에는 모두 사진이 있으므로 아바타 장면 대신 그날 사진이 메인으로 보인다.
      expect(find.byType(DiarySceneView), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.fit == BoxFit.contain &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName.startsWith('assets/diary/'),
        ),
        findsWidgets,
      );
      expect(find.text('4 / 4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
