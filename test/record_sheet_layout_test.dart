import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/app_splash_overlay.dart';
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

  testWidgets('뿌리기: 태그·한 줄 메모 입력 시 키보드(300dp)와 저장 버튼 위로 스크롤돼 가리지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);

    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    tester.view.viewPadding = const FakeViewPadding(bottom: 144, top: 72);
    tester.view.padding = const FakeViewPadding(bottom: 144, top: 72);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          builder: (context, child) => Material(type: MaterialType.transparency, child: child!),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showRecordSheet(context, initial: perfumeById('byredo_blanche')),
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

    const screenH = 2340 / 3;
    const keyboardH = 300.0;
    final scrollable = find.byType(SingleChildScrollView).first;
    final fields = find.byType(TextField);
    // 태그 입력칸은 '+ 직접 쓰기'를 눌러야 나옵니다(기록 창이 길어지지 않게).
    expect(fields, findsOneWidget);
    final memoField = fields.at(0);
    final tagField = fields.at(1);
    final save = find.text('부위를 탭해 횟수를 더하세요');

    // 1) '직접 쓰기'를 누르면 입력칸이 나오며 바로 쓸 수 있고, 키보드(300dp)가 올라온다
    await tester.ensureVisible(find.text('+ 직접 쓰기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ 직접 쓰기'));
    await tester.pump();
    expect(fields, findsNWidgets(2));
    expect(tester.widget<TextField>(tagField).focusNode!.hasFocus, isTrue);
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    final tagRect = tester.getRect(tagField);
    final saveRect1 = tester.getRect(save);
    expect(tagRect.bottom, lessThan(screenH - keyboardH));
    expect(tagRect.bottom, lessThanOrEqualTo(saveRect1.top));

    // 2) 한 줄 메모 탭 (키보드 유지)
    await tester.ensureVisible(memoField);
    await tester.pumpAndSettle();
    await tester.tap(memoField);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    final memoRect = tester.getRect(memoField);
    final saveRect2 = tester.getRect(save);
    expect(memoRect.bottom, lessThan(screenH - keyboardH));
    expect(memoRect.bottom, lessThanOrEqualTo(saveRect2.top));

    // 3) 키보드를 닫아도 포커스가 해제되고 스크롤이 maxScrollExtent를 넘겨 튕기지 않는다
    tester.view.viewInsets = FakeViewPadding.zero;
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.widget<TextField>(tagField).focusNode!.hasFocus, isFalse);
    expect(tester.widget<TextField>(memoField).focusNode!.hasFocus, isFalse);
    final pos = tester.widget<SingleChildScrollView>(scrollable).controller!.position;
    expect(pos.pixels, lessThanOrEqualTo(pos.maxScrollExtent));

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('뿌리기: 선택한 향수를 한 번 더 누르면 선택이 취소된다', (tester) async {
    SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    final blanche = perfumeById('byredo_blanche')!;
    c.read(collectionProvider.notifier).add(blanche.id);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          home: Scaffold(body: RecordSheet(initial: blanche)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    // 초기에는 블랑쉬가 선택된 상태
    expect(find.text('부위를 탭해 횟수를 더하세요'), findsOneWidget);

    // 같은 향수를 한 번 더 탭 → 선택 취소
    await tester.tap(find.text(blanche.nameLocal).first);
    await tester.pump();
    expect(find.text('향수를 먼저 골라 주세요'), findsOneWidget);

    // 다시 탭 → 재선택
    await tester.tap(find.text(blanche.nameLocal).first);
    await tester.pump();
    expect(find.text('부위를 탭해 횟수를 더하세요'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('AROMEMO 타이틀이 0.9초에 나타나고 1.58초부터 서서히 사라져 2초에 끝난다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppPreset.values.first),
        home: const AppSplashOverlay(
          enabled: true,
          child: Scaffold(body: Center(child: Text('HOME_READY'))),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('AROMEMO'), findsOneWidget);
    expect(find.text('My Fragrance Diary'), findsOneWidget);

    final fade = find.descendant(
      of: find.byType(AppSplashOverlay),
      matching: find.byType(FadeTransition),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final logo = find.ancestor(of: find.text('AROMEMO'), matching: find.byType(Opacity));
    expect(tester.widget<Opacity>(logo.first).opacity, 1);
    await tester.pump(const Duration(milliseconds: 680));
    expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
    await tester.pump(const Duration(milliseconds: 210));
    expect(tester.widget<FadeTransition>(fade).opacity.value, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 210));
    expect(tester.widget<FadeTransition>(fade).opacity.value, 0);
    // 투명해진 오버레이가 다음 프레임에 위젯 트리에서도 제거된다.
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('AROMEMO'), findsNothing);
    expect(find.text('HOME_READY'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
