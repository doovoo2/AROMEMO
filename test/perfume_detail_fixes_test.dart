import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

/// 향수 목록·보관함을 쓴 순서를 기억하는 저장소.
class _OrderedStore extends PrefsDiaryStore {
  _OrderedStore(super.prefs);

  final writes = <({bool archived, List<String> ids})>[];

  @override
  void writePerfumes(List<Perfume> perfumes, {required bool archived}) {
    writes.add((archived: archived, ids: [for (final p in perfumes) p.id]));
    super.writePerfumes(perfumes, archived: archived);
  }
}

const _onePixel =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

/// 향수 상세: 낮은 화면의 병 사진 메뉴, 되살리기 순서, 영어 단수형(12-22 점검 10·D10·16번).
void main() {
  setUpAll(loadKoreanFont);

  final aventus = perfumeById('creed_aventus')!;
  const custom = Perfume(
    id: 'custom-1',
    brand: '내 집',
    brandKo: '내 집',
    name: '내 향수',
    nameKo: '내 향수',
    concentration: Concentration.edp,
    year: 0,
    family: '우디',
    top: [],
    middle: [],
    base: [],
    description: '',
    color: Color(0xFFC9A27E),
    isCustom: true,
  );

  Future<void> scrollTo(WidgetTester tester, Finder item) async {
    await tester.scrollUntilVisible(item, 120, scrollable: find.byType(Scrollable).first);
    await settle(tester, 3);
  }

  for (final (size, text) in const [
    (Size(844, 390), 1.0),
    (Size(667, 375), 1.0),
    (Size(568, 320), 1.0),
    (Size(340, 330), 1.0),
    (Size(568, 320), 2.0),
    (Size(390, 844), 1.0),
  ]) {
    testWidgets('병 사진 메뉴의 마지막 항목까지 누를 수 있다 (${size.width.round()}×${size.height.round()} ×$text)', (
      tester,
    ) async {
      final c = await bootScreen(
        tester,
        PerfumeDetailScreen(perfume: aventus),
        size: size,
        text: text,
        collection: {aventus.id},
      );
      c.read(perfumePhotosProvider.notifier).set(aventus.id, _onePixel);
      await settle(tester, 3);
      final open = find.text('내 병 사진 바꾸기');
      await scrollTo(tester, open);
      await tester.tap(open);
      await settle(tester, 3);
      expect(tester.takeException(), isNull);
      final remove = find.text('사진 지우고 병 일러스트로');
      await tester.ensureVisible(remove);
      await settle(tester, 3);
      expect(remove.hitTestable(), findsOneWidget);
      await tester.tap(remove);
      await settle(tester, 3);
      expect(c.read(perfumePhotosProvider), isEmpty);
      await closeScreen(tester);
    });
  }

  testWidgets('되살리기는 목록에 먼저 넣고 보관함에서 나중에 뺀다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = _OrderedStore(await SharedPreferences.getInstance());
    store.writePerfumes([custom], archived: true);
    store.writes.clear();
    final c = await bootScreen(
      tester,
      PerfumeDetailScreen(perfume: custom),
      size: const Size(390, 1800),
      pro: paid,
      overrides: [diaryStoreProvider.overrideWithValue(store)],
    );
    await scrollTo(tester, find.text('되살리기'));
    await tester.tap(find.text('되살리기'));
    await settle(tester, 2);
    expect(
      [for (final w in store.writes) (w.archived, w.ids.length)],
      [(false, 1), (true, 0)],
      reason: '중간에 끊겨도 목록이나 보관함 한쪽에는 남아야 함',
    );
    expect(c.read(customPerfumesProvider).single.id, custom.id);
    expect(c.read(archivedPerfumesProvider), isEmpty);
    await closeScreen(tester);
  });

  for (final (count, message) in const [
    (1, 'Your 1 log with this perfume stays, along with its name.'),
    (2, 'Your 2 logs with this perfume stay, along with its name.'),
  ]) {
    testWidgets('삭제 확인의 영어 기록 수: $count건', (tester) async {
      final c = await bootScreen(
        tester,
        PerfumeDetailScreen(perfume: custom),
        size: const Size(390, 1800),
        lang: AppLang.en,
      );
      c.read(customPerfumesProvider.notifier).add(custom);
      for (var i = 0; i < count; i++) {
        c
            .read(logsProvider.notifier)
            .add(
              SprayLog(
                id: 'log-$i',
                perfumeId: custom.id,
                sprayedAt: DateTime(2026, 12, 1 + i, 9),
                occasion: Occasion.beforeWork,
                points: const {BodyPart.neckL: 1},
              ),
            );
      }
      await settle(tester, 3);
      await scrollTo(tester, find.text('Delete'));
      await tester.tap(find.text('Delete'));
      await settle(tester, 3);
      expect(shownText(message), findsOneWidget);
      await closeScreen(tester);
    });
  }

  testWidgets('남은 분사가 1번이면 영어도 단수로 쓴다', (tester) async {
    final c = await bootScreen(
      tester,
      PerfumeDetailScreen(perfume: aventus),
      size: const Size(390, 1800),
      lang: AppLang.en,
      collection: {aventus.id},
    );
    // 5ml(50회)에서 49회를 써 한 번만 남긴 병.
    c.read(bottleSettingsProvider.notifier).set(aventus.id, const BottleSetting(ml: 5));
    c
        .read(logsProvider.notifier)
        .add(
          SprayLog(
            id: 'log-1',
            perfumeId: aventus.id,
            sprayedAt: DateTime(2026, 12, 1, 9),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.neckL: 49},
          ),
        );
    await settle(tester, 3);
    final left = find.byWidgetPredicate(
      (w) => w is RichText && plain(w.text.toPlainText()).startsWith('About 1 spray'),
    );
    await scrollTo(tester, left);
    expect(plain(tester.widget<RichText>(left).text.toPlainText()), 'About 1 spray');
    await closeScreen(tester);
  });
}
