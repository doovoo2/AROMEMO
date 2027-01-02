import '../core/format.dart';
import '../core/i18n.dart';
import 'character_letters.dart';
import 'character_report_text.dart';
import 'models.dart';
import 'scent_character.dart';
import 'scent_character_text.dart' show L3, trOf;
import 'weather_recommender.dart';

/// 장면 하나의 글. [hand]는 손글씨 한 줄, [body]는 그 아래 이야기입니다.
/// [body]의 `[[...]]`를 누르면 같은 차례의 [taps] 기록이 펼쳐집니다([storyParts]).
class LetterCopy {
  const LetterCopy(this.hand, this.body, [this.taps = const []]);

  final String hand;
  final String body;
  final List<List<SprayLog>> taps;
}

/// 취향 카드와 일기가 주고받는 편지의 글(3개 언어).
///
/// 숫자를 앞세우지 않고, 장면마다 희망적이거나 위로가 되는 말 한 줄을 둡니다.
/// 일기에 적힌 사실만 말하고, 적은 것이 적을수록 단정하지 않습니다.
abstract final class LetterText {
  static String _w(String mood) => trOf(ReportText.moodWords[mood]!);
  static String _tag(String mood) => trData(mood);
  static String _join(List<String> parts) => parts.join(L.isJa ? '' : ' ');
  static String _scent(String group) =>
      tr('${trFamily(group)} 향', '${trFamily(group)} scents', '${trFamily(group)}の香り');
  static String _warm(bool warm) =>
      warm ? tr('포근한 향', 'cozy scents', 'あたたかい香り') : tr('산뜻한 향', 'fresh scents', 'さわやかな香り');

  /// 서로 다른 날 셋까지. '12월 2일과 23일', 'Dec 2 and 23', '12月2日と23日'.
  static String dates(List<SprayLog> logs) {
    final days = <DateTime>{
      for (final l in logs) DateTime(l.sprayedAt.year, l.sprayedAt.month, l.sprayedAt.day),
    }.toList();
    final shown = [
      for (final (i, d) in days.take(3).indexed)
        i > 0 && days[i - 1].month == d.month
            ? tr('${d.day}일', '${d.day}', '${d.day}日')
            : formatMonthDay(d),
    ];
    if (shown.length == 1) return shown.single;
    final head = shown.take(shown.length - 1).join(tr(', ', ', ', '、'));
    return tr(
      '$head${ReportText.josa(head, '과', '와')} ${shown.last}',
      '$head and ${shown.last}',
      '$headと${shown.last}',
    );
  }

  // ── 들머리와 쪽지 ───────────────────────────────────────────

  /// [card]는 취향 카드가 있는지, [months]는 카드를 쓴 지 몇 달인지, [when]은 이 캐릭터의 달('12월').
  static String chapter({required bool card, required int? months, required String when}) {
    if (!card) return tr('$when이 남긴\n장면들', 'Scenes from\nyour diary', '$whenが残した\n場面たち');
    return switch (months) {
      null => tr(
        '취향 카드의 내가 묻고,\n$when이 답했어요',
        'Your taste card asked.\nYour diary wrote back.',
        '好みカードのわたしが尋ねて、\n$whenが答えました',
      ),
      1 => tr(
        '한 달 전의 내가 묻고,\n$when이 답했어요',
        'A month ago, you asked.\nYour diary wrote back.',
        '1か月前のわたしが尋ねて、\n$whenが答えました',
      ),
      final n => tr(
        '$n달 전의 내가 묻고,\n$when이 답했어요',
        '$n months ago, you asked.\nYour diary wrote back.',
        '$nか月前のわたしが尋ねて、\n$whenが答えました',
      ),
    };
  }

  static String chapterHint({required bool card}) => card
      ? tr(
          '취향 카드에 적어 둔 마음마다\n일기가 답장을 보냈어요.',
          'For everything on your taste card,\nyour diary sent a reply.',
          '好みカードに書いた気持ちひとつずつに、\n日記が返事をくれました。',
        )
      : tr(
          '그림을 만져 보며 천천히 넘겨 보세요.',
          'Take your time and touch each picture.',
          '絵にふれながら、ゆっくりめくってみてください。',
        );

  /// 취향 카드가 없을 때 첫 장면 자리에 놓는 작은 권유.
  static String get invite => tr(
    '취향 카드를 적어 두면, 다음 캐릭터를 만나는 날 일기가 답장을 보내요.',
    'Fill in a taste card, and your diary will write back when your next character arrives.',
    '好みカードを書いておくと、次のキャラに会う日に、日記が返事をくれます。',
  );

  /// 쪽지 위의 작은 글씨.
  static String pastMe(int? months) => switch (months) {
    null => tr('취향 카드의 나', 'From your taste card', '好みカードのわたし'),
    1 => tr('한 달 전의 나', 'You, a month ago', '1か月前のわたし'),
    final n => tr('$n달 전의 나', 'You, $n months ago', '$nか月前のわたし'),
  };

  static const _wishAnd = <String, L3>{
    '자신감': ('당당하고', 'confident', '堂々として、'),
    '차분함': ('차분하고', 'calm', '落ち着いていて、'),
    '행복함': ('함께 있으면 즐겁고', 'a joy to be around', '一緒にいると楽しくて、'),
    '상쾌함': ('산뜻하고', 'refreshing', 'さわやかで、'),
    '설레임': ('설레게 하고', 'a little heart-fluttering', 'ときめきをくれて、'),
    '힐링': ('편안하고', 'comforting', '安らぎをくれて、'),
  };
  static const _wishEnd = <String, L3>{
    '자신감': ('당당한', 'confident', '堂々とした'),
    '차분함': ('차분한', 'calm', '落ち着いた'),
    '행복함': ('함께 있으면 즐거운', 'a joy to be around', '一緒にいると楽しい'),
    '상쾌함': ('산뜻한', 'refreshing', 'さわやかな'),
    '설레임': ('설레게 하는', 'a little heart-fluttering', 'ときめきをくれる'),
    '힐링': ('편안한', 'comforting', '安らぎをくれる'),
  };

  /// 쪽지의 손글씨. 답하지 않은 질문이면 null.
  static String? note(LetterScene scene) {
    if (scene is WishScene) {
      final last = trOf(_wishEnd[scene.wishes.last]!);
      if (scene.wishes.length == 1) {
        return tr('$last 사람이 되고 싶어', 'I want to be $last', '$last人になりたい');
      }
      final first = trOf(_wishAnd[scene.wishes.first]!);
      return tr('$first $last 사람이 되고 싶어', 'I want to be $first and $last', '$first$last人になりたい');
    }
    final said = scene.said.take(3).toList();
    if (said.isEmpty) return null;
    final ko = said.join(', ');
    // 브랜드와 향 이름은 그대로, 때와 옷차림은 문장 속이라 소문자로 시작합니다.
    final words = scene is DayScene || scene is LooksScene
        ? [for (final s in said) ReportText.low(s)]
        : said;
    final en = said.length == 1
        ? words.single
        : '${words.sublist(0, words.length - 1).join(', ')} and ${words.last}';
    final ja = said.join('、');
    return switch (scene) {
      DayScene() => tr('향은 주로 $ko에 뿌려', 'I usually wear scent $en', '香りは主に「$ja」'),
      LooksScene() => tr('평소엔 $ko 차림이야', 'My style: $en', 'ふだんの服装は「$ja」'),
      TwoScene() => tr('$ko 향이 좋아', 'I love $en scents', '$jaの香りが好き'),
      NightScene() => tr('$ko${ReportText.josa(ko, '을', '를')} 좋아해', 'I love $en', '$jaが好き'),
      WishScene() || TiredScene() => null,
    };
  }

  /// 지친 날의 쪽지: 그날의 날씨와 마음.
  static String tiredNote(TiredScene s) {
    final sky = switch (s.sky) {
      WeatherKind.snow => tr('눈 오는 날', 'A snowy day', '雪の日'),
      WeatherKind.rain || WeatherKind.storm => tr('비 오는 날', 'A rainy day', '雨の日'),
      WeatherKind.cloudy || WeatherKind.fog => tr('흐린 날', 'A cloudy day', 'くもりの日'),
      _ => null,
    };
    return [?sky, _tag(s.mood)].join(tr(', ', ', ', '、'));
  }

  // ── 손으로 하는 일 안내 ─────────────────────────────────────

  static String get fogHint => tr('김 서린 창을 손가락으로 닦아 보세요', 'Wipe the misty window', 'くもった窓を指で拭いてみて');
  static String get fogWait => tr('창 너머에 누가 있을까요?', 'Who’s behind the window?', '窓の向こうに、誰がいるでしょう？');
  static String get dayHint =>
      tr('해를 끌어 하루를 넘겨 보세요', 'Drag the sun through the day', '太陽を動かして、一日をめくってみて');
  static String get looksHint =>
      tr('사진을 눌러 뒤집어 보세요', 'Tap a photo to turn it over', '写真をタップして裏返してみて');
  static String get twoHint =>
      tr('가운데를 밀어 두 모습을 만나 보세요', 'Slide to meet both of you', '真ん中を動かして、ふたつの姿に会ってみて');
  static String get lampHint => tr('눌러서 불을 켜 보세요', 'Tap to turn on the light', 'タップして灯りをつけてみて');
  static String get lampWait =>
      tr('어두운 방에 누가 함께 있었을까요?', 'Who kept you company in the dark?', '暗い部屋に、何が一緒にいたでしょう？');
  static String get warmHint =>
      tr('꾹 눌러 온기를 나눠 주세요', 'Press and hold to share some warmth', '長押しして、ぬくもりを分けてあげて');
  static String get warmWait =>
      tr('마음이 무거웠던 날도 있었어요.', 'There was a heavier day, too.', '心が重かった日もありました。');
  static String get sealHint => tr('눌러서 열어 보세요', 'Tap to open', 'タップして開けてみて');

  // ── 1. 되고 싶은 나 ─────────────────────────────────────────

  /// 창에 손가락으로 쓴 글씨.
  static String fogWord(String mood) => tr('${_w(mood)} 나', '${_w(mood)} me', '${_w(mood)}わたし');

  static LetterCopy wish(WishScene s) {
    final me = ReportText.meAs(s.wish);
    final tag = _tag(s.wish);
    if (s.logs.isEmpty) {
      final hand = tr('천천히 와도 괜찮아요.', 'It’s okay to take your time.', 'ゆっくりで、大丈夫。');
      if (s.instead case (final mood, final logs)) {
        final other = ReportText.meAs(mood);
        return LetterCopy(
          hand,
          tr(
            '이번에는 [[$other]]를 더 자주 만났어요. $me는 조금 천천히 오고 있나 봐요.',
            'This time you met [[${ReportText.low(other)}]] more often. $me may just be taking a little longer.',
            '今回は[[$other]]に、よく会えましたね。$meは、少しゆっくり\u200B歩いてきている\u200Bようです。',
          ),
          [logs],
        );
      }
      return LetterCopy(
        hand,
        tr(
          '이번 일기에 ‘$tag’${ReportText.josa(tag, '은', '는')} 아직 없었어요. 괜찮아요, 창 너머의 나는 어디 가지 않아요.',
          'You haven’t written “$tag” this time, and that’s fine. The you behind the window isn’t going anywhere.',
          '今回の日記に「$tag」は、まだありませんでした。大丈夫、窓の向こうのわたしは、どこにも行きません。',
        ),
      );
    }

    final often = s.logs.length * 3 >= s.total;
    final few = {for (final l in s.logs) (l.sprayedAt.month, l.sprayedAt.day)}.length <= 3;
    final first = few
        ? tr(
            '[[${dates(s.logs)}]], 일기에 ‘$tag’${ReportText.josa(tag, '이라고', '라고')} 적어 두었어요.',
            'On [[${dates(s.logs)}]], you wrote “$tag” in your diary.',
            '[[${dates(s.logs)}]]、日記に「$tag」と書いてありました。',
          )
        : tr(
            '일기 곳곳에 [[‘$tag’${ReportText.josa(tag, '을', '를')} 적은 날]]이 있어요.',
            'All through your diary are [[days you wrote “$tag”]].',
            '日記のあちこちに、[[「$tag」と書いた日]]があります。',
          );
    final second = switch (s.other) {
      (final mood, _) => tr(
        '[[${ReportText.meAs(mood)}]]도 찾아왔고요.',
        '[[${ReportText.meAs(mood)}]] came by, too.',
        '[[${ReportText.meAs(mood)}]]も、来てくれました。',
      ),
      null => null,
    };
    return LetterCopy(
      often
          ? tr('이미 그런 사람이었어요.', 'You already are that person.', 'もう、その人でした。')
          : tr('그 사람, 벌써 다녀갔어요.', 'That person has already visited.', 'その人は、もう来ていました。'),
      _join([
        first,
        ?second,
        tr(
          '되고 싶은 나는 생각보다 가까이 있었네요.',
          'Who you want to be is closer than you think.',
          'なりたいわたしは、思ったより\u200B近くにいましたね。',
        ),
      ]),
      [s.logs, if (s.other case (_, final logs)) logs],
    );
  }

  // ── 2. 하루의 하늘 ──────────────────────────────────────────

  static String timeName(DayTime t) => trOf(_times[t]!);
  static const _times = <DayTime, L3>{
    DayTime.morning: ('아침', 'morning', '朝'),
    DayTime.day: ('낮', 'afternoon', '昼'),
    DayTime.evening: ('저녁', 'evening', '夕方'),
    DayTime.night: ('밤', 'night', '夜'),
  };

  /// (이어 말할 때, 끝맺을 때, 영어, 일본어)
  static const _felt = <String, (String, String)>{
    '설레임': ('설레거나', '설렜어요'),
    '행복함': ('행복하거나', '행복했어요'),
    '차분함': ('차분하거나', '차분했어요'),
    '상쾌함': ('상쾌하거나', '상쾌했어요'),
    '자신감': ('당당하거나', '당당했어요'),
    '힐링': ('편안하거나', '편안했어요'),
  };

  static LetterCopy day(DayPart p) {
    final time = timeName(p.time);
    final taps = [p.logs];
    switch (p.tale) {
      case DayTale.promised:
        final said = p.occasion!.label;
        final me = occasionForMe(p.occasion!) ?? false;
        return LetterCopy(
          p.time == DayTime.night && me
              ? tr('밤의 나는 나에게 다정했어요.', 'At night, you were kind to yourself.', '夜のわたしは、自分にやさしかった。')
              : tr('그 시간의 나를 잘 챙겼어요.', 'You took good care of that moment.', 'その時間の自分を、大切にしましたね。'),
          me
              ? tr(
                  '카드에 적은 대로 [[$said]]에도 향을 뿌렸네요. 보는 사람이 없어도, 나를 위해서요.',
                  'Just as your card said, you wore scent [[${ReportText.low(said)}]]. No one was watching. It was for you.',
                  'カードに書いたとおり、[[$said]]にも香りをまといましたね。誰も見ていなくても、自分のために。',
                )
              : tr(
                  '카드에 적은 대로 [[$said]]에 향을 둘렀네요. 하루를 여는 나만의 방법이에요.',
                  'Just as your card said, you wore scent [[${ReportText.low(said)}]]. It’s your own way to step out.',
                  'カードに書いたとおり、[[$said]]に香りをまといましたね。出かける前の、わたしだけの合図です。',
                ),
          taps,
        );
      case DayTale.bright:
        final moods = p.moods;
        final felt = tr(
          moods.length == 1
              ? _felt[moods.single]!.$2
              : '${_felt[moods.first]!.$1} ${_felt[moods.last]!.$2}',
          moods.length == 1 ? _w(moods.single) : '${_w(moods.first)} or ${_w(moods.last)}',
          moods.map((m) => '「${_tag(m)}」').join('か'),
        );
        return LetterCopy(
          p.withPeople
              ? tr(
                  '사람들 곁의 $time${ReportText.josa(time, '은', '는')} 환했어요.',
                  'Your ${time}s with people were bright.',
                  '人と過ごす$timeは、明るかった。',
                )
              : tr('기분 좋은 $time이 이어졌어요.', 'One good $time after another.', '心地いい$timeが続きました。'),
          tr(
            '[[$time에 적은 마음]]은 모두 $felt. 하루도 빠짐없이요.',
            '[[Every ${time == 'night' ? 'night-time' : time} mood you wrote]] was $felt. Not a single exception.',
            '[[$timeに書いた気分]]は、すべて$feltでした。一日も欠かさず。',
          ),
          taps,
        );
      case DayTale.oneScent:
        final name = p.perfume!.nameLocal;
        final even = [
          if (p.evenSnow) tr('눈 오는 날에도', 'on snowy days', '雪の日も'),
          if (p.evenLow) tr('조금 지친 날에도', 'on tired days', '少し疲れた日も'),
        ];
        return LetterCopy(
          p.time == DayTime.morning
              ? tr('아침의 나는 향부터 둘렀어요.', 'Mornings began with your scent.', '朝のわたしは、まず香りから。')
              : tr(
                  '$time의 나에게는 단골 향이 있었어요.',
                  'Your ${time}s had a favorite.',
                  '$timeのわたしには、いつもの香りがありました。',
                ),
          _join([
            p.always
                ? tr(
                    '[[$time의 일기]]마다 $name${ReportText.josa(name, '이', '가')} 있었어요.',
                    'In every [[$time you wrote about]], there was $name.',
                    '[[$timeの日記]]には、いつも$nameがありました。',
                  )
                : tr(
                    '[[$time]]이면 주로 $name${ReportText.josa(name, '을', '를')} 골랐어요.',
                    'Most [[${time}s]], you reached for $name.',
                    '[[$time]]はたいてい、$nameを選びました。',
                  ),
            if (even.isNotEmpty)
              tr('${even.join(', ')}요.', 'Even ${even.join(' and ')}.', '${even.join('、')}。')
            else
              tr(
                '익숙한 향은 든든한 내 편이에요.',
                'A familiar scent is always on your side.',
                'なじんだ香りは、心強い味方です。',
              ),
          ]),
          taps,
        );
      case DayTale.mood:
        final mood = p.moods.first;
        if (kLowMoods.contains(mood)) {
          return LetterCopy(
            tr('$time의 나를 안아 주고 싶어요.', 'Your ${time}s deserve a hug.', '$timeのわたしを、抱きしめたい。'),
            tr(
              '‘${_tag(mood)}’${ReportText.josa(_tag(mood), '을', '를')} 적은 [[$time]]에도 향을 곁에 두었네요. 스스로를 돌본 시간이에요.',
              'Even on [[${time}s you wrote “${_tag(mood)}”]], you kept a scent close. That was you looking after yourself.',
              '「${_tag(mood)}」と書いた[[$time]]にも、香りをそばに置きましたね。自分をいたわった時間です。',
            ),
            taps,
          );
        }
        return LetterCopy(
          tr(
            '${_w(mood)} $time이 자주 찾아왔어요.',
            'Many of your ${time}s were ${_w(mood)}.',
            '${_w(mood)}$timeが、よく訪れました。',
          ),
          tr(
            '[[$time의 일기]]에는 ‘${_tag(mood)}’${ReportText.josa(_tag(mood), '이', '가')} 가장 자주 적혀 있어요. ${trOf(_moodTail[p.time]!)}',
            'In [[your $time notes]], “${_tag(mood)}” comes up the most. ${trOf(_moodTail[p.time]!)}',
            '[[$timeの日記]]には、「${_tag(mood)}」がいちばん多く書いてあります。${trOf(_moodTail[p.time]!)}',
          ),
          taps,
        );
      case DayTale.plain:
        return LetterCopy(
          tr(
            '$time에도 향이 곁에 있었어요.',
            'Your ${time}s had scent in them, too.',
            '$timeにも、香りがそばにありました。',
          ),
          trOf(_plainDays[p.time]!),
          taps,
        );
    }
  }

  /// 가장 잦았던 마음 뒤에 붙이는 한마디. 때마다 달라 같은 말이 되풀이되지 않습니다.
  static const _moodTail = <DayTime, L3>{
    DayTime.morning: ('그 마음으로 하루를 열었네요.', 'That’s how you opened your days.', 'その気持ちで、一日をはじめましたね。'),
    DayTime.day: (
      '하루 한가운데에 그런 시간이 있었네요.',
      'Right in the middle of your day, there it was.',
      '一日のまんなかに、そんな時間がありましたね。',
    ),
    DayTime.evening: (
      '하루 끝에 그런 마음이 남았네요.',
      'That’s what stayed at day’s end.',
      '一日の終わりに、その気持ちが残りましたね。',
    ),
    DayTime.night: ('그 마음을 품고 잠든 밤이네요.', 'You took that feeling to bed.', 'その気持ちを抱いて眠った夜ですね。'),
  };
  static const _plainDays = <DayTime, L3>{
    DayTime.morning: (
      '[[그 아침들]]이 일기에 잘 남아 있어요. 마음은 적지 않아도 괜찮아요.',
      '[[Those mornings]] are safe in your diary. You don’t have to write how you felt.',
      '[[その朝たち]]は、日記にちゃんと残っています。気分は書かなくても大丈夫。',
    ),
    DayTime.day: (
      '[[그 오후들]]을 놓치지 않고 적어 두었네요.',
      'You didn’t let [[those afternoons]] slip by.',
      '[[その昼の時間]]を、見過ごさずに書きとめましたね。',
    ),
    DayTime.evening: (
      '하루 끝에서 [[그 저녁들]]을 적어 두었네요. 잘했어요.',
      'At day’s end, you kept [[those evenings]]. Well done.',
      '一日の終わりに、[[その夕方たち]]を書きとめましたね。えらいです。',
    ),
    DayTime.night: (
      '[[그 밤들]]도 그냥 보내지 않고 적어 두었네요.',
      'You didn’t let [[those nights]] just go, either.',
      '[[その夜たち]]も、そのままにせず\u200B書きとめましたね。',
    ),
  };

  // ── 3. 사진 ─────────────────────────────────────────────────

  /// 사진 아래 이름. 같은 이름이 두 번 나오지 않게 한꺼번에 짓습니다.
  static List<String> photoNames(List<LookPhoto> photos) {
    final used = <String>{};
    return [
      for (final p in photos)
        [
          if (p.mood case final mood?) ReportText.meAs(mood),
          if (p.occasion case final o?) trOf(_occasionMe[o]!),
          p.look.category.label,
          p.look.label,
        ].firstWhere(used.add, orElse: () => p.look.label),
    ];
  }

  static const _occasionMe = <Occasion, L3>{
    Occasion.beforeWork: ('일하러 가는 나', 'Off to work', '仕事に行くわたし'),
    Occasion.goingOut: ('나들이 가는 나', 'Heading out', '出かけるわたし'),
    Occasion.afterShower: ('씻고 나온 나', 'Fresh from a shower', 'お風呂あがりのわたし'),
    Occasion.afterWorkout: ('운동하고 온 나', 'After a workout', '運動したわたし'),
    Occasion.beforeDate: ('사람을 만나는 나', 'Meeting someone', '人に会うわたし'),
    Occasion.bedtime: ('쉬는 나', 'Winding down', 'くつろぐわたし'),
    Occasion.custom: ('그날의 나', 'You, that day', 'その日のわたし'),
  };

  /// 사진 뒷면의 손글씨와 작은 글씨.
  static (String, String) photoBack(LookPhoto p) {
    final days = {for (final l in p.logs) (l.sprayedAt.month, l.sprayedAt.day)}.length;
    final when = days > 3
        ? tr('${dates(p.logs)}, 그 뒤로도', '${dates(p.logs)}, and more', '${dates(p.logs)}ほか')
        : dates(p.logs);
    return (p.line == null ? p.look.label : tr('“${p.line}”', '“${p.line}”', '「${p.line}」'), when);
  }

  static LetterCopy looks(LooksScene s) {
    final hand = tr('어떤 옷을 입어도 다 나였어요.', 'Every outfit was you.', 'どの服を着ても、わたしでした。');
    final tail = tr(
      '한 가지 모습으로 정하지 않아도 괜찮아요.',
      'You don’t have to pick just one.',
      'ひとつの姿に決めなくても、大丈夫。',
    );
    final (a, b) = (s.photos.first, s.photos[1]);
    String tap(LookPhoto p) => '[[${tr(p.look.label, '“${p.look.label}”', '「${p.look.label}」')}]]';
    final met = s.photos.where((p) => p.said).firstOrNull;
    if (s.said.isNotEmpty && met == null) {
      return LetterCopy(
        hand,
        _join([
          tr(
            '카드에 적은 것과는 다르게, 일기에는 ${tap(a)} 차림의 내가 자주 나와요.',
            'Your card said otherwise, but your diary shows you in ${tap(a)} a lot.',
            'カードとは違って、日記には${tap(a)}のわたしがよく出てきます。',
          ),
          tr('새로운 나를 만난 거예요.', 'You met a new side of yourself.', '新しいわたしに会えましたね。'),
          tail,
        ]),
        [a.logs],
      );
    }
    final (x, y) = met == null ? (a, b) : (met, identical(met, a) ? b : a);
    return LetterCopy(
      hand,
      _join([
        tr(
          '${tap(x)} 차림의 나도, ${tap(y)} 차림의 나도 일기 속에 있어요.',
          'You in ${tap(x)} and you in ${tap(y)}: both live in your diary.',
          '${tap(x)}のわたしも、${tap(y)}のわたしも、日記の中にいます。',
        ),
        tail,
      ]),
      [x.logs, y.logs],
    );
  }

  // ── 4. 두 모습 ──────────────────────────────────────────────

  static String get twoPeople => tr('사람들 곁의 나', 'You with people', '人といるわたし');
  static String get twoMe => tr('혼자인 날의 나', 'You on your own', 'ひとりのわたし');

  static LetterCopy two(TwoScene s) {
    final people = tr('[[사람들 곁]]', '[[With people]]', '[[人といる日]]');
    final me = tr('[[혼자인 날]]', '[[on your own]]', '[[ひとりの日]]');
    final both = tr('둘 다 내 모습이에요.', 'Both are you.', 'どちらも、わたしです。');
    final scents = switch (s.basis) {
      TwoBasis.group => (_scent(s.people.group!), _scent(s.me.group!)),
      TwoBasis.warmth => (_warm(s.people.warm), _warm(s.me.warm)),
      _ => null,
    };
    final first = switch ((s.basis, scents)) {
      (_, (final a, final b)) => tr(
        '$people에서는 $a을, $me에는 $b을 자주 골랐어요.',
        '$people you often chose $a, and $me, $b.',
        '$peopleは$aを、$meは$bをよく選びました。',
      ),
      (TwoBasis.mood, _) => tr(
        '$people에서는 ${_w(s.people.mood!)} 날이, $me에는 ${_w(s.me.mood!)} 날이 많았어요.',
        '$people you were often ${_w(s.people.mood!)}, and $me, ${_w(s.me.mood!)}.',
        '$peopleは${_w(s.people.mood!)}時間が、$meは${_w(s.me.mood!)}時間が多めでした。',
      ),
      _ => tr(
        '$people의 나도, $me의 나도 향을 둘렀어요.',
        '$people and $me, you wore scent.',
        '$peopleも、$meも、香りをまといました。',
      ),
    };
    final grown = s.grown;
    return LetterCopy(
      grown != null
          ? tr('좋아하는 마음이 하나 더 늘었어요.', 'Your heart made room for one more.', '「好き」が、ひとつ増えました。')
          : s.basis == TwoBasis.plain
          ? tr('어느 쪽도 빼놓을 수 없는 나예요.', 'You wouldn’t be you without both.', 'どちらも欠かせない、わたし。')
          : tr('나는 두 가지 온도를 가졌어요.', 'You carry two kinds of warmth.', 'わたしには、ふたつの温度があります。'),
      _join([
        first,
        if (grown != null)
          tr(
            '그리고 카드에 없던 [[${_scent(grown.$1)}]]도 어느새 자주 곁에 있었어요.',
            'And [[${_scent(grown.$1)}]], not on your card, were often by your side.',
            'そして、カードになかった[[${_scent(grown.$1)}]]も、いつのまにか、よくそばにいました。',
          )
        else if (s.savedForMe == true)
          tr(
            '좋아한다고 적은 향은 나를 위해 아껴 둔 셈이네요.',
            'You saved the scents you love for yourself.',
            '好きだと書いた香りは、自分のために\u200Bとっておいたのですね。',
          )
        else if (s.savedForMe == false)
          tr(
            '좋아한다고 적은 향을 사람들과 나눠 온 거네요.',
            'You’ve been sharing the scents you love.',
            '好きだと書いた香りを、みんなと分け合って\u200Bきたのですね。',
          ),
        both,
      ]),
      [s.people.logs, s.me.logs, if (grown != null) grown.$2],
    );
  }

  // ── 5. 스탠드 ───────────────────────────────────────────────

  static const _occasionWhen = <Occasion, L3>{
    Occasion.beforeWork: ('출근하는 날', 'on work days', '仕事の日'),
    Occasion.goingOut: ('외출하는 날', 'on days out', '出かける日'),
    Occasion.afterShower: ('샤워한 뒤', 'after a shower', 'お風呂あがり'),
    Occasion.afterWorkout: ('운동한 뒤', 'after a workout', '運動のあと'),
    Occasion.beforeDate: ('약속이 있는 날', 'on days with plans', '約束のある日'),
    Occasion.bedtime: ('잠들기 전', 'before bed', '寝る前'),
    Occasion.custom: ('그날', 'that day', 'その日'),
  };
  static const _weatherWhen = <ReportWeather, L3>{
    ReportWeather.cold: ('추운 날', 'on cold days', '寒い日'),
    ReportWeather.hot: ('더운 날', 'on hot days', '暑い日'),
    ReportWeather.rain: ('비 오는 날', 'on rainy days', '雨の日'),
    ReportWeather.snow: ('눈 오는 날', 'on snowy days', '雪の日'),
    ReportWeather.clear: ('맑은 날', 'on clear days', '晴れた日'),
    ReportWeather.cloudy: ('흐린 날', 'on cloudy days', 'くもりの日'),
  };
  static String _when(BrandMoment b) =>
      trOf(b.occasion != null ? _occasionWhen[b.occasion]! : _weatherWhen[b.weather]!);

  /// 벽에 비치는 글: 그날의 한 줄과 날짜.
  static (String, String)? wall(NightScene s) => switch (s.line) {
    final log? => (
      log.memo!.trim(),
      // 'Dec 6'의 6만 다음 줄로 내려가지 않게 묶습니다.
      switch (formatMonthDay(log.sprayedAt).replaceAll(' ', '\u00A0')) {
        final date => tr('$date의 일기', 'Your diary, $date', '$dateの日記'),
      },
    ),
    null => null,
  };

  static LetterCopy night(NightScene s) {
    final name = s.perfume.nameLocal;
    final brands = s.brands.take(2).toList();
    final said = switch (brands) {
      [] => null,
      [final a] => tr(
        '${a.brand}${ReportText.josa(a.brand, '은', '는')} [[${_when(a)}]]에 곁에 있었어요.',
        '${a.brand} was there [[${_when(a)}]].',
        '${a.brand}は[[${_when(a)}]]に、そばにいました。',
      ),
      [final a, final b, ...] => tr(
        '${a.brand}${ReportText.josa(a.brand, '은', '는')} [[${_when(a)}]]에, ${b.brand}${ReportText.josa(b.brand, '은', '는')} [[${_when(b)}]]에 곁에 있었어요.',
        '${a.brand} was there [[${_when(a)}]], and ${b.brand} [[${_when(b)}]].',
        '${a.brand}は[[${_when(a)}]]に、${b.brand}は[[${_when(b)}]]に、そばにいました。',
      ),
    };
    final when = s.atNight
        ? tr('[[하루를 마치는 밤]]에는', '[[At the end of the day]],', '[[一日を終える夜]]には、')
        : tr(
            '${said == null ? '' : '그리고 '}[[가장 많은 날]]을 함께한 향은',
            '[[Most often of all]], it was',
            '[[いちばん多くの日]]をともにしたのは、',
          );
    final main = switch ((s.atNight, s.newName)) {
      (true, true) => tr(
        '$when 카드에 없던 $name${ReportText.josa(name, '이', '가')} 찾아왔네요.',
        '$when $name, not on your card, came to visit.',
        '$whenカードになかった$nameが来てくれました。',
      ),
      (true, false) => tr(
        '$when $name${ReportText.josa(name, '이', '가')} 곁에 있었네요.',
        '$when $name was by your side.',
        '$when$nameがそばにいました。',
      ),
      (false, final fresh) => tr(
        '$when ${fresh ? '카드에 없던 ' : ''}$name${ReportText.josa(name, '이에요', '예요')}.',
        '$when $name${fresh ? ', a name not on your card' : ''}.',
        '$when${fresh ? 'カードになかった' : ''}$nameです。',
      ),
    };
    return LetterCopy(
      s.newName
          ? tr('좋아하는 이름이 하나 늘었어요.', 'There’s a new name you love.', '好きな名前が、ひとつ増えました。')
          : s.atNight
          ? tr('하루를 잘 닫아 준 향이 있어요.', 'One scent closed your days gently.', '一日をそっと閉じてくれた香り。')
          : tr('늘 곁에 있던 향이 있어요.', 'One scent stayed close.', 'いつもそばにいた香り。'),
      _join([
        ?said,
        main,
        s.newName
            ? tr(
                '취향은 이렇게 하루씩 자라나 봐요.',
                'Taste grows like this, a day at a time.',
                '好みは、こうして一日ずつ\u200B育つのかも\u200Bしれません。',
              )
            : s.atNight
            ? tr('오늘 밤도 편안히 쉬어요.', 'Rest well tonight, too.', '今夜も、ゆっくり\u200B休んでくださいね。')
            : tr(
                '익숙한 향은 든든한 내 편이에요.',
                'A familiar scent is always on your side.',
                'なじんだ香りは、心強い味方です。',
              ),
      ]),
      [for (final b in brands) b.logs, s.logs],
    );
  }

  // ── 6. 지친 날 ──────────────────────────────────────────────

  static LetterCopy tired(TiredScene s) {
    final tag = _tag(s.mood);
    final out = isForMe(s.log) == false;
    final gap = switch (s.days) {
      0 => tr('같은 날의 다른', 'later that day', '同じ日のもうひとつ'),
      1 => tr('다음 날', 'the next day', '次の日'),
      2 => tr('이틀 뒤', 'two days later', '2日後'),
      3 => tr('사흘 뒤', 'three days later', '3日後'),
      < 7 => tr('며칠 뒤', 'a few days later', '数日後'),
      7 => tr('일주일 뒤', 'a week later', '1週間後'),
      _ => tr('얼마 뒤', 'a little later', 'しばらくあと'),
    };
    return LetterCopy(
      switch (s.mood) {
        '우울함' => tr('그런 날도 있는 거예요.', 'Some days are like that.', 'そんな日も、あっていい。'),
        '외로움' => tr('그날의 나를 안아 주고 싶어요.', 'That day’s you deserves a hug.', 'あの日のわたしを、抱きしめたい。'),
        _ => tr('그날도 참 애썼어요.', 'You did your best that day, too.', 'その日も、よくがんばりました。'),
      },
      _join([
        out
            ? tr(
                '[[‘$tag’${ReportText.josa(tag, '을', '를')} 적은 날]]에도 향을 두르고 문을 나섰네요.',
                'Even on [[the day you wrote “$tag”]], you put on your scent and stepped outside.',
                '[[「$tag」と書いた日]]も、香りをまとってドアを開けましたね。',
              )
            : tr(
                '[[‘$tag’${ReportText.josa(tag, '을', '를')} 적은 날]]에도 향을 곁에 두고 나를 돌봤네요.',
                'Even on [[the day you wrote “$tag”]], you kept a scent close and looked after yourself.',
                '[[「$tag」と書いた日]]も、香りをそばに置いて、自分を\u200Bいたわりましたね。',
              ),
        if (s.afterMood case final after?) ...[
          tr(
            '그리고 [[$gap]] 일기에는 ‘${_tag(after)}’${ReportText.josa(_tag(after), '이', '가')} 적혀 있어요.',
            'And [[$gap]], your diary says “${_tag(after)}”.',
            'そして[[$gap]]の日記には、「${_tag(after)}」と書いてあります。',
          ),
          tr('마음은 이렇게 다시 개기도 해요.', 'Hearts clear up again, like the sky.', '心は、こうしてまた晴れることもあります。'),
        ] else
          tr('마음이 무거운 날은 쉬어 가도 괜찮아요.', 'On heavy days, it’s fine to rest.', '心が重い日は、休んでいいんです。'),
      ]),
      [
        [s.log],
        if (s.after case final after?) [after],
      ],
    );
  }

  // ── 편지 ────────────────────────────────────────────────────

  static String get letterTitle =>
      tr('한 달을 보낸 나에게', 'To you, after all those days', '一か月を過ごしたわたしへ');
  static String get letterHint =>
      tr('나의 캐릭터가 편지를 두고 갔어요.', 'Your character left you a letter.', 'わたしのキャラが、手紙を置いていきました。');

  /// 편지의 문단들(한 문단은 한두 줄). 첫 문단은 받는 이, 마지막은 보내는 이.
  static List<List<String>> letter(CharacterLetters letters) {
    final result = letters.report.result;
    final scenes = letters.scenes;
    final two = scenes.whereType<TwoScene>().firstOrNull;
    final wish = scenes.whereType<WishScene>().where((s) => s.logs.isNotEmpty).firstOrNull;
    final tired = scenes.whereType<TiredScene>().firstOrNull;
    return [
      [tr('${result.months}의 나에게', 'Dear you,', '${result.months}のわたしへ')],
      if (two != null)
        [
          // 두 모습 장면에서 한 말과 어긋나지 않게, 그 장면이 갈린 까닭을 그대로 따릅니다.
          switch (two.basis) {
            TwoBasis.warmth when two.people.warm => tr(
              '사람들 곁에서는 포근했고,',
              'You were warm with people,',
              '人といる日はあたたかく、',
            ),
            TwoBasis.warmth => tr('사람들 곁에서는 산뜻했고,', 'You were bright with people,', '人といる日はさわやかに、'),
            _ => tr('사람들 곁에서도 나다웠고,', 'You were yourself with people,', '人といる日もわたしらしく、'),
          },
          tr('혼자인 날에도 나를 챙겼어요.', 'and good to yourself when alone.', 'ひとりの日も、自分を大切に。'),
        ]
      else
        [
          tr('하루하루 향을 고르던 마음이', 'All the care you put in', '毎日、香りを選んだ気持ちが'),
          tr('일기에 그대로 남아 있어요.', 'is still here in your diary.', '日記に\u200Bそのまま\u200B残っています。'),
        ],
      if (wish != null)
        [
          tr(
            '되고 싶다던 ${_w(wish.wish)} 나는',
            'You hoped for the ${_w(wish.wish)} you,',
            'なりたかった${_w(wish.wish)}わたしは',
          ),
          tr('벌써 다녀갔고요.', 'and that you came\u00A0by.', 'もう来てくれましたよ。'),
        ],
      if (tired != null)
        [
          tr('마음이 무거운 날도 있었지만', 'There was a heavy day, too,', '心が重い日もあったけれど'),
          switch (tired.afterMood) {
            final after? => tr(
              '그 뒤에 ${_w(after)} 날이 왔네요.',
              'and then a ${_w(after)} one came.',
              'そのあとに、${_w(after)}日が来ましたね。',
            ),
            null => tr('그날도 잘 지나왔어요.', 'and you made it through.', 'その日も、ちゃんと越えました。'),
          },
        ],
      if (letters.blankDays > 0)
        [
          tr('적지 못한 날도 괜찮아요.', 'Days you didn’t write are fine.', '書けなかった日も、大丈夫。'),
          tr('빈칸까지 모두 나의 날들이에요.', 'The blanks are yours, too.', '空白も、ぜんぶわたしの日々です。'),
        ],
      switch (result.number % 3) {
        1 => [
          tr('서두르지 않아도 돼요.', 'There’s no rush.', '急がなくていいですよ。'),
          tr('지금 걸음 그대로 가요.', 'Keep walking just like this.', '今の歩幅のまま、行きましょう。'),
        ],
        2 => [
          tr('잘한 날만 나인 건 아니에요.', 'You aren’t only your best days.', 'いい日だけが、わたしじゃない。'),
          tr('모든 날의 나를 좋아해 주세요.', 'Be fond of every one of them.', 'どの日のわたしも、好きでいて。'),
        ],
        _ => [
          tr('또 한 달을 살아 냈네요.', 'You made it through another month.', 'また一か月、過ごしましたね。'),
          tr('그것만으로 충분해요.', 'That alone is enough.', 'それだけで、十分です。'),
        ],
      },
      [
        tr(
          '${result.character.name} 드림',
          'Yours, ${result.character.name}',
          '${result.character.name}より',
        ),
      ],
    ];
  }

  // ── 다음 달의 쪽지 ──────────────────────────────────────────

  static String get nextTitle => tr(
    '다음 달에는\n어떤 나를 만나고 싶어요?',
    'Who would you like\nto meet next month?',
    '来月は、\nどんなわたしに会いたいですか？',
  );
  static String get nextHint => tr(
    '한 장을 고르면 다음 병에 넣어 둘게요.',
    'Pick one, and it goes into the next bottle.',
    '1枚選ぶと、次のボトルに入れておきます。',
  );
  static String wishLabel(String wish) => wish == kWishNew
      ? tr('처음 만나는 나', 'A me I haven’t met', 'はじめて会うわたし')
      : wish == '힐링'
      ? tr('푹 쉬는 나', 'The well-rested me', 'ゆっくり休むわたし')
      : tr('${_w(wish)} 나', 'The ${_w(wish)} me', '${_w(wish)}わたし');
  static String nextSaved(String wish) => tr(
    '‘${wishLabel(wish)}’, 다음 병에 넣어 두었어요.\n다음 캐릭터가 오면 여기로 답장할게요.',
    '“${wishLabel(wish)}” is in the next bottle.\nYou’ll get a reply with your next character.',
    '「${wishLabel(wish)}」を、次のボトルに入れました。\n次のキャラと一緒に、返事を届けます。',
  );

  /// 지난달 병에서 꺼낸 쪽지의 답.
  static LetterCopy reply(LastWishReply r) {
    final label = wishLabel(r.wish);
    final hand = tr('‘$label’', '“$label”', '「$label」');
    if (r.logs.isEmpty) {
      return LetterCopy(
        hand,
        tr(
          '아직 오는 길인가 봐요. 늦어도 괜찮으니, 다음 병에 다시 넣어 둬도 좋아요.',
          'Still on the way, it seems. Late is fine. You can put it in the next bottle again.',
          'まだ、こちらに向かっているようです。遅くても大丈夫。また次のボトルに入れておきましょう。',
        ),
      );
    }
    if (r.wish == kWishNew) {
      final what = r.perfume?.nameLocal ?? r.look!.label;
      return LetterCopy(
        hand,
        r.perfume != null
            ? tr(
                '[[$what]]${ReportText.josa(what, '을', '를')} 처음 꺼낸 날, 만났어요.',
                'You met on the day you first wore [[$what]].',
                '[[$what]]をはじめてまとった日に、会えました。',
              )
            : tr(
                '[[$what]] 차림을 처음 한 날, 만났어요.',
                'You met on the day you first wore [[$what]].',
                '[[「$what」]]をはじめて着た日に、会えました。',
              ),
        [r.logs],
      );
    }
    final more = {for (final l in r.logs) (l.sprayedAt.month, l.sprayedAt.day)}.length > 3;
    return LetterCopy(
      hand,
      tr(
        '[[${dates(r.logs)}]]${more ? '에도, 그 뒤에도' : '에'} 만났어요. 기다린 보람이 있네요.',
        'You met on [[${dates(r.logs)}]]${more ? ', and again after that' : ''}. Worth the wait.',
        '[[${dates(r.logs)}]]${more ? 'も、そのあとも' : 'に'}会えました。待っていてよかったですね。',
      ),
      [r.logs],
    );
  }

  static String get replyFrom => tr('지난 병에서 꺼낸 쪽지', 'A note from the last bottle', '前のボトルから出てきたメモ');

  // ── 무료 화면 ───────────────────────────────────────────────

  static String lockedTitle(int n) => tr(
    '답장이 $n통 더 와 있어요.',
    n == 1 ? 'One more reply is waiting.' : '$n more replies are waiting.',
    '返事があと$n通、届いています。',
  );

  /// 잠긴 장면의 이름. 실제로 볼 수 있는 장면만 적습니다.
  static String sceneName(LetterScene s) => switch (s) {
    WishScene() => tr('되고 싶은 나', 'Who you want to be', 'なりたいわたし'),
    DayScene() => tr('하루의 하늘', 'Your day’s sky', '一日の空'),
    LooksScene() => tr('빨랫줄의 사진', 'Photos on a line', 'ロープの写真'),
    TwoScene() => tr('두 가지 모습', 'Two sides of you', 'ふたつの姿'),
    NightScene() => tr('밤을 지킨 향', 'The scent by your lamp', '灯りのそばの香り'),
    TiredScene() => tr('지친 날의 위로', 'For a tired day', '疲れた日へ'),
  };

  /// 일기 쪽지가 많을 때 맨 끝의 "+n" 쪽지를 화면 낭독기가 읽는 말.
  static String morePapers(int n) =>
      tr('일기 쪽지 $n장 더 펼치기', 'Show $n more diary ${n == 1 ? 'note' : 'notes'}', '日記のメモをあと$n枚ひらく');

  static String get more => tr('조금 더 보고 싶다면', 'If you’d like to see more', 'もう少し見たいなら');
}
