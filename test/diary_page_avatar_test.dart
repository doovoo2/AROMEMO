import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/history/diary_book.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
import 'package:fragrance_diary/widgets/paper_doll_avatar.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final logs = [
    for (final hour in [9, 18])
      SprayLog(
        id: 'log-$hour',
        perfumeId: 'creed_aventus',
        sprayedAt: DateTime(2026, 12, 13, hour),
        occasion: Occasion.values.first,
        points: {BodyPart.values.first: 1},
      ),
  ];

  Finder avatar(int index) => find.descendant(
    of: find.byKey(ValueKey(logs[index].id)),
    matching: find.byType(PaperDollSprite),
  );

  Future<ValueNotifier<int>> openBook(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() => PaperDollSprite.precache(const Avatar(), width: 144, dpr: 1));
    final index = ValueNotifier(1);
    addTearDown(index.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppPreset.floral),
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 320,
            child: ValueListenableBuilder<int>(
              valueListenable: index,
              builder: (_, value, _) => DiaryBook(
                itemCount: logs.length,
                index: value,
                onIndexChanged: (page) => index.value = page,
                itemBuilder: (_, i) => DiarySceneView(
                  key: ValueKey(logs[i].id),
                  log: logs[i],
                  avatar: const Avatar(),
                  perfumeColor: Colors.pink,
                  expand: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // 실제 디코더에서 완료된 레이어 Future의 콜백까지 실행한다.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    return index;
  }

  testWidgets('같은 날 이전 기록으로 넘긴 뒤에도 넘겨 온 아바타가 유지된다', (tester) async {
    final index = await openBook(tester);
    index.value = 0;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final previous = tester.state(avatar(0));
    await tester.pumpAndSettle();
    expect(tester.state(avatar(0)), same(previous));

    final drag = await tester.startGesture(tester.getCenter(find.byType(DiaryBook)));
    await drag.moveBy(const Offset(-45, 0));
    await tester.pump();
    expect(avatar(1), findsOneWidget);
    expect(tester.state(avatar(0)), same(previous));
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(tester.state(avatar(0)), same(previous));
  });

  testWidgets('같은 날의 두 장이 처음 겹치는 프레임부터 양쪽 아바타가 보인다', (tester) async {
    final index = await openBook(tester);
    double opacity(int i) => tester
        .widget<FadeTransition>(
          find.descendant(of: avatar(i), matching: find.byType(FadeTransition)),
        )
        .opacity
        .value;
    expect(opacity(1), 1);
    index.value = 0;
    await tester.pump();
    expect(opacity(0), 1);
    await tester.pumpAndSettle();
    index.value = 1;
    await tester.pump();
    expect(opacity(0), 1);
    expect(opacity(1), 1);
    await tester.pumpAndSettle();
  });
}
