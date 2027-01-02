import '../core/format.dart';
import '../core/i18n.dart';
import 'diary_place.dart';
import 'models.dart';
import 'notes.dart';
import 'record_tags.dart';
import 'scent_character_text.dart';
import 'weather_recommender.dart';

/// 이달의 향기 캐릭터: 한 달 기록을 세 가지로 나눠 8가지 캐릭터 중 하나를 고릅니다.
///
/// 향(포근/산뜻) × 고르는 버릇(한 병 단골/이것저것 탐험) × 뿌리는 이유(나를 위해/만남을 위해).
/// 모두 기기 안에서 기록으로만 계산하고, 어디에도 보내거나 따로 저장하지 않습니다.
enum ScentCharacter {
  blanket(true, true, true, DiaryPlace.myRoom, '바닐라'),
  scarf(true, true, false, DiaryPlace.restaurant, '앰버'),
  nightExplorer(true, false, true, DiaryPlace.bedroom, '카카오'),
  coat(true, false, false, DiaryPlace.hotel, '시나몬'),
  whiteTee(false, true, true, DiaryPlace.bathroom, '화이트 머스크'),
  lemon(false, true, false, DiaryPlace.entrance, '레몬'),
  wanderer(false, false, true, DiaryPlace.park, '무화과'),
  playlist(false, false, false, DiaryPlace.hanRiver, '자몽');

  const ScentCharacter(this.warm, this.regular, this.forMe, this.place, this.note);

  /// 포근한 향(우디·앰버·바닐라·머스크)인지, 산뜻한 향(시트러스·그린·플로럴)인지.
  final bool warm;

  /// 한 병을 자주 고르는지, 이것저것 꺼내는지.
  final bool regular;

  /// 나를 위해 뿌리는지, 만남을 위해 뿌리는지.
  final bool forMe;

  /// 캐릭터 그림의 배경과 상징 노트.
  final DiaryPlace place;
  final String note;

  static ScentCharacter of({required bool warm, required bool regular, required bool forMe}) =>
      values.firstWhere((c) => c.warm == warm && c.regular == regular && c.forMe == forMe);

  DiarySceneSpec get scene => (place: place, phase: DayPhase.day);
  NoteInfo get noteArt => noteInfo(note);

  String get name => trOf(kCharacterNames[this]!);

  /// 캐릭터를 소개하는 두 줄. 같은 캐릭터를 다시 만나면 다음 문장이 나옵니다.
  String saying(int turn) => trOf(kCharacterSayings[this]![turn % kCharacterSayings[this]!.length]);

  /// 세 가지 갈래 이름.
  List<String> get axes => [
    warm ? tr('포근한 향', 'Cozy scents', 'あたたかい香り') : tr('산뜻한 향', 'Fresh scents', 'さわやかな香り'),
    regular
        ? tr('한 병 단골', 'One-bottle regular', 'いつもの1本')
        : tr('이것저것 탐험', 'Always exploring', 'あれこれ探検'),
    forMe ? tr('나를 위해', 'For me', '自分のために') : tr('만남을 위해', 'For seeing people', '会う人のために'),
  ];

  List<String> get traits => [for (final t in kCharacterTraits[this]!) trOf(t)];

  /// 잘 맞는 캐릭터: 좋아하는 향과 뿌리는 이유는 같고, 고르는 버릇만 다릅니다.
  ScentCharacter get match => of(warm: warm, regular: !regular, forMe: forMe);
  String get matchLine => trOf(kCharacterMatchLines[this]!);

  /// 상극 캐릭터: 세 가지가 모두 반대입니다.
  ScentCharacter get opposite => of(warm: !warm, regular: !regular, forMe: !forMe);
  String get oppositeLine => trOf(kCharacterOppositeLines[this]!);
}

/// 노트 계열의 온도: 포근하면 +, 산뜻하면 −.
double _warmthOf(NoteKind kind) => switch (kind) {
  NoteKind.woody ||
  NoteKind.smoky ||
  NoteKind.amber ||
  NoteKind.sweet ||
  NoteKind.leather ||
  NoteKind.spicy => 1,
  NoteKind.musk => 0.5,
  NoteKind.other => 0,
  NoteKind.floral || NoteKind.fruity => -0.5,
  NoteKind.citrus || NoteKind.green || NoteKind.herbal || NoteKind.aquatic => -1,
};

double _meanWarmth(List<String> notes) => notes.isEmpty
    ? 0
    : notes.fold<double>(0, (sum, n) => sum + _warmthOf(noteInfo(n).kind)) / notes.length;

/// 포근한 향수인지. 대표 노트로 보고, 반반이면 전체 노트를 카탈로그 가운데 값(0.12)과 견줍니다.
/// 이 기준으로 카탈로그 향수가 포근 49%, 산뜻 51%로 나뉩니다(12-26에 잰 값).
bool isWarmScent(Perfume p) {
  final signature = _meanWarmth(p.signatureNotes);
  if (signature != 0) return signature > 0;
  return _meanWarmth([...p.top, ...p.middle, ...p.base]) > 0.12;
}

const _meetingPurposes = {'데이트', '친구들 모임', '가족 모임', '동아리', '출근·업무', '소개팅', '기념일'};

/// 이 기록이 나를 위한 것인지(true), 만남을 위한 것인지(false). 알 수 없으면 null.
bool? isForMe(SprayLog log) {
  final tags = log.tags.map(normalizeRecordTag).toSet();
  if (tags.contains('혼자 시간')) return true;
  if (tags.any(_meetingPurposes.contains)) return false;
  return occasionForMe(log.occasion) ??
      (DiaryPlace.tagged(log.tags) == DiaryPlace.myRoom ? true : null);
}

bool? occasionForMe(Occasion occasion) => switch (occasion) {
  Occasion.afterShower || Occasion.afterWorkout || Occasion.bedtime => true,
  Occasion.beforeWork || Occasion.goingOut || Occasion.beforeDate => false,
  Occasion.custom => null,
};

/// 캐릭터 하나가 나오는 데 필요한 기록 수. 이보다 적으면 유형이 너무 쉽게 바뀝니다.
const int kCharacterMinLogs = 15;

/// 첫 캐릭터는 첫 기록에서 이만큼 지난 뒤에 만납니다.
const int kCharacterFirstDays = 30;

/// 장소마다 기록할 때 고르는 장소 태그('집', '카페' …).
final _placeTags = {
  for (final tag in RecordTagCategory.place.presets.reversed) ?DiaryPlace.tagged([tag]): tag,
};

/// 장소 이름. 기록에서 고른 태그와 같은 말로 적고, 태그에 없는 방(욕실·침실 …)만 그림 이름을 씁니다.
String characterPlaceLabel(DiaryPlace place) =>
    _placeTags[place] == null ? place.label : trData(_placeTags[place]!);

/// 기분을 올리는 태그가 아니라 가라앉은 기분. 공유할 때 따로 뺄 수 있습니다.
const kLowMoods = {'우울함', '외로움', '피곤함'};

/// 캐릭터를 고른 이유 한 줄.
class CharacterReason {
  const CharacterReason(this.kind, this.text);

  final CharacterReasonKind kind;
  final String text;
}

enum CharacterReasonKind {
  choice('고른 향', 'Pick', '選んだ香り'),
  weather('날씨', 'Weather', '天気'),
  mood('기분', 'Mood', '気分'),
  place('장소', 'Place', '場所'),
  note('노트', 'Note', 'ノート'),
  when('시간', 'Timing', 'タイミング');

  const CharacterReasonKind(this.ko, this.en, this.ja);
  final String ko;
  final String en;
  final String ja;
  String get label => tr(ko, en, ja);
}

typedef CharacterMeasures = ({double warmShare, double spread, double? forMeShare});

/// 동률이면 먼저 나오는 날씨를 고릅니다.
enum ReportWeather {
  cold,
  hot,
  rain,
  snow,
  clear,
  cloudy;

  String get _when => switch (this) {
    cold => tr('추운 날엔', 'On cold days', '寒い日は'),
    hot => tr('더운 날엔', 'On hot days', '暑い日は'),
    rain => tr('비 오는 날엔', 'On rainy days', '雨の日は'),
    snow => tr('눈 오는 날엔', 'On snowy days', '雪の日は'),
    clear => tr('맑은 날엔', 'On clear days', '晴れた日は'),
    cloudy => tr('흐린 날엔', 'On cloudy days', 'くもりの日は'),
  };
}

/// 한 번의 결과: 기간과 그 기간의 기록으로 정한 캐릭터.
class CharacterResult {
  CharacterResult._({
    required this.number,
    required this.start,
    required this.end,
    required this.logs,
    required this.turn,
    required this.character,
    required this.measures,
    required this._byId,
  });

  /// 몇 번째로 만난 캐릭터인지(1부터).
  final int number;

  /// 기간: [start] 이상 [end] 미만.
  final DateTime start;
  final DateTime end;
  final List<SprayLog> logs;

  /// 같은 캐릭터를 이전에 몇 번 만났는지. 소개 문장을 돌려 씁니다.
  final int turn;
  final CharacterMeasures measures;
  final ScentCharacter character;
  final Map<String, Perfume> _byId;

  bool get isFirst => number == 1;

  String get saying => character.saying(turn);

  DateTime get _lastDay => DateTime(end.year, end.month, end.day - 1);

  /// '1월의 향기 캐릭터'. 기록이 모자라 여러 달을 합쳤으면 '1월~2월의 향기 캐릭터'.
  String get title {
    if (isFirst) return tr('첫 향기 캐릭터', 'My First Scent Character', 'はじめての香りキャラ');
    return tr('$months의 향기 캐릭터', '$months Scent Character', '$monthsの香りキャラ');
  }

  /// '1월' 또는 '1월~2월'.
  String get months {
    final (a, b) = (start.month, _lastDay.month);
    return a == b
        ? tr('$a월', monthShortEn(a), '$a月')
        : tr('$a월~$b월', '${monthShortEn(a)}–${monthShortEn(b)}', '$a月〜$b月');
  }

  /// '12월 10일 ~ 1월 8일'.
  String get periodLabel =>
      '${formatMonthDay(start)} ${tr('~', '–', '〜')} ${formatMonthDay(logs.last.sprayedAt.isAfter(_lastDay) ? logs.last.sprayedAt : _lastDay)}';

  /// 삭제된 향수는 건너뛰고, 레이어링 순서대로 돌려줍니다.
  Iterable<Perfume> perfumesOf(SprayLog log) =>
      log.allPerfumeIds.map((id) => _byId[id]).whereType<Perfume>();

  /// 기간에 꺼낸 향수 가짓수와, 가장 자주 고른 향수·횟수.
  late final Map<String, int> _wears = _count(logs.expand((l) => perfumesOf(l).map((p) => p.id)));
  int get perfumeCount => _wears.length;
  late final (Perfume, int) topPerfume = () {
    final (id, n) = _top(_wears)!;
    return (_byId[id]!, n);
  }();

  /// 가장 자주 만난 노트와, 그 노트가 들어 있던 기록 수.
  late final (String, int)? topNote = _top(
    _count(logs.expand((l) => perfumesOf(l).expand((p) => p.signatureNotes).toSet())),
  );

  late final Map<String, int> _moods = _count(
    logs.expand(
      (l) => l.tags
          .map(normalizeRecordTag)
          .where((t) => categoryOfRecordTag(t) == RecordTagCategory.mood)
          .toSet(),
    ),
  );

  /// 가장 자주 적은 기분부터.
  List<String> get moods => _ranked(_moods);

  late final Map<DiaryPlace, int> _places = _count(
    logs.map((l) => DiaryPlace.tagged(l.tags)).whereType<DiaryPlace>(),
  );

  /// 태그로 적은 장소만, 자주 간 곳부터.
  List<DiaryPlace> get places => _ranked(_places);

  late final Map<Occasion, int> _occasions = _count(logs.map((l) => l.occasion));

  /// 무료로도 보이는 이유 한 줄: 고르는 버릇.
  CharacterReason get freeReason {
    final total = logs.length;
    if (!character.regular) {
      return CharacterReason(
        CharacterReasonKind.choice,
        tr(
          '향을 $perfumeCount가지나 꺼냈어요. 기록은 $total번이고요.',
          '$perfumeCount different scents in $total logs.',
          '$total回の記録で、$perfumeCount種類の香りを選びました。',
        ),
      );
    }
    final (perfume, n) = topPerfume;
    return CharacterReason(
      CharacterReasonKind.choice,
      tr(
        '가장 자주 고른 향은 ‘${perfume.nameLocal}’.\n$total번 중 $n번이에요.',
        'Your go-to was ‘${perfume.nameLocal}’: $n of $total times.',
        'いちばん選んだのは「${perfume.nameLocal}」。\n$total回のうち$n回です。',
      ),
    );
  }

  /// PRO에서 보이는 나머지 이유. 적은 것이 없는 항목은 지어내지 않고 뺍니다.
  List<CharacterReason> get proReasons {
    final weather = _weatherLine();
    final total = logs.length;
    final mood = _top(_moods);
    final place = _top(_places);
    final note = topNote;
    final (occasion, times) = _top(_occasions)!;
    return [
      if (weather != null) CharacterReason(CharacterReasonKind.weather, weather),
      if (mood != null && mood.$2 >= 2)
        CharacterReason(
          CharacterReasonKind.mood,
          _mostly(
            tr(
              '‘${trData(mood.$1)}’ 태그를 단 날엔',
              'On days tagged “${trData(mood.$1)}”',
              '「${trData(mood.$1)}」の日は',
            ),
            logs.where((l) => l.tags.map(normalizeRecordTag).contains(mood.$1)),
          ),
        ),
      if (place != null && place.$2 >= 2)
        CharacterReason(
          CharacterReasonKind.place,
          _mostly(
            tr(
              '${characterPlaceLabel(place.$1)}에서는',
              'On days tagged “${characterPlaceLabel(place.$1)}”',
              '「${characterPlaceLabel(place.$1)}」の日は',
            ),
            logs.where((l) => DiaryPlace.tagged(l.tags) == place.$1),
          ),
        ),
      if (note != null)
        CharacterReason(
          CharacterReasonKind.note,
          tr(
            '가장 자주 만난 노트는 ${trData(note.$1)}.\n$total번 중 ${note.$2}번이에요.',
            'The note you met most was ${trData(note.$1)}: ${note.$2} of $total times.',
            'いちばん多く出会ったノートは${trData(note.$1)}。\n$total回のうち${note.$2}回です。',
          ),
        ),
      if (occasion != Occasion.custom)
        CharacterReason(
          CharacterReasonKind.when,
          tr(
            '가장 자주 뿌린 때는 ${occasion.label}.\n$total번 중 $times번이에요.',
            '${occasion.label} was your favorite moment: $times of $total times.',
            'いちばん多かったのは${occasion.label}。\n$total回のうち$times回です。',
          ),
        ),
    ];
  }

  /// 한쪽으로 가장 쏠린 날씨. 이유 문장과 보고서가 같은 기록을 씁니다.
  late final (ReportWeather, List<SprayLog>)? weatherGroup = () {
    final buckets = {for (final w in ReportWeather.values) w: <SprayLog>[]};
    for (final log in logs) {
      final temp = log.weatherTempC;
      if (temp != null && temp < 10) buckets[ReportWeather.cold]!.add(log);
      if (temp != null && temp >= 25) buckets[ReportWeather.hot]!.add(log);
      final sky = switch (WeatherKind.ofLog(log)) {
        WeatherKind.rain || WeatherKind.storm => ReportWeather.rain,
        WeatherKind.snow => ReportWeather.snow,
        WeatherKind.clear => ReportWeather.clear,
        WeatherKind.cloudy => ReportWeather.cloudy,
        _ => null,
      };
      if (sky != null) buckets[sky]!.add(log);
    }
    (ReportWeather, List<SprayLog>)? best;
    var bestShare = 0.0;
    for (final MapEntry(key: day, value: hits) in buckets.entries) {
      if (hits.length < 3) continue;
      final share = _leaning(hits).$2 / hits.length;
      if (share > bestShare) {
        bestShare = share;
        best = (day, hits);
      }
    }
    return best;
  }();

  String? _weatherLine() => switch (weatherGroup) {
    (final weather, final hits) => _mostly(weather._when, hits),
    null => null,
  };

  /// [some] 기록에서 절반 넘게 고른 향수 이름. 없으면 포근한 향·산뜻한 향 중 많은 쪽.
  (String, int) _leaning(Iterable<SprayLog> some) {
    final (id, n) = _top(_count(some.expand((l) => perfumesOf(l).map((p) => p.id))))!;
    if (n * 2 > some.length) {
      final name = _byId[id]!.nameLocal;
      return (tr('‘$name’', '‘$name’', '「$name」'), n);
    }
    final warm = some.where((l) => isWarmScent(perfumesOf(l).first)).length;
    return warm * 2 >= some.length
        ? (tr('포근한 향', 'cozy scents', 'あたたかい香り'), warm)
        : (tr('산뜻한 향', 'fresh scents', 'さわやかな香り'), some.length - warm);
  }

  String _mostly(String when, Iterable<SprayLog> some) {
    final (what, n) = _leaning(some);
    final total = some.length;
    if (n == total) {
      return tr(
        '$when 늘 $what.\n$total번 모두 그랬어요.',
        '$when, always $what: all $total times.',
        '$whenいつも$what。\n全$total回です。',
      );
    }
    // 포근한 향과 산뜻한 향이 꼭 반반이면 '주로'라고 하지 않습니다.
    if (n * 2 == total) {
      return tr(
        '$when 절반이 $what.\n$total번 중 $n번이에요.',
        '$when, half were $what: $n of $total times.',
        '$when半分が$what。\n$total回のうち$n回です。',
      );
    }
    return tr(
      '$when 주로 $what.\n$total번 중 $n번이에요.',
      '$when, mostly $what: $n of $total times.',
      '$when主に$what。\n$total回のうち$n回です。',
    );
  }

  /// 성격 소개의 앞부분: '바닐라 향을 자주 뿌리고 카페에 자주 간 당신은'. 무료 화면에는 여기까지만 보입니다.
  /// 일본어는 낱말 가운데서 줄이 바뀌지 않게 '、' 뒤에서 줄을 나눕니다.
  String get introLead {
    final note = topNote?.$1;
    final clause = trOf(_spot.$1);
    if (note == null) {
      return tr(
        '좋아하는 향을 자주 뿌리고 $clause 당신은',
        'You spray what you love and $clause.',
        '好きな香りをよく選び、\n$clauseあなたは、',
      );
    }
    final n = trData(note);
    return tr(
      '$n 향을 자주 뿌리고 $clause 당신은',
      'You reach for $n a lot and $clause.',
      '$nの香りをよく選び、\n$clauseあなたは、',
    );
  }

  /// 성격 소개의 뒷부분: '달콤한 바닐라 라떼를 마시는 잔잔한 타입이에요.'
  String get introPunch {
    final note = topNote?.$1;
    final group = CharacterNoteGroup.of(note == null ? NoteKind.other : noteInfo(note).kind);
    final image = trOf(kCharacterImages[_spot.$2]![group]!)
        .replaceAll('{n}', note == null ? '' : trData(note));
    final mood = trOf(
      kCharacterMoods[moods.firstOrNull] ??
          (character.regular ? kCharacterSteadyMood : kCharacterCuriousMood),
    );
    return tr('$image $mood 타입이에요.', 'You’re the $mood type who $image.', '$image、\n$moodタイプです。');
  }

  /// 소개 글에 쓸 장소. 세 번 넘게 적은 장소가 없으면 가장 자주 뿌린 때로 대신합니다.
  late final (L3, CharacterSpot) _spot = () {
    final place = _top(_places);
    if (place != null && place.$2 >= 3) {
      return (kCharacterPlaceClauses[place.$1]!, CharacterSpot.ofPlace(place.$1));
    }
    final (occasion, _) = _top(_occasions)!;
    return (kCharacterOccasionClauses[occasion]!, CharacterSpot.ofOccasion(occasion));
  }();

  /// 바로 전 캐릭터 [before]와 견준 한 줄.
  String changeFrom(CharacterResult before) {
    final (a, b) = (before.character, character);
    return trOf(
      a == b
          ? kChangeSame
          : a.warm != b.warm
          ? (b.warm ? kChangeToWarm : kChangeToFresh)
          : a.regular != b.regular
          ? (b.regular ? kChangeToRegular : kChangeToExplorer)
          : (b.forMe ? kChangeToMe : kChangeToMeeting),
    );
  }
}

/// 지금까지 만난 캐릭터와, 다음 캐릭터를 기다리는 상태.
class CharacterTimeline {
  const CharacterTimeline({
    required this.results,
    required this.waitingLogs,
    required this.nextDate,
    required this.waitingWarm,
  });

  /// 오래된 순서.
  final List<CharacterResult> results;

  /// 다음 캐릭터를 위해 모인 기록 수.
  final int waitingLogs;

  /// 다음 캐릭터를 만날 수 있는 날. 첫 기록이 없거나, 날짜는 지났고 기록만 모자라면 null.
  final DateTime? nextDate;

  /// 모인 기록 중 포근한 향의 수.
  final int waitingWarm;

  CharacterResult? get latest => results.lastOrNull;
}

/// [logs]에서 지금([now])까지의 캐릭터를 모두 계산합니다.
///
/// 첫 캐릭터는 첫 기록에서 30일이 지나고 기록이 15개가 되면 바로 나오고, 그다음부터는 매달 1일에 나옵니다.
/// 그달 기록이 15개보다 적으면 다음 달 기록까지 합칩니다. 기록 하나는 한 번만 씁니다.
CharacterTimeline characterTimeline(List<SprayLog> logs, Map<String, Perfume> byId, DateTime now) {
  final usable = [
    for (final l in logs)
      if (!l.sprayedAt.isAfter(now) && l.allPerfumeIds.any(byId.containsKey)) l,
  ]..sort((a, b) => a.sprayedAt.compareTo(b.sprayedAt));

  final results = <CharacterResult>[];
  void add(DateTime start, DateTime end, List<SprayLog> part) {
    final measures = _measure(part, byId);
    final character = _characterOf(measures);
    results.add(
      CharacterResult._(
        number: results.length + 1,
        start: start,
        end: end,
        logs: part,
        turn: results.where((r) => r.character == character).length,
        character: character,
        measures: measures,
        byId: byId,
      ),
    );
  }

  CharacterTimeline waiting(List<SprayLog> part, DateTime? next) => CharacterTimeline(
    results: results,
    waitingLogs: part.length,
    nextDate: next,
    waitingWarm: part.where((l) => _isWarmLog(l, byId)).length,
  );

  if (usable.isEmpty) return waiting(const [], null);

  final first = usable.first.sprayedAt;
  final firstDay = DateTime(first.year, first.month, first.day);
  final firstReady = DateTime(first.year, first.month, first.day + kCharacterFirstDays);
  var used = usable.where((l) => l.sprayedAt.isBefore(firstReady)).length;
  var start = firstReady;
  if (now.isBefore(firstReady)) return waiting(usable, firstReady);
  if (used < kCharacterMinLogs) {
    // 날짜는 지났으므로 15번째 기록이 생기는 순간 만납니다.
    if (usable.length < kCharacterMinLogs) return waiting(usable, null);
    used = kCharacterMinLogs;
    final last = usable[used - 1].sprayedAt;
    start = DateTime(last.year, last.month, last.day + 1);
  }
  add(firstDay, start, usable.sublist(0, used));

  while (true) {
    var end = DateTime(start.year, start.month + 1);
    late List<SprayLog> part;
    while (true) {
      part = [
        for (final l in usable.skip(used))
          if (l.sprayedAt.isBefore(end)) l,
      ];
      if (now.isBefore(end)) return waiting(part, end);
      if (part.length >= kCharacterMinLogs) break;
      end = DateTime(end.year, end.month + 1);
    }
    add(start, end, part);
    used += part.length;
    start = end;
  }
}

bool _isWarmLog(SprayLog log, Map<String, Perfume> byId) =>
    isWarmScent(log.allPerfumeIds.map((id) => byId[id]).whereType<Perfume>().first);

/// 기록 묶음으로 캐릭터를 정합니다. [logs]는 비어 있지 않고, 향수를 찾을 수 있는 기록이어야 합니다.
ScentCharacter characterFor(List<SprayLog> logs, Map<String, Perfume> byId) =>
    _characterOf(_measure(logs, byId));

ScentCharacter _characterOf(CharacterMeasures m) => ScentCharacter.of(
  warm: m.warmShare >= 0.5,
  regular: m.spread < 3,
  forMe: m.forMeShare == null || m.forMeShare! >= 0.4,
);

CharacterMeasures _measure(List<SprayLog> logs, Map<String, Perfume> byId) {
  final warm = logs.where((l) => _isWarmLog(l, byId)).length;
  // 자주 고른 향이 몇 병이나 되는지(한 병만 쓰면 1, 다섯 병을 고르게 쓰면 5). 3병보다 적으면 단골입니다.
  final wears = _count(logs.expand((l) => l.allPerfumeIds.where(byId.containsKey)));
  final total = wears.values.fold<int>(0, (a, b) => a + b);
  final spread = 1 / wears.values.fold<double>(0, (sum, n) => sum + (n / total) * (n / total));
  // 나가기 전에 뿌리는 사람이 많아, 나를 위한 기록이 열 번 중 네 번이면 '나를 위해'로 봅니다.
  final reasons = logs.map(isForMe).whereType<bool>().toList();
  return (
    warmShare: warm / logs.length,
    spread: spread,
    forMeShare: reasons.isEmpty ? null : reasons.where((me) => me).length / reasons.length,
  );
}

Map<T, int> _count<T>(Iterable<T> items) {
  final counts = <T, int>{};
  for (final item in items) {
    counts.update(item, (n) => n + 1, ifAbsent: () => 1);
  }
  return counts;
}

/// 가장 많은 것. 같으면 먼저 나온 것.
(T, int)? _top<T>(Map<T, int> counts) {
  MapEntry<T, int>? best;
  for (final e in counts.entries) {
    if (best == null || e.value > best.value) best = e;
  }
  return best == null ? null : (best.key, best.value);
}

/// 많은 순서. 같으면 먼저 나온 순서.
List<T> _ranked<T>(Map<T, int> counts) {
  final keys = counts.keys.toList();
  return [...keys]..sort((a, b) {
    final byCount = counts[b]!.compareTo(counts[a]!);
    return byCount != 0 ? byCount : keys.indexOf(a).compareTo(keys.indexOf(b));
  });
}

/// 최근 1주일 기록으로 쓰는 재미있는 한 줄과, 그 주를 대표하는 노트. 기록이 없으면 null.
({String text, String? note})? weeklyScentLine(
  List<SprayLog> logs,
  Map<String, Perfume> byId,
  DateTime now,
) {
  final from = DateTime(now.year, now.month, now.day - 6);
  final to = DateTime(now.year, now.month, now.day + 1);
  final week = [
    for (final l in logs)
      if (!l.sprayedAt.isBefore(from) && l.sprayedAt.isBefore(to) && byId[l.perfumeId] != null) l,
  ];
  if (week.isEmpty) return null;

  String? noteOf(Iterable<SprayLog> some) =>
      _top(_count(some.map((l) => byId[l.perfumeId]!.signatureNotes.firstOrNull).nonNulls))?.$1;
  bool weekend(SprayLog l) => l.sprayedAt.weekday >= DateTime.saturday;

  final note = noteOf(week);
  final n = note == null ? null : trData(note);
  if (week.length == 1) return (text: trOf(kWeekOnce), note: note);

  final lines = <String>[];
  String fill(L3 text, Map<String, String> values) {
    final line = values.entries.fold(trOf(text), (s, e) => s.replaceAll('{${e.key}}', e.value));
    // 영어 노트 이름은 소문자라, 줄 첫머리에 오면 대문자로 시작합니다.
    return L.isEn
        ? line
              .split('\n')
              .map((l) => l.isEmpty ? l : l[0].toUpperCase() + l.substring(1))
              .join('\n')
        : line;
  }

  // 평일과 주말에 고른 향이 다를 때.
  final weekdays = week.where((l) => !weekend(l)).toList();
  final weekends = week.where(weekend).toList();
  final (a, b) = (noteOf(weekdays), noteOf(weekends));
  if (weekdays.length >= 2 &&
      a != null &&
      b != null &&
      !weekdays.any((l) => byId[l.perfumeId]!.signatureNotes.firstOrNull == b)) {
    lines.add(fill(kWeekSplit, {'a': trData(a), 'b': trData(b)}));
  }
  // 한 향수를 여러 날 뿌렸을 때.
  final days = _count(
    {for (final l in week) (l.perfumeId, l.sprayedAt.month * 100 + l.sprayedAt.day)}
        .map((e) => e.$1),
  );
  final (often, most) = _top(days)!;
  final oftenNote = byId[often]!.signatureNotes.firstOrNull;
  if (most >= 3 && oftenNote != null) {
    lines.add(fill(kWeekStreak, {'n': trData(oftenNote), 'd': '$most'}));
  }
  // 가장 추운 날·더운 날과 비 오는 날에 뿌린 향.
  final measured = week.where((l) => l.weatherTempC != null).toList()
    ..sort((a, b) => a.weatherTempC!.compareTo(b.weatherTempC!));
  if (measured.isNotEmpty) {
    final (low, high) = (measured.first.weatherTempC!.round(), measured.last.weatherTempC!.round());
    final (cold, hot) = (noteOf([measured.first]), noteOf([measured.last]));
    if (low < 0 && cold != null) {
      lines.add(fill(kWeekFreezing, {'n': trData(cold), 't': '${low.abs()}'}));
    }
    if (high >= 30 && hot != null) {
      lines.add(fill(kWeekHot, {'n': trData(hot), 't': '$high'}));
    }
  }
  final rainy = week.where(
    (l) => const {WeatherKind.rain, WeatherKind.storm}.contains(WeatherKind.ofLog(l)),
  );
  final wet = rainy.length >= 2 ? noteOf(rainy) : null;
  if (wet != null) lines.add(fill(kWeekRain, {'n': trData(wet)}));
  if (days.length >= 5) lines.add(fill(kWeekMany, {'d': '${days.length}'}));
  if (lines.isEmpty) return n == null ? null : (text: fill(kWeekPlain, {'n': n}), note: note);

  // 같은 버릇이 이어져도 매주 같은 말만 나오지 않게 주마다 돌려 씁니다.
  final weekNumber =
      DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(2024)).inDays ~/ 7;
  return (text: lines[weekNumber % lines.length], note: note);
}
