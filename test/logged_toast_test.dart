import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/app_toast.dart';
import 'package:fragrance_diary/widgets/discard_guard.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_stickers.dart';
import 'support/screen_boot.dart';

/// "기록했어요" 알림을 누르면 방금 남긴 기록이 열린다.
void main() {
  final perfume = sampleCatalog.first;

  SprayLog old(int daysAgo) => SprayLog(
    id: 'old-$daysAgo',
    perfumeId: perfume.id,
    sprayedAt: DateTime.now().subtract(Duration(days: daysAgo)),
    occasion: Occasion.goingOut,
    points: const {BodyPart.wristL: 1},
  );

  Future<void> boot(WidgetTester tester) async {
    final c = await bootScreen(
      tester,
      const AppShell(),
      collection: {perfume.id},
      overrides: [quietStickers],
    );
    c.read(logsProvider.notifier)
      ..add(old(9))
      ..add(old(3));
    await settle(tester);
  }

  Future<void> record(WidgetTester tester, BuildContext from) async {
    showRecordSheet(from, initial: perfume);
    await settle(tester);
    await tester.ensureVisible(find.text('외출 전'));
    await tester.tap(find.text('외출 전'));
    await tester.ensureVisible(find.text('옷'));
    await settle(tester, 2);
    await tester.tap(find.text('옷'));
    await settle(tester, 2);
    await tester.tap(find.text('저장 · 1회'));
    await settle(tester, 4);
    expect(find.byType(RecordSheet), findsNothing);
    expect(shownText('기록했어요'), findsOneWidget);
  }

  Finder tab(String name) => find.text(name).last;

  /// 기록 탭에 펼쳐진 장의 번호("3 / 3").
  void expectOnNewPage() {
    expect(find.byType(HistoryScreen).hitTestable(), findsOneWidget);
    expect(shownText('3 / 3').hitTestable(), findsOneWidget);
  }

  testWidgets('홈에서 기록하고 알림의 글자를 누르면 기록 탭의 새 기록이 열린다', (tester) async {
    await boot(tester);
    await record(tester, tester.element(find.byType(AppShell)));
    expect(find.byType(HistoryScreen), findsNothing);
    await tester.tap(shownText('기록했어요'));
    await settle(tester);
    expectOnNewPage();
    expect(activeToastCount.value, 0);
  });

  testWidgets('지난 장을 보고 있었어도, 향수 상세에서 기록했어도 새 기록으로 간다', (tester) async {
    await boot(tester);
    await tester.tap(tab('기록'));
    await settle(tester);
    await tester.tap(shownText('지난 기록'));
    await settle(tester);
    await tester.tap(tab('오늘'));
    await settle(tester);
    final shell = tester.element(find.byType(AppShell));
    Navigator.of(shell)
        .push(MaterialPageRoute<void>(builder: (_) => PerfumeDetailScreen(perfume: perfume)));
    await settle(tester);
    await record(tester, tester.element(find.byType(PerfumeDetailScreen)));
    await tester.tap(find.text('보기'));
    await settle(tester);
    expect(find.byType(PerfumeDetailScreen), findsNothing);
    expectOnNewPage();
  });

  testWidgets('알림이 떠 있는 동안 다른 창에 적던 내용은 버리지 않는다', (tester) async {
    await boot(tester);
    await record(tester, tester.element(find.byType(AppShell)));
    Navigator.of(tester.element(find.byType(AppShell))).push(
      MaterialPageRoute<void>(
        builder: (_) => const DiscardGuard(
          dirty: true,
          title: '버릴까요?',
          message: '',
          child: Scaffold(body: Text('적던 화면')),
        ),
      ),
    );
    await settle(tester, 4);
    await tester.tap(shownText('기록했어요'));
    await settle(tester);
    expect(find.text('적던 화면'), findsOneWidget);
    expect(find.text('버릴까요?'), findsNothing);
  });

  testWidgets('누르지 않으면 저절로 사라지고 보던 화면에 그대로 있다', (tester) async {
    await boot(tester);
    await record(tester, tester.element(find.byType(AppShell)));
    await tester.pump(const Duration(seconds: 4));
    await settle(tester, 4);
    expect(shownText('기록했어요'), findsNothing);
    expect(activeToastCount.value, 0);
    expect(find.byType(HistoryScreen), findsNothing);
  });
}
