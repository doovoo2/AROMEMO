import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/perfume_metadata.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 메인 어코드 막대: 짧은 막대에서도 향조 이름이 '파우…'처럼 잘리지 않는다(12-25).
void main() {
  setUpAll(loadKoreanFont);

  /// 향조마다 막대가 가장 짧게 나오는 향수. 이 향수들이 멀쩡하면 나머지도 멀쩡합니다.
  final worst = <String, (Perfume, double)>{};
  for (final p in sampleCatalog) {
    for (final a in mainAccordsFor(p)) {
      if (a.strength < (worst[a.key]?.$2 ?? 2)) worst[a.key] = (p, a.strength);
    }
  }
  final perfumes = {for (final (p, _) in worst.values) p};

  final card = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_MainAccordsCard');

  Future<List<(String, double, bool)>> bars(
    WidgetTester tester,
    Perfume perfume, {
    required AppLang lang,
    required double width,
    double text = 1,
  }) async {
    await bootScreen(
      tester,
      PerfumeDetailScreen(perfume: perfume),
      lang: lang,
      text: text,
      size: Size(width, 2400),
    );
    final found = [
      for (final e
          in find
              .descendant(
                of: find.descendant(of: card, matching: find.byType(ClipRRect)),
                matching: find.byType(RichText),
              )
              .evaluate())
        () {
          final p = e.renderObject! as RenderParagraph;
          final bar = e.findAncestorRenderObjectOfType<RenderClipRRect>()!;
          return (plain(p.text.toPlainText()), bar.size.width, p.didExceedMaxLines);
        }(),
    ];
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
    return found;
  }

  for (final (lang, width, text) in [
    (AppLang.ko, 320.0, 1.0),
    (AppLang.ko, 375.0, 1.0),
    (AppLang.ko, 412.0, 1.0),
    (AppLang.ko, 360.0, 1.5),
    (AppLang.ko, 360.0, 2.0),
    (AppLang.en, 320.0, 2.0),
    (AppLang.ja, 320.0, 1.3),
  ]) {
    testWidgets('이름이 잘리지 않는다: ${lang.name} 폭 ${width.round()} 글자 $text배', (tester) async {
      for (final p in perfumes) {
        final accords = mainAccordsFor(p);
        final shown = await bars(tester, p, lang: lang, width: width, text: text);
        expect(shown, hasLength(accords.length), reason: p.id);
        for (final (i, (label, w, cut)) in shown.indexed) {
          expect(cut, isFalse, reason: '${p.id}: $label');
          // 센 향조의 막대가 더 길어야 합니다.
          final before = i == 0 ? w : shown[i - 1].$2;
          expect(w, lessThanOrEqualTo(before + 0.01), reason: '${p.id}: $label');
        }
      }
    });
  }

  testWidgets('이름이 다 들어가면 막대 길이는 향조의 세기 그대로다', (tester) async {
    final p = perfumeById('diptyque_philosykos')!;
    final accords = mainAccordsFor(p);
    final shown = await bars(tester, p, lang: AppLang.en, width: 412);
    for (final (i, a) in accords.indexed) {
      expect(shown[i].$2 / shown.first.$2, closeTo(a.strength, 0.001), reason: a.key);
    }
  });

  for (final (lang, title, button) in [
    (AppLang.ko, '메인 어코드 (Main Accords)', '컬렉션에 담기'),
    (AppLang.en, 'Main Accords', 'Add to collection'),
    (AppLang.ja, 'メインアコード (Main Accords)', 'コレクションに追加'),
  ]) {
    testWidgets('아주 큰 글자에서도 카드 제목이 잘리지 않고 큰 버튼의 글자가 가장자리에 붙지 않는다: ${lang.name}', (tester) async {
      for (final (width, text) in [(320.0, 1.0), (375.0, 1.94), (320.0, 2.0)]) {
        await bootScreen(
          tester,
          PerfumeDetailScreen(perfume: sampleCatalog.first),
          lang: lang,
          text: text,
          size: Size(width, 2400),
        );
        final why = '폭 ${width.round()} 글자 $text배';
        final heading = tester.renderObject<RenderParagraph>(
          find.descendant(of: card, matching: find.byType(RichText)).at(1),
        );
        expect(plain(heading.text.toPlainText()), title, reason: why);
        expect(heading.didExceedMaxLines, isFalse, reason: why);

        // 향수 상세의 큰 버튼이 떠 있는 GlassButton에서 아래 칸의 FilledButton으로 바뀌어(12-26 N1)
        // FilledButton 기준으로 글자·아이콘 여백을 확인합니다.
        final label = tester.getRect(find.text(button));
        final action = tester.getRect(
          find.ancestor(of: find.text(button), matching: find.byType(FilledButton)).first,
        );
        final icon = tester.getRect(find.byIcon(Icons.bookmark_add_rounded));
        expect(action.right - label.right, greaterThanOrEqualTo(14), reason: why);
        expect(icon.left - action.left, greaterThanOrEqualTo(14), reason: why);
        expect(action.left, greaterThanOrEqualTo(16), reason: why);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      }
    });
  }
}
