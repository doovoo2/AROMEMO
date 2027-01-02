import '../core/i18n.dart';
import 'character_report.dart';
import 'scent_character.dart' show ScentCharacter;
import 'scent_character_text.dart' show L3, trOf;

/// 이달의 향기 캐릭터 화면의 문구(3개 언어). 계산은 `character_report.dart`가 합니다.
///
/// 주인공은 향이 아니라 사람입니다. 일기에서 센 숫자만 쓰고, 등수나 남과 견준 말은 쓰지 않습니다.
/// `[[...]]` 안은 눌러서 그날들을 펼쳐 보는 숫자입니다([storyParts]로 나눕니다).
abstract final class ReportText {
  // ── 이렇게 지냈어요 ─────────────────────────────────────────

  static String get storyTitle => tr('이렇게 지냈어요', 'How you spent it', 'こんなふうに過ごしました');
  static String get storyHint => tr(
    '점선 친 숫자를 누르면 그날들이 펼쳐져요.',
    'Tap a dotted number to see those days.',
    '点線の数字をタップすると、その日々が開きます。',
  );

  static String _tap(int n) => tr('[[$n번]]', n == 1 ? '[[once]]' : '[[$n times]]', '[[$n回]]');

  /// 보고서의 사실들을 차례대로 문장으로. [storyParts]로 나눠 숫자만 누르게 합니다.
  static List<String> story(List<StoryFact> facts) {
    final met = facts.any((f) => f.kind == StoryKind.people);
    return [
      for (final f in facts)
        switch (f.kind) {
          StoryKind.people => people(f.logs.length, f.total),
          StoryKind.forMe => forMe(f.logs.length, f.total),
          StoryKind.impression => impression(f.logs.length, f.total, warm: f.warmSide!),
          StoryKind.moodWith => moodWith(f.mood!, f.purpose!, f.logs.length, f.total),
          StoryKind.night => night(f.logs.length, afterPeople: met),
          StoryKind.look => look(f.look!.label, f.logs.length),
          StoryKind.weather => weather(f.weather!, f.logs.length, f.total, warm: f.warmSide!),
        },
    ];
  }

  /// 사람들 앞에 서는 길(출근·외출·약속).
  static String people(int n, int total) => n == total
      ? tr(
          '향을 입은 ${_tap(n)} 모두 사람들 앞에 서는 길이었어요.',
          'You wore scent ${_tap(n)}, always on your way to face people.',
          '香りをまとった${_tap(n)}は、すべて人の前に出る時間でした。',
        )
      : tr(
          '향을 입은 순간이 $total번. 그중 ${_tap(n)}은 사람들 앞에 서는 길이었어요.',
          'You wore scent $total times, and ${_tap(n)} you were on your way to face people.',
          '香りをまとったのは$total回。そのうち${_tap(n)}は、人の前に出る時間でした。',
        );

  /// 사람을 만난 기록이 하나도 없을 때.
  static String forMe(int n, int total) => tr(
    '향을 입은 순간 $total번 가운데 ${_tap(n)}이 오롯이 나를 위한 시간이었어요.',
    'You wore scent $total times, and ${_tap(n)} it was purely for you.',
    '香りをまとった$total回のうち、${_tap(n)}は自分だけのための時間でした。',
  );

  static String impression(int n, int total, {required bool warm}) => warm
      ? tr(
          '어떤 모습으로 남고 싶었을까요? $total번 가운데 ${_tap(n)}은 포근한 인상이었어요. 가까이 온 사람에게 온기로 남는 쪽이죠.',
          'How did you want to be remembered? ${_cap(_tap(n))} out of $total you chose cozy, the kind that leaves warmth with anyone who comes close.',
          'どんなふうに覚えていてほしかったのでしょう。$total回のうち${_tap(n)}は、あたたかい印象。近くに来た人にぬくもりが残るタイプです。',
        )
      : tr(
          '어떤 모습으로 남고 싶었을까요? $total번 가운데 ${_tap(n)}은 산뜻한 인상이었어요. 지나간 자리에 맑은 공기가 남는 쪽이죠.',
          'How did you want to be remembered? ${_cap(_tap(n))} out of $total you chose fresh, the kind that leaves clear air wherever you pass.',
          'どんなふうに覚えていてほしかったのでしょう。$total回のうち${_tap(n)}は、さわやかな印象。通ったあとに澄んだ空気が残るタイプです。',
        );

  /// 기분과 그날의 일. [mood]·[purpose]는 태그(한국어 열쇠).
  static String moodWith(String mood, String purpose, int n, int total) {
    final day = trOf(_purposeDays[purpose] ?? (purpose, trData(purpose), trData(purpose)));
    final name = trData(mood);
    return n == total
        ? tr(
            '‘$name’을 적은 ${_tap(n)}은 모두 $day이었어요.',
            '${_cap(_tap(n))} you noted “$name”, and every time it was $day.',
            '「$name」と書いた${_tap(n)}は、すべて$dayでした。',
          )
        : tr(
            '‘$name’을 적은 $total번 가운데 ${_tap(n)}은 $day이었어요.',
            'You noted “$name” $total times, and ${_tap(n)} it was $day.',
            '「$name」と書いた$total回のうち${_tap(n)}は、$dayでした。',
          );
  }

  static const _purposeDays = <String, L3>{
    '데이트': ('데이트하는 날', 'a date', 'デートの日'),
    '친구들 모임': ('친구들을 만난 날', 'a day with friends', '友達と会った日'),
    '가족 모임': ('가족과 함께한 날', 'a day with family', '家族と過ごした日'),
    '동아리': ('동아리가 있는 날', 'a club day', 'サークルの日'),
    '출근·업무': ('일하는 날', 'a work day', '仕事の日'),
    '소개팅': ('새로운 사람을 만난 날', 'a blind date', '新しい人と会った日'),
    '혼자 시간': ('혼자 보낸 날', 'a day to yourself', 'ひとりで過ごした日'),
    '여행': ('여행하는 날', 'a travel day', '旅の日'),
    '기념일': ('기념하는 날', 'an anniversary', '記念日'),
  };

  /// 밤 9시가 넘어 나를 위해 뿌린 기록. [afterPeople]이면 앞에서 사람들 앞에 선 이야기를 했을 때.
  static String night(int n, {required bool afterPeople}) => afterPeople
      ? tr(
          '그렇다고 늘 누군가를 위한 건 아니었어요. 밤 9시가 넘어 나만을 위해 입은 향도 ${_tap(n)} 있었어요.',
          'It wasn’t always for someone else, though. ${_cap(_tap(n))}, past 9 at night, it was just for you.',
          'いつも誰かのためだったわけではありません。夜9時を過ぎて、自分だけのためにまとったのも${_tap(n)}。',
        )
      : tr(
          '밤 9시가 넘어 나만을 위해 입은 향이 ${_tap(n)} 있었어요.',
          '${_cap(_tap(n))}, past 9 at night, it was just for you.',
          '夜9時を過ぎて、自分だけのためにまとったのが${_tap(n)}。',
        );

  /// 일기 속 아바타가 가장 자주 입은 옷. [look]은 지금 언어의 옷 이름.
  static String look(String look, int n) => tr(
    '일기 속 내가 가장 자주 입은 옷은 ‘$look’. ${_tap(n)} 그 모습이었어요.',
    'In your diary, your go-to outfit was “$look”, worn ${_tap(n)}.',
    '日記の中でいちばんよく着ていたのは「$look」。${_tap(n)}、その姿でした。',
  );

  static String weather(ReportWeather day, int n, int total, {required bool warm}) {
    final (ko, en, ja) = _weatherDays[day]!;
    return warm
        ? tr(
            '$ko $total번 가운데 ${_tap(n)}은 포근한 인상을 골랐어요.',
            'On $en days you went cozy ${_tap(n)} out of $total.',
            '$jaの$total回のうち${_tap(n)}は、あたたかい印象を選びました。',
          )
        : tr(
            '$ko $total번 가운데 ${_tap(n)}은 산뜻한 인상을 골랐어요.',
            'On $en days you went fresh ${_tap(n)} out of $total.',
            '$jaの$total回のうち${_tap(n)}は、さわやかな印象を選びました。',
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

  // ── 자리마다 다른 나 ────────────────────────────────────────

  static String scenesTitle({required bool byPlace}) => byPlace
      ? tr('자리마다 다른 나', 'A different you in each place', '場所ごとに違うわたし')
      : tr('순간마다 다른 나', 'A different you in each moment', '時間ごとに違うわたし');
  static String get scenesHint => tr(
    '그날 입힌 옷과 적은 마음을 그대로 모았어요. 옆으로 밀어 넘겨 보세요.',
    'The outfits and moods you put in your diary. Swipe to see more.',
    'その日の服と気分をそのまま集めました。横にスワイプしてみてください。',
  );
  static String scenePlace(String label) => tr('$label의 나', label, '$labelのわたし');
  static String sceneCount(int n) => tr('$n번', enCount(n, 'time'), '$n回');
  static String get factMood => tr('마음', 'Mood', '気分');
  static String get factLook => tr('옷차림', 'Outfit', '服装');
  static String get factScent => tr('나를 감싼 향', 'Scent', 'まとった香り');
  static String get factLine => tr('내가 쓴 말', 'Your words', '書いた言葉');

  /// '차분함 2번'.
  static String times(String name, int n) => tr('$name $n번', '$name ×$n', '$name $n回');

  /// 나란히 적는 말. 일본어는 쉼표 모양이 다릅니다.
  static String list(Iterable<String> items) => items.join(L.isJa ? '、' : ', ');

  /// 그 자리에서 가장 자주 적은 기분 한 줄. [top]은 가장 많은 기분들, [only]면 다른 기분은 적지 않음.
  static String sceneMood(List<String> top, {required bool only}) {
    final a = trOf(moodWords[top.first]!);
    if (top.length > 1) {
      final b = trOf(moodWords[top[1]]!);
      return tr('$a 날도 $b 날도 있었어요.', 'Some days $a, some days $b.', '$a日も、$b日もありました。');
    }
    return only
        ? tr('늘 $a 나였어요.', 'Always the $a you.', 'いつも$aわたしでした。')
        : tr('$a 내가 가장 자주 나왔어요.', 'Mostly the $a you.', 'いちばん多かったのは、$aわたし。');
  }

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
  static String warmShare(int percent) =>
      tr('포근한 인상 $percent%', 'Cozy $percent%', 'あたたかい印象 $percent%');
  static String forMeShare(int percent) =>
      tr('나를 위한 순간 $percent%', 'For yourself $percent%', '自分のための時間 $percent%');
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
    '날짜를 누르면 그날의 나를, 마음을 누르면 그런 날만 볼 수 있어요.',
    'Tap a date to see that day, or a mood to see only those days.',
    '日付をタップするとその日のわたし、気分をタップするとその日だけが見られます。',
  );
  static String get noMood => tr('마음은 안 적었어요', 'No mood noted', '気分は書いていません');

  // ── 되고 싶은 나 ────────────────────────────────────────────

  static String get wishTitle =>
      tr('되고 싶은 나, 지금의 나', 'Who you want to be, who you were', 'なりたいわたし、今のわたし');
  static String get wishHint => tr(
    '취향 카드에 적은 답과 실제 일기를 나란히 봐요.',
    'Your taste card next to your actual diary.',
    '好みカードの答えと、実際の日記を並べて見られます。',
  );
  static String get wishInvite => tr(
    '되고 싶은 나를 골라 두면 실제 일기와 나란히 보여 드려요.',
    'Pick who you want to be, and see it next to your diary.',
    'なりたいわたしを選ぶと、実際の日記と並べて見られます。',
  );

  /// '당당한 나'.
  static String meAs(String mood) {
    final w = trOf(moodWords[mood]!);
    return tr('$w 나', 'The $w you', '$wわたし');
  }

  static String wishCount(int n, String? place) => place == null
      ? tr('$n번', enCount(n, 'time'), '$n回')
      : tr('$n번 · 주로 $place', '${enCount(n, 'time')} · mostly $place', '$n回 · 主に$place');

  /// [shy]는 가장 적게 만난 되고 싶은 나(2번 이하). 없으면 null.
  static String wishLine(String? shy) => shy == null
      ? tr('되고 싶던 모습 그대로\n지냈네요.', 'You spent it just\nthe way you hoped.', 'なりたかった姿のまま、\n過ごせましたね。')
      : tr(
          '${trOf(moodWords[shy]!)} 나는 아직 조금 수줍네요.\n다음에는 더 자주 만나 봐요.',
          'The ${trOf(moodWords[shy]!)} you is still a little shy.\nLet’s meet more often.',
          '${trOf(moodWords[shy]!)}わたしは、まだ少し照れ屋。\n次はもっと会えますように。',
        );

  /// 취향 카드의 나머지 답 가운데 하나(때·옷차림·향·브랜드)와 실제 횟수.
  static String get answersTitle => tr('그 밖에 적은 답', 'Your other answers', 'ほかの答え');
  static String answerCount(int n) => n == 0
      ? tr('이번엔 없었어요', 'Not this time', '今回はありませんでした')
      : tr('일기에서 $n번', '${enCount(n, 'time')} in your diary', '日記では$n回');

  // ── 내가 쓴 말 · Top 5 ───────────────────────────────────────

  static String get linesTitle => tr('내가 쓴 말', 'In your own words', 'わたしが書いた言葉');
  static String get linesHint => tr(
    '일기에서 그대로 가져왔어요. 공유 카드에는 들어가지 않아요.',
    'Straight from your diary. It never goes on the share card.',
    '日記からそのまま。シェアカードには載りません。',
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
    tr('자리마다 달라지는 나', 'A different you in each place', '場所ごとに違うわたし'),
    tr('마음 달력과 내가 쓴 말', 'Mood calendar and your own words', '気分カレンダーと書いた言葉'),
    tr('되고 싶은 나와 지금의 나', 'Who you want to be, who you were', 'なりたいわたしと今のわたし'),
    tr('나를 담은 향수병과 달마다 모이는 선반', 'You in a bottle, and a shelf that fills', 'わたしを詰めた香水瓶と棚'),
    tr('잘 맞는 캐릭터와 상극 캐릭터', 'Your best match and total opposite', '相性ぴったりと正反対のキャラ'),
    tr('나의 Top 5와 지난 발자국', 'Your Top 5 and past steps', 'わたしのTop 5とこれまでの足あと'),
  ];

  /// 영어 줄의 첫 글자를 크게('vanilla' → 'Vanilla').
  static String cap(String s) => _cap(s);

  static String _cap(String s) =>
      L.isEn ? s.replaceFirstMapped(RegExp(r'^(\[\[)?[a-z]'), (m) => m[0]!.toUpperCase()) : s;
}

/// `[[...]]`로 적은 눌러 보는 숫자를 나눕니다. [tap]이면 누를 수 있는 글.
List<({String text, bool tap})> storyParts(String line) => [
  for (final (i, part) in line.split(RegExp(r'\[\[|\]\]')).indexed)
    if (part.isNotEmpty) (text: part, tap: i.isOdd),
];

/// 취향 카드(선택 설문)의 문구.
abstract final class TasteText {
  static String get title => tr('취향 카드', 'Taste card', '好みカード');
  static String get lead => tr(
    '어떤 나로 보이고 싶은지 적어 두는 카드예요. 캐릭터 화면에서 실제 일기와 나란히 보여 드려요.',
    'A card for the you you’d like to show. Your character page puts it next to your diary.',
    'どんなわたしに見られたいかを書いておくカードです。キャラの画面で、実際の日記と並べて見られます。',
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
      tr('어떤 사람으로 기억되고 싶나요?', 'How do you want to be remembered?', 'どんな人として覚えていてほしいですか？');
  static String get whenQ =>
      tr('향은 주로 언제 입나요?', 'When do you usually wear scent?', '香りをまとうのは、主にいつですか？');
  static String get looksQ => tr('평소 옷차림은 어떤가요?', 'How do you usually dress?', 'ふだんの服装は？');
  static String get notesQ => tr('좋아하는 향이 있나요?', 'Any scents you love?', '好きな香りはありますか？');
  static String get brandsQ => tr('좋아하는 브랜드가 있나요?', 'Any brands you love?', '好きなブランドはありますか？');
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
