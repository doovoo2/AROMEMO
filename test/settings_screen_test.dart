import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/app_version.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/legal_links.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/features/settings/settings_rows.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';
import 'support/record_harness.dart';
import 'support/screen_boot.dart' as signed show bootScreen;
import 'support/settings_harness.dart';

/// 2026-12-23 설정 화면 새 배치: 묶음 다섯 개, 처음부터 다 펼친 창, 두세 가지를 고르는 작은 창.
const _sizes = {
  'small': Size(320, 568),
  'phone': Size(360, 740),
  'fold_outer': Size(372, 900),
  'fold_inner': Size(832, 714),
  'flip_cover': Size(340, 330),
};

final _opener = Builder(
  builder: (context) => Center(
    child: TextButton(onPressed: () => showSettingsSheet(context), child: const Text('open')),
  ),
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(find.byType(SettingsFrame), findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder item) async {
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

ScrollPosition _scroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: find.byType(SettingsFrame), matching: find.byType(Scrollable)).first,
    )
    .position;

void main() {
  test('설정에 보이는 버전은 pubspec.yaml과 같다', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(line.split(':').last.trim().split('+').first, appVersion);
  });

  for (final MapEntry(key: name, value: size) in _sizes.entries) {
    for (final lang in AppLang.values) {
      testWidgets('$name ${lang.name}: 맨 아래 글자까지 화면 안에 보이고, 넘치거나 한글이 섞이지 않는다', (tester) async {
        for (final text in [1.0, 1.5]) {
          await bootScreen(tester, _opener, lang: lang, pro: free, size: size, text: text);
          // 휴대폰 아래쪽 단추 줄.
          tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
          tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
          await tester.pump();
          await _open(tester);
          expect(tester.takeException(), isNull);
          final position = _scroll(tester);
          for (var at = 0.0; ; at += position.viewportDimension) {
            position.jumpTo(at.clamp(0, position.maxScrollExtent));
            await tester.pump();
            expect(tester.takeException(), isNull, reason: '$at');
            if (at >= position.maxScrollExtent) break;
          }
          final last = shownContaining(
            tr('자체 제작 스튜디오 에셋', 'original in-house studio assets', '自社制作のアセット'),
          );
          expect(
            tester.getRect(last).bottom,
            lessThanOrEqualTo(size.height - 48),
            reason: '×$text: 마지막 줄이 휴대폰 아래쪽 단추에 가려진다',
          );
          // 제목과 닫기는 끝까지 내려도 그대로 있습니다.
          expect(
            find.byTooltip(tr('닫기', 'Close', '閉じる')).hitTestable(),
            findsOneWidget,
            reason: '×$text',
          );
          if (lang != AppLang.ko) {
            for (final e in find.byType(RichText).evaluate()) {
              final value = plain((e.widget as RichText).text.toPlainText());
              if (value == '언어 · Language · 言語') continue;
              expect(value, isNot(matches('[가-힣]')));
            }
          }
          await closeScreen(tester);
        }
      });
    }
  }

  testWidgets('다 펼친 채로 열리고, 닫기 단추로 닫힌다', (tester) async {
    await bootScreen(tester, _opener, pro: free);
    await _open(tester);
    expect(tester.getTopLeft(find.byType(SettingsFrame)).dy, lessThan(844 * 0.15));
    expect(shown('꾸미기').hitTestable(), findsOneWidget);
    expect(shown('내 일기 지키기').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsFrame), findsNothing);
  });

  testWidgets('언어는 작은 창에서 고르면 바로 바뀌고, 지금 언어에 표시가 있다', (tester) async {
    final handle = tester.ensureSemantics();
    final c = await bootScreen(tester, _opener, pro: free);
    await _open(tester);
    await _tap(tester, shown('언어 · Language · 言語'));
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.byIcon(Icons.check_rounded)), findsOneWidget);
    expect(
      semanticsNamed(tester, '한국어').single.getSemanticsData().flagsCollection.isSelected,
      Tristate.isTrue,
    );
    await tester.tap(shown('日本語'));
    await tester.pumpAndSettle();
    expect(c.read(appLangProvider), AppLang.ja);
    expect(sheet, findsNothing);
    handle.dispose();
    await closeScreen(tester);
  });

  testWidgets('앱 색과 화면 효과 줄이기는 누르면 바로 저장된다', (tester) async {
    final handle = tester.ensureSemantics();
    final c = await bootScreen(tester, _opener, pro: free);
    await _open(tester);
    expect(shown(AppPreset.floral.mood), findsOneWidget);
    for (final preset in [AppPreset.woody, AppPreset.floral]) {
      await tester.tap(find.bySemanticsLabel('${preset.label} 컬러'));
      await tester.pumpAndSettle();
      expect(c.read(appPresetProvider), preset);
      expect(shown(preset.mood), findsOneWidget);
    }

    expect(c.read(glassQualityProvider), GlassQuality.standard);
    // 스위치가 아니라 글자를 눌러도 바뀝니다.
    await _tap(tester, shown('화면 효과 줄이기'));
    expect(c.read(glassQualityProvider), GlassQuality.minimal);
    await _tap(tester, shown('화면 효과 줄이기'));
    expect(c.read(glassQualityProvider), GlassQuality.standard);
    handle.dispose();
    await closeScreen(tester);
  });

  testWidgets('이용약관과 개인정보처리방침을 고른 언어로 연다', (tester) async {
    for (final lang in AppLang.values) {
      final opened = <Uri>[];
      await bootScreen(
        tester,
        _opener,
        lang: lang,
        pro: free,
        overrides: [
          legalUrlLauncherProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
      );
      await _open(tester);
      await _tap(tester, shown(tr('이용약관', 'Terms of Service', '利用規約')));
      await _tap(tester, shown(tr('개인정보처리방침', 'Privacy Policy', 'プライバシーポリシー')));
      expect(opened, [LegalLinks.terms(lang), LegalLinks.privacy(lang)]);
      expect(shown(appVersion), findsOneWidget);
      await closeScreen(tester);
    }
  });

  testWidgets('로그인하면 카드에서 로그아웃과 계정 삭제를 고를 수 있고, 닫으면 아무 일도 없다', (tester) async {
    final handle = tester.ensureSemantics();
    final backend = FakeAuthBackend(
      current: const AuthAccount(uid: 'u', provider: SocialProvider.kakao),
    );
    final c = await signed.bootScreen(tester, _opener, pro: free, auth: backend);
    await _open(tester);
    final card = semanticsNamed(tester, RegExp('카카오 계정으로 로그인했어요')).single;
    expect(card.getSemanticsData().flagsCollection.isButton, isTrue);
    await openAccountSheet(tester);
    expect(shown('로그아웃'), findsOneWidget);
    expect(shown('계정 삭제'), findsOneWidget);
    await tester.tapAt(const Offset(195, 60));
    await tester.pumpAndSettle();
    expect(shown('로그아웃'), findsNothing);
    expect(c.read(authProvider).isSignedIn, isTrue);

    await openAccountSheet(tester);
    await tester.tap(shown('로그아웃'));
    await tester.pumpAndSettle();
    expect(c.read(authProvider).isSignedIn, isFalse);
    expect(shown('로그인하지 않았어요'), findsOneWidget);
    expect(shown('일기는 로그인 없이도 저장돼요'), findsOneWidget);
    handle.dispose();
    await closeScreen(tester);
  });

  testWidgets('일기를 글자로 복사하면 설정으로 돌아와 결과를 알린다', (tester) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    const native = MethodChannel('com.fragrancediary/native');
    messenger.setMockMethodCallHandler(native, (call) async {
      if (call.method == 'copySensitiveText') {
        copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(native, null));
    await bootScreen(tester, _opener, collection: {ownedPerfume}, pro: free);
    await _open(tester);
    await openTextBackup(tester, copy: true);
    expect(copied, contains(ownedPerfume));
    expect(find.byType(BottomSheet), findsNothing);
    expect(shownContaining('일기를 복사했어요'), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('누르는 줄은 모두 단추로 읽히고 높이가 48 이상이다', (tester) async {
    final handle = tester.ensureSemantics();
    await bootScreen(tester, _opener, pro: free);
    await _open(tester);
    for (final e in find.byType(SettingsRow).evaluate()) {
      final row = e.widget as SettingsRow;
      if (row.onTap == null) continue;
      final ink = find.descendant(of: find.byWidget(row), matching: find.byType(InkWell));
      expect(tester.getSize(ink).height, greaterThanOrEqualTo(48), reason: row.title);
      await tester.ensureVisible(ink);
      await tester.pump();
      final node = semanticsNamed(tester, RegExp('^${RegExp.escape(row.title)}')).first;
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue, reason: row.title);
      expect(data.hasAction(SemanticsAction.tap), isTrue, reason: row.title);
      if (row.subtitle != null) expect(plain(data.label), contains(row.subtitle));
    }
    handle.dispose();
    await closeScreen(tester);
  });

  testWidgets('좁은 폰의 큰 글자에서도 AROMEMO PRO가 중간에서 끊기지 않는다', (tester) async {
    for (final (width, text) in [(320.0, 1.0), (320.0, 1.5), (360.0, 1.3), (360.0, 2.0)]) {
      for (final lang in AppLang.values) {
        await bootScreen(
          tester,
          _opener,
          lang: lang,
          pro: free,
          size: Size(width, 740),
          text: text,
        );
        await _open(tester);
        final p = tester.renderObject<RenderParagraph>(shown('AROMEMO PRO'));
        final lines = p.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 11));
        expect(lines.map((b) => b.top).toSet(), hasLength(1), reason: '$width ×$text ${lang.name}');
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      }
    }
  });
}
