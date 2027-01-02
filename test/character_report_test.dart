import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/character_report.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/taste_card.dart';

import 'support/character_logs.dart';

SprayLog _entry(
  int n, {
  int? day,
  int hour = 12,
  String scent = warmId,
  List<String> layers = const [],
  Occasion at = Occasion.custom,
  List<String> tags = const [],
  Avatar? avatar,
  String? line,
  String? weather,
  double? temp,
}) => SprayLog(
  id: '$n',
  sprayedAt: DateTime(2027, 1, day ?? n, hour),
  perfumeId: scent,
  layeredPerfumeIds: layers,
  occasion: at,
  tags: tags,
  avatar: avatar,
  memo: line,
  weatherKind: weather,
  weatherTempC: temp,
  points: const {BodyPart.wristL: 1},
);

CharacterReport _report(List<SprayLog> logs) => CharacterReport(
  characterTimeline(logs.reversed.toList(), catalogMap, DateTime(2027, 2)).latest!,
);

List<int> _ids(Iterable<SprayLog> logs) => [for (final l in logs) int.parse(l.id)];

const _denim = Avatar(lookId: 'denim');
const _latest = Avatar(lookId: AvatarLook.defaultId, topColor: 3);
const _other = Avatar(lookId: 'w_balloon_tee');

CharacterReport _example() => _report([
  _entry(
    1,
    hour: 5,
    tags: ['#자신감', '행복함', ' ##행복함 ', '#데이트', '카페'],
    avatar: _denim,
    weather: 'rain',
    line: '처음',
  ),
  _entry(2, day: 1, hour: 10, tags: ['행복함', '데이트', '카페'], avatar: _denim, weather: 'storm'),
  _entry(
    3,
    day: 1,
    hour: 11,
    scent: freshId,
    tags: ['행복함', '데이트', '카페'],
    avatar: _latest,
    weather: 'rain',
    line: '다시',
  ),
  _entry(4, day: 1, hour: 20, tags: ['차분함', '출근·업무', '카페'], avatar: _other),
  _entry(5, day: 1, hour: 21, tags: ['행복함', '#혼자   시간', '집'], line: '밤'),
  _entry(6, day: 2, hour: 4, scent: freshId, tags: ['행복함', '혼자 시간', '집'], line: '  '),
  _entry(7, day: 2, scent: freshId, tags: ['차분함', '출근·업무', '#카페']),
  _entry(8, day: 2, hour: 14, scent: freshId),
  _entry(9, day: 3, scent: freshId),
  for (var i = 10; i <= 15; i++) _entry(i, day: 3, hour: i + 3),
]);

void main() {
  tearDown(() => L.current = AppLang.ko);

  test('사흘 15개 기록을 손으로 센 날짜·기분·목적·옷·향·취향 대조', () {
    final r = _example();
    expect(r.result.character, ScentCharacter.scarf);
    expect(r.result.measures.warmShare, closeTo(0.66666667, 1e-7));
    expect(r.result.measures.spread, closeTo(1.8, 1e-8));
    expect(r.result.measures.forMeShare, closeTo(0.28571429, 1e-7));
    expect(r.days.map((d) => d.date), [DateTime(2027), DateTime(2027, 1, 2), DateTime(2027, 1, 3)]);
    expect(r.days.map((d) => d.mood), ['행복함', '차분함', null]);
    expect(r.days.map((d) => _ids(d.logs)), [
      [1, 2, 3, 4, 5],
      [6, 7, 8],
      [9, 10, 11, 12, 13, 14, 15],
    ]);
    expect(r.moods.map((m) => m.$1), ['행복함', '차분함', '자신감']);
    expect(r.moods.map((m) => _ids(m.$2)), [
      [1, 2, 3, 5, 6],
      [4, 7],
      [1],
    ]);
    expect(r.moodsAt(ReportTime.morning), ['행복함']);
    expect(r.moodsAt(ReportTime.day), ['차분함']);
    expect(r.moodsAt(ReportTime.night), ['행복함']);
    expect(_ids(r.lines), [5, 3, 1]);
    expect(r.top(ReportTop.mood).map((e) => e.mood), ['행복함', '차분함', '자신감']);
    expect(r.top(ReportTop.place).map((e) => e.label), ['카페', '집']);
    expect(r.top(ReportTop.moment).map((e) => e.label), ['데이트', '출근·업무', '혼자 시간']);
    expect(r.top(ReportTop.scent).map((e) => e.perfume?.id), [warmId, freshId]);
    expect(r.top(ReportTop.look).map((e) => e.label), ['가디건·데님', '박시 티·벌룬 데님']);
    expect(
      [for (final kind in ReportTop.values) r.top(kind).map((e) => _ids(e.logs))],
      [
        [
          [1, 2, 3, 5, 6],
          [4, 7],
          [1],
        ],
        [
          [1, 2, 3, 4, 7],
          [5, 6],
        ],
        [
          [1, 2, 3],
          [4, 7],
          [5, 6],
        ],
        [
          [1, 2, 3],
          [4],
        ],
        [
          [1, 2, 4, 5, 10, 11, 12, 13, 14, 15],
          [3, 6, 7, 8, 9],
        ],
      ],
    );
    final wishes = r.wishes(const TasteCard(wish: ['힐링', '행복함']));
    expect(wishes.map((w) => w.$1), ['힐링', '행복함']);
    expect(wishes.map((w) => _ids(w.$2)), [
      [],
      [1, 2, 3, 5, 6],
    ]);
    expect(wishes.map((w) => w.$3), [null, DiaryPlace.cafe]);
    expect(r.wishes(const TasteCard()), isEmpty);
  });

  test('사흘의 이야기마다 분모와 해당 기록을 확인한다', () {
    final facts = _example().facts;
    expect(facts.map((f) => (f.kind, f.total)), [
      (StoryKind.people, 15),
      (StoryKind.impression, 15),
      (StoryKind.moodWith, 5),
      (StoryKind.moodWith, 2),
      (StoryKind.night, 15),
      (StoryKind.look, 4),
      (StoryKind.weather, 3),
    ]);
    expect(facts.map((f) => _ids(f.logs)), [
      [1, 2, 3, 4, 7],
      [1, 2, 4, 5, 10, 11, 12, 13, 14, 15],
      [1, 2, 3],
      [4, 7],
      [5, 6],
      [1, 2, 3],
      [1, 2],
    ]);
    expect(facts[1].warmSide, isTrue);
    expect((facts[2].mood, facts[2].purpose), ('행복함', '데이트'));
    expect((facts[3].mood, facts[3].purpose), ('차분함', '출근·업무'));
    expect(facts[5].look?.id, AvatarLook.defaultId);
    expect((facts.last.weather, facts.last.warmSide), (ReportWeather.rain, true));
  });

  test('장소별로 가장 자주 입은 옷의 마지막 모습, 시간대, 두 향수, 한 줄을 고른다', () {
    final r = _example();
    expect(r.scenes.map((s) => s.label), ['카페', '집']);
    final cafe = r.scenes.first;
    expect((cafe.place, cafe.occasion, cafe.phase), (DiaryPlace.cafe, null, DayPhase.day));
    expect(_ids(cafe.logs), [1, 2, 3, 4, 7]);
    expect(cafe.moods, ['행복함', '차분함', '자신감']);
    expect(cafe.avatar, same(_latest));
    expect(cafe.look?.id, AvatarLook.defaultId);
    expect(cafe.scents.map((s) => s.$1.id), [warmId, freshId]);
    expect(cafe.scents.map((s) => _ids(s.$2)), [
      [1, 2, 4],
      [3, 7],
    ]);
    expect(cafe.line, '다시');
    final home = r.scenes.last;
    expect((home.place, home.occasion, home.phase), (DiaryPlace.myRoom, null, DayPhase.night));
    expect(_ids(home.logs), [5, 6]);
    expect(home.moods, ['행복함']);
    expect(home.avatar, isNull);
    expect(home.look, isNull);
    expect(home.line, '밤');
    expect(home.scents.map((s) => _ids(s.$2)), [
      [5],
      [6],
    ]);
  });

  test('기분·장소·목적·때가 없는 기록 15개는 향만 보여 준다', () {
    final r = _report([
      for (var i = 1; i <= 15; i++) _entry(i, tags: ['', ' ## '], scent: freshId),
    ]);
    expect(r.result.measures, (warmShare: 0.0, spread: 1.0, forMeShare: null));
    expect(r.result.character, ScentCharacter.whiteTee);
    expect(r.days, hasLength(15));
    expect(r.days.every((d) => d.mood == null), isTrue);
    expect(r.moods, isEmpty);
    expect(r.scenes, isEmpty);
    expect(r.lines, isEmpty);
    for (final kind in ReportTop.values) {
      expect(r.top(kind), hasLength(kind == ReportTop.scent ? 1 : 0));
    }
    for (final time in ReportTime.values) {
      expect(r.moodsAt(time), isEmpty);
    }
    expect(r.facts.single.kind, StoryKind.impression);
    expect(r.facts.single.warmSide, isFalse);
    expect(r.facts.single.logs, hasLength(15));
  });

  test('50%와 40%는 포함하고 이유를 모르는 기록은 분모에서 뺀다. 정확히 3병은 탐험이다', () {
    final rows = [
      for (var i = 1; i <= 16; i++)
        _entry(
          i,
          scent: i <= 8 ? warmId : freshId,
          at: i <= 2
              ? Occasion.bedtime
              : i <= 5
              ? Occasion.goingOut
              : Occasion.custom,
        ),
    ];
    final result = _report(rows).result;
    expect(result.measures, (warmShare: 0.5, spread: 2.0, forMeShare: 0.4));
    expect(result.character, ScentCharacter.blanket);
    expect(result.character, characterFor(rows, catalogMap));
    final three = _report([for (var i = 1; i <= 15; i++) _entry(i, scent: warmIds[i % 3])]);
    expect(three.result.measures.spread, 3);
    expect(three.result.character.regular, isFalse);
  });

  test('나를 위한 기록 한 번은 나오고, 밤 한 번·옷 두 번·날씨 두 번·목적 절반은 빠진다', () {
    final r = _report([
      _entry(1, hour: 21, tags: ['행복함', '혼자 시간', '혼자 시간', '힐링'], avatar: _denim, temp: 9),
      _entry(2, tags: ['행복함'], avatar: _latest, temp: 9),
      for (var i = 3; i <= 15; i++) _entry(i, temp: 10),
    ]);
    expect(r.facts.map((f) => f.kind), [StoryKind.forMe, StoryKind.impression]);
    expect(_ids(r.facts.first.logs), [1]);
    expect(r.facts.first.total, 15);
    expect(r.moodsAt(ReportTime.night), ['행복함', '힐링']);
    expect(r.wishes(const TasteCard(wish: ['힐링'])).single.$3, isNull);
  });

  test('기분과 목적은 60% 미만을 건너뛰고 동률이면 먼저 나온 기분부터 둘까지', () {
    final r = _report([
      for (var i = 1; i <= 4; i++)
        _entry(
          i,
          tags: [
            '상쾌함',
            if (i <= 2) ...['차분함', '행복함', '자신감', '데이트'],
          ],
        ),
      for (var i = 5; i <= 15; i++) _entry(i),
    ]);
    expect(r.facts.where((f) => f.kind == StoryKind.moodWith).map((f) => f.mood), ['차분함', '행복함']);
    expect(r.days.first.mood, '자신감');
  });

  test('장소 두 곳이 반복되지 않으면 때로만 묶고 기타와 한 번뿐인 때는 뺀다', () {
    final r = _report([
      _entry(1, at: Occasion.beforeWork, tags: ['집']),
      _entry(2, at: Occasion.beforeWork, tags: ['집']),
      _entry(3, at: Occasion.afterShower, tags: ['공원']),
      _entry(4, at: Occasion.afterShower),
      _entry(5, at: Occasion.afterShower),
      _entry(6, at: Occasion.afterWorkout),
      for (var i = 7; i <= 15; i++) _entry(i),
    ]);
    expect(r.scenes.map((s) => (s.occasion, s.place, s.label)), [
      (Occasion.afterShower, DiaryPlace.bathroom, '샤워 후'),
      (Occasion.beforeWork, DiaryPlace.entrance, '출근 전'),
    ]);
    expect(r.scenes.map((s) => _ids(s.logs)), [
      [3, 4, 5],
      [1, 2],
    ]);
    expect(r.scenes.first.line, isNull);
    expect(r.scenes.first.moods, isEmpty);
    expect(r.top(ReportTop.moment), isEmpty);
  });

  test('장면 넷, 이름표 다섯, 장면 향수 둘까지. 3개 언어로 같은 결과를 다시 읽는다', () {
    const places = ['집', '카페', '공원', '바다', '야구장', '전시회'];
    const purposes = ['데이트', '기념일', '친구들 모임', '소개팅', '출근·업무', '혼자 시간'];
    final scents = [...warmIds, freshId];
    final r = _report([
      for (var i = 0; i < 18; i++)
        _entry(
          i + 1,
          scent: scents[(i + i ~/ 6) % 6],
          tags: [places[i % 6], purposes[i % 6], kTasteWishes[i % 6]],
          avatar: Avatar(lookId: AvatarLook.all[i % 6].id),
        ),
    ]);
    expect(r.scenes.map((s) => s.label), ['집', '카페', '공원', '바다']);
    expect(r.scenes.first.scents.map((e) => e.$1.id), [warmId, 'pdm_herod']);
    expect(r.moods, hasLength(6));
    final byTime = _report(everyDay(from: DateTime(2027), count: 15));
    for (final lang in AppLang.values) {
      L.current = lang;
      for (final kind in ReportTop.values) {
        expect(r.top(kind), hasLength(5));
      }
      final labels = [
        for (final kind in ReportTop.values) ...r.top(kind).map((e) => e.label),
        ...r.scenes.map((e) => e.label),
        byTime.scenes.single.label,
      ];
      expect(labels.every((s) => s.isNotEmpty), isTrue);
      expect(labels.join(' ').contains(RegExp('[가-힣]')), lang == AppLang.ko);
    }
  });

  test('두 달 합친 기간에서 삭제된 향수는 빼고 레이어링에 남은 향수는 센다', () {
    final rows = [
      ...everyDay(from: DateTime(2026, 12, 2), count: 30, tags: ['피곤함']),
      ...everyDay(from: DateTime(2027), count: 7, tags: ['행복함']),
      _entry(8, scent: 'gone', layers: [freshId, warmId], tags: ['행복함']),
      _entry(9, scent: 'gone', tags: ['외로움']),
      ...everyDay(from: DateTime(2027, 2), count: 7, tags: ['행복함']),
      log(DateTime(2027, 3, 1), tags: ['피곤함']),
    ];
    final result = characterTimeline(rows, catalogMap, DateTime(2027, 3, 2)).latest!;
    expect((result.start, result.end), (DateTime(2027), DateTime(2027, 3)));
    final r = CharacterReport(result);
    expect(r.days, hasLength(15));
    expect(r.moods.single.$1, '행복함');
    expect(r.moods.single.$2, hasLength(15));
    expect(r.top(ReportTop.scent).map((e) => (e.perfume!.id, e.logs.length)), [
      (warmId, 15),
      (freshId, 1),
    ]);
    expect(r.facts.singleWhere((f) => f.kind == StoryKind.impression).logs, hasLength(14));
  });

  test('날씨 여섯 묶음의 경계와 최소 횟수, 산뜻한 쪽 기록을 확인한다', () {
    for (final (weather, temp, sky) in <(ReportWeather, double?, String?)>[
      (ReportWeather.cold, 9.9, null),
      (ReportWeather.hot, 25, null),
      (ReportWeather.rain, 10, 'storm'),
      (ReportWeather.snow, 24.9, 'snow'),
      (ReportWeather.clear, null, 'clear'),
      (ReportWeather.cloudy, null, 'cloudy'),
    ]) {
      final r = _report([
        for (var i = 1; i <= 3; i++)
          _entry(i, temp: temp, weather: sky, scent: i == 3 ? warmId : freshId),
        for (var i = 4; i <= 15; i++) _entry(i, temp: 10, weather: 'partlyCloudy'),
      ]);
      final fact = r.facts.singleWhere((f) => f.kind == StoryKind.weather);
      expect((fact.weather, fact.total, fact.warmSide), (weather, 3, false));
      expect(_ids(fact.logs), [1, 2]);
    }
  });

  test('날씨는 기존 이유처럼 한 병에 쏠린 비율을 먼저 보고 동률이면 앞선 묶음을 쓴다', () {
    final r = _report([
      // 추운 날 한 병이 3/4, 맑은 날 한 병이 4/4. 포근한 쪽 수만 보면 둘 다 4/4입니다.
      for (var i = 1; i <= 4; i++) _entry(i, temp: 5, scent: i == 4 ? 'pdm_herod' : warmId),
      for (var i = 5; i <= 8; i++) _entry(i, weather: 'clear'),
      for (var i = 9; i <= 15; i++) _entry(i, weather: 'cloudy'),
    ]);
    expect(r.facts.last.weather, ReportWeather.clear);
    expect(_ids(r.facts.last.logs), [5, 6, 7, 8]);
    expect(r.result.proReasons.first.text, startsWith('맑은 날엔'));
  });

  test('5만 개 일기 중 보고서는 선택한 기간만 읽고 한 번 계산한 결과를 쓴다', () {
    final rows = [
      for (var i = 0; i < 49985; i++)
        log(DateTime(2026, 12, 2).add(Duration(seconds: i)), id: freshId),
      ...everyDay(from: DateTime(2027), count: 15, tags: ['차분함']),
    ];
    final r = _report(rows);
    expect(r.days, hasLength(15));
    expect(r.facts.first.logs, hasLength(15));
    expect(r.moods.single.$2, hasLength(15));
    expect(r.scenes.single.logs, hasLength(15));
    expect(r.top(ReportTop.scent).single.perfume?.id, warmId);
    expect(r.top(ReportTop.scent), same(r.top(ReportTop.scent)));
    expect(r.moodsAt(ReportTime.day), same(r.moodsAt(ReportTime.day)));
    expect(r.facts, same(r.facts));
  });
}
