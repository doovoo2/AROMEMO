import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';
import 'package:fragrance_diary/widgets/sample_vial.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 샘플로 담은 향수는 병 그림 대신 공통 샘플병으로 보인다(12-27 사용자 결정).
void main() {
  final perfume = sampleCatalog.firstWhere((p) => bottleAssetPathFor(p) != null);

  testWidgets('샘플은 샘플병, 본품은 병 그림이고, 바꾸면 바로 바뀐다', (tester) async {
    final c = await bootScreen(
      tester,
      Center(child: PerfumeImage(perfume: perfume)),
      collection: {perfume.id},
    );
    expect(find.byType(SampleVial), findsNothing);
    expect(find.byType(Image), findsOneWidget);

    final collection = c.read(collectionProvider.notifier);
    collection.changeKind(perfume.id, BottleKind.sample);
    await settle(tester);
    expect(find.byType(SampleVial), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    collection.changeKind(perfume.id, BottleKind.full);
    await settle(tester);
    expect(find.byType(SampleVial), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('컬렉션에서 뺀 샘플은 일기에서 샘플병, 카탈로그에서 병 그림이다', (tester) async {
    final c = await bootScreen(
      tester,
      Column(
        children: [
          PerfumeImage(perfume: perfume, key: const Key('diary')),
          PerfumeImage(perfume: perfume, key: const Key('catalog'), browsing: true),
          PerfumeImage(perfume: perfume, key: const Key('picking'), sample: false),
        ],
      ),
      collection: {perfume.id},
    );
    Finder vial(String key) =>
        find.descendant(of: find.byKey(Key(key)), matching: find.byType(SampleVial));
    final collection = c.read(collectionProvider.notifier);
    collection.changeKind(perfume.id, BottleKind.sample);
    await settle(tester);
    expect(vial('diary'), findsOneWidget);
    expect(vial('catalog'), findsOneWidget);
    expect(vial('picking'), findsNothing, reason: '고르는 중에는 고른 구분을 따른다');

    collection.remove(perfume.id);
    await settle(tester);
    expect(vial('diary'), findsOneWidget);
    expect(vial('catalog'), findsNothing);
  });
}
