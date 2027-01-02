import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/character_letters.dart';
import 'package:fragrance_diary/data/character_report.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/taste_card.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';

import 'character_logs.dart';

/// 손으로 적은 편지 장면들. 계산(`character_letters.dart`)과 상관없이 글과 화면을 확인할 때 씁니다.

AvatarLook look(String id) => AvatarLook.of(Avatar(lookId: id));

SprayLog dayLog(
  int day, {
  int hour = 9,
  List<String> tags = const [],
  Occasion occasion = Occasion.beforeWork,
  String id = warmId,
  String lookId = 'w_vest_slacks',
  String? memo,
  String? weather,
}) => SprayLog(
  id: 'letter-$day-$hour',
  perfumeId: id,
  sprayedAt: DateTime(2026, 12, day, hour),
  occasion: occasion,
  points: const {BodyPart.wristL: 1},
  tags: tags,
  memo: memo,
  avatar: Avatar(lookId: lookId),
  weatherKind: weather ?? 'partlyCloudy',
  weatherTempC: 2,
);

LetterStage stage(DiaryPlace place, DayPhase phase, [String lookId = 'w_vest_slacks']) =>
    LetterStage(
      place: place,
      phase: phase,
      avatar: Avatar(lookId: lookId),
    );

// ── 1. 되고 싶은 나 ───────────────────────────────────────────

WishScene sampleWish(
  List<String> wishes, {
  List<int> days = const [2, 23],
  int total = 30,
  (String, List<SprayLog>)? other,
  (String, List<SprayLog>)? instead,
}) => WishScene(
  wish: wishes.first,
  wishes: wishes,
  stage: stage(DiaryPlace.office, DayPhase.morning),
  logs: [
    for (final d in days) dayLog(d, tags: [wishes.first]),
  ],
  total: total,
  other: other,
  instead: instead,
);

List<WishScene> sampleWishes() => [
  for (final w in kTasteWishes) sampleWish([w]),
  sampleWish(['자신감', '차분함'], other: ('차분함', [dayLog(7, hour: 23)])),
  sampleWish(['행복함'], days: [for (var d = 1; d <= 20; d++) d]),
  sampleWish(['힐링'], days: [1, 2, 3, 4, 5]),
  sampleWish(['상쾌함'], days: [], instead: ('차분함', [dayLog(3), dayLog(4)])),
  sampleWish(['상쾌함'], days: []),
];

// ── 2. 하루의 하늘 ────────────────────────────────────────────

DayPart part(
  DayTime time,
  DayTale tale, {
  List<String> moods = const [],
  Occasion? occasion,
  bool perfume = false,
  bool always = false,
  bool evenSnow = false,
  bool evenLow = false,
  bool withPeople = false,
}) => DayPart(
  time: time,
  stage: switch (time) {
    DayTime.morning => stage(DiaryPlace.office, DayPhase.morning),
    DayTime.day => stage(DiaryPlace.cafe, DayPhase.day, 'w_cardigan_jeans'),
    DayTime.evening => stage(DiaryPlace.restaurant, DayPhase.evening, 'w_cable_skirt'),
    DayTime.night => stage(DiaryPlace.bedroom, DayPhase.night, 'w_cardigan_jeans'),
  },
  logs: [dayLog(2), dayLog(5), dayLog(6)],
  tale: tale,
  moods: moods,
  occasion: occasion,
  perfume: perfume ? catalogMap[warmId] : null,
  always: always,
  evenSnow: evenSnow,
  evenLow: evenLow,
  withPeople: withPeople,
);

List<DayPart> sampleDayParts() => [
  for (final t in DayTime.values) ...[
    part(t, DayTale.promised, occasion: Occasion.bedtime),
    part(t, DayTale.promised, occasion: Occasion.beforeWork),
    part(t, DayTale.bright, moods: ['설레임', '행복함'], withPeople: true),
    part(t, DayTale.bright, moods: ['힐링']),
    part(t, DayTale.oneScent, perfume: true, always: true, evenSnow: true, evenLow: true),
    part(t, DayTale.oneScent, perfume: true, evenSnow: true),
    part(t, DayTale.oneScent, perfume: true),
    part(t, DayTale.mood, moods: ['차분함']),
    part(t, DayTale.mood, moods: ['피곤함']),
    part(t, DayTale.plain),
  ],
];

DayScene sampleDay() => DayScene(
  said: [Occasion.bedtime.label],
  parts: [
    part(DayTime.morning, DayTale.oneScent, perfume: true, always: true, evenSnow: true),
    part(DayTime.day, DayTale.mood, moods: ['상쾌함']),
    part(DayTime.evening, DayTale.bright, moods: ['설레임', '행복함'], withPeople: true),
    part(DayTime.night, DayTale.promised, occasion: Occasion.bedtime),
  ],
);

// ── 3. 사진 ───────────────────────────────────────────────────

LookPhoto photo(
  String id, {
  String? mood,
  Occasion? occasion,
  String? line,
  bool said = false,
  List<int> days = const [2, 5],
}) => LookPhoto(
  look: look(id),
  stage: stage(DiaryPlace.cafe, DayPhase.day, id),
  logs: [for (final d in days) dayLog(d, lookId: id)],
  mood: mood,
  occasion: occasion,
  line: line,
  said: said,
);

List<LooksScene Function()> sampleLooks() => [
  () => LooksScene(
    said: [LookCategory.daily.label],
    photos: [
      photo('w_vest_slacks', occasion: Occasion.beforeWork),
      photo('w_cable_skirt', mood: '설레임'),
      photo('w_cardigan_jeans', said: true, days: const [3, 4, 9, 12, 20]),
      photo('w_balloon_tee', mood: '설레임', occasion: Occasion.beforeWork),
    ],
  ),
  () => LooksScene(
    said: [LookCategory.guest.label, LookCategory.athletic.label],
    photos: [photo('w_vest_slacks'), photo('w_cable_skirt')],
  ),
  () => LooksScene(
    photos: [
      photo('w_vest_slacks', mood: '차분함'),
      photo('w_cable_skirt'),
    ],
  ),
];

// ── 4. 두 모습 ────────────────────────────────────────────────

TwoScene sampleTwo(
  TwoBasis basis, {
  bool? savedForMe,
  (String, List<SprayLog>)? grown,
  List<String> said = const [],
}) => TwoScene(
  said: said,
  people: TwoSide(
    stage: stage(DiaryPlace.restaurant, DayPhase.evening, 'w_cable_skirt'),
    logs: [dayLog(3, hour: 18), dayLog(8, hour: 18)],
    group: '구르망',
    warm: true,
    mood: '설레임',
    notes: const ['바닐라', '통카빈', '앰버'],
  ),
  me: TwoSide(
    stage: stage(DiaryPlace.cafe, DayPhase.day, 'w_cardigan_jeans'),
    logs: [dayLog(4, hour: 14), dayLog(9, hour: 14)],
    group: '시트러스',
    mood: '차분함',
    notes: const ['레몬', '베르가못', '자몽'],
  ),
  basis: basis,
  savedForMe: savedForMe,
  grown: grown,
);

List<TwoScene> sampleTwos() => [
  for (final b in TwoBasis.values) sampleTwo(b),
  sampleTwo(TwoBasis.group, savedForMe: true),
  sampleTwo(TwoBasis.warmth, savedForMe: false),
  sampleTwo(TwoBasis.group, grown: ('플로럴', [dayLog(11), dayLog(12), dayLog(13)])),
  sampleTwo(TwoBasis.plain, grown: ('우디', [dayLog(11), dayLog(12), dayLog(13)])),
];

// ── 5. 스탠드 ─────────────────────────────────────────────────

BrandMoment _tomFord() => BrandMoment(
  brand: catalogMap[warmId]!.brandLocal,
  logs: [dayLog(2), dayLog(5)],
  occasion: Occasion.beforeWork,
);

BrandMoment _rainy(ReportWeather weather) => BrandMoment(
  brand: catalogMap['lelabo_bergamote22']!.brandLocal,
  logs: [dayLog(10, hour: 22), dayLog(17, hour: 22)],
  weather: weather,
);

NightScene sampleNight({
  bool atNight = true,
  bool newName = true,
  List<BrandMoment> brands = const [],
  String? line = '모닥불',
}) => NightScene(
  said: [for (final b in brands) b.brand],
  perfume: catalogMap['mm_by_the_fireplace']!,
  logs: [dayLog(1, hour: 23), dayLog(6, hour: 23)],
  stage: stage(DiaryPlace.bedroom, DayPhase.night, 'w_cardigan_jeans'),
  atNight: atNight,
  newName: newName,
  line: line == null ? null : dayLog(6, hour: 23, memo: line),
  brands: brands,
);

List<NightScene Function()> sampleNights() => [
  for (final atNight in [true, false])
    for (final newName in [true, false]) ...[
      () => sampleNight(atNight: atNight, newName: newName, brands: [_tomFord()]),
      () => sampleNight(atNight: atNight, newName: newName),
    ],
  for (final w in ReportWeather.values) () => sampleNight(brands: [_tomFord(), _rainy(w)]),
];

// ── 6. 지친 날 ────────────────────────────────────────────────

TiredScene sampleTired({
  String mood = '피곤함',
  WeatherKind? sky = WeatherKind.snow,
  int? days = 2,
  bool out = true,
}) => TiredScene(
  log: dayLog(16, tags: [mood], occasion: out ? Occasion.beforeWork : Occasion.bedtime),
  mood: mood,
  stage: stage(DiaryPlace.entrance, DayPhase.morning),
  sky: sky,
  after: days == null ? null : dayLog(16 + days, hour: 18, tags: ['행복함']),
  afterMood: days == null ? null : '행복함',
  days: days ?? 0,
);

List<TiredScene> sampleTireds() => [
  for (final m in kLowMoods) ...[
    sampleTired(mood: m),
    sampleTired(mood: m, days: null, out: false, sky: null),
  ],
  for (final d in [0, 1, 2, 3, 4, 14]) sampleTired(days: d),
];

// ── 답과 전체 ─────────────────────────────────────────────────

List<LastWishReply> sampleReplies() => [
  LastWishReply('자신감', [dayLog(2)]),
  LastWishReply('힐링', [for (var d = 1; d < 9; d++) dayLog(d)]),
  const LastWishReply('상쾌함', []),
  const LastWishReply(kWishNew, []),
  LastWishReply(kWishNew, [dayLog(6)], perfume: catalogMap['mm_by_the_fireplace']),
  LastWishReply(kWishNew, [dayLog(6)], look: look('w_cable_skirt')),
];

/// 장면을 손으로 정한 편지. 화면과 글을 계산 없이 확인합니다.
class SampleLetters extends CharacterLetters {
  SampleLetters(
    super.report,
    super.card, {
    this.scenes = const [],
    this.cardMonths,
    this.blankDays = 0,
    this.nextWishes = const ['자신감', '힐링', kWishNew],
    this.reply,
  });

  @override
  // ignore: overridden_fields
  final List<LetterScene> scenes;
  @override
  final int? cardMonths;
  @override
  final int blankDays;
  @override
  final List<String> nextWishes;
  @override
  final LastWishReply? reply;
}

CharacterReport sampleReport([ScentCharacter me = ScentCharacter.scarf]) =>
    CharacterReport(characterTimeline(logsFor(me), catalogMap, DateTime(2027, 2, 3)).latest!);

SampleLetters sampleLetters(ScentCharacter me, {List<LetterScene> scenes = const []}) =>
    SampleLetters(sampleReport(me), const TasteCard(), scenes: scenes);

/// 여섯 장면이 모두 있는 편지.
SampleLetters fullLetters([ScentCharacter me = ScentCharacter.scarf]) => SampleLetters(
  sampleReport(me),
  TasteCard(
    wish: const ['자신감', '차분함'],
    when: const [Occasion.bedtime],
    looks: const [LookCategory.daily],
    groups: const ['시트러스'],
    brands: [catalogMap[warmId]!.brand],
  ),
  cardMonths: 1,
  blankDays: 7,
  reply: LastWishReply('자신감', [dayLog(2)]),
  scenes: [
    sampleWish(['자신감', '차분함'], other: ('차분함', [dayLog(7, hour: 23)])),
    sampleDay(),
    sampleLooks().first(),
    sampleTwo(TwoBasis.group, savedForMe: true, said: [trFamily('시트러스')]),
    sampleNight(brands: [_tomFord(), _rainy(ReportWeather.rain)]),
    sampleTired(),
  ],
);
