import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/start/start_screen.dart';
import 'package:fragrance_diary/widgets/app_text.dart' as app;
import 'package:material_ui/material_ui.dart';

import 'support/record_harness.dart';
import 'support/screen_boot.dart' show loadKoreanFont;

/// 12-27 iPhone SE 점검: 좁은 칸에서 "Philosyko / s"처럼 이름의 끝 글자만, "×1"만 다음 줄로 내려갔습니다.
void main() {
  setUpAll(loadKoreanFont);

  /// 화면에 보이는 향수 이름 중 낱말이 두 줄에 걸쳐 끊긴 것. [seen]에는 본 이름을 모두 담습니다.
  List<String> brokenNames(WidgetTester tester, Set<String> seen) {
    final names = {for (final p in sampleCatalog) p.nameLocal};
    final broken = <String>[];
    for (final p in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
      final text = p.text.toPlainText();
      if (!names.contains(plain(text))) continue;
      seen.add(plain(text));
      // 한국어는 낱말 글자 사이에 보이지 않는 글자가 들어 있습니다.
      for (final word in RegExp(r'[^\s-]+').allMatches(text)) {
        final tops = {
          for (final box in p.getBoxesForSelection(
            TextSelection(baseOffset: word.start, extentOffset: word.end),
          ))
            box.top.round(),
        };
        if (tops.length > 1) broken.add(plain(text));
      }
    }
    return broken;
  }

  // 낱말이 긴 이름들.
  const long = {
    'chanel_coco_mademoiselle',
    'hermes_eau_de_pamplemousse_rose_edc',
    'zoo_tyrannosaurus_rex_extrait',
  };

  for (final (lang, size, text) in [
    (AppLang.ko, const Size(375, 667), 1.0),
    (AppLang.ko, const Size(320, 568), 1.0),
    (AppLang.en, const Size(375, 667), 1.0),
    (AppLang.ja, const Size(375, 667), 1.0),
    (AppLang.en, const Size(320, 568), 1.0),
    (AppLang.en, const Size(360, 780), 1.3),
  ]) {
    final where = '${lang.name} ${size.width.round()} ×$text';

    testWidgets('$where: 기록 창과 홈에서 향수 이름의 낱말이 끊기지 않는다', (tester) async {
      final seen = <String>{};
      await bootScreen(
        tester,
        const HomeScreen(),
        lang: lang,
        collection: long,
        size: size,
        text: text,
      );
      await settle(tester);
      expect(brokenNames(tester, seen), isEmpty, reason: '홈');
      expect(seen, isNotEmpty);
      unawaited(showRecordSheet(tester.element(find.byType(HomeScreen))));
      await settle(tester);
      seen.clear();
      expect(brokenNames(tester, seen), isEmpty, reason: '기록 창');
      expect(seen.length, greaterThanOrEqualTo(3));
      await closeScreen(tester);
    });

    testWidgets('$where: 첫 화면의 향수 고르기에서 이름의 낱말이 끊기지 않는다', (tester) async {
      await bootScreen(tester, const StartScreen(), lang: lang, size: size, text: text);
      await settle(tester);
      final seen = <String>{};
      expect(brokenNames(tester, seen), isEmpty);
      expect(seen, isNotEmpty);
      await closeScreen(tester);
    });
  }

  testWidgets('낱말이 들어갈 만큼만 줄이고, 들어가는 이름과 일본어 문장은 그대로 둔다', (tester) async {
    const style = TextStyle(fontSize: 12);
    late double? Function(String text, double width) sizeOf;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            sizeOf = (text, width) => app.fitWords(context, text, style, width)?.fontSize;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(sizeOf('Fleur de Peau', 90), 12);
    expect(sizeOf('Coco Mademoiselle', 130), inExclusiveRange(8.3, 12));
    expect(sizeOf('Coco Mademoiselle', 20), 12, reason: '너무 작아지면 줄이지 않는다');
    expect(sizeOf('いつものブレンドを楽しむ香り', 70), 12);
  });

  test('횟수는 앞말과 떨어지지 않는다', () {
    expect(safeWrap('Left neck ×1'), 'Left neck\u00A0×1');
    expect(safeWrap('4:53 PM · Wrists ×2 · Neck ×12'), '4:53 PM · Wrists\u00A0×2 · Neck\u00A0×12');
    expect(safeWrap('Santal 33 × Another 13'), 'Santal 33 × Another 13', reason: '레이어링 이름 사이는 그대로');
  });
}
