import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('뿌리기: 저장 버튼은 안드로이드 내비게이션 바 위에, 칩은 정한 순서로', (tester) async {
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    c.read(collectionProvider.notifier).add('creed_aventus');

    // 3버튼 내비게이션 바(48dp)가 있는 폰. 시트가 MediaQuery 여백을 지워도 버튼이 바 위에 있어야 함.
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    tester.view.viewPadding = const FakeViewPadding(bottom: 144);
    tester.view.padding = const FakeViewPadding(bottom: 144);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: RecordSheet(initial: perfumeById('byredo_blanche')),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    final screenH = 2340 / 3;
    final save = find.text('부위를 탭해 횟수를 더하세요');
    expect(tester.getBottomLeft(save).dy, lessThan(screenH - 48));

    double x(String label) => tester.getTopLeft(find.text(label).first).dx;
    expect(x('브랜드') < x('향조') && x('향조') < x('부향률') && x('부향률') < x('이름순'), isTrue);
    expect(x('샤워 후') < x('출근 전') && x('출근 전') < x('외출 전'), isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  for (final navBar in const [48.0, 24.0]) {
    testWidgets('실제 글래스 시트로 열어도 저장 버튼이 내비게이션 바($navBar) 위에 온다', (tester) async {
      SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      tester.view.viewPadding = FakeViewPadding(bottom: navBar * 3, top: 72);
      tester.view.padding = FakeViewPadding(bottom: navBar * 3, top: 72);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            // 앱과 같이 오버레이(시트)도 Material 아래에 둡니다.
            builder: (context, child) => Material(type: MaterialType.transparency, child: child!),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () =>
                        showRecordSheet(context, initial: perfumeById('byredo_blanche')),
                    child: const Text('열기'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      final save = find.text('부위를 탭해 횟수를 더하세요');
      expect(save, findsOneWidget);
      expect(tester.getBottomLeft(save).dy, lessThan(2340 / 3 - navBar));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
