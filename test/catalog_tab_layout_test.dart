import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

/// 향수 탭 새 배치(12-23 결정): 첫 화면부터 향수가 보이고, 카드에서 바로 담고 뺀다.
void main() {
  setUpAll(loadKoreanFont);
  // 누른 자리가 빗나가면 검사가 뜻 없이 통과하므로, 경고로 끝내지 않고 실패로 처리합니다.
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  final cards = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PerfumeCard');
  final bookmarks = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_BookmarkButton');
  final paywall = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PaywallSheet');
  Perfume perfumeOf(Finder one, WidgetTester tester) =>
      (tester.widget(one) as dynamic).perfume as Perfume;

  List<Perfume> visible(WidgetTester tester) => [
    for (final w in tester.widgetList(cards)) (w as dynamic).perfume as Perfume,
  ];

  testWidgets('첫 향수가 화면 위 3분의 1 안에서 시작하고, 개수 문구가 없다', (tester) async {
    await bootScreen(tester, const CatalogScreen(), size: const Size(412, 891), pro: free);
    expect(tester.getRect(cards.first).top, lessThan(260));
    final texts = [
      for (final w in tester.widgetList<RichText>(find.byType(RichText)))
        plain(w.text.toPlainText()),
    ];
    expect(texts.where(RegExp(r'\d종|\d개 브랜드').hasMatch), isEmpty);
    await closeScreen(tester);
  });

  group('기본순', () {
    test('한 브랜드씩 돌아가며 늘어놓고, 빠지거나 겹치는 향수가 없다', () {
      final mixed = organizeCatalog(sampleCatalog, sort: CatalogSort.defaultOrder).single.items;
      expect({for (final p in mixed) p.id}, {for (final p in sampleCatalog) p.id});
      expect(mixed, hasLength(sampleCatalog.length));
      expect({for (final p in mixed.take(20)) p.brand}, hasLength(20));
    });

    test('브랜드 안의 순서는 그대로고, 직접 등록한 향수는 맨 뒤다', () {
      final a = sampleCatalog.where((p) => p.brand == sampleCatalog.first.brand).take(3).toList();
      final b = sampleCatalog.firstWhere((p) => p.brand != a.first.brand);
      final mine = Perfume.fromJson({...a.first.toJson(), 'id': 'custom-1', 'is_custom': true});
      expect(mine.isCustom, isTrue);
      expect(mixBrands([mine, ...a, b]), [a[0], b, a[1], a[2], mine]);
      expect(mixBrands(const []), isEmpty);
    });
  });

  testWidgets('카드의 책갈피로 상세 화면을 열지 않고 담고 빼고 되돌린다', (tester) async {
    final semantics = tester.ensureSemantics();
    final container = await bootScreen(
      tester,
      const CatalogScreen(),
      size: const Size(412, 891),
      pro: free,
      collection: {'dior_miss_dior_parfum', 'creed_aventus'},
    );
    Set<String> owned() => container.read(collectionProvider);
    final first = perfumeOf(bookmarks.first, tester);
    expect(owned(), isNot(contains(first.id)));

    await tester.tap(bookmarks.first);
    await settle(tester, 2);
    expect(find.byType(PerfumeDetailScreen), findsNothing);
    expect(owned().last, first.id);
    expect(shownText('내 컬렉션에 담았어요'), findsOneWidget);
    expect(tappableSemantics(tester, '').where((d) => d.tooltip == '컬렉션에서 빼기'), isNotEmpty);

    // 먼저 담은 향수를 뺐다가 되돌리면 담은 순서까지 그대로다(PRO가 끝날 때 남길 향수가 이 순서로 정해짐).
    await tester.tap(find.text('내 컬렉션').first);
    await settle(tester, 2);
    final order = owned().toList();
    final gone = visible(tester).firstWhere((p) => p.id == 'dior_miss_dior_parfum');
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w.runtimeType.toString() == '_BookmarkButton' && (w as dynamic).perfume.id == gone.id,
      ),
    );
    await settle(tester, 2);
    expect(owned(), isNot(contains(gone.id)));
    await tester.tap(find.text('되돌리기'));
    await settle(tester, 2);
    expect(owned().toList(), order);
    semantics.dispose();
    await closeScreen(tester);
  });

  testWidgets('무료 한도가 차면 담지 않고 PRO를 안내하며, 되돌리기로도 한도를 넘기지 않는다', (tester) async {
    final five = {for (final p in sampleCatalog.reversed.take(kFreeCollectionLimit)) p.id};
    final container = await bootScreen(
      tester,
      const CatalogScreen(),
      size: const Size(412, 891),
      pro: free,
      collection: five,
    );
    await tester.tap(bookmarks.first);
    await settle(tester, 4);
    // 샘플 자리가 남아 있으면 먼저 샘플로 담을지 묻고, 거기서 PRO로 갈 수 있습니다(12-28).
    expect(paywall, findsNothing);
    await tester.tap(find.text('PRO 알아보기'));
    await settle(tester, 4);
    expect(paywall, findsOneWidget);
    expect(container.read(collectionProvider), five);
    Navigator.of(tester.element(paywall)).pop(false);
    await settle(tester, 4);

    await tester.tap(find.text('내 컬렉션').first);
    await settle(tester, 2);
    await tester.tap(bookmarks.first);
    await settle(tester, 3); // 알림이 다 내려온 뒤에 눌러야 합니다.
    expect(container.read(collectionProvider), hasLength(kFreeCollectionLimit - 1));
    container.read(collectionProvider.notifier).add('byredo_blanche');
    await tester.tap(find.text('되돌리기'));
    await settle(tester, 3);
    expect(find.text('되돌리기'), findsNothing, reason: '되돌리기가 눌리지 않았다');
    expect(container.read(collectionProvider), hasLength(kFreeCollectionLimit));
    expect(container.read(collectionProvider), contains('byredo_blanche'));
    await closeScreen(tester);
  });

  testWidgets('순서 창에서 고르고, 고른 줄에서 반대 순서로 뒤집는다', (tester) async {
    await bootScreen(tester, const CatalogScreen(), size: const Size(412, 891), pro: free);
    await pickCatalogSort(tester, CatalogSort.name);
    expect(find.byType(BottomSheet), findsNothing);
    final up = visible(tester).first.nameLocal;
    expect(up, organizeCatalog(sampleCatalog, sort: CatalogSort.name).single.items.first.nameLocal);

    await tester.tap(find.text('이름순'));
    await settle(tester, 4);
    await tester.tap(find.text('가나다순'));
    await settle(tester, 4);
    expect(
      visible(tester).first.nameLocal,
      organizeCatalog(
        sampleCatalog,
        sort: CatalogSort.name,
        ascending: false,
      ).single.items.first.nameLocal,
    );
    await closeScreen(tester);
  });

  for (final lang in AppLang.values) {
    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(412, 891), 1.3),
      (Size(757, 840), 1.0),
    ]) {
      testWidgets('카드·목록·순서 창이 넘치지 않는다 (${lang.name} ${size.width.round()} ×$text)', (
        tester,
      ) async {
        await bootScreen(
          tester,
          const CatalogScreen(),
          size: size,
          text: text,
          lang: lang,
          pro: free,
          collection: {sampleCatalog.first.id},
        );
        for (final sort in const [CatalogSort.concentration, CatalogSort.family]) {
          await pickCatalogSort(tester, sort);
          expect(tester.takeException(), isNull);
        }
        await tester.tap(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SortButton'));
        await settle(tester, 3);
        expect(tester.takeException(), isNull);
        // 글자를 두 배로 키우면 창이 화면을 다 덮으므로 바깥이 아니라 뒤로 가기로 닫습니다.
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await settle(tester, 3);
        expect(find.byType(BottomSheet), findsNothing);
        await tester.tap(find.byIcon(Icons.view_list_rounded));
        await settle(tester, 3);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
    }
  }
}
