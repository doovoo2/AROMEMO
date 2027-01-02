import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/custom_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/record/sample_pro_offer.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/bottle_badges.dart';
import 'package:fragrance_diary/widgets/collection_toggle.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

void main() {
  final perfume = sampleCatalog.first;
  final id = perfume.id;
  final five = sampleCatalog.skip(1).take(5).map((p) => p.id).toSet();
  final three = sampleCatalog.skip(6).take(3).map((p) => p.id).toSet();
  final detail = PerfumeDetailScreen(perfume: perfume);
  final bookmark = opener((ctx) => toggleCollection(ctx, perfume));
  final paywall = find.byKey(const ValueKey('paywall-close'));
  final open = find.text('open');
  final add = find.text('컬렉션에 담기');
  final once = find.text('담지 않고 한 번만 기록하기');
  final title = find.text('어떻게 담을까요?');
  const full = BottleKind.full;
  const sample = BottleKind.sample;
  BottleSetting setting(ProviderContainer c) =>
      c.read(bottleSettingsProvider)[id] ?? const BottleSetting();
  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await settle(tester, 5);
  }

  void fillSamples(ProviderContainer c) {
    expect(
      c.read(collectionProvider.notifier).addAll({for (final key in three) key: sample}),
      isEmpty,
    );
  }

  testWidgets('책갈피로 뺀 샘플은 되돌리면 그대로, 다시 담으면 새 본품이다', (tester) async {
    final c = await bootScreen(tester, bookmark, collection: {id}, pro: free);
    final before = BottleSetting(
      kind: sample,
      ml: 5,
      boughtOn: DateTime(2026),
      startLevel: .5,
      price: const BottlePrice(amount: 2000, currency: PriceCurrency.krw),
      decision: BottleDecision.buy,
    );
    c.read(bottleSettingsProvider.notifier).set(id, before);
    await tap(tester, open);
    await tap(tester, find.text('되돌리기'));
    expect(c.read(collectionProvider), {id});
    expect(setting(c), before);
    await tap(tester, open);
    expect(c.read(collectionProvider), isEmpty);
    await tap(tester, open);
    expect(c.read(collectionProvider), {id});
    final after = setting(c);
    expect(after.openedAt, isNotNull);
    expect(after, BottleSetting(openedAt: after.openedAt, decision: before.decision));
    await closeScreen(tester);
  });

  testWidgets('뺄 때 연타해도 다시 본품으로 담기지 않고 샘플을 되돌릴 수 있다', (tester) async {
    final c = await bootScreen(tester, bookmark, pro: free);
    c.read(collectionProvider.notifier).addAs(id, sample);
    await tester.tap(open);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(open);
    await settle(tester);
    expect(c.read(collectionProvider), isEmpty);
    await tap(tester, find.text('되돌리기'));
    expect(c.read(collectionProvider), {id});
    expect(setting(c).kind, sample);
    await closeScreen(tester);
  });

  testWidgets('책갈피 연타로 방금 담은 향수가 빠지지 않는다', (tester) async {
    final c = await bootScreen(tester, bookmark, pro: free);
    await tester.tap(open);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(open);
    await settle(tester);
    expect(c.read(collectionProvider), {id});
    await closeScreen(tester);
  });

  for (final pro in [false, true]) {
    for (final kind in BottleKind.values) {
      testWidgets('PRO $pro · 상세에서 ${kind.name} 선택 후 화면을 유지하고 뿌리기로 전환', (tester) async {
        final c = await bootScreen(tester, detail, pro: pro ? paid : free);
        final press = tester
            .widget<FilledButton>(find.ancestor(of: add, matching: find.byType(FilledButton)))
            .onPressed!;
        press();
        press();
        await settle(tester);
        expect(title, findsOneWidget);
        expect(find.byType(BottomSheet, skipOffstage: false), findsOneWidget);
        expect(once, pro ? findsOneWidget : findsNothing);
        expect(c.read(collectionProvider), isEmpty);
        await tap(tester, find.text(bottleKindLabel(kind)));
        expect(title, findsNothing);
        expect(c.read(collectionProvider), {id});
        expect(setting(c).kind, kind);
        expect(find.text('이 향수 뿌리기'), findsOneWidget);
        expect(find.byType(RecordSheet), findsNothing);
        await closeScreen(tester);
      });
    }
  }

  testWidgets('이미 담은 향수를 기록용으로 다시 선택할 때 종류를 바꾸지 않는다', (tester) async {
    String? selected;
    final c = await bootScreen(
      tester,
      opener((ctx) async {
        selected = await Navigator.of(ctx).push<String?>(AddPerfumeScreen.route(pickMode: true));
      }),
      pro: paid,
    );
    c.read(collectionProvider.notifier).addAs(id, sample);
    await tap(tester, open);
    await tester.enterText(find.byType(TextField), '${perfume.brand} ${perfume.name}');
    await settle(tester);
    await tap(tester, find.text('선택').first);
    expect(selected, id);
    expect(setting(c).kind, sample);
    expect(title, findsNothing);
    await closeScreen(tester);
  });

  testWidgets('상세에서 뿌리기를 연달아 눌러도 기록 시트는 하나다', (tester) async {
    await bootScreen(tester, detail, pro: free, collection: {id});
    final press = tester
        .widget<FilledButton>(
          find.ancestor(of: find.text('이 향수 뿌리기'), matching: find.byType(FilledButton)),
        )
        .onPressed!;
    press();
    press();
    await settle(tester);
    expect(find.byType(RecordSheet, skipOffstage: false), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('본품만 가득 찬 목록 책갈피는 샘플로 담을지 묻는다', (tester) async {
    final c = await bootScreen(tester, bookmark, collection: five, pro: free);
    await tap(tester, open);
    expect(find.text('본품 5병이 다 찼어요'), findsOneWidget);
    await tap(tester, find.text('샘플로 담기'));
    expect(c.read(collectionProvider), {...five, id});
    expect(setting(c).kind, sample);
    await closeScreen(tester);
  });

  testWidgets('샘플만 가득 찬 목록 책갈피는 본품으로 바로 담는다', (tester) async {
    final c = await bootScreen(tester, bookmark, pro: free);
    fillSamples(c);
    c.read(bottleSettingsProvider.notifier).set(id, const BottleSetting(kind: sample));
    await tap(tester, open);
    expect(c.read(collectionProvider), {...three, id});
    expect(setting(c).kind, full);
    expect(find.byType(AlertDialog), findsNothing);
    await closeScreen(tester);
  });

  testWidgets('두 종류가 가득 찬 목록 책갈피는 바로 PRO를 연다', (tester) async {
    final c = await bootScreen(tester, bookmark, collection: five, pro: free);
    fillSamples(c);
    await tap(tester, open);
    expect(paywall, findsOneWidget);
    expect(title, findsNothing);
    expect(c.read(collectionProvider), {...five, ...three});
    await closeScreen(tester);
  });

  for (final blocked in [full, sample, null]) {
    testWidgets('상세에서 ${blocked?.name ?? "둘 다"} 가득 참 · 구매 후 고른 종류로 담는다', (tester) async {
      final billing = FakeBilling();
      addTearDown(billing.updates.close);
      final c = await bootScreen(
        tester,
        detail,
        billing: billing,
        collection: blocked == sample ? {} : five,
      );
      if (blocked != full) fillSamples(c);
      await tap(tester, add);
      if (blocked != null) {
        expect(tappableSemantics(tester, '가득 참 · PRO'), hasLength(1));
        await tap(tester, find.text(bottleKindLabel(blocked)));
      }
      expect(title, findsNothing);
      expect(paywall, findsOneWidget);
      expect(c.read(collectionProvider), isNot(contains(id)));
      await tap(tester, find.byKey(const ValueKey('billing-purchase')));
      expect(billing.purchases, 1);
      if (blocked == null) {
        expect(title, findsOneWidget);
        expect(once, findsOneWidget);
        await tap(tester, find.text('샘플'));
      }
      expect(c.read(collectionProvider), contains(id));
      expect(setting(c).kind, blocked ?? sample);
      await closeScreen(tester);
    });
  }

  testWidgets('PRO 상세 책갈피에서 한 번만 기록하면 담지 않고 일기만 저장한다', (tester) async {
    final c = await bootScreen(tester, detail, pro: paid);
    await tap(tester, find.byIcon(Icons.bookmark_add_outlined));
    await tap(tester, once);
    expect(find.byType(RecordSheet), findsOneWidget);
    await tap(tester, find.text('옷'));
    await tap(tester, find.text('저장 · 1회'));
    expect(c.read(logsProvider).single.perfumeId, id);
    expect(c.read(collectionProvider), isEmpty);
    await closeScreen(tester);
  });

  for (final kind in BottleKind.values) {
    testWidgets('직접 등록에서 ${kind.name}으로 담는다', (tester) async {
      final c = await bootScreen(
        tester,
        opener((ctx) => Navigator.of(ctx).push(CustomPerfumeScreen.route(initialName: '향기'))),
        pro: free,
        size: const Size(390, 5000),
      );
      await tap(tester, open);
      if (kind == sample) await tap(tester, find.text('샘플'));
      await tap(tester, find.text('내 향수로 등록하기'));
      final key = c.read(customPerfumesProvider).single.id;
      expect(c.read(collectionProvider), {key});
      expect(c.read(bottleSettingsProvider)[key]?.kind ?? full, kind);
      await closeScreen(tester);
    });
  }

  testWidgets('직접 등록에서 가득 찬 샘플을 선택하고 PRO를 닫으면 입력만 남는다', (tester) async {
    final c = await bootScreen(
      tester,
      const CustomPerfumeScreen(),
      pro: free,
      size: const Size(390, 5000),
    );
    fillSamples(c);
    await tester.enterText(find.byType(TextField).first, '새 향수');
    await tap(tester, find.text('샘플'));
    await tap(tester, find.text('내 향수로 등록하기'));
    expect(find.text('샘플 3개가 다 찼어요'), findsOneWidget);
    await tap(tester, find.text('PRO 알아보기'));
    await tap(tester, paywall);
    expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, '새 향수');
    expect(c.read(customPerfumesProvider), isEmpty);
    expect(c.read(collectionProvider), three);
    await closeScreen(tester);
  });

  testWidgets('되살리는 샘플 자리가 없으면 목록에만 복원하고 알려 준다', (tester) async {
    final custom = Perfume.fromJson({...perfume.toJson(), 'id': 'custom-123', 'is_custom': true});
    final c = await bootScreen(
      tester,
      PerfumeDetailScreen(perfume: custom),
      pro: free,
      size: const Size(390, 5000),
    );
    c.read(archivedPerfumesProvider.notifier).add(custom);
    c.read(bottleSettingsProvider.notifier).set(custom.id, const BottleSetting(kind: sample));
    fillSamples(c);
    await settle(tester);
    await tap(tester, find.text('되살리기'));
    expect(c.read(customPerfumesProvider).single.id, custom.id);
    expect(c.read(archivedPerfumesProvider), isEmpty);
    expect(c.read(collectionProvider), three);
    expect(shownText('컬렉션은 가득 차서 담지 못했어요'), findsOneWidget);
    expect(paywall, findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    await closeScreen(tester);
  });

  for (final lang in AppLang.values) {
    for (final pro in [false, true]) {
      testWidgets('${lang.name} · PRO $pro · 320×568 글자 1.6배에서 선택 창을 끝까지 쓸 수 있다', (tester) async {
        await bootScreen(
          tester,
          detail,
          pro: pro ? paid : free,
          lang: lang,
          collection: five,
          size: const Size(320, 568),
          text: 1.6,
        );
        await tap(tester, find.text(tr('컬렉션에 담기', 'Add to collection', 'コレクションに追加')));
        expect(
          find.text(tr('어떻게 담을까요?', 'How would you like to add it?', 'どちらで追加しますか？')),
          findsOneWidget,
        );
        expect(
          find.text(tr('가득 참 · PRO', 'Limit reached · PRO', '上限 · PRO')),
          pro ? findsNothing : findsOneWidget,
        );
        final last = find.text(
          pro
              ? tr('담지 않고 한 번만 기록하기', 'Log once without adding', '追加せずに1回だけ記録する')
              : bottleKindLabel(sample),
        );
        await tester.ensureVisible(last);
        await settle(tester);
        expect(last.hitTestable(), findsOneWidget);
        await closeScreen(tester);
      });
    }
  }

  SprayLog log(int i) => SprayLog(
    id: 'wear-$i',
    perfumeId: id,
    sprayedAt: DateTime(2026, 1, i),
    occasion: Occasion.goingOut,
    points: const {BodyPart.neckL: 1},
  );
  testWidgets('기존 샘플은 별도 값 없이도 3회부터 안내한다', (tester) async {
    final c = await bootScreen(tester, bookmark, pro: free, collection: {id});
    c.read(bottleSettingsProvider.notifier).set(id, const BottleSetting(kind: sample));
    for (var i = 1; i <= 3; i++) {
      c.read(logsProvider.notifier).add(log(i));
    }
    expect(c.read(sampleProBaselineProvider), isEmpty);
    unawaited(offerProAfterSample(tester.element(open), log(3)));
    await settle(tester);
    expect(paywall, findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('내 병에서 처음 샘플로 바꿀 때도 본품 기록을 빼고, 삭제로 기록이 줄어도 문제가 없다', (tester) async {
    final c = await bootScreen(tester, bookmark, pro: free, collection: {id});
    final logs = c.read(logsProvider.notifier);
    for (var i = 1; i <= 5; i++) {
      logs.add(log(i));
    }
    expect(c.read(collectionProvider.notifier).changeKind(id, sample), isTrue);
    expect(c.read(sampleProBaselineProvider)[id], 5);
    logs.remove(log(1).id);
    logs.remove(log(2).id);
    logs.add(log(6));
    unawaited(offerProAfterSample(tester.element(open), log(6)));
    await settle(tester);
    expect(paywall, findsNothing);
    await closeScreen(tester);
  });

  testWidgets('본품 5회 뒤 샘플 세 번째부터 안내하고 새 병·재담기·종류 변경 후에도 이어 센다', (tester) async {
    final c = await bootScreen(tester, bookmark, pro: free, collection: {id});
    final logs = c.read(logsProvider.notifier);
    for (var i = 1; i <= 5; i++) {
      logs.add(log(i));
    }
    final collection = c.read(collectionProvider.notifier)..remove(id);
    c.read(bottleSettingsProvider.notifier).set(id, const BottleSetting(ml: 50));
    expect(collection.addAs(id, sample), isTrue);
    expect(setting(c).ml, lessThanOrEqualTo(maxSampleMl));
    for (var i = 6; i <= 11; i++) {
      if (i == 9) {
        c.invalidate(sampleProBaselineProvider);
        expect(c.read(sampleProBaselineProvider)[id], 5);
        c.read(bottleSettingsProvider.notifier).set(id, setting(c).newBottle(DateTime.now()));
      }
      if (i == 10) {
        collection.remove(id);
        collection.addAs(id, sample);
      }
      if (i == 11) {
        collection.changeKind(id, full);
        collection.changeKind(id, sample);
      }
      final wear = log(i);
      logs.add(wear);
      unawaited(offerProAfterSample(tester.element(open), wear));
      await settle(tester);
      expect(paywall, i < 8 ? findsNothing : findsOneWidget, reason: '$i');
      if (i >= 8) await tap(tester, paywall);
    }
    await closeScreen(tester);
  });
}
