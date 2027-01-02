import '../core/i18n.dart';
import 'avatar.dart';
import 'avatar_looks.dart';
import 'diary_place.dart';
import 'models.dart';
import 'record_tags.dart';
import 'scent_character.dart';
import 'taste_card.dart';

export 'scent_character.dart' show ReportWeather;

/// 취향 카드의 답 가운데 '되고 싶은 나'를 뺀 나머지.
enum TasteKind { when, looks, notes, brands }

enum ReportTop { mood, place, moment, look, scent }

enum ReportTime {
  morning,
  day,
  night;

  static ReportTime of(DateTime at) => switch (at.hour) {
    >= 5 && < 11 => morning,
    >= 11 && < 21 => day,
    _ => night,
  };
}

enum StoryKind { people, forMe, impression, moodWith, night, look, weather }

class StoryFact {
  const StoryFact(
    this.kind,
    this.logs,
    this.total, {
    this.mood,
    this.purpose,
    this.look,
    this.warmSide,
    this.weather,
  });

  final StoryKind kind;
  final List<SprayLog> logs;
  final int total;
  final String? mood;
  final String? purpose;
  final AvatarLook? look;
  final bool? warmSide;
  final ReportWeather? weather;
}

class ReportDay {
  const ReportDay(this.date, this.logs, this.mood);

  final DateTime date;
  final List<SprayLog> logs;
  final String? mood;
}

class ReportRank {
  const ReportRank._(this._label, this.logs, {this.perfume, this.mood});

  final String Function() _label;
  String get label => _label();
  final List<SprayLog> logs;
  final Perfume? perfume;
  final String? mood;
}

class ReportScene {
  const ReportScene._({
    required this.place,
    required this.occasion,
    required this.logs,
    required this.moods,
    required this.avatar,
    required this.look,
    required this.phase,
    required this.scents,
    required this.line,
  });

  final DiaryPlace place;
  final Occasion? occasion;
  String get label => occasion?.label ?? characterPlaceLabel(place);
  final List<SprayLog> logs;
  final List<String> moods;
  final Avatar? avatar;
  final AvatarLook? look;
  final DayPhase phase;

  /// 향수와 그 향수를 뿌린 기록들. 횟수는 기록의 수입니다.
  final List<(Perfume, List<SprayLog>)> scents;
  final String? line;
}

/// 한 기간 안에서만 묶습니다. 기록은 오래된 순이고, 동률은 처음 나온 순입니다.
List<(T, List<SprayLog>)> _groups<T>(Iterable<SprayLog> logs, Iterable<T> Function(SprayLog) keys) {
  final groups = <T, List<SprayLog>>{};
  for (final log in logs) {
    for (final key in keys(log)) {
      (groups[key] ??= []).add(log);
    }
  }
  final ranked = groups.entries.indexed.toList()
    ..sort((a, b) {
      final order = b.$2.value.length.compareTo(a.$2.value.length);
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  return [for (final (_, e) in ranked) (e.key, e.value)];
}

bool _hasLine(SprayLog log) => log.memo?.trim().isNotEmpty ?? false;

Iterable<AvatarLook> _look(SprayLog log) => [
  if (log.avatar case final avatar?) AvatarLook.of(avatar),
];

/// 기분과 목적은 한 기록에서 같은 태그를 한 번만 셉니다.
class _Tags {
  _Tags(SprayLog log) {
    for (final tag in log.tags.map(normalizeRecordTag)) {
      if (RecordTagCategory.mood.presets.contains(tag)) moods.add(tag);
      if (RecordTagCategory.purpose.presets.contains(tag)) purposes.add(tag);
    }
    place = DiaryPlace.tagged(log.tags);
  }

  final moods = <String>{};
  final purposes = <String>{};
  late final DiaryPlace? place;
}

/// 이미 캐릭터가 정해진 기간의 기록만 읽습니다. 취향 카드는 [wishes]에서만 견줍니다.
class CharacterReport {
  CharacterReport(this.result);

  final CharacterResult result;
  List<SprayLog> get _logs => result.logs;
  late final _tags = {for (final log in _logs) log: _Tags(log)};
  Iterable<String> _moods(SprayLog log) => _tags[log]!.moods;
  Iterable<String> _purposes(SprayLog log) => _tags[log]!.purposes;
  Iterable<DiaryPlace> _place(SprayLog log) => [?_tags[log]!.place];

  late final List<ReportDay> days = () {
    final byDay = <DateTime, List<SprayLog>>{};
    for (final log in _logs) {
      final t = log.sprayedAt;
      (byDay[DateTime(t.year, t.month, t.day)] ??= []).add(log);
    }
    return [
      for (final e in byDay.entries) ReportDay(e.key, e.value, e.value.expand(_moods).lastOrNull),
    ];
  }();

  late final List<(String, List<SprayLog>)> moods = _groups(_logs, _moods);
  late final _places = _groups(_logs, _place);
  late final _looks = _groups(_logs, _look);
  late final List<SprayLog> lines = _logs.reversed.where(_hasLine).toList();

  final _ranks = <ReportTop, List<ReportRank>>{};
  List<ReportRank> top(ReportTop kind) => _ranks[kind] ??= switch (kind) {
    ReportTop.mood => [
      for (final (key, logs) in moods.take(5)) ReportRank._(() => trData(key), logs, mood: key),
    ],
    ReportTop.place => [
      for (final (place, logs) in _places.take(5))
        ReportRank._(() => characterPlaceLabel(place), logs),
    ],
    ReportTop.moment => [
      for (final (key, logs) in _groups(_logs, _purposes).take(5))
        ReportRank._(() => trData(key), logs),
    ],
    ReportTop.look => [
      for (final (look, logs) in _looks.take(5)) ReportRank._(() => look.label, logs),
    ],
    ReportTop.scent => [
      for (final (p, logs) in _groups(_logs, result.perfumesOf).take(5))
        ReportRank._(() => p.nameLocal, logs, perfume: p),
    ],
  };

  final _times = <ReportTime, List<String>>{};
  List<String> moodsAt(ReportTime t) => _times[t] ??= _mostFrequentMoods(t);

  List<String> _mostFrequentMoods(ReportTime t) {
    final ranked = _groups(_logs.where((l) => ReportTime.of(l.sprayedAt) == t), _moods);
    return [
      for (final (key, logs) in ranked)
        if (logs.length == ranked.first.$2.length) key,
    ];
  }

  late final _wishes = {
    for (final (key, logs) in moods)
      if (kTasteWishes.contains(key)) key: (key, logs, _groups(logs, _place).firstOrNull?.$1),
  };

  List<(String, List<SprayLog>, DiaryPlace?)> wishes(TasteCard card) => [
    for (final key in card.wish) _wishes[key] ?? (key, const <SprayLog>[], null),
  ];

  /// 나머지 답마다, 그 답과 맞는 기록. 0번이어도 돌려줍니다.
  List<({TasteKind kind, String label, List<SprayLog> logs})> answers(TasteCard card) {
    List<SprayLog> worn(bool Function(Perfume p) test) => [
      for (final log in _logs)
        if (result.perfumesOf(log).any(test)) log,
    ];
    return [
      for (final o in card.when)
        (kind: TasteKind.when, label: o.label, logs: [..._logs.where((l) => l.occasion == o)]),
      for (final c in card.looks)
        (
          kind: TasteKind.looks,
          label: c.label,
          logs: [..._logs.where((l) => _look(l).any((look) => look.category == c))],
        ),
      for (final n in card.notes)
        (
          kind: TasteKind.notes,
          label: trData(n),
          logs: worn((p) => [p.top, p.middle, p.base, p.signature].any((g) => g.contains(n))),
        ),
      for (final b in card.brands)
        (
          kind: TasteKind.brands,
          label: kTasteBrandNames[b]?.brandLocal ?? b,
          logs: worn((p) => p.brand == b),
        ),
    ];
  }

  late final List<StoryFact> facts = _facts().toList();

  Iterable<StoryFact> _facts() sync* {
    final total = _logs.length;
    final people = <SprayLog>[];
    final mine = <SprayLog>[];
    final warm = <SprayLog>{};
    for (final log in _logs) {
      switch (isForMe(log)) {
        case true:
          mine.add(log);
        case false:
          people.add(log);
        case null:
          break;
      }
      if (isWarmScent(result.perfumesOf(log).first)) warm.add(log);
    }
    if (people.isNotEmpty) {
      yield StoryFact(StoryKind.people, people, total);
    } else if (mine.isNotEmpty) {
      yield StoryFact(StoryKind.forMe, mine, total);
    }

    final side = result.character.warm;
    yield StoryFact(
      StoryKind.impression,
      _logs.where((l) => warm.contains(l) == side).toList(),
      total,
      warmSide: side,
    );

    var pairs = 0;
    for (final (mood, logs) in moods) {
      if (logs.length < 2 || pairs == 2) break;
      final best = _groups(logs, _purposes).firstOrNull;
      if (best == null) continue;
      final (purpose, hits) = best;
      if (hits.length >= 2 && hits.length * 5 >= logs.length * 3) {
        yield StoryFact(StoryKind.moodWith, hits, logs.length, mood: mood, purpose: purpose);
        pairs++;
      }
    }

    final night = mine.where((l) => ReportTime.of(l.sprayedAt) == ReportTime.night).toList();
    if (night.length >= 2) yield StoryFact(StoryKind.night, night, total);

    if (_looks.firstOrNull case (final look, final logs) when logs.length >= 3) {
      yield StoryFact(
        StoryKind.look,
        logs,
        _logs.where((l) => l.avatar != null).length,
        look: look,
      );
    }

    if (result.weatherGroup case (final weather, final logs)) {
      final cozy = logs.where(warm.contains).toList();
      final warmSide = cozy.length * 2 >= logs.length;
      yield StoryFact(
        StoryKind.weather,
        warmSide ? cozy : logs.where((l) => !warm.contains(l)).toList(),
        logs.length,
        warmSide: warmSide,
        weather: weather,
      );
    }
  }

  late final List<ReportScene> scenes = () {
    final places = _places.where((e) => e.$2.length >= 2).take(4).toList();
    if (places.length >= 2) {
      return [for (final (place, logs) in places) _scene(place, null, logs)];
    }
    final occasions = _groups(_logs, (l) => [if (l.occasion != Occasion.custom) l.occasion]);
    return [
      for (final (o, logs) in occasions.where((e) => e.$2.length >= 2).take(4))
        _scene(DiaryPlace.forOccasion(o), o, logs),
    ];
  }();

  ReportScene _scene(DiaryPlace place, Occasion? occasion, List<SprayLog> logs) {
    final outfit = _groups(logs, _look).firstOrNull;
    return ReportScene._(
      place: place,
      occasion: occasion,
      logs: logs,
      moods: [for (final (mood, _) in _groups(logs, _moods)) mood],
      avatar: outfit?.$2.last.avatar,
      look: outfit?.$1,
      phase: _groups(logs, (l) => [DayPhase.of(l.sprayedAt)]).first.$1,
      scents: _groups(logs, result.perfumesOf).take(2).toList(),
      line: logs.reversed.where(_hasLine).firstOrNull?.memo?.trim(),
    );
  }
}
