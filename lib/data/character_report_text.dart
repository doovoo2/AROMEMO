import '../core/i18n.dart';
import 'character_report.dart';
import 'scent_character.dart' show ScentCharacter, kLowMoods;
import 'scent_character_text.dart' show L3, trOf;

/// 이달의 향기 캐릭터 화면의 문구(3개 언어). 계산은 `character_report.dart`가 합니다.
///
/// 주인공은 향이 아니라 사람입니다. 일기에 있는 사실만 말하고, 등수나 남과 견준 말은 쓰지 않습니다.
/// 숫자는 앞세우지 않습니다. `[[...]]` 안은 눌러서 그날의 일기를 펼쳐 보는 말입니다([storyParts]로 나눕니다).
abstract final class ReportText {
  // ── 이렇게 지냈어요 ─────────────────────────────────────────

  /// [months]는 이 캐릭터의 달('12월').
  static String storyTitle(String months) =>
      tr('$months의 나는 이랬어요', 'This was you in $months', '$monthsのわたしは、こうでした');
  static String get storyHint => tr(
    '밑줄 친 말을 누르면 그날의 일기가 펼쳐져요.',
    'Tap an underlined phrase to open those pages.',
    '下線の言葉をタップすると、その日の日記が開きます。',
  );

  /// 보고서의 사실들을 차례대로 문장으로. 문장마다 누르는 말(`[[...]]`)이 하나이고,
  /// 누르면 그 사실의 기록이 펼쳐집니다([storyParts]).
  static List<String> story(List<StoryFact> facts, {required String months}) => [
    for (final (i, f) in facts.indexed)
      switch (f.kind) {
        StoryKind.people => people(often: f.logs.length * 2 >= f.total, always: f.always),
        StoryKind.forMe => forMe,
        StoryKind.impression => impression(warm: f.warmSide!, first: i == 0),
        StoryKind.unusual => unusual(trFamily(f.group!), months),
        StoryKind.moodWith => moodWith(f.mood!, f.purpose!, always: f.always),
        StoryKind.night => night,
        StoryKind.look => look(f.look!.label),
        StoryKind.weather => weather(f.weather!, warm: f.warmSide!, always: f.always),
      },
  ];

  /// 사람들 앞에 서는 길(출근·외출·약속).
  static String people({required bool often, required bool always}) => always
      ? tr(
          '향을 두른 날은 모두 [[사람들을 만나러 가는 길]]이었네요. 문을 나서기 전마다 나를 챙겼어요.',
          'Every time you wore scent, you were [[on your way to see people]]. You took care of yourself before every door.',
          '香りをまとった日は、すべて[[人に会いに行く道]]でした。ドアを開ける前に、いつも自分を整えましたね。',
        )
      : often
      ? tr(
          '[[사람들을 만나러 가는 길]]이 참 많았네요. 그때마다 나를 잘 챙겼어요.',
          'You were so often [[on your way to see people]], and you took care of yourself each time.',
          '[[人に会いに行く道]]が、たくさんありましたね。そのたびに、自分を大切に整えました。',
        )
      : tr(
          '[[사람들을 만나러 가는 길]]에도 나를 잊지 않고 챙겼어요.',
          'Even [[on your way to see people]], you didn’t forget yourself.',
          '[[人に会いに行く道]]でも、自分のことを忘れませんでした。',
        );

  /// 사람을 만난 기록이 하나도 없을 때.
  static String get forMe => tr(
    '오롯이 [[나를 위한 시간]]들을 일기에 담았네요. 나에게 참 다정했어요.',
    'You filled your diary with [[time just for you]]. You were good to yourself.',
    '[[自分だけのための時間]]を、日記に残しましたね。自分に、とても\u200Bやさしくできました。',
  );

  /// [first]: 앞 문장이 없으면 '그리고'로 시작하지 않습니다.
  static String impression({required bool warm, bool first = false}) => first
      ? warm
            ? tr(
                '자주 [[포근한 향]]을 둘렀네요. 가까이 온 사람에게 온기부터 건네고 싶었던 걸까요?',
                'You often chose [[cozy scents]]. Were you hoping to hand out a little warmth first?',
                'よく[[あたたかい香り]]をまといましたね。近くに来た人に、まずぬくもりを渡したかった\u200Bのでしょうか。',
              )
            : tr(
                '자주 [[산뜻한 향]]을 둘렀네요. 지나간 자리에 맑은 공기를 남기고 싶었던 걸까요?',
                'You often chose [[fresh scents]]. Were you hoping to leave clear air behind you?',
                'よく[[さわやかな香り]]をまといましたね。通ったあとに、澄んだ空気を残したかった\u200Bのでしょうか。',
              )
      : warm
      ? tr(
          '그리고 자주 [[포근한 향]]을 둘렀어요. 가까이 온 사람에게 온기부터 건네고 싶었던 걸까요?',
          'And you often chose [[cozy scents]]. Were you hoping to hand out a little warmth first?',
          'そして、よく[[あたたかい香り]]をまといました。近くに来た人に、まずぬくもりを渡したかった\u200Bのでしょうか。',
        )
      : tr(
          '그리고 자주 [[산뜻한 향]]을 둘렀어요. 지나간 자리에 맑은 공기를 남기고 싶었던 걸까요?',
          'And you often chose [[fresh scents]]. Were you hoping to leave clear air behind you?',
          'そして、よく[[さわやかな香り]]をまといました。通ったあとに、澄んだ空気を残したかった\u200Bのでしょうか。',
        );

  /// 평소 드물던 계열을 이번에 자주 입었을 때.
  static String unusual(String group, String months) => tr(
    '평소에는 손이 잘 안 가던 [[$group 향]]을 $months에는 자주 꺼냈어요. 새로운 나를 만났네요.',
    'You rarely reached for [[$group scents]] before, but in $months you did. You met a new side of yourself.',
    'ふだんはあまり手が伸びなかった[[$groupの香り]]を、$monthsはよく選びました。新しいわたしに会えましたね。',
  );

  /// 기분과 그날의 일. [mood]·[purpose]는 태그(한국어 열쇠).
  static String moodWith(String mood, String purpose, {required bool always}) {
    final day = trOf(_purposeDays[purpose] ?? (purpose, trData(purpose), trData(purpose)));
    final felt = trOf(_moodDays[mood]!);
    final line = always
        ? tr(
            '$felt 날은 늘 [[$day]]이었어요.',
            'Every day you felt $felt was [[$day]].',
            '$felt日は、いつも[[$day]]でした。',
          )
        : tr(
            '$felt 날은 대부분 [[$day]]이었어요.',
            'Most days you felt $felt, it was [[$day]].',
            '$felt日は、たいてい[[$day]]でした。',
          );
    return kLowMoods.contains(mood)
        ? tr(
            '$line 그날들도 잘 지나왔네요.',
            '$line You made it through those, too.',
            '$lineその日々も、ちゃんと越えてきましたね。',
          )
        : line;
  }

  static const _moodDays = <String, L3>{
    '설레임': ('설레던', 'excited', 'ときめいた'),
    '행복함': ('행복했던', 'happy', '幸せだった'),
    '차분함': ('차분했던', 'calm', '落ち着いていた'),
    '상쾌함': ('상쾌했던', 'refreshed', 'すがすがしかった'),
    '자신감': ('당당했던', 'confident', '堂々としていた'),
    '힐링': ('편안했던', 'soothed', 'くつろいだ'),
    '우울함': ('마음이 가라앉은', 'blue', '心が沈んだ'),
    '외로움': ('외로웠던', 'lonely', '寂しかった'),
    '피곤함': ('지쳤던', 'tired', '疲れていた'),
  };

  static const _purposeDays = <String, L3>{
    '데이트': ('데이트하는 날', 'a date day', 'デートの日'),
    '친구들 모임': ('친구들을 만난 날', 'a day with friends', '友達と会った日'),
    '가족 모임': ('가족과 함께한 날', 'a day with family', '家族と過ごした日'),
    '동아리': ('동아리가 있는 날', 'a club day', 'サークルの日'),
    '출근·업무': ('일하는 날', 'a work day', '仕事の日'),
    '소개팅': ('새로운 사람을 만난 날', 'a blind date', '新しい人と会った日'),
    '혼자 시간': ('혼자 보낸 날', 'a day to yourself', 'ひとりで過ごした日'),
    '여행': ('여행하는 날', 'a travel day', '旅の日'),
    '기념일': ('기념하는 날', 'an anniversary', '記念日'),
  };

  /// 밤 9시가 넘어 나를 위해 뿌린 기록.
  static String get night => tr(
    '아무도 보지 않는 [[늦은 밤]]에도 향을 둘렀네요. 나에게 건네는 다정한 인사였어요.',
    'And [[late at night]], with no one watching, you still wore scent. A kind word to yourself.',
    '誰も見ていない[[夜ふけ]]にも、香りをまといましたね。自分への、やさしいあいさつです。',
  );

  /// 일기 속 아바타가 가장 자주 입은 옷. [look]은 지금 언어의 옷 이름.
  static String look(String look) => tr(
    '일기에서 가장 자주 만난 나는 [[‘$look’]] 차림이었어요. 그 옷이 참 편했나 봐요.',
    'The you who showed up most wore [[“$look”]]. It must have felt just right.',
    '日記でいちばんよく会ったわたしは、[[「$look」]]の姿。きっと、心地よかったのですね。',
  );

  static String weather(ReportWeather day, {required bool warm, required bool always}) {
    final (ko, en, ja) = _weatherDays[day]!;
    final scent = warm
        ? tr('[[포근한 향]]', '[[cozy scents]]', '[[あたたかい香り]]')
        : tr('[[산뜻한 향]]', '[[fresh scents]]', '[[さわやかな香り]]');
    return always
        ? tr(
            '$ko마다 $scent을 꺼냈어요. 그날의 하늘까지 담긴 일기네요.',
            'On every $en day you reached for $scent. Your diary remembers the sky, too.',
            '$jaはいつも、$scentを選びました。その日の空まで残っている日記ですね。',
          )
        : tr(
            '$ko이면 $scent을 자주 꺼냈어요. 그날의 하늘까지 담긴 일기네요.',
            'On $en days you often reached for $scent. Your diary remembers the sky, too.',
            '$jaは、$scentをよく選びました。その日の空まで残っている日記ですね。',
          );
  }

  static const _weatherDays = <ReportWeather, L3>{
    ReportWeather.cold: ('추운 날', 'cold', '寒い日'),
    ReportWeather.hot: ('더운 날', 'hot', '暑い日'),
    ReportWeather.rain: ('비 오는 날', 'rainy', '雨の日'),
    ReportWeather.snow: ('눈 오는 날', 'snowy', '雪の日'),
    ReportWeather.clear: ('맑은 날', 'clear', '晴れた日'),
    ReportWeather.cloudy: ('흐린 날', 'cloudy', 'くもりの日'),
  };

  /// 나란히 적는 말. 일본어는 쉼표 모양이 다릅니다.
  static String list(Iterable<String> items) => items.join(L.isJa ? '、' : ', ');

  /// 기분 태그를 사람을 꾸미는 말로. '[설레는] 나', 'the [excited] you', '[ときめく]わたし'.
  static const moodWords = <String, L3>{
    '설레임': ('설레는', 'excited', 'ときめく'),
    '행복함': ('행복한', 'happy', '幸せな'),
    '차분함': ('차분한', 'calm', '落ち着いた'),
    '상쾌함': ('상쾌한', 'refreshed', 'すがすがしい'),
    '자신감': ('당당한', 'confident', '堂々とした'),
    '힐링': ('편안한', 'soothed', 'くつろいだ'),
    '우울함': ('가라앉은', 'blue', '沈んだ'),
    '외로움': ('외로운', 'lonely', '寂しい'),
    '피곤함': ('지친', 'tired', '疲れた'),
  };

  // ── 여덟 사람 가운데 내 자리 ─────────────────────────────────

  static String get mapTitle =>
      tr('여덟 사람 가운데 내 자리', 'Where you stand among the eight', '8人のなかのわたしの場所');
  static String get mapHint => tr(
    '궁금한 캐릭터를 눌러 보세요. 안쪽은 나를 위해, 바깥쪽은 만남을 위해 향을 입는 사람이에요.',
    'Tap a character. Inside wears scent for themselves, outside for seeing people.',
    '気になるキャラをタップ。内側は自分のため、外側は会う人のために香りをまとう人です。',
  );
  static String get mapTop => tr('변화를 즐기는', 'Loves change', '変化を楽しむ');
  static String get mapBottom => tr('한결같은', 'Steady', '一途');
  static String get mapLeft => tr('산뜻한 인상', 'Fresh', 'さわやか');
  static String get mapRight => tr('포근한 인상', 'Cozy', 'あたたかい');
  static String get mapHere =>
      tr('지금 내가 서 있는 곳이에요.', 'This is where you stand now.', '今のわたしがいる場所です。');
  static String different(String axes) =>
      tr('나와 다른 점: $axes', 'Unlike you: $axes', 'わたしと違うところ：$axes');
  static String get stepsShow => tr('지난 발자국 보기', 'Show past steps', 'これまでの足あとを見る');
  static String get stepsHide => tr('발자국 숨기기', 'Hide steps', '足あとを隠す');

  /// 지도 칸에 들어가는 짧은 이름.
  static const mapNames = <ScentCharacter, L3>{
    ScentCharacter.blanket: ('단골손님', 'Blanket', '常連さん'),
    ScentCharacter.scarf: ('목도리', 'Scarf', 'マフラー'),
    ScentCharacter.nightExplorer: ('탐험가', 'Explorer', '探検家'),
    ScentCharacter.coat: ('코트', 'Coat', 'コート'),
    ScentCharacter.whiteTee: ('흰 티셔츠', 'White Tee', '白T'),
    ScentCharacter.lemon: ('레몬', 'Lemon', 'レモン'),
    ScentCharacter.wanderer: ('산책가', 'Wanderer', 'お散歩'),
    ScentCharacter.playlist: ('플레이\n리스트', 'Playlist', 'プレイ\nリスト'),
  };

  // ── 마음 달력 ───────────────────────────────────────────────

  static String get calendarTitle => tr('마음 달력', 'Mood calendar', '気分カレンダー');
  static String get calendarHint => tr(
    '색은 그날의 마음, 빈칸은 쉬어 간 날이에요. 날짜나 마음을 눌러 보세요.',
    'Colors are how you felt; blanks are days you rested. Tap a date or a mood.',
    '色はその日の気分、空白はひと休みした日。日付や気分をタップしてみてください。',
  );
  static String get noMood => tr('마음은 안 적었어요', 'No mood noted', '気分は書いていません');

  /// '당당한 나'.
  static String meAs(String mood) {
    final w = trOf(moodWords[mood]!);
    return tr('$w 나', 'The $w you', '$wわたし');
  }

  /// 문장 가운데 오는 영어 이름표는 소문자로 시작합니다('Before work' → 'before work').
  static String low(String s) => L.isEn && s.isNotEmpty ? s[0].toLowerCase() + s.substring(1) : s;

  /// 받침이 있으면 [closed], 없으면 [open]. 한글이 아니면 소리 나는 대로 고릅니다(숫자 0·1·3·6·7·8은 받침).
  static String josa(String word, String closed, String open) {
    if (word.isEmpty) return open;
    final c = word.codeUnitAt(word.length - 1);
    final hasFinal = c >= 0xac00 && c <= 0xd7a3
        ? (c - 0xac00) % 28 != 0
        : '013678lmnLMN'.contains(String.fromCharCode(c));
    return hasFinal ? closed : open;
  }

  // ── 내가 쓴 말 · Top 5 ───────────────────────────────────────

  static String get linesTitle => tr('내가 쓴 말', 'In your own words', 'わたしが書いた言葉');
  static String get linesHint => tr(
    '그날의 내가 남긴 말이에요. 공유 카드에는 들어가지 않아요.',
    'What you told yourself that day. It never goes on the share card.',
    'その日のわたしが残した言葉です。シェアカードには載りません。',
  );
  static String get topTitle => tr('나의 Top 5', 'Your Top 5', 'わたしのTop 5');
  static String get topHint => tr(
    '내 일기에 적힌 것만 셌어요. 줄을 누르면 그날들이 펼쳐져요.',
    'Counted only from your diary. Tap a row to see those days.',
    '日記に書いたことだけを数えました。行をタップすると、その日々が開きます。',
  );
  static String get tabMood => tr('마음', 'Mood', '気分');
  static String get tabPlace => tr('자리', 'Place', '場所');
  static String get tabMoment => tr('순간', 'Moment', '予定');
  static String get tabLook => tr('옷차림', 'Outfit', '服装');
  static String get tabScent => tr('향', 'Scent', '香り');
  static String count(int n) => tr('$n번', '×$n', '$n回');

  // ── 나를 한 병에 담으면 ──────────────────────────────────────

  /// [month]가 null이면 첫 캐릭터(한 달이 아닐 수 있음).
  static String bottleTitle(String? month) => month == null
      ? tr('처음의 나를 한 병에 담으면', 'The first you, in a bottle', 'はじめのわたしを1本に詰めたら')
      : tr('$month의 나를 한 병에 담으면', 'Your $month, in a bottle', '$monthのわたしを1本に詰めたら');
  static String get bottleHint => tr(
    '불빛 하나가 일기를 쓴 하루, 발밑의 언덕은 그날들의 마음이에요. 병을 흔들고, 불빛을 눌러 보세요.',
    'Each light is a day you wrote. The hills are how you felt. Shake the bottle, tap a light.',
    '光ひとつが日記を書いた1日、足もとの丘はその日々の気分。ボトルを振って、光をタップしてみてください。',
  );
  static String bottleCount(int days, int moods) => moods == 0
      ? tr('$days일의 불빛', enCount(days, 'light'), '$days日分の光')
      : tr(
          '$days일의 불빛과 $moods가지 마음',
          '${enCount(days, 'light')}, ${enCount(moods, 'mood')}',
          '$days日分の光と$moodsつの気分',
        );
  static String get bottleNoMood => tr(
    '기분 태그를 달면 발밑에 언덕이 생겨요.',
    'Add mood tags and hills will grow here.',
    '気分のタグをつけると、足もとに丘ができます。',
  );

  /// 가장 많이 적은 기분들(태그 열쇠).
  static String bottleGround(List<String> moods) {
    final names = [for (final m in moods) trData(m)];
    final ko = names.length == 2 ? '${names[0]}과 ${names[1]}' : names.join(', ');
    final en = names.length == 1
        ? names.single
        : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
    return tr(
      '내가 딛고 선 마음은 $ko이에요.',
      'What you stood on most: $en.',
      'いちばん多く足もとにあったのは${names.map((n) => '「$n」').join()}。',
    );
  }

  static String hillPicked(String mood, int n) {
    final w = trOf(moodWords[mood]!);
    return tr('$w 나, $n번', 'The $w you, ${enCount(n, 'time')}', '$wわたし、$n回');
  }

  /// [date]는 `formatMonthDay`로 적은 날짜.
  static String meOn(String date) => tr('$date의 나', 'You on $date', '$dateのわたし');
  static String get pump => tr('펌프 누르기', 'Squeeze the pump', 'ポンプを押す');
  static String bottleSemantics(int days) => tr(
    '내 아바타가 담긴 둥근 향수병. 불빛 $days개',
    'A round perfume bottle with your avatar inside and ${enCount(days, 'light')}',
    'わたしのアバターが入った丸い香水瓶。光が$days個',
  );
  static String get morningNote => tr('첫 향 · 아침의 나', 'Top note · Morning', 'トップ · 朝のわたし');
  static String get dayNote => tr('가운데 향 · 낮과 저녁의 나', 'Heart · Day and evening', 'ミドル · 昼と夕方のわたし');
  static String get nightNote => tr('잔향 · 밤의 나', 'Base · Night', 'ラスト · 夜のわたし');
  static String get shelfHint =>
      tr('한 달에 한 병씩 선반에 모여요.', 'One bottle a month joins the shelf.', '毎月1本ずつ、棚に並びます。');
  static String get shelfNext => tr('모으는 중', 'Filling up', '集め中');
  static String get shelfOpen => tr('이때의 나 보기', 'See this one', 'この時のわたしを見る');

  // ── 무료 화면의 잠긴 칸 ──────────────────────────────────────

  static List<String> get locked => [
    tr('마음 달력과 내가 쓴 말', 'Your mood calendar and your own words', '気分カレンダーと書いた言葉'),
    tr('지금까지의 나를 담은 병과 선반', 'You in a bottle, and a shelf that fills', 'わたしを詰めた香水瓶と棚'),
    tr('캐릭터가 두고 간 편지', 'The letter your character left', 'キャラが置いていった手紙'),
    tr('나와의 궁합과 달마다 옮겨 간 발자국', 'Your chemistry, and the steps you took', 'キャラの相性と、これまでの足あと'),
  ];

  /// 영어 줄의 첫 글자를 크게('vanilla' → 'Vanilla').
  static String cap(String s) =>
      L.isEn ? s.replaceFirstMapped(RegExp(r'^(\[\[)?[a-z]'), (m) => m[0]!.toUpperCase()) : s;
}

/// `[[...]]`로 적은 눌러 보는 말을 나눕니다. [tap]이면 누를 수 있는 글.
List<({String text, bool tap})> storyParts(String line) => [
  for (final (i, part) in line.split(RegExp(r'\[\[|\]\]')).indexed)
    if (part.isNotEmpty) (text: part, tap: i.isOdd),
];

/// 취향 카드(선택 설문)의 문구.
abstract final class TasteText {
  static String get title => tr('취향 카드', 'Taste card', '好みカード');
  static String get lead => tr(
    '지금의 나를 적어 두는 카드예요. 캐릭터를 만나는 날, 그동안의 일기가 이 카드에 답장을 보내요.',
    'A card for who you are right now. When your character arrives, your diary writes back to it.',
    '今のわたしを書いておくカードです。キャラに会う日、それまでの日記がこのカードに返事をくれます。',
  );
  static String get privacy => tr(
    '모두 골라도 되고, 안 골라도 돼요. 답은 이 휴대폰과 내 백업 파일에만 있어요.',
    'Answer all, some or none. It stays on this phone and in your own backup file.',
    '全部答えても、答えなくても大丈夫。この端末と自分のバックアップファイルにだけ保存されます。',
  );
  static String get make => tr('취향 카드 만들기', 'Make my taste card', '好みカードを作る');
  static String get edit => tr('취향 카드 고치기', 'Edit my taste card', '好みカードを編集');
  static String get later => tr('나중에 할게요', 'Maybe later', 'あとで');
  static String get skip => tr('건너뛰기', 'Skip', 'スキップ');
  static String get next => tr('다음', 'Next', '次へ');
  static String get save => tr('저장', 'Save', '保存');
  static String get saved => tr('취향 카드를 저장했어요', 'Taste card saved', '好みカードを保存しました');
  static String get clear => tr('답 모두 지우기', 'Clear all answers', '答えをすべて消す');

  static String get wishQ =>
      tr('어떤 사람으로 기억되고 싶나요?', 'How do you want to be remembered?', 'どんな人として記憶に残りたい？');
  static String get whenQ =>
      tr('향은 주로 언제 입나요?', 'When do you usually wear scent?', '香りを\u200Bまとうのは、主に\u200Bいつですか？');
  static String get looksQ => tr('평소 옷차림은 어떤가요?', 'How do you usually dress?', 'ふだんの服装は？');
  static String get notesQ => tr('좋아하는 향이 있나요?', 'Any scents you love?', '好きな香りは\u200Bありますか？');
  static String get brandsQ => tr('좋아하는 브랜드가 있나요?', 'Any brands you love?', '好きなブランドは\u200Bありますか？');
  static String get groupsLabel => tr('계열', 'Scent families', '系統');
  static String get notesLabel => tr('노트', 'Notes', 'ノート');
  static String upTo(int n) => tr('$n개까지', 'Up to $n', '$nつまで');

  /// 되고 싶은 나의 선택지. 열쇠는 기분 태그.
  static const wishes = <String, L3>{
    '자신감': ('당당한 사람', 'Confident', '堂々とした人'),
    '차분함': ('차분한 사람', 'Calm', '落ち着いた人'),
    '행복함': ('함께 있으면 즐거운 사람', 'A joy to be around', '一緒にいると楽しい人'),
    '상쾌함': ('산뜻한 사람', 'Refreshing', 'さわやかな人'),
    '설레임': ('설레게 하는 사람', 'Heart-fluttering', 'ときめかせる人'),
    '힐링': ('편안한 사람', 'Comforting', '安らげる人'),
  };
}
