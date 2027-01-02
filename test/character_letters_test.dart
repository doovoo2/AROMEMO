import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/character_letters.dart';
import 'package:fragrance_diary/data/character_letters_text.dart';
import 'package:fragrance_diary/data/character_report.dart';
import 'package:fragrance_diary/data/character_report_text.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/notes.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/taste_card.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';

import 'support/character_logs.dart';

const _out = Occasion.beforeWork;
const _in = Occasion.afterShower;
const _wood = 'pdm_herod';
const _coolWood = 'pdm_sedley';
const _shirt = 'w_cardigan_jeans';
const _vest = 'w_vest_slacks';

SprayLog _log(
  int day, {
  int hour = 9,
  String scent = warmId,
  List<String> layers = const [],
  Occasion when = Occasion.custom,
  List<String> tags = const [],
  String? look,
  String? memo,
  String? weather,
  double? temp,
}) => SprayLog(
  id: '$day-$hour',
  sprayedAt: DateTime(2026, 12, day, hour),
  perfumeId: scent,
  layeredPerfumeIds: layers,
  occasion: when,
  points: const {BodyPart.wristL: 1},
  tags: tags,
  avatar: look == null ? null : Avatar(lookId: look),
  memo: memo,
  weatherKind: weather,
  weatherTempC: temp,
);

// 부족한 수는 다른 향, 태그와 아바타가 없는 낮 기록으로 채웁니다.
final _fill = catalogMap.values
    .where((p) => ![...warmIds, ...freshIds].any((id) => catalogMap[id]!.brand == p.brand))
    .take(15)
    .toList();

CharacterLetters _letters(
  List<SprayLog> logs, {
  TasteCard card = const TasteCard(),
  List<SprayLog> before = const [],
  String? last,
}) {
  final all = [
    ...before,
    ...logs,
    for (var i = logs.length; i < 15; i++) _log(i + 1, hour: 13, scent: _fill[i].id),
  ];
  final results = characterTimeline(all, catalogMap, DateTime(2027, 3, 1)).results;
  return CharacterLetters(
    CharacterReport(results.last, past: results.take(results.length - 1).toList()),
    card,
    lastWish: last,
  );
}

extension on CharacterLetters {
  T? scene<T extends LetterScene>() => scenes.whereType<T>().singleOrNull;
}

List<String> _ids(List<SprayLog> logs) => logs.map((l) => l.id).toList();

List<SprayLog> _before(int amber, {String rest = _wood, String? look}) => [
  for (var i = 0; i < 16; i++) _log(i - 29, scent: i < amber ? warmId : rest, look: look),
];

void main() {
  tearDown(() => L.current = AppLang.ko);

  test('같은 곳에서 가장 잦은 시간에 입은 마지막 옷만 고른다', () {
    WishScene scene(String? outfit) => _letters([
      for (var i = 1; i <= 3; i++) _log(i, tags: ['자신감', '회사·학교'], look: i == 3 ? null : outfit),
      _log(4, hour: 17, tags: ['자신감', '회사·학교'], look: _shirt),
      for (var i = 5; i <= 7; i++) _log(i, hour: 18, tags: ['자신감', '집'], look: _shirt),
    ], card: const TasteCard(wish: ['자신감'])).scene<WishScene>()!;
    final s = scene(_vest);
    expect(s.stage.place, DiaryPlace.office);
    expect(s.stage.phase, DayPhase.morning);
    expect(s.stage.avatar, same(s.logs[1].avatar));
    expect(scene(null).stage.avatar, isNull);
  });

  test('취향에 맞는 기록 6개, 많은 쪽 60%, 비율 차이 40%p 경계', () {
    bool? saved(int a, int n, int b, int m) => _letters([
      for (var i = 0; i < n; i++) _log(i + 1, when: _out, scent: i < a ? warmId : freshId),
      for (var i = 0; i < m; i++) _log(i + n + 1, when: _in, scent: i < b ? warmId : freshId),
    ], card: const TasteCard(notes: ['바닐라'])).scene<TwoScene>()!.savedForMe;
    expect(saved(1, 6, 4, 6), isNull);
    expect(saved(1, 6, 5, 6), isTrue);
    expect(saved(5, 6, 1, 6), isFalse);
    expect(saved(2, 10, 6, 10), isTrue);
    expect(saved(2, 10, 6, 11), isNull);
    expect(saved(4, 10, 6, 6), isTrue);
    expect(saved(5, 10, 6, 6), isNull);
  });

  test('바로 전 25%인 계열은 건너뛰고 그다음 후보를 찾는다', () {
    TwoScene scene(int previous) => _letters(
      [
        for (var i = 1; i <= 16; i++)
          _log(i, when: i.isOdd ? _out : _in, scent: i <= 9 ? warmId : freshId),
      ],
      before: _before(previous),
      card: const TasteCard(groups: ['레더']),
    ).scene<TwoScene>()!;
    expect(scene(3).grown!.$1, '앰버');
    expect(scene(4).grown!.$1, '시트러스');
    expect(_ids(scene(4).grown!.$2), [for (var i = 10; i <= 16; i++) '$i-9']);
  });

  test('노트만 고른 카드, 계열과 같은 이름, 레이어링, 3일과 25% 경계', () {
    TwoScene scene(TasteCard card, {int count = 4, int days = 4, bool layered = false}) =>
        _letters([
          for (var i = 0; i < 16; i++)
            _log(
              i < 4 ? i % days + 1 : i + 1,
              hour: i < days ? 9 : 10,
              when: i.isOdd ? _out : _in,
              scent: i < count ? warmId : freshId,
              layers: layered && i == 0 ? [freshId] : [],
            ),
        ], card: card).scene<TwoScene>()!;
    const notes = TasteCard(notes: ['레몬']);
    expect(scene(notes, days: 3).grown!.$1, '앰버');
    expect(scene(notes, days: 2).grown, isNull);
    expect(scene(notes, count: 3).grown, isNull);
    expect(scene(notes, layered: true).grown, isNull);
    expect(scene(const TasteCard(groups: ['시트러스'], notes: ['바닐라'])).grown, isNull);
    expect(scene(const TasteCard(groups: ['구르망', '시트러스'])).grown, isNull);
    final sameName = _letters([
      for (var i = 1; i <= 15; i++) _log(i, when: i.isOdd ? _out : _in, scent: _wood),
    ], card: const TasteCard(notes: ['우디'])).scene<TwoScene>()!;
    expect(sameName.grown, isNull);
  });

  test('카드에 없는 브랜드도 직전의 같은 향수면 새 이름이 아니다. 스탠드는 밤의 침실이다', () {
    NightScene scene(int previous, {String brand = 'Acqua di Parma'}) => _letters(
      [for (var i = 1; i <= 3; i++) _log(i, when: _out, look: _vest)],
      card: TasteCard(brands: [brand]),
      before: previous < 0 ? [] : _before(previous),
    ).scene<NightScene>()!;
    expect(scene(-1).newName, isTrue);
    expect(scene(0).newName, isTrue);
    expect(scene(1).newName, isFalse);
    expect(scene(0, brand: 'Tom Ford').newName, isFalse);
    final s = scene(0);
    expect(s.atNight, isFalse);
    expect(_ids(s.logs), ['1-9', '2-9', '3-9']);
    expect(s.stage.place, DiaryPlace.bedroom);
    expect(s.stage.phase, DayPhase.night);
    expect(s.stage.avatar?.lookId, _vest);
  });

  test('브랜드의 순간은 전체 60%까지, 흔한 때와 추위 뒤에 드문 눈을 찾는다', () {
    List<BrandMoment> moments(int works, int snowy) => _letters([
      for (var i = 1; i <= 15; i++)
        _log(
          i,
          scent: i <= 2 ? freshId : warmId,
          when: i <= works ? _out : _in,
          temp: 5,
          weather: i <= snowy ? 'snow' : 'clear',
        ),
    ], card: const TasteCard(brands: ['Acqua di Parma', 'Tom Ford'])).scene<NightScene>()!.brands;
    expect(moments(9, 2).single.occasion, _out);
    final snow = moments(10, 9).single;
    expect(snow.weather, ReportWeather.snow);
    expect(_ids(snow.logs), ['1-9', '2-9']);
    expect(moments(10, 10), isEmpty);
    expect(moments(10, 1), isEmpty);
  });

  test('가장 많은 기분이 가라앉았으면 다음 기분으로 대신하지 않는다', () {
    TwoScene scene(String mood) => _letters([
      for (var i = 1; i <= 5; i++) _log(i, when: _out, tags: [i <= 3 ? mood : '힐링']),
      for (var i = 6; i <= 7; i++) _log(i, when: _in, tags: ['차분함']),
    ]).scene<TwoScene>()!;
    expect(scene('피곤함').people.mood, isNull);
    expect(scene('피곤함').basis, TwoBasis.plain);
    expect(scene('자신감').basis, TwoBasis.mood);
    expect(scene('자신감').people.mood, '자신감');
    expect(_ids(scene('자신감').me.logs), ['6-9', '7-9']);
  });

  test('바람은 카드 순으로 동률을 풀고 한 기록의 기분 중복을 빼고 센다', () {
    const card = TasteCard(wish: ['힐링', '행복함']);
    final logs = [
      _log(1, tags: ['행복함']),
      _log(2, tags: [' #힐링 ', '힐링', '행복함']),
      _log(3, tags: ['힐링']),
    ];
    final letters = _letters(logs, card: card, last: '행복함');
    final wish = letters.scene<WishScene>()!;
    expect(letters.free, same(wish));
    expect(wish.wish, '힐링');
    expect(_ids(wish.logs), ['2-9', '3-9']);
    expect(wish.total, 3);
    expect(_ids(wish.other!.$2), ['1-9', '2-9']);
    expect(wish.instead, isNull);
    expect(letters.nextWishes, ['힐링', '자신감', kWishNew]);
    expect(letters.reply, isNull);
    final other = _letters(logs.take(2).toList(), card: card);
    expect(other.scene<WishScene>()!.wish, '행복함');
    expect(other.nextWishes.toSet(), hasLength(3));
    final missed = _letters([
      for (var i = 1; i <= 3; i++) _log(i, tags: ['우울함']),
      _log(4, tags: ['상쾌함']),
      _log(5, tags: ['상쾌함']),
    ], card: card).scene<WishScene>()!;
    expect(missed.wish, '힐링');
    expect(missed.logs, isEmpty);
    expect(missed.other, isNull);
    expect(missed.instead!.$1, '상쾌함');
    expect(_ids(missed.instead!.$2), ['4-9', '5-9']);
    expect(
      _letters([
        _log(1, tags: ['상쾌함']),
      ], card: card).scene<WishScene>()!.instead,
      isNull,
    );
  });

  test('하루의 네 구간 경계와 우선순위, 같은 약속은 가장 자주 만난 구간에만 나온다', () {
    final letters = _letters([
      _log(1, hour: 5, when: _out),
      _log(2, hour: 10, when: _out),
      _log(3, hour: 11, when: _out, tags: ['행복함']),
      _log(4, hour: 15, when: _out, tags: ['행복함']),
      _log(5, hour: 16, when: _out, tags: ['힐링']),
      for (var i = 6; i <= 9; i++)
        _log(i, hour: i == 6 ? 17 : 20, when: _out, tags: i == 6 ? [] : ['힐링']),
      _log(10, hour: 20),
      _log(11, hour: 21, weather: 'snow'),
      _log(12, hour: 4, tags: ['피곤함']),
      _log(13, hour: 22),
      _log(14, hour: 23),
      _log(15, hour: 23, scent: freshId),
    ], card: const TasteCard(when: [_out]));
    final day = letters.scene<DayScene>()!;
    expect(letters.free, same(day));
    expect(day.parts.map((p) => p.time), DayTime.values);
    expect(day.parts.map((p) => p.tale), [
      DayTale.plain,
      DayTale.bright,
      DayTale.promised,
      DayTale.oneScent,
    ]);
    expect(_ids(day.parts.first.logs), ['1-5', '2-10']);
    expect(day.parts[1].moods, ['행복함', '힐링']);
    expect(day.parts[1].withPeople, isTrue);
    expect(_ids(day.parts[1].logs), ['3-11', '4-15', '5-16']);
    expect(_ids(day.parts[2].logs), ['6-17', '7-20', '8-20', '9-20']);
    final scent = day.parts.last;
    expect(_ids(scent.logs), ['11-21', '12-4', '13-22', '14-23']);
    expect(scent.perfume!.id, warmId);
    expect(scent.evenSnow && scent.evenLow, isTrue);
    expect(scent.always, isFalse);
  });

  test('같은 향 3회와 80% 문턱, 낮은 기분만 해당 기록으로 좁힌다', () {
    DayPart morning(List<SprayLog> logs) => _letters(logs).scene<DayScene>()!.parts.first;
    final three = [_log(1), _log(2), _log(3)];
    expect(morning(three).always, isTrue);
    expect(morning(three.take(2).toList()).tale, DayTale.plain);
    expect(morning([...three, _log(4, scent: freshId)]).tale, DayTale.plain);
    for (final mood in ['피곤함', '설레임']) {
      final part = morning([
        _log(1, tags: [mood]),
        _log(2, tags: [mood]),
        _log(3, scent: freshId),
      ]);
      expect(part.tale, DayTale.mood);
      expect(_ids(part.logs), ['1-9', '2-9', if (mood == '설레임') '3-9']);
    }
    DayPart bright(Occasion last) => morning([
      for (var i = 1; i <= 4; i++) _log(i, when: _out, tags: i < 4 ? ['힐링'] : []),
      _log(5, when: last),
    ]);
    expect(bright(Occasion.custom).withPeople, isTrue);
    expect(bright(_in).withPeople, isFalse);
    expect(_ids(bright(_in).logs), ['1-9', '2-9', '3-9']);
    expect(_letters([_log(1)]).scene<DayScene>(), isNull);
  });

  test('옷 네 벌에 카드의 옷을 포함하고 빈 메모, 기타, 낮은 기분은 빼고 고른다', () {
    final daily = AvatarLook.forCategory(LookCategory.daily).take(4).toList();
    final guest = AvatarLook.forCategory(LookCategory.guest).first;
    final logs = [
      for (var i = 1; i <= 5; i++)
        _log(
          i,
          look: daily.first.id,
          when: i == 2 ? _out : Occasion.custom,
          memo: i == 3 ? ' 한 줄 ' : '  ',
          tags: i <= 2
              ? ['힐링']
              : i <= 4
              ? ['외로움']
              : [],
        ),
      for (var i = 1; i < 4; i++) _log(i + 5, look: daily[i].id, tags: ['행복함']),
      _log(9, look: guest.id),
    ];
    final photos = _letters(
      logs,
      card: const TasteCard(looks: [LookCategory.guest]),
    ).scene<LooksScene>()!.photos;
    expect(photos.map((p) => p.look), [...daily.take(3), guest]);
    expect(photos.last.said, isTrue);
    expect(photos.first.said, isFalse);
    expect(photos.first.line, '한 줄');
    expect(photos.first.occasion, _out);
    expect(photos.first.mood, '힐링');
    expect(photos[1].mood, isNull);
    expect(_ids(photos.last.logs), ['9-9']);
    expect(photos.every((p) => p.stage.avatar != null), isTrue);
    expect(
      _letters([
        ...logs,
        _log(10, look: daily.first.id, tags: ['피곤함']),
      ]).scene<LooksScene>()!.photos.first.mood,
      isNull,
    );
    expect(_letters(logs.take(5).toList()).scene<LooksScene>(), isNull);
  });

  test('양쪽 2개, 4일, 계열 60%와 25%p, 온도 2/3 경계와 노트 그림', () {
    TwoScene? split(int a, int n, int b, int m, {bool warmth = false, int days = 10}) {
      final x = warmth ? _wood : warmId;
      final y = warmth ? _coolWood : _wood;
      return _letters([
        for (var i = 0; i < n; i++)
          _log(i % days + 1, hour: 5 + i, when: _out, scent: i < a ? x : y),
        for (var i = 0; i < m; i++) _log(i + n + 1, when: _in, scent: i < b ? y : x),
      ]).scene<TwoScene>();
    }

    expect(split(1, 1, 2, 2), isNull);
    expect(split(2, 2, 2, 2)!.basis, TwoBasis.plain);
    expect(split(4, 4, 4, 4, days: 3)!.basis, TwoBasis.plain);
    expect(split(4, 4, 4, 4, days: 4)!.basis, TwoBasis.group);
    expect(split(3, 5, 4, 5)!.basis, TwoBasis.group);
    expect(split(3, 6, 4, 5)!.basis, TwoBasis.plain);
    expect(split(3, 5, 3, 5)!.basis, TwoBasis.plain);
    final exact = split(5, 8, 5, 8)!;
    expect(exact.basis, TwoBasis.group);
    expect(exact.people.group, '앰버');
    expect(exact.me.group, '우디');
    expect(_ids(exact.people.logs), [for (var i = 0; i < 8; i++) '${i + 1}-${5 + i}']);
    final notes = [...exact.people.notes, ...exact.me.notes];
    expect(notes, isNotEmpty);
    expect(notes.length, lessThanOrEqualTo(6));
    expect(notes.map((n) => noteDictionary[n]!.asset).toSet(), hasLength(notes.length));
    expect(split(4, 6, 4, 6, warmth: true)!.basis, TwoBasis.warmth);
    expect(split(3, 5, 4, 6, warmth: true)!.basis, TwoBasis.plain);
  });

  test('밤의 두 기록을 먼저 고르고 같은 브랜드 순간은 한 번만 말한다', () {
    final s = _letters(
      [
        _log(1, when: Occasion.bedtime, memo: '불빛'),
        _log(2, hour: 21, when: _in, memo: '  '),
        for (var i = 3; i <= 6; i++) _log(i, when: _out, scent: freshId),
        for (var i = 7; i <= 8; i++) _log(i, when: _out, scent: _wood),
        _log(9, when: _in, scent: 'mm_jazz_club', weather: 'storm'),
        _log(10, when: Occasion.goingOut, scent: 'mm_by_the_fireplace', weather: 'rain'),
      ],
      card: const TasteCard(brands: ['Acqua di Parma', 'Parfums de Marly', 'Maison Margiela']),
    ).scene<NightScene>()!;
    expect(s.atNight, isTrue);
    expect(_ids(s.logs), ['1-9', '2-21']);
    expect(s.line!.id, '1-9');
    expect(s.brands.map((m) => _ids(m.logs)), [
      ['3-9', '4-9', '5-9', '6-9'],
      ['9-9', '10-9'],
    ]);
    expect(s.brands.last.weather, ReportWeather.rain);
    expect(
      _letters([_log(1, when: _in, hour: 20), _log(2, when: _in, hour: 21)]).scene<NightScene>(),
      isNull,
    );
    expect(_letters([_log(1), _log(2), _log(3, memo: ' ')]).scene<NightScene>()!.line, isNull);
  });

  test('지친 날 뒤 처음 갠 기록은 14일까지, 섞인 기분과 다음 기간은 제외한다', () {
    TiredScene tired(int d) => _letters([
      _log(1, tags: ['우울함']),
      _log(2, tags: ['피곤함', '행복함'], weather: 'snow'),
      _log(d, tags: ['힐링']),
      _log(d + 1, tags: ['차분함']),
      _log(22, tags: ['외로움']),
      _log(31, tags: ['행복함']),
      for (var i = 3; i <= 12; i++) _log(i),
    ]).scene<TiredScene>()!;
    final s = tired(16);
    expect(s.log.id, '2-9');
    expect(s.sky, WeatherKind.snow);
    expect(s.after!.id, '16-9');
    expect(s.afterMood, '힐링');
    expect(s.days, 14);
    expect(tired(17).log.id, '22-9');
    expect(tired(17).after, isNull);
    final sameDay = _letters([
      _log(1, tags: ['우울함']),
      _log(1, hour: 20, tags: ['힐링']),
    ]).scene<TiredScene>()!;
    expect(sameDay.days, 0);
    expect(sameDay.after!.id, '1-20');
  });

  test('빈 일기 15개와 기분만 있는 일기, 사라진 향수는 사실을 보태지 않는다', () {
    final empty = _letters([]);
    expect(empty.scenes, isEmpty);
    expect(empty.free, isNull);
    expect(empty.cardMonths, isNull);
    expect(empty.nextWishes, ['자신감', '힐링', kWishNew]);
    final logs = [
      for (var i = 0; i < 15; i++) _log(i + 1, hour: 13, scent: _fill[i].id, tags: ['외로움']),
    ];
    final moods = _letters([
      ...logs,
      _log(16, scent: 'gone', tags: ['힐링']),
    ]);
    expect(moods.scenes.single, isA<TiredScene>());
    expect(moods.free, isNull);
    expect(moods.scene<TiredScene>()!.after, isNull);
    expect(moods.report.result.logs, hasLength(15));
    final deleted = _letters([
      for (var i = 1; i <= 3; i++) _log(i, scent: 'gone', layers: [freshId]),
    ]);
    expect(deleted.scene<NightScene>()!.perfume.id, freshId);
  });

  test('카드 21일, 45일과 반올림, 두 달을 합친 기간의 첫 기록부터 빈 날을 센다', () {
    final letters = _letters([
      for (var i = 5; i <= 12; i++) _log(i),
      for (var i = 32; i <= 38; i++) _log(i),
    ], before: _before(5));
    final report = letters.report;
    expect(report.result.start, DateTime(2026, 12));
    expect(report.result.end, DateTime(2027, 2));
    expect(letters.blankDays, 62 - 4 - 15);
    for (final (days, months) in [(20, null), (21, 1), (45, 1), (46, 2), (74, 2), (75, 3)]) {
      final date = DateTime(2027, 2, 1 - days);
      expect(
        CharacterLetters(report, TasteCard(savedAt: date, wish: const ['힐링'])).cardMonths,
        months,
      );
    }
  });

  test('지난 쪽지의 답은 오래된 순, 처음인 향수 먼저, 없으면 옷 하나만', () {
    CharacterLetters month(String? wish, {bool newScent = false, bool newLook = false}) => _letters(
      [
        for (var i = 15; i >= 1; i--)
          _log(
            i,
            look: newLook && i <= 2 ? _vest : _shirt,
            tags: i == 2 || i == 8 ? ['자신감'] : [],
            layers: newScent && i >= 5 ? [freshId] : [],
          ),
      ],
      before: _before(16, look: _shirt),
      last: wish,
    );
    expect(month(null).reply, isNull);
    expect(_ids(month('자신감').reply!.logs), ['2-9', '8-9']);
    expect(month('힐링').reply!.logs, isEmpty);
    expect(month(kWishNew).reply!.logs, isEmpty);
    final scent = month(kWishNew, newScent: true, newLook: true).reply!;
    expect(scent.perfume!.id, freshId);
    expect(_ids(scent.logs), ['5-9']);
    final look = month(kWishNew, newLook: true).reply!;
    expect(look.look!.id, _vest);
    expect(_ids(look.logs), ['1-9']);
    final all = _letters(
      [for (var d = 1; d <= 15; d++) _log(d, scent: _wood), for (var d = 32; d <= 46; d++) _log(d)],
      before: _before(16),
      last: kWishNew,
      card: const TasteCard(brands: ['Acqua di Parma']),
    );
    expect(all.reply!.logs, isEmpty);
    expect(all.scene<NightScene>()!.newName, isTrue);
  });

  test('90개 기록의 여섯 장면과 쪽지에서 세 언어 문장과 밑줄마다 실제 기록이 이어진다', () {
    final letters = _letters(
      [
        for (var d = 1; d <= 30; d++) ...[
          _log(d, when: _out, tags: ['자신감'], look: _vest, scent: d <= 2 ? freshId : _wood),
          _log(d, hour: 14, when: Occasion.goingOut, look: _shirt, tags: [d == 1 ? '피곤함' : '행복함']),
          _log(d, hour: 22, when: _in, look: _shirt, tags: ['차분함']),
        ],
      ],
      before: _before(0),
      last: '자신감',
      card: const TasteCard(
        wish: ['차분함', '자신감'],
        looks: [LookCategory.daily],
        when: [_out],
        groups: ['앰버'],
        notes: ['바닐라'],
        brands: ['Acqua di Parma'],
      ),
    );
    expect(letters.blankDays, 1); // 12월 31일
    void check(LetterCopy copy) {
      expect(copy.hand.trim(), isNotEmpty);
      expect(copy.body.trim(), isNotEmpty);
      expect(storyParts(copy.body).where((p) => p.tap), hasLength(copy.taps.length));
      for (final logs in copy.taps) {
        expect(logs, isNotEmpty);
        expect(logs.every(letters.report.result.logs.contains), isTrue);
      }
    }

    for (final lang in AppLang.values) {
      L.current = lang;
      final scenes = letters.scenes;
      expect(letters.scenes, same(scenes));
      expect(scenes.map((s) => s.runtimeType), [
        WishScene,
        DayScene,
        LooksScene,
        TwoScene,
        NightScene,
        TiredScene,
      ]);
      for (final s in scenes) {
        expect(LetterText.sceneName(s), isNotEmpty);
        if (s is! TiredScene) expect(LetterText.note(s), isNotEmpty);
        switch (s) {
          case WishScene():
            check(LetterText.wish(s));
          case DayScene():
            expect(s.said, [_out.label]);
            for (final p in s.parts) {
              check(LetterText.day(p));
            }
          case LooksScene():
            expect(s.said, [LookCategory.daily.label]);
            expect(LetterText.photoNames(s.photos), hasLength(s.photos.length));
            check(LetterText.looks(s));
          case TwoScene():
            expect(s.said, [trFamily('앰버'), trData('바닐라')]);
            check(LetterText.two(s));
          case NightScene():
            expect(s.said, [catalogMap[freshId]!.brandLocal]);
            expect(s.brands.single.brand, s.said.single);
            check(LetterText.night(s));
          case TiredScene():
            check(LetterText.tired(s));
        }
      }
      check(LetterText.reply(letters.reply!));
      expect(LetterText.letter(letters), isNotEmpty);
    }
  });

  test('5만 개 기록이 있어도 선택한 기간의 기록만 장면과 기분 답장에 쓴다', () {
    final logs = [
      for (var i = 0; i < 49985; i++) log(DateTime(2026, 11, 1, 9, 0, i), tags: ['우울함', '행복함']),
      for (var i = 1; i <= 15; i++) _log(i, scent: freshId, tags: ['힐링']),
    ];
    final results = characterTimeline(logs, catalogMap, DateTime(2027, 1)).results;
    final letters = CharacterLetters(
      CharacterReport(results.last, past: [results.first]),
      const TasteCard(wish: ['힐링']),
      lastWish: '행복함',
    );
    expect(letters.scenes.map((s) => s.runtimeType), [WishScene, NightScene]);
    expect(letters.scene<WishScene>()!.logs, hasLength(15));
    expect(letters.reply!.logs, isEmpty);
    expect(letters.scene<NightScene>()!.perfume.id, freshId);
    expect(letters.scenes, same(letters.scenes));
  });
}
