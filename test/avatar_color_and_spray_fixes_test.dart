import 'package:flutter_test/flutter_test.dart';

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fragrance_diary/features/record/spray_effect.dart';
import 'package:fragrance_diary/widgets/swatch_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('색을 바꾸는 동안 스프링 애니메이션이 오류를 내지 않는다', (tester) async {
    var index = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SwatchPicker(
              colors: const [Colors.red, Colors.green, Colors.blue, Colors.amber],
              index: index,
              onChanged: (i) => setState(() => index = i),
            ),
          ),
        ),
      ),
    );
    for (final target in [1, 2, 0, 3]) {
      await tester.tap(find.byType(AnimatedContainer).at(target));
      // 애니메이션 전체를 프레임 단위로 지나가며 매 프레임 오류를 확인합니다.
      for (var t = 0; t < 20; t++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
      expect(index, target);
    }
  });

  test('향수를 고르기 전 분사 그림(기본 물방울)이 실제로 있다', () {
    for (final s in SprayEffect.forPerfume(null, Colors.pink).sprites) {
      expect(File(s).existsSync(), isTrue, reason: s);
    }
  });

  testWidgets('아바타 이름을 바꾸고 확인을 눌러도 오류가 나지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const MaterialApp(home: AvatarEditorScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.edit_rounded));
    await tester.pump(const Duration(milliseconds: 400)); // 편집기는 숨쉬기 애니메이션이 계속 돌아 settle 대신 시간으로
    await tester.enterText(find.byType(TextField), '향기');
    // 폰처럼 키보드가 떠 있다가, 확인을 누르면 닫히며 화면이 다시 그려집니다.
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('확인'));
    await tester.pump();
    tester.view.resetViewInsets();
    // 대화상자가 사라지는 애니메이션 동안 매 프레임 오류를 확인합니다.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    }
    expect(find.text('향기'), findsWidgets);
  });
}
