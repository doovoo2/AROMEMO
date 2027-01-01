import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/legal_links.dart';
import 'package:fragrance_diary/features/auth/login_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_auth_backend.dart';
import 'support/screen_boot.dart';

/// 로그인 화면: 나이 확인을 답 없이 닫을 때, 언어 단추·약관 링크(12-22 점검 12·14·15·19번).
void main() {
  // iPhone 글꼴 이름으로도 실제 글꼴을 올린다. 없으면 글자마다 정사각형 폭이 되어 줄이 다르게 바뀐다.
  setUpAll(() => loadKoreanFont(also: const ['CupertinoSystemText', 'CupertinoSystemDisplay']));

  const under14 = 'Aromemo는 만 14세 이상만 이용할 수 있어요';
  final google = find.byKey(const Key('login_btn_google'));
  final dialog = find.byKey(const Key('age14_dialog'));

  group('나이 확인', () {
    testWidgets('답하지 않고 닫으면 안내도 저장도 하지 않고, 다시 누르면 다시 묻는다', (tester) async {
      final auth = FakeAuthBackend();
      final c = await bootScreen(tester, const LoginScreen(), auth: auth);
      await tester.tap(google);
      await settle(tester, 3);
      expect(dialog, findsOneWidget);
      await tester.tapAt(const Offset(8, 8));
      await settle(tester, 3);
      expect(dialog, findsNothing);
      expect(shownText(under14), findsNothing);
      expect(c.read(under14Provider), isFalse);
      expect(c.read(age14ConfirmedProvider), isFalse);
      expect(auth.signIns, 0);
      await tester.tap(google);
      await settle(tester, 3);
      expect(dialog, findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('아니요를 고르면 지금처럼 알리고 저장하며 로그인하지 않는다', (tester) async {
      final auth = FakeAuthBackend();
      final c = await bootScreen(tester, const LoginScreen(), auth: auth);
      await tester.tap(google);
      await settle(tester, 3);
      await tester.tap(find.byKey(const Key('age14_btn_no')));
      await settle(tester, 3);
      expect(shownText(under14), findsOneWidget);
      expect(c.read(under14Provider), isTrue);
      expect(c.read(age14ConfirmedProvider), isFalse);
      expect(auth.signIns, 0);
      await closeScreen(tester);
    });
  });

  group('언어 단추', () {
    for (final (width, text) in const [(320.0, 2.0), (320.0, 1.0), (360.0, 2.0)]) {
      for (final pop in [false, true]) {
        testWidgets('${width.round()}폭 ×$text ${pop ? '설정에서' : '첫 화면'}: 옆으로 넘치지 않는다', (
          tester,
        ) async {
          await bootScreen(
            tester,
            LoginScreen(popOnComplete: pop),
            size: Size(width, 640),
            text: text,
          );
          expect(tester.takeException(), isNull);
          expect(tester.getRect(find.text('日本語')).right, lessThanOrEqualTo(width - 26));
          await closeScreen(tester);
        });
      }
    }

    testWidgets('높이 44 이상에서 눌리고, 고른 언어를 화면 낭독기가 안다', (tester) async {
      final semantics = tester.ensureSemantics();
      final c = await bootScreen(tester, const LoginScreen());
      for (final (label, chosen) in [('한국어', true), ('EN', false), ('日本語', false)]) {
        final data = tappableSemantics(tester, label).single;
        expect(data.rect.height, greaterThanOrEqualTo(44), reason: label);
        expect(data.flagsCollection.isButton, isTrue, reason: label);
        expect(
          data.flagsCollection.isSelected,
          chosen ? Tristate.isTrue : Tristate.isFalse,
          reason: label,
        );
      }
      // 글자 위아래 빈 곳을 눌러도 바뀝니다.
      await tester.tapAt(tester.getCenter(find.text('EN')) - const Offset(0, 20));
      await settle(tester, 2);
      expect(c.read(appLangProvider), AppLang.en);
      semantics.dispose();
      await closeScreen(tester);
    });
  });

  // iPhone SE에서 '保存さ / れます。'로 갈렸습니다(27-01-01 Mac 점검).
  testWidgets('일본어 iPhone: 기기 보관 안내는 말 덩어리에서만 줄을 바꾼다', (tester) async {
    for (final width in [320.0, 360.0, 375.0, 390.0, 402.0, 430.0]) {
      for (final text in [1.0, 1.3, 2.0]) {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        await bootScreen(
          tester,
          const LoginScreen(),
          lang: AppLang.ja,
          size: Size(width, 2400),
          text: text,
        );
        expectPhraseBreaks(tester, shownText('ログインしても日記と写真はこの端末にのみ保存されます。'), '$width ×$text');
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
        debugDefaultTargetPlatformOverride = null;
      }
    }
  });

  testWidgets('약관 링크는 높이 44 이상에서 눌린다', (tester) async {
    final opened = <Uri>[];
    await bootScreen(
      tester,
      const LoginScreen(),
      overrides: [
        legalUrlLauncherProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
    );
    for (final key in const [Key('login_link_privacy'), Key('login_link_terms')]) {
      expect(tester.getSize(find.byKey(key)).height, greaterThanOrEqualTo(44));
    }
    await tester.tapAt(tester.getCenter(find.text('이용약관')) + const Offset(0, 20));
    await settle(tester, 1);
    expect(opened, [LegalLinks.terms(AppLang.ko)]);
    await closeScreen(tester);
  });

  // 누르는 영역만 넓혔으므로 글자와 단추가 놓인 자리는 고치기 전(d612526) 그대로여야 합니다.
  for (final (pop, before) in const [
    (
      false,
      {
        '한국어': 174.0,
        'EN': 174.0,
        'AROMEMO': 328.5,
        '개인정보처리방침': 664.0,
        '이용약관': 664.0,
        'google': 484.0,
      },
    ),
    (
      true,
      {
        '한국어': 174.0,
        'EN': 174.0,
        'AROMEMO': 336.5,
        '개인정보처리방침': 672.0,
        '이용약관': 672.0,
        'google': 492.0,
      },
    ),
  ]) {
    testWidgets('보이는 자리는 그대로다 (${pop ? '설정에서' : '첫 화면'})', (tester) async {
      await bootScreen(tester, LoginScreen(popOnComplete: pop));
      final now = {
        for (final t in ['한국어', 'EN', 'AROMEMO', '개인정보처리방침', '이용약관'])
          t: tester.getCenter(find.text(t)).dy,
        'google': tester.getCenter(google).dy,
      };
      expect(now.keys, before.keys);
      for (final MapEntry(:key, :value) in before.entries) {
        expect(now[key], closeTo(value, 0.6), reason: key);
      }
      await closeScreen(tester);
    });
  }
}
