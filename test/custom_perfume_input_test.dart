import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/catalog/custom_perfume_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 향수 직접 등록: 적던 내용·남은 노트·이상한 연도를 말없이 버리지 않는다(12-22 점검 2·3·20번).
void main() {
  Finder field(String hint) => find.byWidgetPredicate(
    (w) => w is TextField && plain(w.decoration?.hintText ?? '').contains(hint),
  );
  final name = field('레어 앰버');
  final year = field('모르면 비워');
  final notes = field('레몬, 장미');
  final screen = find.byType(CustomPerfumeScreen);
  final dialog = find.byType(AlertDialog);

  Future<ProviderContainer> open(WidgetTester tester, {String initialName = '', Size? size}) async {
    final container = await bootScreen(
      tester,
      opener((c) => Navigator.of(c).push(CustomPerfumeScreen.route(initialName: initialName))),
      // 세로로 길게 띄워 모든 칸이 한 번에 만들어지게 합니다.
      size: size ?? const Size(390, 2200),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(screen, findsOneWidget);
    return container;
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('내 향수로 등록하기'));
    await settle(tester);
  }

  List<Perfume> saved(ProviderContainer container) => container.read(customPerfumesProvider);

  group('뒤로 가기', () {
    testWidgets('아무것도 바꾸지 않았으면 묻지 않고 닫힌다', (tester) async {
      await open(tester, initialName: '검색한 이름');
      await back(tester);
      expect(dialog, findsNothing);
      expect(screen, findsNothing);
      await closeScreen(tester);
    });

    final edits = <String, Future<void> Function(WidgetTester)>{
      '이름': (t) => t.enterText(name, '나만의 향수'),
      '브랜드': (t) => t.enterText(field('작은 니치'), '작은 집'),
      '출시 연도': (t) => t.enterText(year, '2020'),
      '메모': (t) => t.enterText(field('어디서 샀는지'), '여행지에서'),
      '추가하지 않은 노트': (t) => t.enterText(notes.first, '베르가못'),
      '계열': (t) => t.tap(find.text('우디')),
      '농도': (t) => t.tap(find.text(Concentration.values.last.short)),
    };
    for (final MapEntry(key: what, value: edit) in edits.entries) {
      testWidgets('$what을(를) 바꿨으면 한 번 묻는다', (tester) async {
        await open(tester);
        await edit(tester);
        await settle(tester, 2);
        await back(tester);
        expect(dialog, findsOneWidget);
        expect(screen, findsOneWidget);
        await closeScreen(tester);
      });
    }

    testWidgets('계속 쓰기는 적던 내용을 그대로 두고, 버리기는 등록하지 않고 닫는다', (tester) async {
      final c = await open(tester);
      await tester.enterText(name, '나만의 향수');
      await settle(tester, 1);
      await tester.tap(find.bySemanticsLabel('뒤로').first);
      await settle(tester);
      await tester.tap(find.text('계속 쓰기'));
      await settle(tester);
      expect(screen, findsOneWidget);
      expect(tester.widget<TextField>(name).controller!.text, '나만의 향수');

      await back(tester);
      await tester.tap(find.text('버리기'));
      await settle(tester);
      expect(screen, findsNothing);
      expect(saved(c), isEmpty);
      await closeScreen(tester);
    });

    testWidgets('등록한 뒤에는 묻지 않고 닫힌다', (tester) async {
      final c = await open(tester);
      await tester.enterText(name, '나만의 향수');
      await save(tester);
      expect(dialog, findsNothing);
      expect(screen, findsNothing);
      expect(saved(c).single.nameKo, '나만의 향수');
      await closeScreen(tester);
    });
  });

  group('노트 칸에 남은 글자', () {
    testWidgets('추가를 누르지 않은 노트도 세 칸 모두 함께 등록된다', (tester) async {
      final c = await open(tester);
      await tester.enterText(name, '나만의 향수');
      await tester.enterText(notes.at(0), '베르가못');
      await tester.enterText(notes.at(1), '장미');
      await tester.enterText(notes.at(2), '바닐라');
      await save(tester);
      final p = saved(c).single;
      expect(p.top, ['베르가못']);
      expect(p.middle, ['장미']);
      expect(p.base, ['바닐라']);
      await closeScreen(tester);
    });

    testWidgets('이미 넣은 노트와 겹치면 한 번만, 20개를 넘으면 넣지 않는다', (tester) async {
      final c = await open(tester);
      await tester.enterText(name, '나만의 향수');
      await tester.enterText(notes.at(0), '장미,');
      await settle(tester, 1);
      await tester.enterText(notes.at(0), '장미');
      for (var i = 0; i < 20; i++) {
        await tester.enterText(notes.at(1), '향$i,');
        await tester.pump();
      }
      await tester.enterText(notes.at(1), '스물한째');
      await save(tester);
      final p = saved(c).single;
      expect(p.top, ['장미']);
      expect(p.middle, hasLength(20));
      expect(p.middle, isNot(contains('스물한째')));
      await closeScreen(tester);
    });
  });

  group('출시 연도', () {
    for (final (lang, message) in const [
      (AppLang.ko, '출시 연도를 확인해 주세요'),
      (AppLang.en, 'Check the release year'),
      (AppLang.ja, '発売年を確認してください'),
    ]) {
      testWidgets('범위를 벗어나면 알리고 등록하지 않는다 (${lang.name})', (tester) async {
        final c = await bootScreen(
          tester,
          opener((c) => Navigator.of(c).push(CustomPerfumeScreen.route(initialName: 'Mine'))),
          size: const Size(390, 2200),
          lang: lang,
        );
        await tester.tap(find.text('open'));
        await settle(tester);
        final yearField = find.byWidgetPredicate(
          (w) => w is TextField && w.keyboardType == TextInputType.number,
        );
        await tester.enterText(yearField, '202');
        await tester.tap(find.byType(FilledButton).last);
        await settle(tester, 3);
        expect(shownText(message), findsOneWidget);
        expect(screen, findsOneWidget);
        expect(c.read(customPerfumesProvider), isEmpty);
        await closeScreen(tester);
      });
    }

    testWidgets('빈칸은 그대로 등록되고, 맞는 연도는 저장된다', (tester) async {
      final c = await open(tester);
      await tester.enterText(name, '빈칸');
      await save(tester);
      expect(saved(c).single.year, 0);
      await tester.tap(find.text('open'));
      await settle(tester);
      await tester.enterText(name, '연도');
      await tester.enterText(year, '1998');
      await save(tester);
      expect(saved(c).last.year, 1998);
      await closeScreen(tester);
    });
  });
}
