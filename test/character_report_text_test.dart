// 이달의 향기 캐릭터 화면의 글: 세 언어 모두 있고, 문장마다 누르는 말이 하나이며, 숫자를 앞세우지 않습니다.
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/character_report.dart';
import 'package:fragrance_diary/data/character_report_text.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/record_tags.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/taste_card.dart';

import 'support/character_logs.dart';

SprayLog _log(int day, {int hour = 12, List<String> tags = const [], Avatar? avatar, int n = 0}) =>
    SprayLog(
      id: '$day-$n',
      sprayedAt: DateTime(2027, 1, day, hour),
      perfumeId: day.isEven ? warmId : freshId,
      occasion: day.isEven ? Occasion.beforeWork : Occasion.goingOut,
      tags: tags,
      avatar: avatar,
      weatherKind: 'rain',
      weatherTempC: 5,
      points: const {BodyPart.wristL: 1},
    );

CharacterReport _report() => CharacterReport(
  characterTimeline(
    [
      for (var d = 15; d >= 1; d--)
        switch (d % 3) {
          0 => _log(d, hour: 22, tags: ['힐링', '혼자 시간']),
          1 => _log(
            d,
            tags: ['설레임', '데이트', '카페'],
            avatar: const Avatar(lookId: 'denim'),
          ),
          _ => _log(d, tags: ['자신감', '출근·업무', '사무실']),
        },
    ],
    catalogMap,
    DateTime(2027, 2, 5),
  ).latest!,
);

void main() {
  tearDown(() => L.current = AppLang.ko);

  test('이야기는 문장마다 누르는 말이 하나이고, 횟수를 적지 않는다', () {
    final facts = _report().facts;
    expect(
      facts.map((f) => f.kind).toSet(),
      containsAll([
        StoryKind.people,
        StoryKind.impression,
        StoryKind.moodWith,
        StoryKind.night,
        StoryKind.look,
        StoryKind.weather,
      ]),
    );
    for (final lang in AppLang.values) {
      L.current = lang;
      final lines = ReportText.story(facts, months: _report().result.months);
      expect(lines, hasLength(facts.length));
      // 앞 문장이 없으면 '그리고'로 시작하지 않는다.
      final alone = ReportText.story(
        facts.where((f) => f.kind == StoryKind.impression).toList(),
        months: '',
      ).single;
      expect(alone, isNot(matches(RegExp('^(그리고|And|そして)'))));
      expect(storyParts(alone).where((p) => p.tap), hasLength(1));
      for (final (i, line) in lines.indexed) {
        final taps = storyParts(line).where((p) => p.tap).toList();
        expect(taps, hasLength(1), reason: line);
        expect(facts[i].logs, isNotEmpty);
        expect(line, isNot(matches(RegExp(r'\d+ ?(번|times|回)'))), reason: line);
        expect(line.contains(RegExp('[가-힣]')), lang == AppLang.ko, reason: line);
      }
    }
  });

  test('목적 태그와 날씨, 캐릭터, 되고 싶은 나의 이름이 빠짐없이 세 언어로 있다', () {
    expect(TasteText.wishes.keys, kTasteWishes);
    expect(ReportText.mapNames.keys.toSet(), ScentCharacter.values.toSet());
    for (final lang in [AppLang.en, AppLang.ja]) {
      L.current = lang;
      final texts = [
        for (final w in ReportWeather.values) ReportText.weather(w, warm: true, always: true),
        for (final w in ReportWeather.values) ReportText.weather(w, warm: false, always: false),
        for (final m in ReportText.moodWords.keys) ...[
          ReportText.meAs(m),
          ReportText.moodWith(m, '데이트', always: true),
          ReportText.moodWith(m, '여행', always: false),
        ],
        ReportText.bottleGround(['힐링', '차분함']),
        ReportText.bottleCount(1, 1),
        ...ReportText.locked,
      ];
      expect(texts.where((t) => t.contains(RegExp('[가-힣]'))), isEmpty);
    }
  });

  test('장소 이름은 기록할 때 고른 태그와 같은 말이다', () {
    addTearDown(() => L.current = AppLang.ko);
    for (final lang in AppLang.values) {
      L.current = lang;
      for (final tag in RecordTagCategory.place.presets) {
        expect(characterPlaceLabel(DiaryPlace.tagged([tag])!), trData(tag), reason: lang.name);
      }
      if (lang == AppLang.ko) continue;
      for (final place in DiaryPlace.values) {
        expect(characterPlaceLabel(place), isNot(matches(RegExp('[가-힣]'))), reason: '$place');
      }
    }
  });
}
