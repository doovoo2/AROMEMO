import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/app_text.dart' show textRuler;
import 'package:fragrance_diary/widgets/look_name.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 아바타 꾸미기: 긴 옷·헤어 이름은 줄을 나눠 읽을 수 있는 크기로 보이고, 제목은 좁은 폰에서도 잘리지 않는다
/// (12-23 Mac 점검: iPhone SE 일본어 제목 '自分だけのアバ…', 이름을 한 줄에 맞추느라 4.7pt까지 작아짐).
void main() {
  setUpAll(loadKoreanFont);
  tearDown(() => L.current = AppLang.ko);

  /// 옷 카드의 안쪽 폭(카드 118 − 여백 12 − 테두리 3.2).
  const cardWidth = 102.8;

  /// 헤어 카드의 안쪽 폭(카드 110)과, 좁은 폰의 오른쪽 아래 '지금 입은 옷' 칸의 안쪽 폭(칸 92 − 여백 14 − 테두리 2).
  const hairCardWidth = 94.8;
  const railWidth = 76.0;

  /// 화면에 실제로 보이는 글자 크기([font]는 줄이기 전 크기).
  double shownSize(WidgetTester tester, Finder text, double font) =>
      font * tester.getRect(text).height / tester.renderObject<RenderParagraph>(text).size.height;

  Finder painted(String name) => find.byWidgetPredicate(
    (w) =>
        w is RichText &&
        plain(w.text.toPlainText()).replaceAll(RegExp(r'\s'), '') ==
            name.replaceAll(RegExp(r'\s'), ''),
  );

  Future<void> open(WidgetTester tester, AppLang lang, Size size) async {
    await bootScreen(
      tester,
      opener((c) => Navigator.of(c).push(AvatarEditorScreen.route())),
      lang: lang,
      size: size,
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(tester.takeException(), isNull);
  }

  for (final lang in AppLang.values) {
    for (final size in const [Size(340, 640), Size(360, 780), Size(375, 667)]) {
      testWidgets('${lang.name} $size: 제목이 말줄임 없이 다 보인다', (tester) async {
        await open(tester, lang, size);
        final title = tr('나만의 아바타', 'My own avatar');
        final box = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.text(title), matching: find.byType(RichText)),
        );
        expect(box.didExceedMaxLines, isFalse);
        expect(box.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(box.size.width));
        await closeScreen(tester);
      });
    }
  }

  Set<String> hairNames() => {
    for (final hair in [...HairStyle.women, ...HairStyle.men]) hair.label,
  };

  for (final lang in AppLang.values) {
    testWidgets('${lang.name}: 카드와 "지금 입은 옷" 칸의 모든 이름이 8pt보다 작아지지 않는다', (tester) async {
      L.current = lang;
      Future<void> check(String name, double width, double font, {double? height, int? max}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: width,
                height: height,
                child: Center(
                  child: LookName(
                    name,
                    maxLines: max,
                    style: TextStyle(fontFamily: 'Pretendard', fontSize: font, height: 1.15),
                  ),
                ),
              ),
            ),
          ),
        );
        final text = find.descendant(of: find.byType(LookName), matching: find.byType(RichText));
        final shown = tester.renderObject<RenderParagraph>(text).text.toPlainText();
        final lines = shown.split('\n').length;
        expect(lines, lessThanOrEqualTo(max ?? (lang == AppLang.ko ? 1 : 2)), reason: name);
        expect(shownSize(tester, text, font), greaterThanOrEqualTo(8), reason: shown);
      }

      for (final preset in AvatarLook.planned) {
        await check(preset.label, cardWidth, 10.2, height: LookName.cardHeight);
        await check(preset.label, railWidth, 10.2, max: 3);
      }
      for (final name in hairNames()) {
        await check(name, hairCardWidth, 10.2, height: LookName.cardHeight);
        await check('✂️\u00A0$name', railWidth, 9.4, max: 3);
      }
    });
  }

  // 고른 옷과 헤어의 이름이 모두 긴 때. 되돌리기 단추까지 떠 있어 자리가 가장 좁습니다.
  for (final lang in AppLang.values) {
    for (final size in const [Size(340, 640), Size(360, 780), Size(375, 667)]) {
      for (final text in const [1.0, 1.5]) {
        testWidgets('${lang.name} $size 글자 $text배: 지금 입은 옷·헤어 이름이 작아지거나 단추와 겹치지 않는다', (
          tester,
        ) async {
          L.current = lang;
          final longest = AvatarLook.all.reduce((a, b) => b.label.length > a.label.length ? b : a);
          final (face, hair) = [
            for (final f in FaceStyle.forGender(male: longest.male))
              for (final h in HairStyle.forFace(f))
                if (h.id != f.firstHair) (f, h),
          ].reduce((a, b) => b.$2.label.length > a.$2.label.length ? b : a);
          final container = await bootScreen(
            tester,
            opener((c) => Navigator.of(c).push(AvatarEditorScreen.route())),
            lang: lang,
            size: size,
            text: text,
          );
          container
              .read(avatarProvider.notifier)
              .save(Avatar(male: longest.male, lookId: longest.id, faceId: face.id));
          await tester.tap(find.text('open'));
          await settle(tester);
          await tester.tap(find.text(tr('헤어', 'Hair')));
          await settle(tester);
          // 카드 줄은 보이는 만큼만 만들어지므로, 그 카드가 나올 때까지 옆으로 넘깁니다.
          final cards = find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
          );
          final card = find.descendant(of: cards, matching: painted(hair.label));
          await tester.scrollUntilVisible(card, 150, scrollable: cards.last, maxScrolls: 40);
          await tester.ensureVisible(card.last);
          await settle(tester, 2);
          await tester.tap(card.last);
          await settle(tester);
          expect(tester.takeException(), isNull);

          final undo = tester.getRect(find.byKey(const ValueKey('avatar-undo')));
          final rail = find.byWidgetPredicate(
            (w) => w is RichText && plain(w.text.toPlainText()).startsWith('✂️'),
          );
          final outfit = painted(longest.label);
          expect(tester.getRect(outfit).top, greaterThan(undo.bottom));
          expect(tester.getRect(rail).bottom, lessThan(size.height));
          if (text == 1) {
            expect(shownSize(tester, outfit, 10.2), greaterThanOrEqualTo(8), reason: longest.label);
            expect(shownSize(tester, rail, 9.4), greaterThanOrEqualTo(8));
            expect(shownSize(tester, card.last, 10.2), greaterThanOrEqualTo(8));
          }
          await closeScreen(tester);
        });
      }
    }
  }

  // 12-30: 360폭에서 "의상 …", "얼굴·피…"처럼 잘려 무엇을 고르는 칸인지 알 수 없었음.
  for (final lang in AppLang.values) {
    for (final size in const [Size(340, 640), Size(360, 780), Size(375, 667)]) {
      testWidgets('${lang.name} $size: 아래 네 탭의 이름이 잘리지 않는다', (tester) async {
        await open(tester, lang, size);
        for (final name in [
          tr('스타일', 'Style'),
          tr('헤어', 'Hair'),
          tr('의상 컬러', 'Colors'),
          tr('얼굴·피부', 'Face'),
        ]) {
          final box = tester.renderObject<RenderParagraph>(painted(name).last);
          expect(
            box.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(box.size.width + .5),
            reason: name,
          );
          expect(shownSize(tester, painted(name).last, 11), greaterThanOrEqualTo(8), reason: name);
        }
        await closeScreen(tester);
      });
    }
  }

  test('영어 옷 갈래 이름은 대문자로 시작한다', () {
    L.current = AppLang.en;
    for (final c in LookCategory.values) {
      expect(c.label, matches(RegExp('^[A-Z]')), reason: c.name);
    }
  });

  // 12-29 Mac 점검: iPhone SE에서 "비즈니스 캐주얼"이 한 줄에 맞추느라 아주 작아짐.
  for (final lang in AppLang.values) {
    for (final size in const [Size(340, 640), Size(360, 780), Size(375, 667)]) {
      testWidgets('${lang.name} $size: 옷 갈래 이름이 8pt보다 작아지지 않는다', (tester) async {
        await open(tester, lang, size);
        for (final male in const [false, true]) {
          await tester.tap(find.text(male ? tr('남성', 'Men') : tr('여성', 'Women')));
          await settle(tester);
          for (final c in LookCategory.forGender(male: male)) {
            final name = painted(c.label);
            expect(name, findsOneWidget, reason: c.label);
            expect(shownSize(tester, name, 10.5), greaterThanOrEqualTo(8), reason: c.label);
          }
        }
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
    }
  }

  test('옷 이름은 언어마다 겹치지 않고, 영어·일본어에 한글이 섞이지 않는다', () {
    for (final lang in AppLang.values) {
      L.current = lang;
      for (final male in [false, true]) {
        final names = [
          for (final l in AvatarLook.planned)
            if (l.male == male) l.label,
        ];
        expect(names.toSet(), hasLength(names.length), reason: lang.name);
        if (lang != AppLang.ko) expect(names.join(), isNot(matches('[가-힣]')));
      }
      if (lang != AppLang.ko) {
        for (final s in [
          for (final c in LookCategory.values) c.label,
          for (final f in [...FaceStyle.women, ...FaceStyle.men]) f.label,
          ...hairNames(),
        ]) {
          expect(s, isNot(matches('[가-힣]')));
        }
      }
    }
  });

  testWidgets('이름의 폭은 그릴 때와 같은 언어·굵기로 잰다', (tester) async {
    late TextPainter painter;
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('ja'),
        delegates: const [DefaultWidgetsLocalizations.delegate],
        child: MediaQuery(
          data: const MediaQueryData(boldText: true, textScaler: TextScaler.linear(1.3)),
          child: Builder(
            builder: (context) {
              painter = textRuler(context, const TextStyle(fontSize: 10.2));
              return const LookName('ピーチフローラルラップ', style: TextStyle(fontSize: 10.2));
            },
          ),
        ),
      ),
    );
    final drawn = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.byType(LookName), matching: find.byType(RichText)),
    );
    expect(drawn.locale, const Locale('ja'));
    expect(painter.locale, drawn.locale);
    expect(painter.textScaler, drawn.textScaler);
    final style = painter.text!.style!;
    expect(style.fontWeight, drawn.text.style!.fontWeight);
    expect(style.fontSize, drawn.text.style!.fontSize);
    expect(style.fontFamily, drawn.text.style!.fontFamily);
    expect(style.letterSpacing, drawn.text.style!.letterSpacing);
    painter.dispose();
  });

  test('일본어 이름은 가나가 정사각형인 글꼴(iPhone)로도 8pt보다 작아지지 않는다', () {
    L.current = AppLang.ja;
    // 가나·한자는 글자 크기만큼, 나머지(띄어쓰기·영문·'·')는 절반으로 재는 자.
    double Function(String) ruler(double font) =>
        (s) => s.runes.fold(0, (w, r) => w + (r > 0x2E80 || r == 0xD7 ? font : font / 2));
    void check(String name, double width, double font, int maxLines) {
      final measure = ruler(font);
      final lines = lookNameLines(name, width, measure, maxLines: maxLines);
      final widest = lines.map(measure).reduce((a, b) => a > b ? a : b);
      expect(
        font * width / (widest > width ? widest : width),
        greaterThanOrEqualTo(8),
        reason: '$lines',
      );
      expect(lines.length, lessThanOrEqualTo(maxLines));
    }

    for (final preset in AvatarLook.planned) {
      check(preset.label, cardWidth, 10.2, 2);
      check(preset.label, railWidth, 10.2, 3);
    }
    for (final name in hairNames()) {
      check(name, hairCardWidth, 10.2, 2);
      check('✂️\u00A0$name', railWidth, 9.4, 3);
    }
  });

  test('세 줄까지 쓰는 자리에서도 필요한 만큼만 나누고, 앞말에 붙는 글자는 줄 앞에 오지 않는다', () {
    double measure(String s) => s.length * 10.0;
    List<String> three(String name, double width) =>
        lookNameLines(name, width, measure, maxLines: 3);
    expect(three('Beige jacket', 120), ['Beige jacket']);
    expect(three('Beige jacket, miniskirt', 130), ['Beige jacket,', 'miniskirt']);
    expect(three('Knee-length lavender chiffon wrap', 120), [
      'Knee-length',
      'lavender',
      'chiffon wrap',
    ]);
    expect(three('ラベンダーパーカー×バイカーショーツ', 80), ['ラベンダー', 'パーカー×', 'バイカーショーツ']);
    expect(three('네이비 가디건 무릎 플레어', 80), ['네이비 가디건', '무릎 플레어']);
    // 가위 그림만 첫 줄에 남기지 않습니다.
    expect(lookNameLines('✂️\u00A0기본 · 긴 S컬', 90, measure), ['✂️\u00A0기본 ·', '긴 S컬']);
    expect(lookNameLines('✂️\u00A0ハイトップフェード', 90, measure), ['✂️\u00A0ハイトップ', 'フェード']);
  });

  test('한 줄에 들어가면 나누지 않고, 넘치면 낱말 사이에서만 나눈다', () {
    // 글자 하나를 10으로 재는 자.
    double measure(String s) => s.length * 10.0;
    expect(lookNameLines('ベージュチノ', 100, measure), ['ベージュチノ']);
    expect(lookNameLines('チャコールスタジャン×ワイドジーンズ', 100, measure), ['チャコールスタジャン×', 'ワイドジーンズ']);
    expect(lookNameLines('チャコールジャケットミニセットアップ', 100, measure), ['チャコールジャケット', 'ミニセットアップ']);
    expect(lookNameLines('Navy cardigan and flared skirt', 180, measure), [
      'Navy cardigan',
      'and flared skirt',
    ]);
    expect(lookNameLines('Beige jacket, miniskirt', 180, measure), ['Beige jacket,', 'miniskirt']);
    expect(lookNameLines('Supercalifragilistic', 100, measure), ['Supercalifragilistic']);
  });

  testWidgets('한국어 옷 이름은 길어도 한 줄로 두고 카드 높이도 그대로다', (tester) async {
    expect(LookName.cardHeight, 18);
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: SizedBox(width: 60, child: LookName('네이비 가디건 무릎 플레어'))),
      ),
    );
    expect(find.text('네이비 가디건 무릎 플레어'), findsOneWidget);
  });

  testWidgets('화면 낭독기는 줄을 나누기 전 이름을 읽는다', (tester) async {
    L.current = AppLang.en;
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: SizedBox(width: 60, child: LookName('Navy cardigan and flared skirt'))),
      ),
    );
    expect(find.bySemanticsLabel('Navy cardigan and flared skirt'), findsOneWidget);
  });
}
