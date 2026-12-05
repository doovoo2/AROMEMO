import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/features/history/diary_book.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('날짜를 눌러 넘기기', () {
    testWidgets('다른 장을 고르면 바로 바뀌지 않고 한 장씩 넘어가 그 장에 멈춘다', (tester) async {
      final index = ValueNotifier(5);
      final changed = <int>[];
      await tester.binding.setSurfaceSize(const Size(400, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(AppPreset.floral),
          home: Scaffold(
            body: ValueListenableBuilder<int>(
              valueListenable: index,
              builder: (context, i, _) => DiaryBook(
                itemCount: 6,
                index: i,
                onIndexChanged: changed.add,
                itemBuilder: (context, p) => Center(child: Text('page $p')),
              ),
            ),
          ),
        ),
      );
      expect(find.text('page 5'), findsOneWidget);

      // 바로 앞 장: 한 번 넘기는 동안 두 장이 함께 보입니다.
      index.value = 4;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('page 5'), findsOneWidget);
      expect(find.text('page 4'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('page 4'), findsOneWidget);
      expect(find.text('page 5'), findsNothing);
      expect(changed, [4]);

      // 멀리 있는 장: 중간 장을 거쳐 넘어가고 마지막에 한 번만 알립니다.
      index.value = 0;
      await tester.pump();
      final seen = <String>{};
      for (var k = 0; k < 40; k++) {
        await tester.pump(const Duration(milliseconds: 40));
        for (var p = 0; p < 6; p++) {
          if (find.text('page $p').evaluate().isNotEmpty) seen.add('page $p');
        }
      }
      await tester.pumpAndSettle();
      expect(find.text('page 0'), findsOneWidget);
      expect(seen, containsAll(['page 3', 'page 2', 'page 1', 'page 0']));
      expect(changed, [4, 0]);
    });
  });
}
