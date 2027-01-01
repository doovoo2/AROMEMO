import 'dart:io';
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/sticker_text.dart';
import 'package:fragrance_diary/features/stickers/sticker_book_screen.dart'
    show japaneseStickerTile;
import 'package:fragrance_diary/widgets/app_text.dart' as app;
import 'package:material_ui/material_ui.dart';

/// 줄이 바뀔 때 "요?", "요."처럼 한두 글자만 남지 않는다(12-17 사용자 요청).
void main() {
  String plain(String s) => s.replaceAll(RegExp('[\u2060\u200B]'), '').replaceAll('\u00A0', ' ');

  List<String> linesOf(String text, double width) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(fontSize: 10, fontFamily: 'FlutterTest'),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    final lines = <String>[];
    var at = 0;
    while (at < text.length) {
      final range = painter.getLineBoundary(TextPosition(offset: at));
      final end = range.end <= at ? at + 1 : range.end;
      lines.add(plain(text.substring(at, end)).trim());
      at = end;
      while (at < text.length && (text[at] == ' ' || text[at] == '\n')) {
        at++;
      }
    }
    painter.dispose();
    return lines;
  }

  const korean = [
    '컬렉션에 담고 기록할까요?',
    '무료 버전은 내 컬렉션에 담은 향수만 기록할 수 있어요. ‘상탈 33’ 향수를 담고 시작할까요?',
    '가장 많이 뿌린 향수 TOP 5',
    '크리미한 샌달우드에 가죽과 아이리스가 겹쳐지는 중성적인 우디 향.',
  ];
  const japanese = ['コレクションに追加しますか？', 'この期間のスプレー記録はまだありません。', 'よく使った香水 TOP 5'];

  test('한국어는 낱말 중간에서 끊기지 않고, 마지막 줄에 한두 글자만 남지 않는다', () {
    for (final text in korean) {
      for (var width = 110.0; width <= 420; width += 10) {
        final lines = linesOf(safeWrap(text), width);
        expect(lines.join(' '), text, reason: '폭 $width에서 낱말이 끊김: $lines');
        if (lines.length > 1) expect(lines.last.length, greaterThan(2), reason: '$width $lines');
      }
    }
    // 규칙이 없으면 실제로 한 글자가 남는다(재현).
    expect(linesOf(korean.first, 130).last, '요?');
  });

  test('향수 이름의 오 드 퍼퓸은 "오 / 드 퍼퓸"으로 갈리지 않는다', () {
    expect(linesOf(safeWrap('옴니아 아메시스트 오 드 퍼퓸'), 120), ['옴니아 아메시스트', '오 드 퍼퓸']);
    expect(linesOf(safeWrap('디올 옴므 오 드 뚜왈렛 2020'), 90), ['디올 옴므', '오 드 뚜왈렛', '2020']);
    expect(linesOf(safeWrap('오 드 매그놀리아'), 60), ['오 드', '매그놀리아']);
    final names = [
      for (final p in sampleCatalog)
        if (RegExp(r'(^| )오 [드데] ').hasMatch(p.nameKo)) p.nameKo,
    ];
    expect(names.length, greaterThan(70));
    for (final name in names) {
      for (var width = 80.0; width <= 200; width += 10) {
        final lines = linesOf(safeWrap(name), width);
        expect(lines.join(' '), name, reason: '폭 $width: $lines');
        for (final line in lines) {
          expect(line, isNot(matches(RegExp(r'(^| )오$'))), reason: '폭 $width: $lines');
        }
      }
    }
  });

  test('일본어는 마지막 줄에 네 글자 이상 남는다', () {
    for (final text in japanese) {
      for (var width = 80.0; width <= 300; width += 10) {
        final lines = linesOf(safeWrap(text), width);
        if (lines.length > 1) {
          expect(lines.last.length, greaterThanOrEqualTo(4), reason: '$width $lines');
        }
      }
    }
  });

  test('스티커 칸의 일본어 이름·조건은 말 덩어리 사이에서만 줄이 바뀐다', () {
    final texts = [
      for (final copy in kStickerTexts.values) ...[copy.name.$3, copy.how.$3],
      for (final how in kStickerMaleHow.values) how.$3,
    ];
    expect(texts.length, greaterThan(150));
    for (final text in texts) {
      final wrapped = japaneseStickerTile(text);
      final phrases = wrapped.split(RegExp('[\u200B\n]')).map(plain).toList();
      expect(plain(wrapped), plain(text));
      // 앞에서 나눌 곳이 있으면 마지막 줄에 두 글자만 남기지 않는다.
      for (final line in wrapped.split('\n')) {
        final parts = line.split('\u200B').map(plain).toList();
        if (parts.length > 2) expect(parts.last.length, greaterThan(2), reason: '$parts');
      }
      // 두 덩어리뿐인 문구는 10자가 들어가는 칸에서 한 줄이거나, 마지막 줄이 세 글자 이상이다.
      final tile = linesOf(safeWrap(wrapped), 100);
      if (tile.length > 1) expect(tile.last.length, greaterThan(2), reason: '$tile');
      final longest = phrases.map((p) => p.length).reduce(max);
      // 칸 하나에는 10자 안팎이 들어갑니다. 덩어리가 그보다 길면 어쩔 수 없이 가운데서 나뉩니다.
      for (var width = max(longest, 9) * 10.0; width <= 140; width += 10) {
        final lines = linesOf(safeWrap(wrapped), width);
        var at = 0;
        final ends = {for (final p in phrases) at += p.length};
        var end = 0;
        for (final line in lines) {
          end += line.length;
          expect(ends, contains(end), reason: '폭 $width: $lines');
        }
      }
    }
    // 규칙이 없으면 낱말 가운데서 끊긴다(재현).
    expect(linesOf(safeWrap('7日間毎日ちがう香水'), 90), isNot(contains('香水')));
    for (final (text, lines) in [
      ('7日間毎日\u200Bちがう香水', ['7日間毎日', 'ちがう香水']),
      ('同じ香水で3種類の天気', ['同じ香水で', '3種類の天気']),
      ('お呼ばれコーデで記録', ['お呼ばれ', 'コーデで記録']),
      ('コーデを全種類着て記録', ['コーデを', '全種類着て記録']),
      ('ばっさり、新しい気分', ['ばっさり、', '新しい気分']),
      ('組み合わせを3つ保存', ['組み合わせを', '3つ保存']),
      ('同じ組み合わせを5回', ['同じ', '組み合わせを5回']),
      ('公式サイトから申請できます', ['公式サイトから', '申請できます']),
    ]) {
      expect(linesOf(safeWrap(keepJapanesePhrases(text)), 90), lines, reason: text);
    }
  });

  // 줄바꿈용으로 끼운 보이지 않는 글자에도 좁힌 자간이 붙어, 칸이 글자보다 좁아지고 끝 글자가 잘렸다
  // (12-27 iPhone 일본어, 갤럭시 한국어: "넘기다" → "넘기디").
  testWidgets('좁힌 자간 때문에 끝 글자가 잘리지 않는다', (tester) async {
    const tight = TextStyle(fontSize: 20, letterSpacing: -0.4, fontFamily: 'FlutterTest');
    Future<RenderParagraph> draw(String text, {required bool inherited}) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: inherited
                ? DefaultTextStyle(style: tight, child: app.Text(text))
                : app.Text(text, style: tight),
          ),
        ),
      );
      return tester.renderObject<RenderParagraph>(find.byType(RichText));
    }

    for (final text in ['첫 장을 넘기다', '내 향기 캐릭터의 성격과 궁합까지 모두 만나 보세요', 'ランウェイの主役', 'Runway Star']) {
      final plainText = TextPainter(
        text: TextSpan(text: text, style: tight),
        textDirection: TextDirection.ltr,
      )..layout();
      for (final inherited in [false, true]) {
        final drawn = await draw(text, inherited: inherited);
        expect(drawn.size.width, greaterThanOrEqualTo(plainText.width), reason: text);
      }
      plainText.dispose();
    }
    // 숨은 글자를 끼우지 않는 영어는 디자인대로 좁힌다.
    final english = await draw('Runway Star', inherited: false);
    expect(english.text.style?.letterSpacing, -0.4);
  });

  test('일본어 한자·가타카나 낱말은 가운데서 끊기지 않는다', () {
    const words = {
      'すべての結果と機能を使う': ['結果', '機能を'],
      'フルボトル5本・サンプル3本を超えて記録': ['5本', '3本を', '超え'],
      'すべてのコレクションとレイヤリングを使う': ['コレクション', 'レイヤリング'],
      'バックアップファイルを作る': ['ファイル'],
      '3回中2回、12時間後も香りが残りました': ['3回中2回', '12時間後'],
      // 가나 없이 한자만 있는 줄도 같다.
      'Delina · 午前\u00A08:10': ['午前 8:10'],
    };
    for (final MapEntry(key: text, value: kept) in words.entries) {
      for (var width = 90.0; width <= 300; width += 5) {
        final lines = linesOf(safeWrap(text), width);
        for (final word in kept) {
          expect(lines.any((l) => l.contains(word)), isTrue, reason: '$width $lines');
        }
      }
    }
  });

  test('보이는 글자는 바뀌지 않고, 영어·이모지·여러 문단도 그대로다', () {
    for (final text in [
      ...korean,
      ...japanese,
      'Add to your collection?',
      '향기 👩‍👩‍👦 가족',
      '첫 문단이에요.\n\n· 둘째 문단이에요.',
      '',
      ' ',
      '향',
    ]) {
      expect(plain(safeWrap(text)), text);
    }
    expect(safeWrap('Add to your collection?'), same('Add to your collection?'));
    expect(safeWrap('향기 👩‍👩‍👦 가족'), contains('👩‍👩‍👦'));
    // 칸보다 긴 가운뎃점 묶음은 점 뒤에서 나눌 수 있다.
    expect(linesOf(safeWrap('월간·3개월·전체'), 60).first, '월간·');
  });

  testWidgets('앱 Text는 원래 문구를 data와 화면 낭독기에 남기고, 한 줄 글자는 건드리지 않는다', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 120,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [app.Text('컬렉션에 담을까요?'), app.Text('한 줄 이름', maxLines: 1)],
            ),
          ),
        ),
      ),
    );
    expect(find.text('컬렉션에 담을까요?'), findsOneWidget);
    expect(find.bySemanticsLabel('컬렉션에 담을까요?'), findsOneWidget);
    final drawn = [
      for (final p in tester.renderObjectList<RenderParagraph>(find.byType(RichText)))
        p.text.toPlainText(),
    ];
    expect(drawn.first, contains('\u2060'));
    expect(drawn.last, '한 줄 이름');
    semantics.dispose();
  });

  test('화면 파일은 모두 앱 Text를 쓴다', () {
    // 나눠 둔 파일(part)은 본 파일이 가져온 Text를 씁니다.
    String importsOf(File f, String source) {
      final main = RegExp(r"^part of '(.+)';", multiLine: true).firstMatch(source)?.group(1);
      return main == null ? source : File('${f.parent.path}/$main').readAsStringSync();
    }

    final missing = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && !f.path.endsWith('app_text.dart'))
          if (f.readAsStringSync() case final source
              when RegExp(r'\bText\(').hasMatch(source) &&
                  !importsOf(f, source).contains('app_text.dart'))
            f.path,
    ];
    expect(missing, isEmpty);
  });
}
