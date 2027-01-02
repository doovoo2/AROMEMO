// 취향 카드와 일기가 주고받는 편지의 글: 장면마다 세 언어로 있고, 누르는 말의 수가 펼칠 기록 묶음의 수와 같다.
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/character_letters.dart';
import 'package:fragrance_diary/data/character_letters_text.dart';
import 'package:fragrance_diary/data/character_report_text.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/taste_card.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';

import 'support/letter_samples.dart';

String _plain(String line) => storyParts(line).map((p) => p.text).join();

void main() {
  tearDown(() => L.current = AppLang.ko);

  /// 세 언어에서 글이 비지 않고, 섞이지 않고, 누르는 말과 기록이 짝이 맞는지.
  void check(LetterCopy Function() read, {bool names = false}) {
    for (final lang in AppLang.values) {
      L.current = lang;
      final copy = read();
      final text = '${copy.hand}\n${copy.body}';
      expect(copy.hand.trim(), isNotEmpty);
      expect(storyParts(copy.body).where((p) => p.tap), hasLength(copy.taps.length), reason: text);
      expect(copy.taps.every((t) => t.isNotEmpty), isTrue, reason: text);
      expect(text, isNot(matches(RegExp(r'\d+ ?(번|times|回|%)'))), reason: text);
      if (lang != AppLang.ko && !names) {
        expect(text, isNot(matches(RegExp('[가-힣]'))), reason: text);
      }
      if (lang == AppLang.en) {
        expect(text, isNot(matches(RegExp('[ぁ-んァ-ヶ一-龠‘’「」、。]{2}'))), reason: text);
        expect(_plain(copy.body), isNot(contains('  ')), reason: text);
      }
    }
    L.current = AppLang.ko;
  }

  test('장면마다 갈래 전부가 세 언어로 있다', () {
    for (final s in sampleWishes()) {
      check(() => LetterText.wish(s));
    }
    for (final p in sampleDayParts()) {
      check(() => LetterText.day(p));
    }
    for (final s in sampleLooks()) {
      check(() => LetterText.looks(s()));
    }
    for (final s in sampleTwos()) {
      check(() => LetterText.two(s));
    }
    for (final s in sampleNights()) {
      check(() => LetterText.night(s()));
    }
    for (final s in sampleTireds()) {
      check(() => LetterText.tired(s));
    }
    for (final r in sampleReplies()) {
      check(() => LetterText.reply(r));
    }
  });

  test('아직 만나지 못한 바람은 만나지 못했다고만 말하고, 적지 않은 까닭을 지어내지 않는다', () {
    final missed = sampleWishes().where((s) => s.logs.isEmpty && s.instead == null);
    expect(missed, isNotEmpty);
    for (final lang in AppLang.values) {
      L.current = lang;
      for (final s in missed) {
        final copy = LetterText.wish(s);
        expect(copy.body, contains(trData(s.wish)));
        expect(copy.taps, isEmpty);
      }
    }
  });

  test('쪽지의 손글씨와 이름표가 세 언어로 있다', () {
    for (final lang in AppLang.values) {
      L.current = lang;
      final texts = [
        for (final w in kTasteWishes) ...[
          LetterText.fogWord(w),
          LetterText.wishLabel(w),
          LetterText.nextSaved(w),
          LetterText.note(sampleWish([w]))!,
          LetterText.note(sampleWish([w, kTasteWishes[0]]))!,
        ],
        LetterText.wishLabel(kWishNew),
        for (final t in DayTime.values) LetterText.timeName(t),
        for (final s in sampleLooks()) ...[
          LetterText.note(s()) ?? '-',
          ...LetterText.photoNames(s().photos),
        ],
        for (final w in WeatherKind.values) LetterText.tiredNote(sampleTired(sky: w)),
        for (final n in [null, 1, 3]) ...[
          LetterText.pastMe(n),
          LetterText.chapter(card: true, months: n, when: tr('12월', 'Dec', '12月')),
        ],
        LetterText.chapter(card: false, months: null, when: tr('12월', 'Dec', '12月')),
        LetterText.lockedTitle(1),
        LetterText.lockedTitle(4),
      ];
      for (final t in texts) {
        expect(t.trim(), isNotEmpty);
        expect(t.contains(RegExp('[가-힣]')), lang == AppLang.ko && t != '-', reason: t);
      }
    }
  });

  test('사진 이름은 겹치지 않는다', () {
    for (final s in sampleLooks()) {
      final names = LetterText.photoNames(s().photos);
      expect(names.toSet(), hasLength(names.length));
    }
  });

  test('조사와 날짜가 자연스럽다', () {
    final met = LetterText.wish(sampleWish(['자신감', '차분함'], days: [2, 23]));
    expect(met.hand, '그 사람, 벌써 다녀갔어요.');
    expect(_plain(met.body), startsWith('12월 2일과 23일, 일기에 ‘자신감’이라고 적어 두었어요.'));
    expect(LetterText.note(sampleWish(['자신감', '차분함'])), '당당하고 차분한 사람이 되고 싶어');
    L.current = AppLang.en;
    expect(
      LetterText.note(const DayScene(parts: [], said: ['Before work', 'Before a date'])),
      'I usually wear scent before work and before a date',
    );
    L.current = AppLang.ko;
    L.current = AppLang.en;
    expect(
      _plain(LetterText.wish(sampleWish(['자신감'], days: [2, 23])).body),
      startsWith('On Dec 2 and 23, you wrote'),
    );
    L.current = AppLang.ja;
    expect(
      _plain(LetterText.wish(sampleWish(['자신감'], days: [2, 23])).body),
      startsWith('12月2日と23日、日記に'),
    );
  });

  test('편지는 없는 이야기를 적지 않고, 여덟 캐릭터와 세 언어로 끝까지 읽힌다', () {
    for (final lang in AppLang.values) {
      L.current = lang;
      for (final me in ScentCharacter.values) {
        final text = LetterText.letter(sampleLetters(me)).expand((p) => p).join('\n');
        expect(text, contains(me.name));
        expect(text.contains(RegExp('[가-힣]')), lang == AppLang.ko, reason: text);
      }
    }
    L.current = AppLang.ko;
    // 장면이 없으면 만난 나나 지친 날을 말하지 않습니다.
    final quiet = LetterText.letter(sampleLetters(ScentCharacter.scarf))
        .expand((p) => p)
        .join('\n');
    expect(quiet, isNot(contains('다녀갔고요')));
    expect(quiet, isNot(contains('무거운 날')));
  });

  test('편지가 두 모습 장면과 다른 말을 하지 않는다(캐릭터가 아니라 그 장면을 따름)', () {
    String opening(TwoScene two) =>
        LetterText.letter(sampleLetters(ScentCharacter.scarf, scenes: [two]))[1].first;
    TwoScene warmth({required bool people}) => TwoScene(
      basis: TwoBasis.warmth,
      people: TwoSide(
        stage: stage(DiaryPlace.office, DayPhase.day),
        logs: [dayLog(3)],
        warm: people,
      ),
      me: TwoSide(stage: stage(DiaryPlace.cafe, DayPhase.day), logs: [dayLog(4)], warm: !people),
    );
    expect(opening(warmth(people: true)), contains('포근'));
    expect(opening(warmth(people: false)), contains('산뜻'));
    for (final basis in [TwoBasis.group, TwoBasis.mood, TwoBasis.plain]) {
      expect(opening(sampleTwo(basis)), isNot(matches('포근|산뜻')), reason: basis.name);
    }
  });
}
