import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

/// 12-17·12-19에 목록에서 뺀 향수(실제 병 사진이나 판매 여부를 확인하지 못함).
const _removed = [
  'miumiu_twist',
  'lancome_idole_aura',
  'lancome_idole_nectar',
  'tamburins_haystacks',
  'tamburins_wood_salt_beach',
  'tamburins_holy_metal',
  'tamburins_unknown_oud',
  'smn_iris',
  'smn_bizzarria',
  'smn_acqua_della_regina',
  'smn_rosa_novella',
  'smn_pot_pourri',
  'prada_infusion_de_mandarine',
  // 12-19: 현행 병 사진을 구하지 못함(아르마프 리미티드 퍼퓸, 불가리 오 떼 EDC 2종).
  'armaf_club_de_nuit_intense_man_limited_edition_parfum',
  'bvlgari_au_the_vert',
  'bvlgari_au_the_blanc',
];

void main() {
  test('뺀 향수는 카탈로그에 없다', () {
    expect(sampleCatalog.map((p) => p.id).toSet().intersection(_removed.toSet()), isEmpty);
  });

  testWidgets('뺀 향수로 남긴 기록과 컬렉션이 있어도 오늘·향수·기록·통계 화면이 열린다', (tester) async {
    final now = DateTime.now();
    final logs = [
      for (final (i, id) in _removed.indexed)
        SprayLog(
          id: 'log-$i',
          perfumeId: id,
          sprayedAt: now.subtract(Duration(minutes: i + 1)),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.neckL: 1},
          layeredPerfumeIds: i == 0 ? const ['creed_aventus'] : const [],
          perfumePoints: i == 0
              ? {
                  id: const {BodyPart.neckL: 1},
                  'creed_aventus': const {BodyPart.wristR: 1},
                }
              : const {},
          memo: '지우면 안 되는 메모 $i',
        ),
    ];
    SharedPreferences.setMockInitialValues({
      AppLangController.storageKey: 'ko',
      PrefsDiaryStore.logsKey: jsonEncode([for (final l in logs) l.toJson()]),
      PrefsDiaryStore.collectionKey: [..._removed.take(4), 'creed_aventus'],
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        weatherProvider.overrideWith(_StaticWeather.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const FragranceDiaryApp()),
    );
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(tester.takeException(), isNull);
    }

    await settle();
    expect(container.read(logsProvider), hasLength(_removed.length));
    // 뺀 향수는 화면에 없어 무료 한도에 세지 않지만, 저장된 컬렉션에서는 지우지 않습니다.
    expect(container.read(collectionProvider), {'creed_aventus'});
    expect(
      container.read(diaryStoreProvider).readCollection(),
      containsAll([..._removed.take(4), 'creed_aventus']),
    );
    await tester.tap(find.text('향수').last);
    await settle();
    await tester.tap(find.text('기록').last);
    await settle();
    expect(find.textContaining('알 수 없는 향수'), findsWidgets);
    await tester.tap(find.text('통계').first);
    await settle();

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
