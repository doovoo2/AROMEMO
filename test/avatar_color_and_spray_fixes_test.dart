import 'package:flutter_test/flutter_test.dart';

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fragrance_diary/core/i18n.dart';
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

  testWidgets('옷 종류가 화면보다 많으면 아래로 더 있다고 알리고, 끝까지 내리면 사라진다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(401, 740));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const MaterialApp(home: AvatarEditorScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final more = find.byKey(const Key('category_more'));
    expect(more, findsOneWidget);
    await tester.dragFrom(tester.getCenter(more) - const Offset(0, 40), const Offset(0, -300));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(more, findsNothing);
    await tester.binding.setSurfaceSize(const Size(401, 1100));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(more, findsNothing);
    await tester.pumpWidget(const SizedBox());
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

  // iOS 시뮬레이터 점검(12-22): 영어·일본어 화면에서도 기본 별명이 한국어 '나'로 보였습니다.
  for (final (lang, expected) in [(AppLang.en, 'Me'), (AppLang.ja, 'わたし')]) {
    testWidgets('${lang.name} 화면에서 기본 별명을 그 언어로 보여 주고 저장은 그대로 둔다', (tester) async {
      L.current = lang;
      addTearDown(() => L.current = AppLang.ko);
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
      expect(find.text(expected), findsWidgets);
      expect(find.text('나'), findsNothing);

      // 기본 별명을 그대로 확인하면 언어와 관계없는 기본값('나')으로 남습니다.
      await tester.tap(find.byIcon(Icons.edit_rounded));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, expected);
      await tester.tap(find.byType(FilledButton).last);
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text(expected), findsWidgets);
      expect(find.text('나'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
