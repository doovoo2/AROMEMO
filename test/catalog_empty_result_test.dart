import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/custom_perfume_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

/// 향수 탭에서 아무것도 안 보일 때, 왜 안 보이는지 사실대로 말한다(12-22 점검 4·5번).
void main() {
  setUpAll(loadKoreanFont);

  final designer = sampleCatalog.firstWhere((p) => p.brandTier == BrandTier.designer);

  Future<void> open(
    WidgetTester tester, {
    Set<String>? collection,
    AppLang lang = AppLang.ko,
    Size size = const Size(390, 1400),
    double text = 1,
  }) => bootScreen(
    tester,
    const CatalogScreen(),
    collection: collection ?? {designer.id},
    pro: free,
    lang: lang,
    size: size,
    text: text,
  );

  Future<void> tap(WidgetTester tester, Finder item) async {
    await tester.tap(item);
    await settle(tester, 3);
  }

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField).first, query);
    await settle(tester, 3);
  }

  int matches(String query) => sampleCatalog.where(Perfume.matcher(query)).length;

  testWidgets('분류 때문에 안 보일 뿐이면 컬렉션이 비었다고 하지 않는다', (tester) async {
    await open(tester);
    await tap(tester, find.text('내 컬렉션').first);
    await tap(tester, find.text('니치').first);
    expect(shownText('컬렉션이 비어 있어요'), findsNothing);
    expect(shownText('이 분류에는 담은 향수가 없어요'), findsOneWidget);
    await tap(tester, find.text('내 컬렉션 모두 보기'));
    expect(shownText('이 분류에는'), findsNothing);
    expect(find.text(designer.nameLocal), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('실제로 0종이면 분류와 상관없이 비어 있다고 하고 추가로 이끈다', (tester) async {
    await open(tester, collection: const {});
    await tap(tester, find.text('내 컬렉션').first);
    expect(shownText('컬렉션이 비어 있어요'), findsOneWidget);
    await tap(tester, find.text('니치').first);
    expect(shownText('컬렉션이 비어 있어요'), findsOneWidget);
    await tap(tester, find.text('향수 추가하기'));
    await settle(tester);
    expect(find.byType(AddPerfumeScreen), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('담지 않은 향수를 내 컬렉션에서 찾으면 전체에서 찾은 수와 전체에서 보기를 먼저 보여 준다', (tester) async {
    await open(tester);
    await tap(tester, find.text('내 컬렉션').first);
    await search(tester, '어벤투스');
    final n = matches('어벤투스');
    expect(n, greaterThan(0));
    expect(shownText('찾는 향수가 없어요'), findsNothing);
    expect(shownText('전체에서 $n종을 찾았어요'), findsOneWidget);
    final showAll = find.widgetWithText(FilledButton, '전체에서 보기');
    final register = shownText('직접 등록하기');
    expect(showAll, findsOneWidget);
    expect(find.ancestor(of: register, matching: find.byType(FilledButton)), findsNothing);
    expect(tester.getTopLeft(showAll).dy, lessThan(tester.getTopLeft(register).dy));

    await tap(tester, showAll);
    expect(find.text('어벤투스'), findsWidgets);
    expect(shownText('전체에서'), findsNothing);
    expect(find.byType(CustomPerfumeScreen), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField).first).onChanged, isNotNull);
    await closeScreen(tester);
  });

  testWidgets('전체 목록에서 분류 때문에 못 찾아도 전체에서 보기로 풀린다', (tester) async {
    await open(tester);
    await tap(tester, find.text('디자이너').first);
    await search(tester, '어벤투스');
    final n = matches('어벤투스');
    expect(shownText('전체에서 $n종을 찾았어요'), findsOneWidget);
    await tap(tester, find.text('전체에서 보기'));
    expect(shownText('전체에서'), findsNothing);
    expect(shownText('찾는 향수가 없어요'), findsNothing);
    await closeScreen(tester);
  });

  testWidgets('전체에도 없을 때만 직접 등록을 앞에 둔다', (tester) async {
    await open(tester);
    await tap(tester, find.text('내 컬렉션').first);
    await search(tester, '세상에없는향수');
    expect(shownText('찾는 향수가 없어요'), findsOneWidget);
    expect(find.text('전체에서 보기'), findsNothing);
    await tap(tester, find.widgetWithText(FilledButton, '‘세상에없는향수’ 직접 등록하기'));
    await settle(tester);
    expect(find.byType(CustomPerfumeScreen), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('비슷한 향수만 나왔을 때도 결과 끝에서 바로 직접 등록할 수 있다', (tester) async {
    await open(tester, size: const Size(390, 2400));
    const button = Key('catalog_register_after_results');
    expect(find.byKey(button), findsNothing);
    await search(tester, '어벤투스');
    await tap(tester, find.byKey(button));
    await settle(tester);
    expect(
      tester.widget<CustomPerfumeScreen>(find.byType(CustomPerfumeScreen)).initialName,
      '어벤투스',
    );
    await closeScreen(tester);
  });

  testWidgets('향수 추가 화면은 결과가 많아도 위에서 바로 직접 등록할 수 있다', (tester) async {
    await bootScreen(tester, const AddPerfumeScreen(), size: const Size(390, 700));
    const button = Key('add_custom_top');
    expect(find.byKey(button), findsNothing);
    await search(tester, '로즈');
    expect(tester.getBottomLeft(find.byKey(button)).dy, lessThan(300));
    await tap(tester, find.byKey(button));
    await settle(tester);
    expect(tester.widget<CustomPerfumeScreen>(find.byType(CustomPerfumeScreen)).initialName, '로즈');
    await closeScreen(tester);
  });

  for (final (lang, message, button) in const [
    (AppLang.en, 'Nothing here, but', 'Search all perfumes'),
    (AppLang.ja, '種見つかりました', '全体で見る'),
  ]) {
    for (final (size, text) in const [(Size(320, 900), 1.0), (Size(360, 1200), 2.0)]) {
      testWidgets('빈 결과 안내가 ${lang.name}로 나오고 넘치지 않는다 (${size.width.round()} ×$text)', (
        tester,
      ) async {
        await open(tester, lang: lang, size: size, text: text);
        await tap(tester, find.text(tr('내 컬렉션', 'My collection')).first);
        await search(tester, 'aventus');
        expect(shownText(message), findsOneWidget);
        expect(find.text(button), findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
    }
  }
}
