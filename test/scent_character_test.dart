import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/scent_character_text.dart';

import 'support/character_logs.dart';

/// 이달의 향기 캐릭터: 언제 나오고, 무엇으로 정해지고, 세 언어 문장이 자연스럽게 이어지는지.
void main() {
  tearDown(() => L.current = AppLang.ko);

  CharacterTimeline at(List<SprayLog> logs, DateTime now) =>
      characterTimeline(logs, catalogMap, now);

  group('언제 만나는지', () {
    test('기록이 없으면 기다리는 상태이고 날짜도 정해지지 않는다', () {
      final t = at(const [], DateTime(2026, 12, 26));
      expect(t.latest, isNull);
      expect(t.waitingLogs, 0);
      expect(t.nextDate, isNull);
    });

    test('기록이 15개를 넘어도 첫 기록에서 30일이 지나야 나온다', () {
      final logs = everyDay(from: DateTime(2026, 12, 10), count: 20);
      final before = at(logs, DateTime(2027, 1, 8, 23, 59));
      expect(before.latest, isNull);
      expect(before.waitingLogs, 20);
      expect(before.nextDate, DateTime(2027, 1, 9));
      final after = at(logs, DateTime(2027, 1, 9));
      expect(after.latest?.isFirst, isTrue);
      expect(after.latest?.logs, hasLength(20));
    });

    test('30일이 지났는데 14개면 기다리고, 15번째 기록이 생기면 바로 나온다', () {
      final logs = everyDay(from: DateTime(2026, 12, 10), count: 14);
      final now = DateTime(2027, 1, 20, 21);
      expect(at(logs, now).latest, isNull);
      expect(at(logs, now).nextDate, isNull);
      expect(at(logs, now).waitingLogs, 14);
      final more = [...logs, log(DateTime(2027, 1, 20, 20))];
      expect(at(more, now).latest?.logs, hasLength(15));
    });

    test('두 번째부터는 매달 1일에 나오고, 기록 하나는 한 번만 쓴다', () {
      final logs = everyDay(from: DateTime(2026, 12, 10), count: 85); // 3월 4일까지
      expect(at(logs, DateTime(2027, 1, 31, 23)).results, hasLength(1));
      expect(at(logs, DateTime(2027, 2, 1)).results, hasLength(2));
      final t = at(logs, DateTime(2027, 3, 4, 23));
      expect(t.results.map((r) => r.title), ['첫 향기 캐릭터', '1월의 향기 캐릭터', '2월의 향기 캐릭터']);
      expect(t.results.map((r) => r.logs.length), [30, 23, 28]);
      expect(t.waitingLogs, 4);
      expect(t.nextDate, DateTime(2027, 4));
      expect(t.results.expand((r) => r.logs).map((l) => l.id).toSet(), hasLength(81));
    });

    test('그달 기록이 모자라면 다음 달과 합치고, 해가 바뀌어도 이어진다', () {
      final logs = [
        ...everyDay(from: DateTime(2026, 10, 1), count: 31),
        ...everyDay(from: DateTime(2026, 12, 1), count: 9),
        ...everyDay(from: DateTime(2027, 1, 1), count: 9),
      ];
      expect(at(logs, DateTime(2027, 1, 1)).results, hasLength(1));
      final t = at(logs, DateTime(2027, 2, 1));
      expect(t.results, hasLength(2));
      expect(t.latest!.title, '10월~1월의 향기 캐릭터');
      expect(t.latest!.logs, hasLength(19));
    });

    test('오래 쉬었다가 돌아와도 멈추지 않고 계산한다', () {
      final logs = [
        ...everyDay(from: DateTime(2020, 1, 1), count: 31),
        ...everyDay(from: DateTime(2030, 5, 1), count: 20),
      ];
      final t = at(logs, DateTime(2030, 6, 1));
      expect(t.results, hasLength(2));
    });

    test('기기 시계보다 뒤의 기록과 찾을 수 없는 향수는 세지 않는다', () {
      final logs = [
        ...everyDay(from: DateTime(2026, 12, 1), count: 10),
        log(DateTime(2027, 5, 1)),
        log(DateTime(2026, 12, 2), id: 'missing_perfume'),
      ];
      expect(at(logs, DateTime(2026, 12, 20)).waitingLogs, 10);
    });
  });

  group('무엇으로 정하는지', () {
    test('세 갈래를 조합하면 8가지가 하나씩 나온다', () {
      final all = {
        for (final warm in [true, false])
          for (final regular in [true, false])
            for (final forMe in [true, false])
              ScentCharacter.of(warm: warm, regular: regular, forMe: forMe),
      };
      expect(all, ScentCharacter.values.toSet());
    });

    test('실제 기록으로 8가지 캐릭터에 모두 닿는다', () {
      for (final c in ScentCharacter.values) {
        expect(characterFor(logsFor(c), catalogMap), c, reason: c.name);
      }
    });

    test('잘 맞는 캐릭터와 상극은 서로 짝이고, 자기 자신이 아니다', () {
      for (final c in ScentCharacter.values) {
        expect(c.match.match, c);
        expect(c.opposite.opposite, c);
        expect({c, c.match, c.opposite}, hasLength(3));
      }
    });

    test('포근한 향과 산뜻한 향이 카탈로그에서 한쪽으로 쏠리지 않는다', () {
      final warm = sampleCatalog.where(isWarmScent).length / sampleCatalog.length;
      expect(warm, inInclusiveRange(0.4, 0.6));
    });

    test('목적 태그가 있으면 뿌린 때보다 먼저 본다', () {
      expect(isForMe(log(DateTime(2026, 12, 1), occasion: Occasion.goingOut)), isFalse);
      expect(
        isForMe(log(DateTime(2026, 12, 1), occasion: Occasion.goingOut, tags: ['혼자 시간'])),
        isTrue,
      );
      expect(
        isForMe(log(DateTime(2026, 12, 1), occasion: Occasion.bedtime, tags: ['데이트'])),
        isFalse,
      );
      expect(isForMe(log(DateTime(2026, 12, 1), occasion: Occasion.custom)), isNull);
    });
  });

  group('소개와 이유', () {
    CharacterResult resultOf(List<SprayLog> logs) =>
        at(logs, logs.last.sprayedAt.add(const Duration(days: 40))).results.first;

    test('사용자가 든 예시처럼 노트·장소·기분을 이어 소개한다', () {
      final r = resultOf(
        everyDay(from: DateTime(2026, 12, 1), count: 20, id: warmId, tags: ['카페', '차분함']),
      );
      expect(r.topNote!.$1, '바닐라');
      expect(
        '${r.introLead} ${r.introPunch}',
        '바닐라 향을 자주 뿌리고 카페에 자주 간 당신은 달콤한 바닐라 라떼를 마시는 잔잔한 타입이에요.',
      );
      L.current = AppLang.en;
      expect(
        '${r.introLead} ${r.introPunch}',
        'You reach for vanilla a lot and keep turning up at cafés. You’re the calm type who sips a sweet vanilla latte.',
      );
      L.current = AppLang.ja;
      expect('${r.introLead}\n${r.introPunch}'.split('\n'), [
        'バニラの香りをよく選び、',
        'カフェによく行くあなたは、',
        '甘いバニララテを飲む、',
        'おだやかなタイプです。',
      ]);
    });

    test('장소를 적지 않았으면 간 곳을 지어내지 않고 뿌린 때로 소개한다', () {
      final r = resultOf(
        everyDay(from: DateTime(2026, 12, 1), count: 20, occasion: Occasion.bedtime),
      );
      expect(r.places, isEmpty);
      expect(r.introLead, contains('잠들기 전에 향을 챙긴'));
      expect(r.proReasons.map((e) => e.kind), isNot(contains(CharacterReasonKind.place)));
      expect(r.proReasons.map((e) => e.kind), isNot(contains(CharacterReasonKind.weather)));
      expect(r.proReasons.map((e) => e.kind), isNot(contains(CharacterReasonKind.mood)));
    });

    test('날씨 이유는 실제로 뿌린 횟수와 맞는다', () {
      final cold = everyDay(from: DateTime(2026, 12, 1), count: 8, id: warmId, temp: 2);
      final mild = everyDay(from: DateTime(2026, 12, 9), count: 10, id: freshId, temp: 15);
      final r = resultOf([...cold, ...mild]);
      final weather = r.proReasons.firstWhere((e) => e.kind == CharacterReasonKind.weather);
      expect(weather.text, '추운 날엔 늘 ‘${catalogMap[warmId]!.nameKo}’.\n8번 모두 그랬어요.');
    });

    test('같은 캐릭터를 다시 만나면 다른 문장이 나온다', () {
      final logs = everyDay(from: DateTime(2026, 9, 1), count: 122);
      final sayings = at(logs, DateTime(2027, 1, 1)).results.map((r) => r.saying).toList();
      expect(sayings.length, greaterThanOrEqualTo(3));
      expect(sayings.take(3).toSet(), hasLength(3));
    });

    test('지난번과 달라진 점을 바뀐 갈래에 맞게 말한다', () {
      final warm = resultOf(logsFor(ScentCharacter.blanket));
      final fresh = resultOf(logsFor(ScentCharacter.whiteTee));
      expect(fresh.changeFrom(warm), trOf(kChangeToFresh));
      expect(warm.changeFrom(fresh), trOf(kChangeToWarm));
      expect(warm.changeFrom(warm), trOf(kChangeSame));
    });
  });

  group('세 언어 문구', () {
    final hangul = RegExp('[가-힣]');
    final kana = RegExp('[ぁ-んァ-ヶ一-龠]');

    test('모든 캐릭터에 이름·문장 3개·성격 3줄·궁합 2줄이 있다', () {
      for (final c in ScentCharacter.values) {
        expect(kCharacterSayings[c], hasLength(3));
        expect(kCharacterTraits[c], hasLength(3));
        expect(kCharacterMatchLines[c], isNotNull);
        expect(kCharacterOppositeLines[c], isNotNull);
        for (final s in kCharacterSayings[c]!) {
          for (final text in [s.$1, s.$2, s.$3]) {
            expect('\n'.allMatches(text), hasLength(1), reason: text);
          }
        }
      }
    });

    test('소개 글의 장소·때·그림이 빠짐없이 있고, 다른 언어가 섞이지 않는다', () {
      final all = <L3>[
        ...kCharacterNames.values,
        ...kCharacterSayings.values.expand((e) => e),
        ...kCharacterTraits.values.expand((e) => e),
        ...kCharacterMatchLines.values,
        ...kCharacterOppositeLines.values,
        ...kCharacterMoods.values,
        for (final place in DiaryPlace.values) kCharacterPlaceClauses[place]!,
        for (final o in Occasion.values) kCharacterOccasionClauses[o]!,
        for (final spot in CharacterSpot.values)
          for (final group in CharacterNoteGroup.values) kCharacterImages[spot]![group]!,
        kWeekOnce,
        kWeekSplit,
        kWeekStreak,
        kWeekFreezing,
        kWeekHot,
        kWeekRain,
        kWeekMany,
        kWeekPlain,
        kChangeSame,
        kChangeToWarm,
        kChangeToFresh,
        kChangeToRegular,
        kChangeToExplorer,
        kChangeToMe,
        kChangeToMeeting,
      ];
      for (final (ko, en, ja) in all) {
        expect(hangul.hasMatch(ko), isTrue, reason: ko);
        expect(hangul.hasMatch(en) || kana.hasMatch(en), isFalse, reason: en);
        expect(hangul.hasMatch(ja), isFalse, reason: ja);
        expect(kana.hasMatch(ja), isTrue, reason: ja);
        // 등록 상표라 쓰지 않는 말.
        for (final text in [ko, en, ja]) {
          expect(text.toLowerCase(), isNot(anyOf(contains('mbti'), contains('bti'))));
        }
      }
    });
  });

  group('매주 한 줄', () {
    final monday = DateTime(2026, 12, 21, 9);

    test('기록이 없으면 아무 말도 하지 않는다', () {
      expect(weeklyScentLine(const [], catalogMap, monday), isNull);
      expect(weeklyScentLine([log(DateTime(2026, 12, 1))], catalogMap, monday), isNull);
    });

    test('한 번뿐이면 그대로 말한다', () {
      expect(weeklyScentLine([log(monday)], catalogMap, monday)!.text, startsWith('이번 주는 딱 한 번'));
    });

    test('영하인 날엔 그날 뿌린 노트로 말한다', () {
      final line = weeklyScentLine(
        [
          log(DateTime(2026, 12, 21, 9), id: warmId, temp: -7),
          log(DateTime(2026, 12, 22, 9), id: freshId, temp: 3),
        ],
        catalogMap,
        DateTime(2026, 12, 22, 22),
      );
      expect(line!.text, '영하 7도에도 바닐라 향이 있었어요.\n이쯤 되면 난방 기구예요.');
    });

    test('꼭 반반이면 "주로"라고 하지 않고 절반이라고 말한다', () {
      final logs = [
        for (var d = 0; d < 20; d++)
          log(DateTime(2026, 12, 1 + d), id: d.isEven ? warmId : freshId, tags: ['차분함']),
      ];
      final r = characterTimeline(logs, catalogMap, DateTime(2027, 1, 5)).results.single;
      final mood = r.proReasons.firstWhere((x) => x.kind == CharacterReasonKind.mood);
      expect(mood.text, '‘차분함’ 태그를 단 날엔 절반이 포근한 향.\n20번 중 10번이에요.');
    });

    test('평일과 주말에 고른 향이 다르면 둘을 견준다', () {
      final line = weeklyScentLine(
        [
          log(DateTime(2026, 12, 21, 9), id: warmId),
          log(DateTime(2026, 12, 22, 9), id: warmId),
          log(DateTime(2026, 12, 26, 9), id: freshId),
        ],
        catalogMap,
        DateTime(2026, 12, 26, 22),
      );
      final fresh = catalogMap[freshId]!.signatureNotes.first;
      expect(line!.text, '평일은 바닐라 향이 다 했어요.\n$fresh 향은 주말에만 출근했고요.');
      L.current = AppLang.en;
      final en = weeklyScentLine(
        [log(DateTime(2026, 12, 21, 9), id: freshId), log(DateTime(2026, 12, 22, 9), id: freshId)],
        catalogMap,
        DateTime(2026, 12, 26, 22),
      )!.text;
      expect(en[0], en[0].toUpperCase());
    });
  });
}
