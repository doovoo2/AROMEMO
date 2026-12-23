import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/large_title_header.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 12-22 점검 12번: 휴대폰 글자를 크게 했을 때 겹치거나 잘리던 곳(기록·첫 화면·기록 탭).
/// '넘침 오류'가 나지 않는 겹침과 글자 잘림까지 봅니다.
Finder _type(String name) => find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

/// [within] 안의 글자가 제 높이만큼 자리를 받았는지(위아래가 잘리지 않았는지) 봅니다.
void _expectNotCut(WidgetTester tester, Finder within, String where) {
  final texts = find.descendant(of: within, matching: find.byType(RichText));
  expect(texts, findsWidgets, reason: where);
  for (final e in texts.evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    final text = plain(p.text.toPlainText());
    expect(p.size.height + 0.01, greaterThanOrEqualTo(p.textSize.height), reason: '$where: $text');
    expect(p.didExceedMaxLines, isFalse, reason: '$where: $text');
  }
}

/// 확대·축소까지 반영한, 화면에 실제로 그려진 자리.
Rect _shownRect(RenderBox box) =>
    MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);

/// [text]가 [frame] 안에 다 들어 있는지.
void _expectInside(Rect frame, Rect text, String where) {
  final f = frame.inflate(0.5);
  expect(
    f.contains(text.topLeft) && f.contains(text.bottomRight),
    isTrue,
    reason: '$where: $text in $frame',
  );
}

void main() {
  for (final (name, screen) in [('오늘', const HomeScreen())]) {
    testWidgets('$name 머리글: 글자를 키워도 날짜 줄이 위의 앱 이름과 겹치지 않는다', (tester) async {
      for (final size in [const Size(360, 740), const Size(884, 1104)]) {
        for (final (scale, lang) in [
          (1.0, AppLang.ko),
          (1.5, AppLang.ko),
          (1.6, AppLang.en),
          (2.0, AppLang.ko),
          (2.0, AppLang.ja),
        ]) {
          await bootScreen(
            tester,
            Scaffold(body: screen),
            lang: lang,
            collection: {ownedPerfume},
            pro: paid,
            size: size,
            text: scale,
          );
          final where = '$size $scale $lang';
          final header = find.byWidgetPredicate(
            (w) => w is SliverPersistentHeader && w.delegate is LargeTitleHeaderDelegate,
          );
          final delegate =
              tester.widget<SliverPersistentHeader>(header).delegate as LargeTitleHeaderDelegate;
          Rect rectOf(String s) => tester.getRect(
            find.descendant(of: header, matching: shown(plain(s)), skipOffstage: false),
          );
          final subtitle = rectOf(delegate.subtitle!);
          final title = rectOf(delegate.title);
          final icon = tester.getRect(
            find.descendant(of: header, matching: find.byType(Image)).first,
          );
          for (final brand in [icon, rectOf('AROMEMO'), rectOf('My Fragrance Diary')]) {
            expect(subtitle.top, greaterThanOrEqualTo(brand.bottom), reason: where);
          }
          expect(title.top, greaterThanOrEqualTo(subtitle.bottom - 0.01), reason: where);
          // 겹치지 않게 하더라도 기본 크기보다 작아지지는 않습니다.
          final p = tester.renderObject<RenderParagraph>(
            find.descendant(of: header, matching: shown(delegate.title)),
          );
          expect(p.textScaler.scale(34), greaterThanOrEqualTo(34), reason: where);
          await closeScreen(tester);
        }
      }
    });
  }

  testWidgets('오늘 머리글: 큰 글자로 접히는 동안에도 앱 이름과 날짜가 또렷한 채로 겹치지 않는다', (tester) async {
    await bootScreen(
      tester,
      const Scaffold(body: HomeScreen()),
      collection: {ownedPerfume},
      pro: paid,
      size: const Size(360, 740),
      text: 2,
    );
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    final header = find.byWidgetPredicate(
      (w) => w is SliverPersistentHeader && w.delegate is LargeTitleHeaderDelegate,
    );
    final delegate =
        tester.widget<SliverPersistentHeader>(header).delegate as LargeTitleHeaderDelegate;
    for (var offset = 0.0; offset <= 120; offset += 4) {
      position.jumpTo(offset);
      await tester.pump();
      final brand = find.descendant(of: header, matching: shown('My Fragrance Diary'));
      if (brand.evaluate().isEmpty) continue;
      final opacity = tester
          .widget<Opacity>(find.ancestor(of: brand, matching: find.byType(Opacity)).first)
          .opacity;
      if (opacity < 0.25) continue;
      final icon = tester.getRect(find.descendant(of: header, matching: find.byType(Image)).first);
      final subtitle = tester.getRect(
        find.descendant(of: header, matching: shown(plain(delegate.subtitle!))),
      );
      expect(subtitle.top, greaterThanOrEqualTo(icon.bottom - 0.5), reason: '$offset $opacity');
    }
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('향수 머리글: 한 줄 제목이 글자를 키워도 잘리지 않고 아래 검색칸과 겹치지 않는다', (tester) async {
    for (final (scale, lang) in [
      (1.0, AppLang.ko),
      (1.5, AppLang.en),
      (2.0, AppLang.ko),
      (2.0, AppLang.ja),
    ]) {
      await bootScreen(
        tester,
        const Scaffold(body: CatalogScreen()),
        lang: lang,
        collection: {ownedPerfume},
        pro: paid,
        size: const Size(360, 740),
        text: scale,
      );
      final where = '$scale $lang';
      final header = find.byWidgetPredicate(
        (w) => w is SliverPersistentHeader && w.delegate is CompactTitleHeaderDelegate,
      );
      final delegate =
          tester.widget<SliverPersistentHeader>(header).delegate as CompactTitleHeaderDelegate;
      final title = find.descendant(of: header, matching: shown(delegate.title));
      expect(
        tester.getRect(title).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(TextField).first).top),
        reason: where,
      );
      final p = tester.renderObject<RenderParagraph>(title);
      expect(p.didExceedMaxLines, isFalse, reason: where);
      expect(p.size.height + 0.01, greaterThanOrEqualTo(p.textSize.height), reason: where);
      await closeScreen(tester);
    }
  });

  testWidgets('기록 시트: "언제?" 칩과 저장 단추 글자가 잘리지 않고 "향수 추가" 칸이 넘치지 않는다', (tester) async {
    for (final (scale, lang) in [
      (1.0, AppLang.ko),
      (1.5, AppLang.ko),
      (2.0, AppLang.ko),
      (2.0, AppLang.en),
      (2.0, AppLang.ja),
    ]) {
      for (final collection in [
        {ownedPerfume, 'byredo_blanche'},
        <String>{},
      ]) {
        // 담은 향수가 없으면 시트 대신 향수 찾기가 열리므로, 연 뒤에 비워 빈 칸을 봅니다.
        final c = await bootScreen(
          tester,
          recordOpener(perfume: null),
          lang: lang,
          collection: {ownedPerfume, ...collection},
          pro: paid,
          size: const Size(360, 740),
          text: scale,
        );
        await openRecordSheet(tester);
        if (collection.isEmpty) {
          c.read(collectionProvider.notifier).remove(ownedPerfume);
          await settle(tester, 4);
        }
        final where = '$scale $lang ${collection.length}';
        _expectNotCut(tester, _type('OccasionChip'), where);
        _expectNotCut(tester, _type('_SaveButton'), where);
        // 담은 향수가 있으면 맨 위의 '추가'로 더하므로, 빈 칸 안내 옆에만 있습니다.
        expect(_type('_AddPerfumeTile'), collection.isEmpty ? findsOneWidget : findsNothing);
        if (collection.isEmpty) {
          await tester.ensureVisible(_type('_AddPerfumeTile'));
          await settle(tester, 2);
          _expectNotCut(tester, _type('_AddPerfumeTile'), where);
          final tile = tester.getRect(_type('_AddPerfumeTile'));
          for (final e
              in find
                  .descendant(of: _type('_AddPerfumeTile'), matching: find.byType(RichText))
                  .evaluate()) {
            final box = e.renderObject! as RenderBox;
            _expectInside(tile, _shownRect(box), where);
          }
          _expectNotCut(
            tester,
            find.ancestor(of: _type('_AddPerfumeTile'), matching: find.byType(Row)).first,
            where,
          );
        }
        // 테스트 글꼴은 영어가 실제보다 두 배 가까이 넓어 2배에서 옆으로 넘칩니다(large_text_overflow_test 참고).
        final overflow = tester.takeException();
        if (lang != AppLang.en) expect(overflow, isNull, reason: where);
        await closeScreen(tester);
      }
    }
  });

  testWidgets('첫 화면: "지금 향수 뿌리기"가 글자를 키워도 다 보인다', (tester) async {
    for (final width in [320.0, 360.0, 412.0]) {
      for (final (scale, lang, label) in [
        (1.0, AppLang.ko, '지금 향수 뿌리기'),
        (1.0, AppLang.en, 'Spray perfume now'),
        (1.0, AppLang.ja, null),
        (1.3, AppLang.ko, '지금 향수 뿌리기'),
        (2.0, AppLang.ko, '지금 향수 뿌리기'),
        (2.0, AppLang.en, 'Spray perfume now'),
        (2.0, AppLang.ja, null),
      ]) {
        await bootScreen(
          tester,
          const Scaffold(body: HomeScreen()),
          lang: lang,
          collection: {ownedPerfume},
          pro: paid,
          size: Size(width, 800),
          text: scale,
        );
        final where = '$width $scale $lang';
        final button = find.byWidgetPredicate((w) => w is FilledButton).first;
        final text = find.descendant(
          of: button,
          matching: find.byWidgetPredicate(
            (w) => w is RichText && plain(w.text.toPlainText()).length > 3,
          ),
        );
        if (label != null) expect(plain(tester.widget<RichText>(text).text.toPlainText()), label);
        _expectInside(tester.getRect(button), tester.getRect(text), where);
        final p = tester.renderObject<RenderParagraph>(text);
        expect(p.didExceedMaxLines, isFalse);
        expect(p.size.height, greaterThanOrEqualTo(p.textSize.height));
        // 다 보이게 줄이더라도 읽을 수 있는 크기(글자 10px 이상)는 지킵니다.
        if (lang != AppLang.en) {
          expect(tester.getRect(text).height, greaterThanOrEqualTo(14.5), reason: where);
        }
        await closeScreen(tester);
      }
    }
  });

  testWidgets('첫 화면: 기본 글자 크기에서 오늘 기록 줄이 말줄임 없이 다 보인다', (tester) async {
    for (final width in [320.0, 360.0, 390.0]) {
      for (final (lang, line) in [
        (AppLang.ko, '1번 기록 · 총 3회'),
        (AppLang.en, '1 log · 3 sprays'),
        (AppLang.ja, '1回記録 · 合計3回'),
      ]) {
        final c = await bootScreen(
          tester,
          const Scaffold(body: HomeScreen()),
          lang: lang,
          collection: {ownedPerfume},
          pro: paid,
          size: Size(width, 800),
        );
        c
            .read(logsProvider.notifier)
            .add(
              SprayLog(
                id: 'a',
                perfumeId: ownedPerfume,
                sprayedAt: DateTime.now(),
                occasion: Occasion.custom,
                points: const {BodyPart.chest: 3},
              ),
            );
        await settle(tester, 3);
        final text = shown(line);
        expect(text, findsOneWidget, reason: '$width $lang');
        expect(tester.renderObject<RenderParagraph>(text).didExceedMaxLines, isFalse);
        expect(tester.getRect(text).right, lessThanOrEqualTo(width - 16 - 16 + 0.5));
        await closeScreen(tester);
      }
    }
  });

  testWidgets('첫 화면: 기본 글자 크기에서 날씨 카드 제목이 말줄임 없이 다 보인다', (tester) async {
    for (final width in [320.0, 360.0, 375.0]) {
      for (final (lang, mine, all) in [
        (AppLang.ko, '날씨 맞춤 Top 3', '날씨 추천 Top 3'),
        (AppLang.en, 'My weather Top 3', 'Weather Top 3'),
        (AppLang.ja, '天気に合う3選', '天気のおすすめ'),
      ]) {
        for (final owned in [true, false]) {
          await bootScreen(
            tester,
            const Scaffold(body: HomeScreen()),
            lang: lang,
            collection: {if (owned) ownedPerfume},
            pro: paid,
            size: Size(width, 1400),
          );
          final title = shown(owned ? mine : all);
          expect(title, findsOneWidget, reason: '$width $lang $owned');
          expect(
            tester.renderObject<RenderParagraph>(title).didExceedMaxLines,
            isFalse,
            reason: '$width $lang $owned',
          );
          expect(tester.takeException(), isNull);
          await closeScreen(tester);
        }
      }
    }
  });

  testWidgets('기록 탭: 달 이름·장 수와 "통계" 글자가 잘리지 않는다', (tester) async {
    for (final (scale, lang) in [
      (1.0, AppLang.ko),
      (1.5, AppLang.ko),
      (2.0, AppLang.ko),
      (2.0, AppLang.ja),
    ]) {
      await bootScreen(
        tester,
        const Scaffold(body: HistoryScreen()),
        lang: lang,
        collection: {ownedPerfume},
        pro: paid,
        size: const Size(360, 740),
        text: scale,
      );
      _expectNotCut(tester, _type('_MonthRow'), '$scale $lang');
      _expectNotCut(tester, _type('_StatsButton'), '$scale $lang');
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    }
  });
}
