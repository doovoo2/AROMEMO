import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/paper_doll_manifest.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
import 'package:fragrance_diary/widgets/paper_doll_avatar.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 12-28에 고친 아바타 그림 문제가 돌아오지 않게 합니다.
void main() {
  test('히잡을 쓰면 눈썹이 스카프 색을 따라가지 않는다', () {
    PaperDollSpec spec(String hair, Color color) => PaperDollSpec(
      garment: 'knit',
      skin: const Color(0xFFF2D3BD),
      hair: hair,
      face: PaperDollSpec.femaleDefaultFace,
      view: BodyView.front,
      top: Colors.white,
      bottom: Colors.white,
      hairColor: color,
    );
    const pink = Color(0xFFE79AB5);
    const blue = Color(0xFF3E5F8A);
    expect(spec('hijab', pink).browColor, spec('hijab', blue).browColor);
    expect(spec('bob', pink).browColor, isNot(spec('bob', blue).browColor));
  });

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

  test('가림 표시(hide)와 가림 그림 파일이 서로 맞는다', () {
    const dir = 'assets/avatars/doll/garments';
    for (final MapEntry(key: id, value: garment) in dollGarments.entries) {
      for (final (view, layer) in [('front', garment.front), ('back', garment.back)]) {
        expect(File('$dir/${id}_$view.webp').existsSync(), isTrue, reason: '$id $view');
        expect(File('$dir/${id}_${view}_hide.webp').existsSync(), layer.hide, reason: '$id $view');
      }
    }
  });
}
