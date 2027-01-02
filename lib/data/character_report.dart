import '../core/i18n.dart';
import 'avatar_looks.dart';
import 'diary_place.dart';
import 'models.dart';
import 'record_tags.dart';
import 'scent_character.dart';
import 'scent_groups.dart';

export 'scent_character.dart' show ReportWeather;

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

enum StoryKind { people, forMe, impression, unusual, moodWith, night, look, weather }

class StoryFact {
  const StoryFact(
    this.kind,
    this.logs,
    this.total, {
    this.mood,
    this.purpose,
    this.look,
    this.group,
    this.warmSide,
    this.weather,
  });

  final StoryKind kind;
  final List<SprayLog> logs;
  final int total;

  /// 한 번도 빠짐없이 그랬는지.
  bool get always => logs.length == total;
  final String? mood;
  final String? purpose;
  final AvatarLook? look;

  /// 향의 계열(열쇠).
  final String? group;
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

/// 이미 캐릭터가 정해진 기간의 기록을 읽습니다. 취향 카드와 견주는 이야기는 `character_letters.dart`에 있습니다.
class CharacterReport {
  CharacterReport(this.result, {this.past = const []});

  final CharacterResult result;

  /// 이보다 먼저 만난 캐릭터들. '평소'와 견줄 때 봅니다.
  final List<CharacterResult> past;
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

    if (_unusual() case (final group, final logs)) {
      yield StoryFact(StoryKind.unusual, logs, total, group: group);
    }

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

  /// 평소에는 드물다가(열 번 중 한 번 이하) 이번에 자주(네 번 중 한 번 이상) 입은 계열.
  (String, List<SprayLog>)? _unusual() {
    Iterable<String> groups(CharacterResult r, SprayLog log) => {
      for (final p in r.perfumesOf(log)) ?scentGroupsOf(p).firstOrNull,
    };
    final before = <String, int>{};
    var all = 0;
    for (final r in past) {
      all += r.logs.length;
      for (final group in r.logs.expand((l) => groups(r, l))) {
        before.update(group, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    if (all == 0) return null;
    return _groups(
      _logs,
      (l) => groups(result, l),
    ).where((e) => e.$2.length * 4 >= _logs.length && (before[e.$1] ?? 0) * 10 <= all).firstOrNull;
  }
}
