import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 12-28에 고친 아바타 그림 문제가 돌아오지 않게 합니다.
void main() {
  testWidgets('일기 장면에서도 발밑 그림자가 보인다', (tester) async {
    await bootScreen(
      tester,
      const Center(
        child: SizedBox(
          width: 300,
          height: 280,
          child: DiarySceneView.at(
            place: (place: DiaryPlace.cafe, phase: DayPhase.day),
            avatar: Avatar(),
          ),
        ),
      ),
    );
    expect(find.byType(GroundShadow), findsOneWidget);
    await closeScreen(tester);
  });
}
