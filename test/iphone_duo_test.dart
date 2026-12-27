import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/character/scent_character_screen.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/features/stickers/sticker_book_screen.dart';
import 'package:fragrance_diary/features/verdict/sample_verdict_screen.dart';
import 'package:fragrance_diary/widgets/app_toast.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'support/foldable.dart';
import 'support/screen_boot.dart' show closeScreen, loadKoreanFont, settle;

/// iPhone Duo는 오른쪽 84만큼을 시계·상태 표시와 탭 바가 씁니다. 12-27 점검에서 그 칸에 들어간 단추
/// (첫 화면 로그인, 향수 추가, 설정 닫기 등)가 가려지고 눌리지 않았습니다.
final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

/// 오른쪽 칸에 일부러 두는 것: 탭 바와 뿌리기 단추.
final _strip = [find.byType(GlassTabBar), find.byKey(const Key('strip_spray_button'))];

void main() {
  setUpAll(loadKoreanFont);

  BuildContext shell(WidgetTester tester) => tester.element(find.byType(AppShell));

  final perfume = sampleCatalog.firstWhere((p) => p.id == 'jm_pear_freesia');
  Future<void> push(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  final screens = <String, void Function(WidgetTester)>{
    '향수 상세': (t) => push(shell(t), PerfumeDetailScreen(perfume: perfume)),
    '향수 추가': (t) => Navigator.of(shell(t)).push(AddPerfumeScreen.route()),
    '아바타': (t) => Navigator.of(shell(t)).push(AvatarEditorScreen.route()),
    '스티커북': (t) => push(shell(t), const StickerBookScreen()),
    '향기 캐릭터': (t) => Navigator.of(shell(t)).push(ScentCharacterScreen.route()),
    '살까 말까': (t) => push(shell(t), SampleVerdictScreen(perfume: perfume)),
    '기록 창': (t) => unawaited(showRecordSheet(shell(t))),
    '설정': (t) => unawaited(showSettingsSheet(shell(t))),
    'PRO 안내': (t) => unawaited(showPaywallSheet(shell(t))),
    '통계': (t) => unawaited(showScentStatsSheet(shell(t))),
    '안내 알약': (t) => showAppToast(
      shell(t),
      '기록했어요. 오늘 뿌린 향수는 기록 탭에서 다시 볼 수 있어요',
      actionLabel: '보기',
      onAction: () {},
    ),
  };

  for (final (name, screen) in [('바깥 화면', duoOuter), ('안쪽 가로', duoInnerWide)]) {
    testWidgets('$name: 탭 세 곳의 내용이 오른쪽 칸을 비운다', (tester) async {
      await bootApp(tester, screen);
      final tabs = find.descendant(
        of: find.byType(GlassTabBar),
        matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.selected != null),
      );
      expect(tabs, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        await tester.tap(tabs.at(i));
        await settle(tester);
        expect(outside(tester, screen.content, skip: _strip), isEmpty, reason: '${i + 1}번째 탭');
        expect(tester.takeException(), isNull);
      }
      expect(find.byType(HistoryScreen).hitTestable(), findsOneWidget);
      await closeScreen(tester);
    }, variant: _ios);

    testWidgets('$name: 기록 탭의 제목이 둥근 모서리에 붙지 않는다', (tester) async {
      await bootApp(tester, screen);
      await tester.tap(find.byIcon(Icons.calendar_month_outlined).last);
      await settle(tester);
      final title = find.descendant(of: find.byType(HistoryScreen), matching: find.text('기록'));
      expect(tester.getRect(title.first).top, greaterThanOrEqualTo(14));
      await closeScreen(tester);
    }, variant: _ios);

    testWidgets('$name: 탭 바와 뿌리기 단추는 오른쪽 칸에서 눌린다', (tester) async {
      await bootApp(tester, screen);
      final spray = find.byKey(const Key('strip_spray_button'));
      expect(tester.getRect(spray).left, greaterThanOrEqualTo(screen.content.right));
      expect(tester.getRect(spray).right, lessThanOrEqualTo(screen.size.width));
      await tester.tap(spray);
      await settle(tester);
      expect(find.byType(RecordSheet), findsOneWidget);
      await closeScreen(tester);
    }, variant: _ios);

    testWidgets('$name: 첫 화면의 로그인이 가려지지 않는다', (tester) async {
      await bootApp(tester, screen, start: true);
      final login = find.byKey(const Key('start_login_button'));
      expect(tester.getRect(login).right, lessThanOrEqualTo(screen.content.right));
      expect(outside(tester, screen.content), isEmpty);
      await closeScreen(tester);
    }, variant: _ios);

    for (final MapEntry(key: title, value: open) in screens.entries) {
      testWidgets('$name: $title 내용이 오른쪽 칸을 비운다', (tester) async {
        await bootApp(tester, screen);
        open(tester);
        await settle(tester);
        expect(outside(tester, screen.content, skip: _strip), isEmpty);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      }, variant: _ios);
    }
  }

  testWidgets('안쪽 세로 화면과 다른 iPhone은 탭 바가 아래에 그대로 있다', (tester) async {
    await bootApp(tester, duoInnerTall);
    expect(find.byKey(const Key('strip_spray_button')), findsNothing);
    expect(find.text('향수').hitTestable(), findsWidgets);
    useFoldScreen(tester, const FoldScreen(Size(402, 874), EdgeInsets.only(top: 62, bottom: 34)));
    await settle(tester);
    expect(find.byKey(const Key('strip_spray_button')), findsNothing);
    expect(find.text('향수').hitTestable(), findsWidgets);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  }, variant: _ios);
}
