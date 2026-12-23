import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/widgets/look_name.dart';
import 'package:fragrance_diary/widgets/signature_watercolor_avatar.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 아바타 꾸미기: 긴 옷 이름은 두 줄로 나눠 읽을 수 있는 크기로 보이고, 제목은 좁은 폰에서도 잘리지 않는다
/// (12-23 Mac 점검: iPhone SE 일본어 제목 '自分だけのアバ…', 영어·일본어 옷 이름이 한 줄에 맞추느라 아주 작아짐).
void main() {
  setUpAll(loadKoreanFont);
  tearDown(() => L.current = AppLang.ko);

  /// 옷 카드의 안쪽 폭(카드 118 − 여백 12 − 테두리 3.2).
  const cardWidth = 102.8;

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

  testWidgets('영어·일본어 옷 이름은 모두 두 줄 안에서 8pt보다 작아지지 않는다', (tester) async {
    for (final lang in [AppLang.en, AppLang.ja]) {
      L.current = lang;
      for (final preset in WcStylePreset.all) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: cardWidth,
                height: LookName.cardHeight,
                child: Center(
                  child: LookName(
                    preset.label,
                    style: const TextStyle(fontFamily: 'Pretendard', fontSize: 10.2, height: 1.15),
                  ),
                ),
              ),
            ),
          ),
        );
        final text = find.descendant(of: find.byType(LookName), matching: find.byType(RichText));
        final box = tester.renderObject<RenderParagraph>(text);
        final shown = box.text.toPlainText();
        expect(shown.split('\n').length, lessThanOrEqualTo(2), reason: preset.label);
        final scale = tester.getRect(text).height / box.size.height;
        expect(10.2 * scale, greaterThanOrEqualTo(8), reason: '${lang.name} $shown');
      }
    }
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
