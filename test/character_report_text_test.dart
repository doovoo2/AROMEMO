// 이달의 향기 캐릭터 화면의 글: 세 언어 모두 있고, 숫자는 그 숫자를 센 기록과 같습니다.
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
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

/// `[[17번]]` 안의 수. 영어 'once'는 1.
int _number(String tap) =>
    tap.toLowerCase() == 'once' ? 1 : int.parse(RegExp(r'\d+').firstMatch(tap)![0]!);

void main() {
  tearDown(() => L.current = AppLang.ko);

  test('이야기의 누르는 숫자는 문장마다 하나이고, 펼칠 기록 수와 같다', () {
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
      final lines = ReportText.story(facts);
      expect(lines, hasLength(facts.length));
      for (final (i, line) in lines.indexed) {
        final taps = storyParts(line).where((p) => p.tap).toList();
        expect(taps, hasLength(1), reason: line);
        expect(_number(taps.single.text), facts[i].logs.length, reason: line);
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
        for (final w in ReportWeather.values) ReportText.weather(w, 2, 3, warm: true),
        for (final w in ReportWeather.values) ReportText.weather(w, 2, 3, warm: false),
        for (final m in kTasteWishes) ...[ReportText.meAs(m), ReportText.wishLine(m)],
        ReportText.bottleGround(['힐링', '차분함']),
        ReportText.bottleCount(1, 1),
        ...ReportText.locked,
      ];
      expect(texts.where((t) => t.contains(RegExp('[가-힣]'))), isEmpty);
    }
  });

  test('취향 카드의 때·옷차림·노트·브랜드 답을 실제 기록 수와 나란히 센다', () {
    final r = _report();
    final warm = catalogMap[warmId]!;
    final card = TasteCard(
      when: const [Occasion.beforeWork, Occasion.bedtime],
      looks: const [LookCategory.daily, LookCategory.guest],
      notes: [warm.signatureNotes.first],
      brands: [warm.brand],
    );
    expect(r.answers(card).map((a) => (a.kind, a.label, a.logs.length)), [
      (TasteKind.when, '출근 전', 7),
      (TasteKind.when, '잠들기 전', 0),
      (TasteKind.looks, LookCategory.daily.label, 5),
      (TasteKind.looks, LookCategory.guest.label, 0),
      (TasteKind.notes, warm.signatureNotes.first, 7),
      (TasteKind.brands, '톰 포드', 7),
    ]);
    L.current = AppLang.en;
    expect(r.answers(card).last.label, 'Tom Ford');
    expect(r.answers(card).map((a) => a.label).join().contains(RegExp('[가-힣]')), isFalse);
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
