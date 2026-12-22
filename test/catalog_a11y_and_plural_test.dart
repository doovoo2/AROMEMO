import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

/// 향수 탭: 글자를 크게 쓸 때의 잘림, 고른 상태 읽기, 영어 단수형(12-22 점검 12·15·16번).
void main() {
  setUpAll(loadKoreanFont);

  Future<void> open(
    WidgetTester tester, {
    AppLang lang = AppLang.ko,
    Size size = const Size(360, 1400),
    double text = 1,
    Set<String> collection = const {},
  }) => bootScreen(
    tester,
    const CatalogScreen(),
    lang: lang,
    size: size,
    text: text,
    collection: collection,
    pro: free,
  );

  String brandWithLongestName() {
    final names = {for (final p in sampleCatalog) p.brandLocal};
    return names.reduce((a, b) => a.length >= b.length ? a : b);
  }

  for (final (lang, text) in const [
    (AppLang.ko, 2.0),
    (AppLang.en, 1.6),
    (AppLang.en, 2.0),
    (AppLang.ja, 2.0),
  ]) {
    testWidgets('긴 브랜드 머리줄이 옆으로 넘치지 않는다 (${lang.name} ×$text)', (tester) async {
      await open(tester, lang: lang, text: text);
      final brand = brandWithLongestName();
      await tester.enterText(find.byType(TextField).first, brand);
      await settle(tester, 2);
      await tester.tap(find.text(CatalogSort.brand.label));
      await settle(tester, 4);
      expect(tester.takeException(), isNull);
      final header = find.byWidgetPredicate(
        (w) => w is Text && w.data == brand && w.style?.fontWeight == FontWeight.w800,
      );
      expect(header, findsWidgets);
      expect(tester.getRect(header.first).right, lessThan(360 - 20));
      await closeScreen(tester);
    });
  }

  for (final (lang, text) in const [
    (AppLang.ko, 1.0),
    (AppLang.ko, 2.0),
    (AppLang.en, 2.0),
    (AppLang.ja, 2.0),
  ]) {
    testWidgets('전체·내 컬렉션 글자가 아래에서 잘리지 않는다 (${lang.name} ×$text)', (tester) async {
      await open(tester, lang: lang, text: text);
      final control = find.byType(GlassSegmentedControl);
      // 기본 글자 크기에서는 높이가 그대로입니다.
      if (text == 1) expect(tester.getSize(control).height, 32);
      for (final label in [tr('전체', 'All'), tr('내 컬렉션', 'My collection')]) {
        final texts = find.descendant(of: control, matching: find.text(label));
        for (final e in texts.evaluate()) {
          final box = e.renderObject! as RenderParagraph;
          expect(
            box.size.height,
            greaterThanOrEqualTo(box.getMaxIntrinsicHeight(double.infinity) - 0.5),
            reason: label,
          );
        }
      }
      await closeScreen(tester);
    });
  }

  testWidgets('분류·정렬 칩이 단추이고 무엇이 골라졌는지 화면 낭독기가 안다', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    SemanticsData chip(String label) => tappableSemantics(tester, label).firstWhere(
      (d) => plain(d.label).split('\n').first == label,
      orElse: () => fail('$label 칩을 찾지 못함'),
    );
    void expectChip(String label, {required bool selected}) {
      final flags = chip(label).flagsCollection;
      expect(flags.isButton, isTrue, reason: label);
      expect(flags.isSelected, selected ? Tristate.isTrue : Tristate.isFalse, reason: label);
    }

    expectChip('니치', selected: false);
    expectChip('디자이너', selected: false);
    expectChip(CatalogSort.brand.label, selected: false);
    await tester.tap(find.text('니치').first);
    await settle(tester, 2);
    expectChip('니치', selected: true);
    expectChip('디자이너', selected: false);
    await tester.tap(find.text(CatalogSort.brand.label));
    await settle(tester, 2);
    expectChip(CatalogSort.brand.label, selected: true);
    semantics.dispose();
    await closeScreen(tester);
  });

  testWidgets('결과가 하나면 영어도 단수로 쓴다', (tester) async {
    final counts = <String, int>{};
    for (final p in sampleCatalog) {
      counts[p.name] = sampleCatalog.where(Perfume.matcher(p.name)).length;
      if (counts[p.name] == 1) break;
    }
    final only = counts.entries.firstWhere((e) => e.value == 1).key;
    await open(tester, lang: AppLang.en);
    await tester.enterText(find.byType(TextField).first, only);
    await settle(tester, 2);
    expect(find.text('1 perfume'), findsOneWidget);
    await closeScreen(tester);

    await bootScreen(tester, const AddPerfumeScreen(), lang: AppLang.en, pro: free);
    await tester.enterText(find.byType(TextField).first, only);
    await settle(tester, 2);
    expect(shownText('1 result'), findsOneWidget);
    expect(shownText('1 results'), findsNothing);
    await closeScreen(tester);
  });
}
