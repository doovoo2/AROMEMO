import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/catalog/sample_end_sheet.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 샘플은 "내 향수가 되기 전, 잠깐 만나 보는 향"(12-27 사용자 결정): 10ml까지, 무료 3개,
/// 다 쓰면 본품으로 들일지 보내 줄지 묻고, 컬렉션에서는 본품과 다른 칸에 둔다.
void main() {
  final perfume = sampleCatalog.first;
  final others = sampleCatalog.skip(1).take(8).toList();
  final now = DateTime(2026, 12, 27, 15);
  const sample = BottleSetting(kind: BottleKind.sample, ml: 1); // 10번이면 다 씀

  SprayLog wear(String id, int daysAgo, int sprays, {String? perfumeId, bool answered = true}) =>
      SprayLog(
        id: id,
        perfumeId: perfumeId ?? perfume.id,
        sprayedAt: now.subtract(Duration(days: daysAgo)),
        occasion: Occasion.goingOut,
        points: {BodyPart.wristL: sprays},
        check: answered
            ? WearCheck(
                stay: ScentStay.soft,
                again: WearAgain.yes,
                answeredAt: now.subtract(Duration(days: daysAgo)),
              )
            : null,
      );

  group('샘플의 크기와 다 쓴 샘플', () {
    test('샘플은 10ml까지고, 큰 병을 샘플로 바꾸면 2ml로 본다', () {
      expect(const BottleSetting(kind: BottleKind.sample, ml: 50).ml, 10);
      expect(BottleSetting.fromJson({'kind': 'sample', 'ml': 30}).ml, 10);
      expect(const BottleSetting(ml: 75).copyWith(kind: BottleKind.sample).ml, 2);
      expect(const BottleSetting(ml: 10).copyWith(kind: BottleKind.sample).ml, 10);
      expect(const BottleSetting(ml: 75).ml, 75);
      expect(bottleSizeChoices(BottleKind.sample), everyElement(lessThanOrEqualTo(maxSampleMl)));
      expect(bottleSizeChoices(BottleKind.full), containsAll([5, 10, 30, 50, 100]));
    });

    test('컬렉션의 다 쓴 샘플만, 최근에 뿌린 것부터', () {
      final (a, b, c, d) = (others[0].id, others[1].id, others[2].id, others[3].id);
      final ended = endedSamples(
        {a, b, c},
        {a: sample, b: sample, c: const BottleSetting(ml: 5), d: sample},
        [
          wear('1', 9, 10, perfumeId: a),
          wear('2', 2, 12, perfumeId: b),
          wear('3', 1, 60, perfumeId: c), // 본품
          wear('4', 1, 10, perfumeId: d), // 컬렉션에 없음
        ],
        now,
      );
      expect([for (final e in ended) (e.perfumeId, e.used)], [(b, 12), (a, 10)]);
    });
  });

  Future<ProviderContainer> boot(
    WidgetTester tester, {
    Widget home = const Scaffold(body: HomeScreen()),
    Set<String>? collection,
    ProState pro = const ProState(source: ProSource.store),
    AppLang lang = AppLang.ko,
    Size size = const Size(390, 844),
    double text = 1,
    List<SprayLog>? logs,
  }) async {
    final c = await bootScreen(
      tester,
      home,
      pro: pro,
      collection: collection ?? {perfume.id},
      lang: lang,
      size: size,
      text: text,
      overrides: [diaryClockProvider.overrideWithValue(() => now)],
    );
    c.read(bottleSettingsProvider.notifier).set(perfume.id, sample);
    for (final log in logs ?? [wear('1', 3, 6), wear('2', 2, 4)]) {
      c.read(logsProvider.notifier).add(log);
    }
    await settle(tester, 4);
    return c;
  }

  Future<void> decide(WidgetTester tester, SampleEnd end) async {
    final button = find.byKey(const Key('sample_end_decide'));
    await tester.ensureVisible(button);
    await settle(tester, 2);
    await tester.tap(button);
    await settle(tester, 4);
    final option = find.byKey(Key('sample_end_${end.name}'));
    await tester.ensureVisible(option);
    await settle(tester, 2);
    await tester.tap(option);
    await settle(tester, 4);
  }

  final card = find.byKey(const Key('sample_end_card'));

  testWidgets('답할 질문이 남아 있으면 기다렸다가, 답하면 다 쓴 샘플을 묻는다', (tester) async {
    final c = await boot(
      tester,
      logs: [
        wear('1', 3, 6),
        SprayLog(
          id: '2',
          perfumeId: perfume.id,
          sprayedAt: now.subtract(const Duration(hours: 3)),
          occasion: Occasion.goingOut,
          points: const {BodyPart.wristL: 4},
        ),
      ],
    );
    expect(find.byKey(const Key('wear_check_stay_soft')), findsOneWidget);
    expect(card, findsNothing);
    await c
        .read(logsProvider.notifier)
        .saveWearCheck('2', WearCheck(stay: ScentStay.soft, again: WearAgain.yes, answeredAt: now));
    await settle(tester, 3);
    expect(card, findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('나중에를 누르면 사라지고, 또 뿌리면 다시 묻는다', (tester) async {
    final c = await boot(tester);
    expect(card, findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('sample_end_close')));
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('sample_end_close')));
    await settle(tester, 3);
    expect(card, findsNothing);
    c.read(logsProvider.notifier).add(wear('3', 1, 1));
    await settle(tester, 3);
    expect(card, findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('본품으로 들이면 100ml 새 병부터 세고, 되돌리면 샘플로 돌아온다', (tester) async {
    final c = await boot(tester);
    await decide(tester, SampleEnd.toFull);
    final full = c.read(bottleSettingsProvider)[perfume.id]!;
    expect((full.kind, full.ml, full.openedAt), (BottleKind.full, 100, now));
    expect(c.read(bottleSupplyProvider(perfume.id)).remaining, 1000);
    expect(c.read(logsProvider), hasLength(2));
    expect(card, findsNothing);
    await tester.tap(find.text('되돌리기'));
    await settle(tester, 3);
    expect(c.read(bottleSettingsProvider)[perfume.id], sample);
    await closeScreen(tester);
  });

  testWidgets('본품 자리가 없으면 PRO를 안내하고 샘플은 그대로 둔다', (tester) async {
    final c = await boot(tester, collection: {perfume.id, for (final p in others.take(5)) p.id});
    await decide(tester, SampleEnd.toFull);
    expect(find.byKey(const ValueKey('paywall-close')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('paywall-close')));
    await settle(tester, 4);
    expect(c.read(bottleSettingsProvider)[perfume.id], sample);
    await closeScreen(tester);
  });

  testWidgets('보내 주면 컬렉션에서만 빠지고 기록과 답은 남으며, 되돌릴 수 있다', (tester) async {
    final c = await boot(tester);
    await decide(tester, SampleEnd.letGo);
    expect(c.read(collectionProvider), isEmpty);
    expect(c.read(logsProvider).map((l) => l.check), everyElement(isNotNull));
    await tester.tap(find.text('되돌리기'));
    await settle(tester, 3);
    expect(c.read(collectionProvider), {perfume.id});
    await closeScreen(tester);
  });

  testWidgets('조금 남았으면 1/4로, 또 있으면 새 샘플로 센다', (tester) async {
    final c = await boot(tester);
    await decide(tester, SampleEnd.leftOver);
    expect(c.read(bottleSupplyProvider(perfume.id)).remaining, 3); // 1ml의 1/4 = 2.5번
    expect(card, findsNothing);
    c.read(bottleSettingsProvider.notifier).set(perfume.id, sample);
    await settle(tester, 3);
    await decide(tester, SampleEnd.another);
    expect(c.read(bottleSupplyProvider(perfume.id)).remaining, 10);
    await closeScreen(tester);
  });

  testWidgets('향수 상세에서도 다 쓴 샘플을 정할 수 있고, 샘플 용량만 고른다', (tester) async {
    await boot(
      tester,
      home: PerfumeDetailScreen(perfume: perfume),
      size: const Size(390, 2400),
    );
    expect(shownText('이 샘플을 다 썼어요'), findsOneWidget);
    expect(find.text('새 병 열었어요'), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('my_bottle_sample_end')));
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('my_bottle_sample_end')));
    await settle(tester, 4);
    expect(find.byKey(const Key('sample_end_letGo')), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const Key('sample_end_letGo')))).pop();
    await settle(tester, 4);
    await tester.ensureVisible(find.text('샘플 용량 · 남은 양 바꾸기'));
    await settle(tester, 2);
    await tester.tap(find.text('샘플 용량 · 남은 양 바꾸기'));
    await settle(tester, 4);
    expect(find.text('10ml'), findsOneWidget);
    expect(find.text('30ml'), findsNothing);
    await closeScreen(tester);
  });

  testWidgets('예전에 다 쓴 향수를 샘플로 다시 담으면 새 샘플부터 센다', (tester) async {
    final c = await boot(tester, collection: const {});
    expect(card, findsNothing);
    expect(c.read(collectionProvider.notifier).add(perfume.id), isTrue);
    await settle(tester, 3);
    expect(c.read(bottleSupplyProvider(perfume.id)).empty, isFalse);
    expect(card, findsNothing);
    await closeScreen(tester);
  });

  group('써 보는 중 칸', () {
    test('샘플은 본품 아래 한 칸에 모이고, 샘플이 없으면 예전과 같다', () {
      final items = others.take(5).toList();
      final settings = {items[1].id: sample, items[3].id: sample};
      List<PerfumeGroup> organize(List<Perfume> list, CatalogSort sort) =>
          organizeCatalog(list, sort: sort);
      L.current = AppLang.ko;
      for (final sort in CatalogSort.values) {
        final plain = organize(items, sort);
        final same = shelveCollection(items, const {}, (l) => organize(l, sort));
        expect([for (final g in same) g.title], [for (final g in plain) g.title]);
        final shelves = shelveCollection(items, settings, (l) => organize(l, sort));
        expect(shelves.last.title, '써 보는 중');
        expect({for (final p in shelves.last.items) p.id}, settings.keys.toSet());
        expect(shelves.first.title, isNotEmpty);
        expect(shelves.expand((g) => g.items), hasLength(items.length));
      }
    });

    testWidgets('내 컬렉션에서 샘플로 바꾸면 바로 아래 칸으로 옮겨진다', (tester) async {
      final c = await boot(
        tester,
        home: const Scaffold(body: CatalogScreen()),
        collection: {others[0].id, others[1].id},
        size: const Size(390, 1600),
        logs: const [],
      );
      c.read(collectionProvider);
      expect(find.text('써 보는 중'), findsNothing);
      await tester.tap(find.text('내 컬렉션').last);
      await settle(tester, 4);
      expect(find.text('써 보는 중'), findsNothing);
      c.read(collectionProvider.notifier).changeKind(others[1].id, BottleKind.sample);
      await settle(tester, 4);
      expect(find.text('써 보는 중'), findsOneWidget);
      expect(shownText('본품 1/5 · 샘플 1/3'), findsOneWidget);
      final shelf = tester.getTopLeft(find.text('써 보는 중')).dy;
      expect(tester.getTopLeft(find.text('본품')).dy, lessThan(shelf));
      await closeScreen(tester);
    });
  });

  testWidgets('PRO 화면은 컬렉션·통계·캐릭터가 앞이고 살까 말까가 맨 뒤다', (tester) async {
    await boot(
      tester,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => unawaited(showPaywallSheet(context)),
            child: const Text('open'),
          ),
        ),
      ),
      size: const Size(390, 2400),
      logs: const [],
    );
    await tester.tap(find.text('open'));
    await settle(tester, 5);
    final tops = [
      for (final f in const [
        PaywallFeature.unlimitedCollection,
        PaywallFeature.stats,
        PaywallFeature.character,
        PaywallFeature.stickers,
        PaywallFeature.layering,
        PaywallFeature.verdict,
      ])
        tester.getTopLeft(find.byKey(Key('paywall_benefit_${f.name}'))).dy,
    ];
    expect(tops, [...tops]..sort());
    await closeScreen(tester);
  });

  for (final lang in AppLang.values) {
    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(360, 780), 1.6),
      (Size(840, 900), 1.0),
    ]) {
      testWidgets('${lang.name} $size ×$text: 카드와 고르는 창이 넘치지 않고 한글이 섞이지 않는다', (tester) async {
        await boot(tester, lang: lang, size: size, text: text);
        final decideButton = find.byKey(const Key('sample_end_decide'));
        await Scrollable.ensureVisible(tester.element(decideButton), alignment: 0.5);
        await settle(tester, 2);
        void noHangul(Finder within) {
          if (lang == AppLang.ko) return;
          for (final p in tester.renderObjectList<RenderParagraph>(
            find.descendant(of: within, matching: find.byType(RichText)),
          )) {
            expect(p.text.toPlainText(), isNot(matches(RegExp('[가-힣]'))));
          }
        }

        noHangul(card);
        await tester.tap(decideButton);
        await settle(tester, 4);
        noHangul(find.byType(BottomSheet));
        for (final end in SampleEnd.values) {
          final option = find.byKey(Key('sample_end_${end.name}'));
          await tester.ensureVisible(option);
          await settle(tester, 1);
          expect(option.hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
    }
  }
}
