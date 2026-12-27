import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';

import 'support/foldable.dart';
import 'support/screen_boot.dart' show closeScreen, loadKoreanFont, settle;

/// 창 안의 내용(글래스 시트 자체는 늘 화면 전체를 차지합니다).
final _content = find.byWidgetPredicate(
  (w) => const {'RecordSheet', '_SettingsBody', '_PaywallSheet'}.contains(w.runtimeType.toString()),
);

/// 창을 열어 둔 채 폴더블을 반으로 접으면 제목과 닫기가 화면 위로 잘리고, 접은 채 연 창은 펴도 반쪽 높이로
/// 남던 문제(12-27 점검).
void main() {
  setUpAll(loadKoreanFont);

  const flipFold = Rect.fromLTRB(0, 480, 411, 480);
  const wideFold = Rect.fromLTRB(466.5, 0, 466.5, 704);

  final sheets = <String, void Function(BuildContext)>{
    '기록': (c) => unawaited(showRecordSheet(c)),
    '설정': (c) => unawaited(showSettingsSheet(c)),
    'PRO 안내': (c) => unawaited(showPaywallSheet(c)),
  };

  for (final MapEntry(key: name, value: open) in sheets.entries) {
    for (final (device, screen, fold, half) in [
      ('플립', flip8Main, flipFold, const Rect.fromLTRB(0, 0, 411, 480)),
      ('폴드', fold8Inner, wideFold, const Rect.fromLTRB(0, 0, 466.5, 704)),
    ]) {
      testWidgets('$device: 열어 둔 $name 창이 접고 펼 때마다 화면에 맞는다', (tester) async {
        await bootApp(tester, screen);
        final sheet = _content;
        Rect frame() => tester.getRect(
          find.descendant(of: sheet, matching: find.byIcon(Icons.close_rounded)).first,
        );

        open(tester.element(find.byType(AppShell)));
        await settle(tester);
        final flat = frame();

        useFoldScreen(tester, screen, fold: fold);
        await settle(tester);
        final folded = frame();
        expect(folded.top, greaterThanOrEqualTo(half.top), reason: '접으면 닫기가 위로 잘리지 않음');
        expect(folded.right, lessThanOrEqualTo(half.right));
        expect(folded.bottom, lessThan(half.top + 200), reason: '창이 절반의 위쪽까지 올라옴');
        if (name == '기록') {
          final save = tester.getRect(find.byType(FilledButton).last);
          expect(half.contains(save.topLeft) && half.contains(save.bottomRight), isTrue);
        }

        useFoldScreen(tester, screen);
        await settle(tester);
        expect(frame(), rectMoreOrLessEquals(flat, epsilon: 1), reason: '펴면 처음 크기로');
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });

      testWidgets('$device: 접은 채 연 $name 창이 펴면 다 펼쳐진다', (tester) async {
        await bootApp(tester, screen);
        useFoldScreen(tester, screen, fold: fold);
        await settle(tester, 2);
        open(tester.element(find.byType(AppShell)));
        await settle(tester);
        useFoldScreen(tester, screen);
        await settle(tester);
        final sheet = tester.getRect(_content);
        expect(sheet.bottom, greaterThan(screen.size.height - 60));
        expect(sheet.width, greaterThan(screen.size.width - 60));
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
    }
  }

  testWidgets('반으로 접은 채 통계 창을 열어도 절반 안에 든다', (tester) async {
    await bootApp(tester, flip8Main);
    unawaited(showScentStatsSheet(tester.element(find.byType(AppShell))));
    await settle(tester);
    useFoldScreen(tester, flip8Main, fold: flipFold);
    await settle(tester);
    final sheet = tester.getRect(find.byType(BottomSheet));
    expect(sheet.top, greaterThanOrEqualTo(0));
    expect(sheet.bottom, lessThanOrEqualTo(480));
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });
}
