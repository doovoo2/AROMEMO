import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/features/catalog/custom_perfume_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/sub_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// iOS 시뮬레이터 점검(12-22): 직접 등록 화면에서 브랜드 칸을 누르면 iPhone SE에서는 아래 고정 버튼에,
/// iPad 가로에서는 키보드에 칸이 가려졌습니다. 칸을 누르면 키보드·버튼 위로 스크롤돼야 합니다.
void main() {
  const cases = {'iPhone SE 세로': (Size(375, 667), 260.0), 'iPad 가로': (Size(1158, 756), 428.0)};
  for (final c in cases.entries) {
    testWidgets('${c.key}: 브랜드 칸을 누르면 키보드와 등록 버튼 위에 보인다', (tester) async {
      final (size, keyboard) = c.value;
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.values.first),
            home: const CustomPerfumeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final brand = find.byType(TextField).at(1);
      await tester.tap(brand);
      // 키보드가 올라온 상태를 흉내 냅니다.
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();

      final fieldBottom = tester.getBottomLeft(brand).dy;
      final visibleBottom = size.height - keyboard - SubPage.coveredByBottom;
      expect(fieldBottom, lessThanOrEqualTo(visibleBottom + 0.5));
      expect(tester.getTopLeft(brand).dy, greaterThanOrEqualTo(0));
      expect(tester.testTextInput.hasAnyClients, isTrue, reason: '키보드가 열려도 입력 중인 칸이 유지된다');
      expect(tester.takeException(), isNull);
    });
  }
}
