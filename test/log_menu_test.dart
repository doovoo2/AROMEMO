import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/handwritten_text.dart';
import 'package:fragrance_diary/widgets/log_tile.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';

/// 12-28: 방금 쓴 기록을 홈에서 바로 고치고, 적어 둔 한 줄을 누르면 고치기가 열린다.
SprayLog _log({String? memo = '비 오는 날의 살냄새'}) => SprayLog(
  id: 'a',
  perfumeId: ownedPerfume,
  sprayedAt: DateTime.now(),
  occasion: Occasion.goingOut,
  points: const {BodyPart.neckL: 1, BodyPart.neckR: 1},
  memo: memo,
);

Future<ProviderContainer> _home(WidgetTester tester, {Size size = const Size(390, 1600)}) async {
  final c = await bootScreen(
    tester,
    const HomeScreen(),
    collection: const {ownedPerfume},
    pro: free,
    size: size,
  );
  c.read(logsProvider.notifier).add(_log());
  await settle(tester);
  await tester.scrollUntilVisible(
    find.byType(LogTile),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await settle(tester, 2);
  return c;
}

void main() {
  Finder inTile(Finder f) => find.descendant(of: find.byType(LogTile), matching: f);

  testWidgets('홈의 오늘 기록: ⋯에서 고치기와 지우기, 공유는 그대로 한 번에', (tester) async {
    final c = await _home(tester);
    expect(inTile(find.byTooltip('9:16 향기 카드 공유')), findsOneWidget);

    await tester.tap(inTile(find.byTooltip('더 보기')));
    await settle(tester, 3);
    await tester.tap(find.text('이 기록 고치기'));
    await settle(tester);
    expect(find.byType(RecordSheet), findsOneWidget);
    expect(find.text('기록 고치기'), findsOneWidget);
    await tester.enterText(
      find.byWidgetPredicate((w) => w is TextField && w.controller?.text == '비 오는 날의 살냄새'),
      '고친 한 줄',
    );
    await settle(tester, 2);
    await tester.tap(find.text('저장'));
    await settle(tester);
    expect(c.read(logsProvider).single.memo, '고친 한 줄');

    await tester.tap(inTile(find.byTooltip('더 보기')));
    await settle(tester, 3);
    await tester.tap(find.text('이 기록 지우기'));
    await settle(tester, 3);
    await tester.tap(find.text('취소'));
    await settle(tester, 3);
    expect(c.read(logsProvider), hasLength(1));
    await tester.tap(inTile(find.byTooltip('더 보기')));
    await settle(tester, 3);
    await tester.tap(find.text('이 기록 지우기'));
    await settle(tester, 3);
    await tester.tap(find.text('지우기'));
    await settle(tester, 3);
    expect(c.read(logsProvider), isEmpty);
    expect(shown('기록을 지웠어요'), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('홈의 한 줄을 누르면 향수 상세가 아니라 고치기가 키보드와 함께 열린다', (tester) async {
    await _home(tester);
    await tester.tap(inTile(find.byType(HandwrittenText)));
    await settle(tester);
    expect(find.text('기록 고치기'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    await closeScreen(tester);
  });

  testWidgets('일기장의 한 줄을 누르면 고치기가 열리고, 한 줄은 화면 읽기로도 누를 수 있다', (tester) async {
    final handle = tester.ensureSemantics();
    final c = await bootScreen(
      tester,
      const HistoryScreen(),
      collection: const {ownedPerfume},
      pro: free,
    );
    c.read(logsProvider.notifier).add(_log());
    await settle(tester);
    expect(
      tester.getSemantics(find.byType(HandwrittenText)),
      isSemantics(isButton: true, hasTapAction: true, onTapHint: '한 줄 고치기'),
    );
    await tester.tap(find.byType(HandwrittenText));
    await settle(tester);
    expect(find.text('기록 고치기'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    await closeScreen(tester);
    handle.dispose();
  });
}
