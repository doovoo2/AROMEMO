import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 설정 화면 테스트가 함께 쓰는 도우미.
const _step = Duration(milliseconds: 100);

/// 계정 카드를 눌러 로그아웃·계정 삭제를 고르는 작은 창을 엽니다.
Future<void> openAccountSheet(WidgetTester tester) async {
  final card = find.byKey(const Key('settings_account_card'));
  await tester.ensureVisible(card);
  await tester.pumpAndSettle(_step);
  await tester.tap(card);
  await tester.pumpAndSettle(_step);
}

/// '글자로 옮기기'에서 복사하기([copy]) 또는 붙여 넣기를 고릅니다.
Future<void> openTextBackup(WidgetTester tester, {required bool copy}) async {
  final row = find.byIcon(Icons.content_copy_rounded);
  await tester.ensureVisible(row);
  await tester.pumpAndSettle(_step);
  await tester.tap(row);
  await tester.pumpAndSettle(_step);
  // 작은 창이 위에 떠 있어, 복사 그림은 두 개 중 나중 것입니다.
  final choice = copy
      ? find.byIcon(Icons.content_copy_rounded).last
      : find.byIcon(Icons.content_paste_rounded);
  await tester.ensureVisible(choice);
  await tester.pumpAndSettle(_step);
  await tester.tap(choice);
  await tester.pumpAndSettle(_step);
}
