import '../core/i18n.dart';
import 'avatar.dart';
import 'avatar_looks.dart';
import 'character_report.dart';
import 'diary_place.dart';
import 'models.dart';
import 'notes.dart';
import 'record_tags.dart';
import 'scent_character.dart';
import 'scent_groups.dart';
import 'taste_card.dart';
import 'weather_recommender.dart';

/// 취향 카드의 내가 묻고 그달의 일기가 답하는 장면들. 계산만 하고 글은 `character_letters_text.dart`에 있습니다.
///
/// 캐릭터를 정하는 데에는 쓰지 않습니다. 모두 [CharacterReport]의 기간 안 기록에서 셉니다.
class CharacterLetters {
  CharacterLetters(this.report, this.card, {this.lastWish});

  final CharacterReport report;
  final TasteCard card;

  /// 지난 캐릭터에서 병에 넣어 둔 쪽지([nextWishes]의 열쇠). 없으면 null.
  final String? lastWish;

  List<SprayLog> get _logs => report.result.logs;
  CharacterResult? get _previous => report.past.lastOrNull;
  late final _perfumes = {for (final l in _logs) l: report.result.perfumesOf(l).toSet()};
  late final _mine = {for (final l in _logs) l: isForMe(l)};
  late final _moods = {
    for (final l in _logs)
      l: l.tags.map(normalizeRecordTag).where(RecordTagCategory.mood.presets.contains).toSet(),
  };
  late final _byMood = Map.fromEntries(report.moods.map((e) => MapEntry(e.$1, e.$2)));
  List<SprayLog> _hits(String mood) => _byMood[mood] ?? const [];
  bool _hasMood(SprayLog log) => _moods[log]!.isNotEmpty;
  bool _low(SprayLog log) => _moods[log]!.any(kLowMoods.contains);

  // 언어가 바뀌어도 화면 상태가 남습니다. 기록 묶음은 그대로 쓰고 이름표만 새로 읽습니다.
  final _localized = <AppLang, List<LetterScene>>{};

  /// 보여 줄 장면. 늘 wish → day → looks → two → night → tired 순이고, 기록이 모자란 장면은 없습니다.
  List<LetterScene> get scenes => _localized.putIfAbsent(
    L.current,
    () => [
      ?_wish,
      if (_parts.length >= 2) DayScene(parts: _parts, said: [for (final o in card.when) o.label]),
      if (_photos.length >= 2)
        LooksScene(photos: _photos, said: [for (final c in card.looks) c.label]),
      ?_two?.call(),
      ?_night?.call(),
      ?_tired,
    ],
  );

  /// 무료에서 끝까지 보여 주는 장면 하나. 되고 싶은 나가 있으면 그것, 없으면 첫 장면. 지친 날은 고르지 않습니다.
  LetterScene? get free => scenes.where((s) => s is! TiredScene).firstOrNull;

  late final _end = _date(report.result.end);
  late final int? _months = () {
    final at = card.savedAt;
    if (at == null) return null;
    final days = _end.difference(_date(at)).inDays;
    if (days < 21) return null;
    return days <= 45 ? 1 : (days / 30).round();
  }();

  /// 취향 카드를 쓰고 이 캐릭터를 만나기까지 몇 달인지. 세 주가 안 되거나 모르면 null.
  int? get cardMonths => _months;

  /// 첫 기록부터 기간 끝(미포함)까지 일기가 없는 날 수.
  late final _blank = _end.difference(_date(_logs.first.sprayedAt)).inDays - report.days.length;
  int get blankDays => _blank;

  /// 다음 달에 만나고 싶은 나 세 가지. 기분 태그이거나 [kWishNew].
  late final _choices = () {
    String least(Iterable<String> wishes) =>
        wishes.reduce((a, b) => _hits(a).length <= _hits(b).length ? a : b);
    final first = least(card.wish.isEmpty ? kTasteWishes : card.wish);
    return [first, first == '힐링' ? least(kTasteWishes.where((w) => w != first)) : '힐링', kWishNew];
  }();
  List<String> get nextWishes => _choices;

  /// [lastWish]에 대한 이번 달의 답. 쪽지가 없었으면 null.
  late final _answer = _reply();
  LastWishReply? get reply => _answer;

  LastWishReply? _reply() {
    final wish = lastWish;
    if (wish == null || report.result.isFirst) return null;
    if (wish != kWishNew) {
      return kTasteWishes.contains(wish) ? LastWishReply(wish, _hits(wish)) : null;
    }
    // 이전 기록은 '처음'을 확인할 때만, 이번 달의 후보가 남아 있는 동안만 봅니다.
    final scents = {
      for (final ps in _perfumes.values)
        for (final p in ps) p.id,
    };
    final looks = _looks.keys.toSet();
    for (final past in report.past) {
      for (final log in past.logs) {
        scents.removeAll(log.allPerfumeIds);
        if (log.avatar case final avatar? when looks.isNotEmpty) {
          looks.remove(AvatarLook.of(avatar));
        }
        if (scents.isEmpty && looks.isEmpty) return LastWishReply(wish, const []);
      }
    }
    for (final log in _logs) {
      for (final p in _perfumes[log]!) {
        if (scents.contains(p.id)) return LastWishReply(wish, [log], perfume: p);
      }
    }
    for (final log in _logs) {
      if (log.avatar case final avatar?) {
        final look = AvatarLook.of(avatar);
        if (looks.contains(look)) return LastWishReply(wish, [log], look: look);
      }
    }
    return LastWishReply(wish, const []);
  }

  late final WishScene? _wish = () {
    if (card.wish.isEmpty) return null;
    final wish = card.wish.reduce((a, b) => _hits(a).length >= _hits(b).length ? a : b);
    final logs = _hits(wish);
    final other = card.wish.where((w) => w != wish && _hits(w).isNotEmpty).firstOrNull;
    final instead = logs.isEmpty
        ? report.moods.where((m) => !kLowMoods.contains(m.$1) && m.$2.length >= 2).firstOrNull
        : null;
    return WishScene(
      wish: wish,
      wishes: card.wish,
      logs: logs,
      total: _logs.where(_hasMood).length,
      other: other == null ? null : (other, _hits(other)),
      instead: instead,
      stage: _stage(logs.isEmpty ? instead?.$2 ?? _logs : logs),
    );
  }();

  late final _parts = _dayParts();

  List<DayPart> _dayParts() {
    final times = _group(_logs, _time);
    final promises = <DayTime, (Occasion, List<SprayLog>)>{};
    for (final o in card.when) {
      final hits = _group(_logs.where((l) => l.occasion == o), _time);
      if (hits.isEmpty) continue;
      final best = _most(hits);
      final logs = hits[best]!;
      if (logs.length >= 2 && logs.length > (promises[best]?.$2.length ?? 0)) {
        promises[best] = (o, logs);
      }
    }
    return [
      for (final t in DayTime.values)
        if (times[t] case final logs? when logs.length >= 2) _part(t, logs, promises[t]),
    ];
  }

  DayPart _part(DayTime time, List<SprayLog> logs, (Occasion, List<SprayLog>)? promise) {
    final withPeople =
        !logs.any((l) => _mine[l] == true) &&
        logs.where((l) => _mine[l] == false).length * 5 >= logs.length * 4;
    if (promise case (final o, final hits)) {
      return DayPart(
        time: time,
        stage: _stage(hits),
        logs: hits,
        tale: DayTale.promised,
        withPeople: withPeople,
        occasion: o,
      );
    }
    final tagged = logs.where(_hasMood).toList();
    final moods = _many(tagged, (l) => _moods[l]!);
    if (tagged.length >= 3 && moods.length <= 2 && !moods.keys.any(kLowMoods.contains)) {
      return DayPart(
        time: time,
        stage: _stage(tagged),
        logs: tagged,
        tale: DayTale.bright,
        moods: moods.keys.toList(),
        withPeople: withPeople,
      );
    }
    final scents = _scents(logs);
    final p = _most(scents);
    final hits = scents[p]!;
    if (hits.length >= 3 && hits.length * 5 >= logs.length * 4) {
      return DayPart(
        time: time,
        stage: _stage(hits),
        logs: hits,
        tale: DayTale.oneScent,
        withPeople: withPeople,
        perfume: p,
        always: hits.length == logs.length,
        evenSnow: hits.any((l) => WeatherKind.ofLog(l) == WeatherKind.snow),
        evenLow: hits.any(_low),
      );
    }
    if (moods.isNotEmpty) {
      final mood = _most(moods);
      if (moods[mood]!.length >= 2) {
        final shown = kLowMoods.contains(mood) ? moods[mood]! : logs;
        return DayPart(
          time: time,
          stage: _stage(shown),
          logs: shown,
          tale: DayTale.mood,
          withPeople: withPeople,
          moods: [mood],
        );
      }
    }
    return DayPart(
      time: time,
      stage: _stage(logs),
      logs: logs,
      tale: DayTale.plain,
      withPeople: withPeople,
    );
  }

  late final _looks = _group(_logs.where((l) => l.avatar != null), (l) => AvatarLook.of(l.avatar!));
  late final _photos = () {
    bool said(AvatarLook look) => card.looks.contains(look.category);
    final ranked = _rank(_looks);
    final shown = ranked.take(4).toList();
    if (ranked.where(said).firstOrNull case final met? when !shown.any(said)) shown.last = met;
    return [for (final look in shown) _photo(look, _looks[look]!, said(look))];
  }();

  LookPhoto _photo(AvatarLook look, List<SprayLog> logs, bool said) {
    final tagged = logs.where(_hasMood).toList();
    final moods = _many(tagged, (l) => _moods[l]!.where((m) => !kLowMoods.contains(m)));
    final mood = moods.isEmpty ? null : _most(moods);
    final hits = moods[mood]?.length ?? 0;
    final when = _group(logs.where((l) => l.occasion != Occasion.custom), (l) => l.occasion);
    return LookPhoto(
      look: look,
      stage: _stage(logs),
      logs: logs,
      said: said,
      mood: hits >= 2 && hits * 2 >= tagged.length ? mood : null,
      occasion: when.isEmpty ? null : _most(when),
      line: _line(logs)?.memo!.trim(),
    );
  }

  Map<Perfume, List<SprayLog>> _scents(Iterable<SprayLog> logs) =>
      _many(logs, (l) => _perfumes[l]!);

  late final _two = _twoSides();

  TwoScene Function()? _twoSides() {
    final people = _logs.where((l) => _mine[l] == false).toList();
    final me = _logs.where((l) => _mine[l] == true).toList();
    if (people.length < 2 || me.length < 2) return null;

    final usedArt = <String>{};
    final warmLogs = {
      for (final l in [...people, ...me])
        if (isWarmScent(_perfumes[l]!.first)) l,
    };
    TwoSide side(List<SprayLog> logs) {
      final groups = _many(logs, _primary);
      final warm = _group(logs, warmLogs.contains);
      final moods = _many(logs, (l) => _moods[l]!);
      final mood = moods.isEmpty ? null : _most(moods);
      final scents = _rank(_scents(logs));
      return TwoSide(
        logs: logs,
        stage: _stage(logs),
        group: groups.isEmpty ? null : _most(groups),
        warm: _most(warm),
        mood: !kLowMoods.contains(mood) && (moods[mood]?.length ?? 0) >= 2 ? mood : null,
        notes: [
          for (final p in scents)
            for (final n in _notes(p))
              if (noteDictionary.containsKey(n)) n,
        ].where((n) => usedArt.add(noteDictionary[n]!.asset)).take(3).toList(),
      );
    }

    final a = side(people);
    final b = side(me);
    final enough = _days(people) >= 4 && _days(me) >= 4;
    bool standsOut(
      List<SprayLog> here,
      List<SprayLog> there,
      bool Function(SprayLog) matches, {
      bool warmth = false,
    }) {
      final hits = here.where(matches).length;
      // 두 가지뿐인 온도는 우연히 갈리기 쉬워 양쪽 모두 2/3 이상일 때만 씁니다.
      return (warmth ? hits * 3 >= here.length * 2 : hits * 5 >= here.length * 3) &&
          _gap(hits, here.length, there.where(matches).length, there.length);
    }

    final basis = switch ((a.group, b.group)) {
      (final x?, final y?)
          when enough &&
              x != y &&
              standsOut(people, me, (l) => _primary(l).contains(x)) &&
              standsOut(me, people, (l) => _primary(l).contains(y)) =>
        TwoBasis.group,
      _
          when enough &&
              a.warm != b.warm &&
              standsOut(people, me, (l) => warmLogs.contains(l) == a.warm, warmth: true) &&
              standsOut(me, people, (l) => warmLogs.contains(l) == b.warm, warmth: true) =>
        TwoBasis.warmth,
      _ when a.mood != null && b.mood != null && a.mood != b.mood => TwoBasis.mood,
      _ => TwoBasis.plain,
    };
    final saved = _savedForMe(people, me);
    final grown = _grown();
    return () => TwoScene(
      people: a,
      me: b,
      basis: basis,
      savedForMe: saved,
      grown: grown,
      said: [for (final g in card.groups) trFamily(g), for (final n in card.notes) trData(n)],
    );
  }

  late final _groups = {for (final l in _logs) l: _groupsOf(_perfumes[l]!)};
  Iterable<String> _primary(SprayLog log) => _groups[log]!;

  Set<String> _groupsOf(Iterable<Perfume> perfumes) => {
    for (final p in perfumes) ?scentGroupsOf(p).firstOrNull,
  };

  late final _liked = {
    for (final l in _logs)
      if (_perfumes[l]!.any(
        (p) => scentGroupsOf(p).any(card.groups.contains) || _notes(p).any(card.notes.contains),
      ))
        l,
  };

  bool? _savedForMe(List<SprayLog> people, List<SprayLog> me) {
    if (card.groups.isEmpty && card.notes.isEmpty) return null;
    final a = people.where(_liked.contains).length;
    final b = me.where(_liked.contains).length;
    final total = a + b;
    if (total < 6) return null;
    // 카드의 여러 답 중 하나만 맞아도 세므로 차이가 40%p 이상인 경우로 좁힙니다.
    if (b * 5 >= total * 3 && _gap(b, me.length, a, people.length, percent: 40)) return true;
    if (a * 5 >= total * 3 && _gap(a, people.length, b, me.length, percent: 40)) return false;
    return null;
  }

  (String, List<SprayLog>)? _grown() {
    if (card.groups.isEmpty && card.notes.isEmpty) return null;
    final groups = _many(_logs.where((l) => !_liked.contains(l)), _primary);
    groups.removeWhere(
      (g, logs) => card.notes.contains(g) || logs.length * 4 < _logs.length || _days(logs) < 3,
    );
    // 지난번에도 자주 꺼낸 계열은 새로 만났다고 하지 않습니다.
    if (_previous case final prev? when groups.isNotEmpty) {
      final before = _many(prev.logs, (l) => _groupsOf(prev.perfumesOf(l)));
      groups.removeWhere((g, _) => (before[g]?.length ?? 0) * 4 >= prev.logs.length);
    }
    if (groups.isEmpty) return null;
    final group = _most(groups);
    return (group, groups[group]!);
  }

  late final _night = _nightScene();

  NightScene Function()? _nightScene() {
    final nightly = _scents(
      _logs.where(
        (l) =>
            l.occasion == Occasion.bedtime ||
            (_mine[l] == true && ReportTime.of(l.sprayedAt) == ReportTime.night),
      ),
    );
    nightly.removeWhere((_, logs) => logs.length < 2);
    final atNight = nightly.isNotEmpty;
    final choices = atNight ? nightly : _scents(_logs);
    final perfume = _most(choices);
    final logs = choices[perfume]!;
    if (!atNight && logs.length < 3) return null;
    final stage = LetterStage(
      place: DiaryPlace.bedroom,
      phase: DayPhase.night,
      avatar: _stage(logs).avatar,
    );
    final newName =
        card.brands.isNotEmpty &&
        !card.brands.contains(perfume.brand) &&
        !(_previous?.logs.any((l) => l.allPerfumeIds.contains(perfume.id)) ?? false);
    final line = _line(logs);
    final moments = _moments(perfume.brand).take(2).toList();
    return () => NightScene(
      perfume: perfume,
      logs: logs,
      stage: stage,
      atNight: atNight,
      line: line,
      newName: newName,
      said: [for (final b in card.brands) _brand(b)],
      brands: [for (final moment in moments) moment()],
    );
  }

  String _brand(String key) => kTasteBrandNames[key]?.brandLocal ?? key;

  Iterable<BrandMoment Function()> _moments(String except) sync* {
    final used = <Object>{};
    bool distinct(bool Function(SprayLog) matches) =>
        _logs.where(matches).length * 5 <= _logs.length * 3;
    for (final brand in card.brands) {
      if (brand == except) continue;
      final logs = _logs.where((l) => _perfumes[l]!.any((p) => p.brand == brand)).toList();
      if (logs.length < 2) continue;
      final o = logs.first.occasion;
      bool sameTime(SprayLog l) => l.occasion == o;
      if (o != Occasion.custom && logs.every(sameTime) && distinct(sameTime)) {
        if (used.add(o)) yield () => BrandMoment(brand: _brand(brand), logs: logs, occasion: o);
      } else {
        final weather = ReportWeather.values.where((w) {
          bool matches(SprayLog l) => _matches(l, w);
          return logs.every(matches) && distinct(matches);
        }).firstOrNull;
        if (weather != null && used.add(weather)) {
          yield () => BrandMoment(brand: _brand(brand), logs: logs, weather: weather);
        }
      }
    }
  }

  late final _tired = _tiredScene();

  TiredScene? _tiredScene() {
    SprayLog? clear;
    TiredScene? latest;
    for (final log in _logs.reversed) {
      if (!_hasMood(log)) continue;
      if (!_low(log)) {
        clear = log;
        continue;
      }
      final days = clear == null
          ? 0
          : _date(clear.sprayedAt).difference(_date(log.sprayedAt)).inDays;
      final after = days <= 14 ? clear : null;
      if (after == null && latest != null) continue;
      final scene = TiredScene(
        log: log,
        mood: _moods[log]!.firstWhere(kLowMoods.contains),
        stage: _stage([log]),
        sky: WeatherKind.ofLog(log),
        after: after,
        days: after == null ? 0 : days,
        afterMood: after == null ? null : _moods[after]!.first,
      );
      if (after != null) return scene;
      latest = scene;
    }
    return latest;
  }
}

// 시각과 일광 절약 시간에 흔들리지 않는 날짜 차이.
DateTime _date(DateTime t) => DateTime.utc(t.year, t.month, t.day);
int _days(List<SprayLog> logs) => {for (final l in logs) _date(l.sprayedAt)}.length;

DayTime _time(SprayLog log) => switch (ReportTime.of(log.sprayedAt)) {
  ReportTime.morning => DayTime.morning,
  ReportTime.day => log.sprayedAt.hour < 17 ? DayTime.day : DayTime.evening,
  ReportTime.night => DayTime.night,
};

LetterStage _stage(List<SprayLog> logs) {
  final places = _group(logs, (l) => DiaryPlace.fromTags(l.tags, occasion: l.occasion));
  final place = _most(places);
  final phases = _group(places[place]!, (l) => DayPhase.of(l.sprayedAt));
  final phase = _most(phases);
  return LetterStage(
    place: place,
    phase: phase,
    avatar: phases[phase]!.reversed.map((l) => l.avatar).nonNulls.firstOrNull,
  );
}

SprayLog? _line(List<SprayLog> logs) =>
    logs.reversed.where((l) => l.memo?.trim().isNotEmpty ?? false).firstOrNull;

Iterable<String> _notes(Perfume p) => [...p.signature, ...p.top, ...p.middle, ...p.base];

// 경계에서 반올림 오차가 없도록 정수로 비교합니다.
bool _gap(int a, int n, int b, int m, {int percent = 25}) =>
    (a * m - b * n) * 100 >= n * m * percent;

bool _matches(SprayLog log, ReportWeather weather) => switch (weather) {
  ReportWeather.cold => (log.weatherTempC ?? 10) < 10,
  ReportWeather.hot => (log.weatherTempC ?? 24) >= 25,
  ReportWeather.rain =>
    WeatherKind.ofLog(log) == WeatherKind.rain || WeatherKind.ofLog(log) == WeatherKind.storm,
  ReportWeather.snow => WeatherKind.ofLog(log) == WeatherKind.snow,
  ReportWeather.clear => WeatherKind.ofLog(log) == WeatherKind.clear,
  ReportWeather.cloudy => WeatherKind.ofLog(log) == WeatherKind.cloudy,
};

Map<T, List<SprayLog>> _group<T>(Iterable<SprayLog> logs, T Function(SprayLog) key) =>
    _many(logs, (l) => [key(l)]);

Map<T, List<SprayLog>> _many<T>(Iterable<SprayLog> logs, Iterable<T> Function(SprayLog) keys) {
  final groups = <T, List<SprayLog>>{};
  for (final log in logs) {
    for (final key in keys(log)) {
      (groups[key] ??= []).add(log);
    }
  }
  return groups;
}

// 동률은 먼저 나온 순. 하나만 고를 때는 정렬하지 않습니다.
T _most<T>(Map<T, List<SprayLog>> groups) {
  var best = groups.entries.first;
  for (final entry in groups.entries) {
    if (entry.value.length > best.value.length) best = entry;
  }
  return best.key;
}

List<T> _rank<T>(Map<T, List<SprayLog>> groups) {
  final entries = groups.entries.indexed.toList()
    ..sort((a, b) {
      final order = b.$2.value.length.compareTo(a.$2.value.length);
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  return [for (final (_, e) in entries) e.key];
}

/// 쪽지 가운데 '처음 만나는 나'.
const kWishNew = 'new';

/// 그림 한 장: 어디에서, 어느 시간에, 무엇을 입고.
class LetterStage {
  const LetterStage({required this.place, required this.phase, this.avatar});

  final DiaryPlace place;
  final DayPhase phase;

  /// 그날 일기의 아바타. 없으면 화면이 지금 내 아바타를 씁니다.
  final Avatar? avatar;
}

sealed class LetterScene {
  const LetterScene({this.said = const []});

  /// 취향 카드에서 이 장면과 이어진 답(지금 언어). 답하지 않았으면 비어 있고, 쪽지를 붙이지 않습니다.
  final List<String> said;
}

/// 1. 되고 싶은 나(김 서린 창).
class WishScene extends LetterScene {
  const WishScene({
    required this.wish,
    required this.wishes,
    required this.stage,
    required this.logs,
    required this.total,
    this.other,
    this.instead,
  });

  /// 창에 적히는 바람(기분 태그)과, 카드에 적은 바람 모두(1~2개).
  final String wish;
  final List<String> wishes;
  final LetterStage stage;

  /// 그 기분을 적은 기록. 아직 만나지 못했으면 비어 있습니다.
  final List<SprayLog> logs;
  final int total;

  /// 함께 적은 다른 바람도 만났으면.
  final (String mood, List<SprayLog> logs)? other;

  /// 만나지 못했을 때, 대신 가장 자주 적은 가라앉지 않은 기분.
  final (String mood, List<SprayLog> logs)? instead;
}

/// 하루를 넷으로 나눈 때.
enum DayTime { morning, day, evening, night }

/// 그때의 이야기를 무엇으로 말할지. 앞에 있는 것부터 고릅니다.
enum DayTale {
  /// 카드에 적은 때가 이 시간에 있었다.
  promised,

  /// 적은 마음이 모두 가라앉지 않은 기분이고 두 가지 이하였다.
  bright,

  /// 거의 늘 같은 향이었다.
  oneScent,

  /// 가장 자주 적은 기분이 있다.
  mood,
  plain,
}

class DayPart {
  const DayPart({
    required this.time,
    required this.stage,
    required this.logs,
    required this.tale,
    this.moods = const [],
    this.occasion,
    this.perfume,
    this.always = false,
    this.evenSnow = false,
    this.evenLow = false,
    this.withPeople = false,
  });

  final DayTime time;
  final LetterStage stage;

  /// 눌러서 펼칠 기록. 말하는 내용에 맞춰 줄어듭니다.
  /// promised는 [occasion]의 기록, bright는 마음을 적은 기록, oneScent는 [perfume]의 기록,
  /// mood는 가라앉은 기분이면 그 기분을 적은 기록이고 아니면 이 시간의 기록 전부, plain은 전부.
  final List<SprayLog> logs;
  final DayTale tale;

  /// [DayTale.bright]는 적은 기분 전부(1~2개), [DayTale.mood]는 가장 잦은 기분 하나.
  final List<String> moods;
  final Occasion? occasion;
  final Perfume? perfume;

  /// 한 번도 빠짐없이 그 향이었는지.
  final bool always;
  final bool evenSnow;
  final bool evenLow;

  /// 이 시간의 기록이 거의 사람들을 만나는 길이었는지.
  final bool withPeople;
}

/// 2. 하루의 하늘. 아침부터 밤까지, 기록이 있는 때만(2~4개).
class DayScene extends LetterScene {
  const DayScene({required this.parts, super.said});
  final List<DayPart> parts;
}

class LookPhoto {
  const LookPhoto({
    required this.look,
    required this.stage,
    required this.logs,
    this.mood,
    this.occasion,
    this.line,
    this.said = false,
  });

  final AvatarLook look;

  /// [LetterStage.avatar]가 늘 있습니다.
  final LetterStage stage;
  final List<SprayLog> logs;

  /// 그 옷을 입은 날들에 두드러진 기분(가라앉은 기분은 쓰지 않음).
  final String? mood;
  final Occasion? occasion;

  /// 그날 적은 한 줄.
  final String? line;

  /// 카드에 적은 옷차림인지.
  final bool said;
}

/// 3. 빨랫줄에 건 사진(2~4장).
class LooksScene extends LetterScene {
  const LooksScene({required this.photos, super.said});
  final List<LookPhoto> photos;
}

/// 두 모습이 무엇에서 갈렸는지.
enum TwoBasis { group, warmth, mood, plain }

class TwoSide {
  const TwoSide({
    required this.stage,
    required this.logs,
    this.group,
    this.warm = false,
    this.mood,
    this.notes = const [],
  });

  final LetterStage stage;
  final List<SprayLog> logs;
  final String? group;
  final bool warm;
  final String? mood;

  /// 그림으로 띄울 노트(카탈로그 열쇠) 세 개까지.
  final List<String> notes;
}

/// 4. 사람들 곁의 나와 혼자인 날의 나.
class TwoScene extends LetterScene {
  const TwoScene({
    required this.people,
    required this.me,
    required this.basis,
    this.savedForMe,
    this.grown,
    super.said,
  });

  final TwoSide people;
  final TwoSide me;
  final TwoBasis basis;

  /// 좋아한다고 적은 계열이 혼자인 날에 몰려 있으면 true, 사람들 곁이면 false, 말할 만큼이 아니면 null.
  final bool? savedForMe;

  /// 카드에 없던 계열이 새로 잦아졌으면.
  final (String group, List<SprayLog> logs)? grown;
}

/// 이름 하나가 늘 같은 순간에 있었을 때.
class BrandMoment {
  const BrandMoment({required this.brand, required this.logs, this.occasion, this.weather});

  /// 지금 언어의 브랜드 이름.
  final String brand;
  final List<SprayLog> logs;
  final Occasion? occasion;
  final ReportWeather? weather;
}

/// 5. 하루를 닫아 준 향(스탠드 불빛).
class NightScene extends LetterScene {
  const NightScene({
    required this.perfume,
    required this.logs,
    required this.stage,
    required this.atNight,
    this.newName = false,
    this.line,
    this.brands = const [],
    super.said,
  });

  final Perfume perfume;
  final List<SprayLog> logs;
  final LetterStage stage;

  /// 밤에 나를 위해 고른 향인지. false면 가장 자주 곁에 있던 향입니다.
  final bool atNight;

  /// 카드에 브랜드를 적었는데 그 가운데 없는 이름인지.
  final bool newName;

  /// 벽에 비치는 그날의 한 줄이 있는 기록.
  final SprayLog? line;

  /// 카드에 적은 이름들이 함께한 순간(2개까지). [NightScene.perfume]과 같은 브랜드는 넣지 않습니다.
  final List<BrandMoment> brands;
}

/// 6. 조금 지쳤던 날.
class TiredScene extends LetterScene {
  const TiredScene({
    required this.log,
    required this.mood,
    required this.stage,
    this.sky,
    this.after,
    this.afterMood,
    this.days = 0,
  });

  final SprayLog log;
  final String mood;
  final LetterStage stage;
  final WeatherKind? sky;

  /// 그 뒤에 처음으로 마음이 갠 기록과 그 기분, 며칠 뒤였는지.
  final SprayLog? after;
  final String? afterMood;
  final int days;
}

/// 지난달 병에 넣어 둔 쪽지의 답. [logs]가 비어 있으면 아직 만나지 못했습니다.
class LastWishReply {
  const LastWishReply(this.wish, this.logs, {this.perfume, this.look});

  final String wish;
  final List<SprayLog> logs;

  /// [kWishNew]: 이번에 처음 꺼낸 향수. 없으면 처음 입은 옷.
  final Perfume? perfume;
  final AvatarLook? look;
}
