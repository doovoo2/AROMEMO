// 병 속 그림: 기분 태그마다 언덕이 있고, 적어 둔 파일이 실제로 들어 있으며, 안 쓰는 그림이 없습니다.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/character_report_text.dart';
import 'package:fragrance_diary/data/character_letters.dart';
import 'package:fragrance_diary/data/record_tags.dart';
import 'package:fragrance_diary/features/character/report/letters/day_scene_card.dart';
import 'package:fragrance_diary/widgets/scent_globe_art.dart';

void main() {
  test('기분 태그마다 언덕과 세 언어 이름이 있다', () {
    final moods = RecordTagCategory.mood.presets.toSet();
    expect(kMoodHills.keys.toSet(), moods);
    expect(ReportText.moodWords.keys.toSet(), moods);
    expect(kMoodHills.values.map((h) => h.fill).toSet(), hasLength(moods.length));
  });

  test('적어 둔 그림이 모두 있고, 안 쓰는 그림은 없다', () {
    final used = {
      kFlaconAsset,
      kBulbAsset,
      for (final h in kMoodHills.values) h.asset,
      for (var m = 1; m <= 12; m++) globeSky(m),
      for (final time in DayTime.values) daySkyArt(time),
    };
    final files = Directory('assets/character')
        .listSync()
        .map((f) => f.path.replaceAll(r'\', '/'))
        .toSet();
    expect(files, used);
  });
}
