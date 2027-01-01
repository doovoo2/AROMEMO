import 'dart:async';

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

/// PRO 창의 닫기 단추는 내려 읽어도 보이고, 일본어는 낱말 가운데서 끊기지 않는다(27-01-01 Mac 점검).
void main() {
  // iPhone 글꼴 이름으로도 실제 글꼴을 올린다. 없으면 글자마다 정사각형 폭이 되어 줄이 다르게 바뀐다.
  setUpAll(() => loadKoreanFont(also: const ['CupertinoSystemText', 'CupertinoSystemDisplay']));

  final close = find.byKey(const ValueKey('paywall-close'));
  final scroll = find.ancestor(
    of: find.byKey(const Key('paywall_benefit_stats')),
    matching: find.byType(SingleChildScrollView),
  );

  Future<List<bool>> open(
    WidgetTester tester, {
    Size size = const Size(375, 667),
    double text = 1,
    AppLang lang = AppLang.ko,
    PaywallFeature trigger = PaywallFeature.sample,
  }) async {
    final results = <bool>[];
    await bootScreen(
      tester,
      opener((c) => unawaited(showPaywallSheet(c, trigger: trigger).then(results.add))),
      lang: lang,
      billing: FakeBilling(),
      size: size,
      text: text,
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    return results;
  }

  double offset(WidgetTester tester) => tester
      .state<ScrollableState>(find.descendant(of: scroll, matching: find.byType(Scrollable)).first)
      .position
      .pixels;

  /// [text]가 말 덩어리나 띄어 쓴 자리에서만 줄을 바꾸는지 보고, 바뀐 횟수를 돌려준다.
  int expectPhraseBreaks(WidgetTester tester, Finder text, String where) {
    var wrapped = 0;
    final p = tester.renderObject<RenderParagraph>(text);
    final full = p.text.toPlainText();
    final painter = TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
    )..layout(maxWidth: p.constraints.maxWidth);
    for (var end = painter.getLineBoundary(const TextPosition(offset: 0)).end; end < full.length;) {
      wrapped++;
      final cut = '${plain(full.substring(0, end))} | ${plain(full.substring(end))}';
      expect(
        full[end] == '\n' || const {'\u200B', '\n', ' '}.contains(full[end - 1]),
        isTrue,
        reason: '$where $cut',
      );
      final next = painter
          .getLineBoundary(TextPosition(offset: full[end] == '\n' ? end + 1 : end))
          .end;
      if (next <= end) break;
      end = next;
    }
    painter.dispose();
    return wrapped;
  }

  for (final (name, size, text) in [
    ('iPhone SE', const Size(375, 667), 1.0),
    ('큰 글자', const Size(375, 667), 2.0),
    ('플립 바깥 화면', const Size(446, 493), 1.0),
    ('낮은 화면', const Size(411, 320), 1.0),
  ]) {
    testWidgets('$name: 끝까지 내려 읽어도 닫기가 제자리에 있고, 누르면 닫힌다', (tester) async {
      final results = await open(tester, size: size, text: text);
      final before = tester.getRect(close);
      await tester.drag(scroll, const Offset(0, -160));
      await settle(tester);
      expect(offset(tester), greaterThan(0));
      expect(tester.getRect(close), before);
      await tester.fling(scroll, const Offset(0, -2500), 5000);
      await settle(tester, 20);
      expect(find.text('개인정보처리방침').hitTestable(), findsOneWidget, reason: '끝까지 내려옴');
      expect(tester.getRect(close), before);
      // 글은 닫기 줄 아래에서만 보입니다.
      expect(tester.getRect(scroll).top, greaterThanOrEqualTo(before.bottom));
      await tester.tap(close.hitTestable());
      await settle(tester);
      expect(close, findsNothing);
      expect(results, [false]);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });
  }

  testWidgets('내려 읽다가 창을 가운데 높이로 낮춰도 닫기가 보인다', (tester) async {
    await open(tester);
    await tester.drag(scroll, const Offset(0, -160));
    await settle(tester);
    final top = tester.getRect(close).top;
    await tester.timedDragFrom(
      tester.getCenter(close) - const Offset(150, 30),
      const Offset(0, 200),
      const Duration(milliseconds: 600),
    );
    await settle(tester);
    final low = tester.getRect(close);
    expect(low.top, greaterThan(top + 100), reason: '창이 가운데 높이로 내려옴');
    expect(low.bottom, lessThan(667));
    await tester.drag(scroll, const Offset(0, -60));
    await settle(tester);
    expect(close.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('아주 낮은 화면에서 글자까지 크게 쓰면 닫기 줄도 함께 굴려, 글이 보일 자리를 남긴다', (tester) async {
    await open(tester, size: const Size(411, 340), text: 2);
    expect(close.hitTestable(), findsOneWidget);
    expect(find.ancestor(of: close, matching: scroll), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('일본어 iPhone: 환불 신청 안내의 끝에 마침표만 다음 줄로 넘어가지 않는다', (tester) async {
    for (final width in [320.0, 350.0, 375.0, 390.0, 430.0]) {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await open(tester, size: Size(width, 2600), lang: AppLang.ja);
      expectPhraseBreaks(
        tester,
        find.descendant(
          of: find.byKey(const ValueKey('paywall-legal-apple-refund')),
          matching: find.byType(RichText),
        ),
        '$width',
      );
      await closeScreen(tester);
      debugDefaultTargetPlatformOverride = null;
    }
  });

  for (final trigger in PaywallFeature.values) {
    testWidgets('일본어 ${trigger.name}: 제목·혜택·법정 문구가 말 덩어리와 띄어 쓴 자리에서만 줄을 바꾼다', (tester) async {
      var wrapped = 0;
      for (final width in [360.0, 375.0, 390.0, 412.0, 430.0]) {
        await open(tester, size: Size(width, 2600), lang: AppLang.ja, trigger: trigger);
        final texts = [
          shownText(plain(trigger.headline.split('\n').first)).first,
          for (final key in ['withdrawal', 'plan', 'exceptions'])
            find.descendant(
              of: find.byKey(ValueKey('paywall-legal-$key')),
              matching: find.byType(RichText),
            ),
          for (final e
              in find
                  .descendant(
                    of: find.byWidgetPredicate(
                      (w) => w.key is ValueKey<String> && '${w.key}'.contains('paywall_benefit_'),
                    ),
                    matching: find.byType(RichText),
                  )
                  .evaluate())
            find.byElementPredicate((other) => other == e),
        ];
        expect(texts.length, greaterThan(15));
        for (final f in texts) {
          wrapped += expectPhraseBreaks(tester, f, '$width');
        }
        // 화면 낭독기에는 줄바꿈용 글자 없이 읽힙니다.
        expect(find.bySemanticsLabel(RegExp('すべてのサンプルの「買う？やめる？」結果')), findsOneWidget);
        await closeScreen(tester);
      }
      expect(wrapped, greaterThan(50));
    });
  }
}
