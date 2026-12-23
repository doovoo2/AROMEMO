import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/app_toast.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart' hide bootScreen, closeScreen, plain, settle;
import 'support/screen_boot.dart';

/// 12-22 점검에서 고친 것을 다시 검수해 나온 문제들의 회귀 테스트.
class _SlowRestore extends FakeBilling {
  final gate = Completer<void>();

  @override
  Future<ProState> restore() async {
    restores++;
    await gate.future;
    return current = paid;
  }
}

class _SlowPhoto extends ImagePickerPlatform {
  final done = Completer<XFile?>();

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) => done.future;
}

Finder _type(String name) => find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

Future<void> _reveal(WidgetTester tester, Finder f) async {
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
  await settle(tester, 3);
}

void main() {
  setUpAll(loadKoreanFont);

  group('PRO 안내를 닫는 움직임 중에 결제 응답이 와도 적던 기록이 닫히지 않는다', () {
    for (final restore in [false, true]) {
      for (final ms in [100, 400]) {
        testWidgets('${restore ? '복원' : '구매'} · 닫고 ${ms}ms 뒤', (tester) async {
          final store = _SlowRestore()..purchaseGate = Completer<void>();
          final c = await bootScreen(
            tester,
            recordOpener(),
            collection: {ownedPerfume},
            billing: store,
          );
          await openRecordSheet(tester);
          final memo = find.byType(TextField).last;
          await _reveal(tester, memo);
          await tester.enterText(memo, '오늘은 비가 와서 좋았다');
          await settle(tester, 3);
          await _reveal(tester, find.textContaining('레이어링').first);
          await tester.tap(find.textContaining('레이어링').first);
          await settle(tester);
          final close = find.byKey(const ValueKey('paywall-close'));
          expect(close, findsOneWidget);
          final buy = find.byKey(ValueKey(restore ? 'billing-restore' : 'billing-purchase'));
          await tester.ensureVisible(buy);
          await settle(tester, 2);
          await tester.tap(buy);
          await tester.pump(const Duration(milliseconds: 100));
          await tester.ensureVisible(close);
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(close);
          await tester.pump();
          await tester.pump(Duration(milliseconds: ms));
          expect(close, findsOneWidget, reason: '아직 닫히는 중');
          (restore ? store.gate : store.purchaseGate!).complete();
          await settle(tester, 12);
          expect(store.purchases + store.restores, 1);
          expect(c.read(proProvider).isPro, isTrue);
          expect(close, findsNothing);
          expect(find.byType(RecordSheet), findsOneWidget);
          expect(tester.widget<TextField>(memo).controller!.text, '오늘은 비가 와서 좋았다');
          expect(tester.takeException(), isNull);
          await closeScreen(tester);
        });
      }
    }
  });

  testWidgets('사진을 불러오는 중에 닫으면 묻고, 취소로 끝나면 묻지 않는다', (tester) async {
    final before = ImagePickerPlatform.instance;
    final slow = _SlowPhoto();
    ImagePickerPlatform.instance = slow;
    addTearDown(() => ImagePickerPlatform.instance = before);
    await bootScreen(tester, recordOpener(), collection: {ownedPerfume});
    await openRecordSheet(tester);
    await _reveal(tester, find.text('사진 붙이기'));
    await tester.tap(find.text('사진 붙이기'));
    await settle(tester);
    await tester.tap(find.text('앨범에서 선택'));
    await settle(tester, 2);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(shownText('적던 내용을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('계속 쓰기'));
    await settle(tester);
    slow.done.complete(null);
    await settle(tester, 2);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(shownText('적던 내용을 버릴까요?'), findsNothing);
    expect(find.byType(RecordSheet), findsNothing);
    await closeScreen(tester);
  });

  group('되돌리기 안내', () {
    Future<BuildContext> host(WidgetTester tester, {double text = 1}) async {
      late BuildContext ctx;
      await bootScreen(
        tester,
        Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox.expand();
          },
        ),
        size: const Size(360, 740),
        text: text,
      );
      return ctx;
    }

    testWidgets('글자를 두 배로 키우고 문구가 길어도 화면 위쪽만 쓰고, 단추를 누를 수 있다', (tester) async {
      final ctx = await host(tester, text: 2);
      var undone = 0;
      showAppToast(
        ctx,
        '‘가을 저녁 데이트에 뿌리는 진하고 달콤한 조합’ 레이어링을 지웠어요',
        actionLabel: '되돌리기',
        onAction: () => undone++,
      );
      await settle(tester, 3);
      final box = tester.getRect(
        find.descendant(of: _type('_Toast'), matching: find.byType(Container)).first,
      );
      expect(box.height, lessThan(200));
      expect(box.right, lessThanOrEqualTo(336.5));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('되돌리기'));
      await settle(tester, 3);
      expect(undone, 1);
      await closeScreen(tester);
    });

    testWidgets('새 안내가 뜨면 앞의 되돌리기 안내와 겹치지 않게 먼저 치운다', (tester) async {
      final ctx = await host(tester);
      showAppToast(ctx, '조합을 지웠어요', actionLabel: '되돌리기', onAction: () {});
      await settle(tester, 3);
      showAppToast(ctx, '저장했어요');
      await settle(tester, 3);
      expect(shownText('조합을 지웠어요'), findsNothing);
      expect(find.text('되돌리기'), findsNothing);
      expect(shownText('저장했어요'), findsOneWidget);
      await closeScreen(tester);
    });
  });

  for (final (lang, size, text) in const [
    (AppLang.ko, Size(360, 740), 2.0),
    (AppLang.en, Size(360, 740), 2.0),
    (AppLang.ja, Size(360, 740), 2.0),
    (AppLang.en, Size(280, 653), 1.0),
    (AppLang.ja, Size(320, 568), 1.3),
  ]) {
    testWidgets('조합이 있어도 조합 머리줄이 옆으로 넘치지 않는다 (${lang.name} ${size.width.round()} ×$text)', (
      tester,
    ) async {
      final c = await bootScreen(
        tester,
        recordOpener(),
        lang: lang,
        collection: {ownedPerfume, 'byredo_blanche'},
        pro: paid,
        size: size,
        text: text,
      );
      c
          .read(layeringCombosProvider.notifier)
          .save(perfumeIds: const [ownedPerfume, 'byredo_blanche'], name: '');
      await openRecordSheet(tester);
      final head = find.byIcon(Icons.bookmark_rounded).first;
      await _reveal(tester, head);
      expect(tester.takeException(), isNull);
      final width = tester.getRect(find.byType(RecordSheet));
      for (final part in [
        tr('내 레이어링 조합', 'My layering combos'),
        tr('길게 눌러 이름·삭제', 'Long-press to edit'),
      ]) {
        final line = tester.getRect(shownText(part).first);
        expect(line.right, lessThanOrEqualTo(width.right), reason: part);
      }
      await closeScreen(tester);
    });
  }

  testWidgets('조합 머리줄은 자리가 넉넉하면 전처럼 한 줄 양 끝에 놓인다', (tester) async {
    final c = await bootScreen(
      tester,
      recordOpener(),
      collection: {ownedPerfume, 'byredo_blanche'},
      pro: paid,
    );
    c
        .read(layeringCombosProvider.notifier)
        .save(perfumeIds: const [ownedPerfume, 'byredo_blanche'], name: '');
    await openRecordSheet(tester);
    final title = shownText('내 레이어링 조합').first;
    final hint = shownText('길게 눌러 이름·삭제').first;
    await _reveal(tester, title);
    expect(tester.getCenter(hint).dy, closeTo(tester.getCenter(title).dy, 1));
    expect(tester.getRect(hint).right, greaterThan(350));
    await closeScreen(tester);
  });

  testWidgets('추천 태그와 고르는 향수가 화면 읽기에 단추·선택됨으로 읽힌다', (tester) async {
    final handle = tester.ensureSemantics();
    await bootScreen(
      tester,
      recordOpener(),
      collection: {ownedPerfume, 'byredo_blanche'},
      pro: paid,
      size: const Size(412, 2200),
    );
    await openRecordSheet(tester);
    SemanticsData one(String label) => tappableSemantics(tester, label).last;
    expect(one('#설레임').flagsCollection.isButton, isTrue);
    expect(one('#설레임').flagsCollection.isSelected.toBoolOrNull(), isFalse);
    await tester.tap(find.text('#설레임').last);
    await settle(tester, 3);
    expect(one('#설레임').flagsCollection.isSelected.toBoolOrNull(), isTrue);

    final owned = perfumeById(ownedPerfume)!.nameLocal;
    final other = perfumeById('byredo_blanche')!.nameLocal;
    bool? picked(String name) => tappableSemantics(tester, name)
        .firstWhere((d) => d.flagsCollection.isButton && plain(d.label) == name)
        .flagsCollection
        .isSelected
        .toBoolOrNull();
    expect(picked(owned), isTrue);
    expect(picked(other), isFalse);
    handle.dispose();
    await closeScreen(tester);
  });

  for (final lang in AppLang.values) {
    testWidgets('글자를 두 배로 키워도 브랜드 구분 칩과 향 막대 이름이 잘리지 않는다 (${lang.name})', (tester) async {
      void expectWhole(Finder within) {
        final texts = find.descendant(of: within, matching: find.byType(RichText));
        expect(texts, findsWidgets);
        for (final e in texts.evaluate()) {
          final p = e.renderObject! as RenderParagraph;
          expect(
            p.size.height + 0.5,
            greaterThanOrEqualTo(p.getMaxIntrinsicHeight(p.size.width)),
            reason: plain(p.text.toPlainText()),
          );
        }
      }

      await bootScreen(
        tester,
        const CatalogScreen(),
        lang: lang,
        text: 2,
        size: const Size(360, 2400),
        collection: {ownedPerfume},
      );
      expectWhole(_type('_SortButton'));
      await pickCatalogSort(tester, CatalogSort.brand);
      expectWhole(_type('_SubFilterPill'));
      expectWhole(_type('_SortButton'));
      await closeScreen(tester);

      await bootScreen(
        tester,
        PerfumeDetailScreen(perfume: perfumeById(ownedPerfume)!),
        lang: lang,
        text: 2,
        size: const Size(360, 2400),
        collection: {ownedPerfume},
      );
      expectWhole(_type('_MainAccordsCard'));
      await closeScreen(tester);
    });
  }
}
