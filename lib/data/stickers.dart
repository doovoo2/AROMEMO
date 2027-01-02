import '../core/i18n.dart';
import 'avatar.dart';
import 'avatar_art_types.dart';
import 'avatar_looks.dart';
import 'bottle_supply.dart';
import 'diary_place.dart';
import 'layering_combo.dart';
import 'models.dart';
import 'notes.dart';
import 'pro_membership.dart';
import 'record_tags.dart';
import 'scent_character.dart';
import 'scent_character_text.dart' show trOf;
import 'sticker_text.dart';
import 'weather_recommender.dart';

/// 스티커북: 기록을 남기다 보면 붙는 스티커 100장과 타이틀 25개.
///
/// 모두 기기 안의 기록으로만 계산하고 서버로 보내지 않습니다. 한 번 받은 스티커는 기록을 지우거나
/// PRO가 끝나도 그대로 남습니다(받은 날은 StickerBookController가 기억).
enum StickerGroup {
  diary,
  weather,
  places,
  style,
  explore,
  layering(pro: true),
  club(pro: true),
  hidden;

  const StickerGroup({this.pro = false});

  /// PRO에서만 모을 수 있는 묶음.
  final bool pro;

  String get label => trOf(kStickerGroupTexts[this]!.$1);
  String get subtitle => trOf(kStickerGroupTexts[this]!.$2);

  List<Sticker> get stickers => [
    for (final s in Sticker.values)
      if (s.group == this) s,
  ];
  List<StickerTitle> get titles => [
    for (final t in StickerTitle.values)
      if (t.group == this) t,
  ];
}

/// 스티커 한 장. 이름(enum 이름)으로 저장하므로 바꾸지 않습니다.
///
/// [art]는 오린 그림(assets/stickers/cut)을 무엇으로 만들었는지입니다. 앞이 look이면 남성 그림이 따로 있습니다.
enum Sticker {
  firstPage(StickerGroup.diary, 1, 'app'),
  photoProof(StickerGroup.diary, 5, 'photo:cafe_latte'),
  oneLiner(StickerGroup.diary, 10, 'icon:pen'),
  sevenPages(StickerGroup.diary, 7, 'note:peony'),
  moodCollector(StickerGroup.diary, 7, 'icon:heart'),
  dreamCode(StickerGroup.diary, 7, 'scene:bedroom'),
  weekPilgrim(StickerGroup.diary, 7, 'note:bergamot'),
  halfMonth(StickerGroup.diary, 15, 'text:15'),
  hundredth(StickerGroup.diary, 100, 'text:100'),
  photoStudio(StickerGroup.diary, 50, 'photo:sea_sunset'),
  scentEssay(StickerGroup.diary, 50, 'icon:feather'),
  morningRitual(StickerGroup.diary, 30, 'scene:entrance'),
  fullPage(StickerGroup.diary, 20, 'icon:page'),
  fullMonth(StickerGroup.diary, 25, 'text:25'),

  spoonOfSun(StickerGroup.weather, 7, 'icon:sun'),
  underUmbrella(StickerGroup.weather, 3, 'icon:umb'),
  overClouds(StickerGroup.weather, 5, 'icon:cloud'),
  scentCoat(StickerGroup.weather, 5, 'look:office'),
  humanAircon(StickerGroup.weather, 5, 'note:mint'),
  weatherFairy(StickerGroup.weather, 5, 'icon:rainbow'),
  rainRegular(StickerGroup.weather, 10, 'icon:umb10'),
  anyWeather(StickerGroup.weather, 4, 'icon:bottle'),
  sunBank(StickerGroup.weather, 30, 'icon:jar'),
  rainSeat(StickerGroup.weather, 5, 'icon:rainbottle'),
  degreeTraveler(StickerGroup.weather, 25, 'icon:thermo'),

  windowSeat(StickerGroup.places, 5, 'scene:cafe'),
  noAudience(StickerGroup.places, 10, 'scene:bedroom_cozy'),
  mondayShield(StickerGroup.places, 10, 'scene:office'),
  walkingScent(StickerGroup.places, 5, 'scene:park'),
  beforeDessert(StickerGroup.places, 5, 'scene:restaurant'),
  withWaves(StickerGroup.places, 3, 'scene:sea'),
  besideArt(StickerGroup.places, 3, 'scene:gallery'),
  insteadOfPassport(StickerGroup.places, 5, 'scene:travel'),
  everyStep(StickerGroup.places, 10, 'scene:hanriver'),
  cityNight(StickerGroup.places, 5, 'scene:hotel'),
  wholeMap(StickerGroup.places, 15, 'icon:map'),
  reservedSeat(StickerGroup.places, 30, 'scene:bookstore'),

  commuteRunway(StickerGroup.style, 5, 'look:office'),
  bestGuest(StickerGroup.style, 3, 'look:guest'),
  sneakers(StickerGroup.style, 5, 'look:boyish'),
  heartAlert(StickerGroup.style, 5, 'look:date'),
  cottonCandy(StickerGroup.style, 5, 'look:pastel'),
  snip(StickerGroup.style, 5, 'look:short'),
  curlsAlive(StickerGroup.style, 5, 'look:perm'),
  dyeFree(StickerGroup.style, 5, 'look:dye'),
  wardrobe(StickerGroup.style, 8, 'look:closet'),
  salonVip(StickerGroup.style, 10, 'look:salon'),
  toneOnTone(StickerGroup.style, 15, 'look:match'),
  gymBuddy(StickerGroup.style, 5, 'look:athletic'),
  twentyLooks(StickerGroup.style, 20, 'icon:hanger'),
  colorChip(StickerGroup.style, 10, 'icon:palette'),
  glassesOn(StickerGroup.style, 4, 'icon:glasses'),
  inSeason(StickerGroup.style, 50, 'notes:cherry_blossom,watermelon,fig,mandarin'),

  shelfOpen(StickerGroup.explore, 3, 'icon:bottle'),
  tasteFairy(StickerGroup.explore, 1, 'note:vanilla_pod'),
  fiveFingers(StickerGroup.explore, 5, 'icon:bottles5'),
  noseTour(StickerGroup.explore, 10, 'note:fig'),
  signature(StickerGroup.explore, 30, 'note:rose'),
  brandWalk(StickerGroup.explore, 10, 'note:iris'),
  niceToMeetMe(StickerGroup.explore, 1, 'note:cocoa'),
  noteLibrary(StickerGroup.explore, 30, 'icon:book'),
  equalLove(StickerGroup.explore, 5, 'icon:hearts'),
  soulScent(StickerGroup.explore, 100, 'icon:crown'),
  lastDrop(StickerGroup.explore, 1, 'icon:empty'),

  onePlusOne(StickerGroup.layering, 1, 'notes:rose,sandalwood'),
  pushPull(StickerGroup.layering, 3, 'notes:vanilla_pod,lemon'),
  trio(StickerGroup.layering, 3, 'icon:swirl'),
  flowerAndWood(StickerGroup.layering, 3, 'notes:peony,cedarwood'),
  secretRecipe(StickerGroup.layering, 3, 'icon:letter'),
  rainMix(StickerGroup.layering, 3, 'icon:umbmix'),
  roomPerfumer(StickerGroup.layering, 5, 'icon:flask'),
  recipeNote(StickerGroup.layering, 5, 'icon:notebook'),
  keepTesting(StickerGroup.layering, 10, 'notes:fig,jasmine'),
  signatureBlend(StickerGroup.layering, 10, 'icon:blend'),
  fourSeasonBlend(StickerGroup.layering, 4, 'icon:flask4'),
  scentPalette(StickerGroup.layering, 10, 'notes:grapefruit,jasmine,patchouli,mint'),
  labJournal(StickerGroup.layering, 50, 'icon:journal'),

  clubEntry(StickerGroup.club, 1, 'icon:ticket'),
  threeMonths(StickerGroup.club, 3, 'icon:moon'),
  fourSeasonsTogether(StickerGroup.club, 12, 'notes:cherry_blossom,lemon,fig,cinnamon'),
  tenBottles(StickerGroup.club, 10, 'icon:bottles10'),
  sampleRich(StickerGroup.club, 15, 'note:amber_resin'),
  shelfTooSmall(StickerGroup.club, 50, 'icon:bottles50'),
  wiseNose(StickerGroup.club, 5, 'icon:check'),
  walletKeeper(StickerGroup.club, 15, 'icon:wallet'),
  seasonReview(StickerGroup.club, 1, 'icon:chart'),
  threeFaces(StickerGroup.club, 3, 'look:dye'),
  likeMyMatch(StickerGroup.club, 3, 'note:honey'),
  oppositeDay(StickerGroup.club, 3, 'note:grapefruit'),
  brandWorldTour(StickerGroup.club, 25, 'note:oud'),
  twentyBottles(StickerGroup.club, 20, 'icon:bottles20'),

  firstSnow(StickerGroup.hidden, 1, 'icon:snow'),
  moonKnows(StickerGroup.hidden, 1, 'icon:moon'),
  newYear(StickerGroup.hidden, 1, 'icon:sunrise'),
  longTimeNoSee(StickerGroup.hidden, 1, 'icon:hourglass'),
  fourSeasonsOfMe(StickerGroup.hidden, 4, 'icon:seasons'),
  eightFaces(StickerGroup.hidden, 8, 'icon:faces'),
  yearOfScent(StickerGroup.hidden, 365, 'text:365'),
  elevenEleven(StickerGroup.hidden, 1, 'text:11:11'),
  sameDayLastYear(StickerGroup.hidden, 1, 'icon:calendar');

  const Sticker(this.group, this.goal, this.art);

  final StickerGroup group;

  /// 이만큼 모이면 붙습니다(룩 종류는 아바타에 따라 달라 [StickerProgress.goal]을 씁니다).
  final int goal;
  final String art;

  StickerCopy get _copy => kStickerTexts[this]!;
  String get label => trOf(_copy.name);
  String get line => trOf(_copy.line);

  /// 조건. 남성 아바타에 없는 룩은 짝이 되는 룩으로 바꿔 적습니다.
  String how({bool male = false}) => trOf((male ? kStickerMaleHow[this] : null) ?? _copy.how);

  bool get isHidden => group == StickerGroup.hidden;
}

/// 무료로 모을 수 있는 스티커 수(PRO 묶음을 뺀 것, 숨은 스티커 포함).
final int kFreeStickerCount = Sticker.values.where((s) => !s.group.pro).length;

/// 스티커를 모으면 받는 타이틀. [group]이 null이면 모든 스티커를 합쳐 셉니다. 이름(enum 이름)으로 저장합니다.
enum StickerTitle {
  lover(null, 10),
  collector(null, 30, 25),
  maestro(null, 60, 50),
  legend(null, 90, 70),
  diaryRookie(StickerGroup.diary, 4, 3),
  diaryKeeper(StickerGroup.diary, 8, 6),
  diaryAuthor(StickerGroup.diary, 13, 9),
  umbrellaNose(StickerGroup.weather, 3),
  weatherNose(StickerGroup.weather, 6, 5),
  cloudFriend(StickerGroup.weather, 10, 7),
  stroller(StickerGroup.places, 4, 3),
  traveler(StickerGroup.places, 8, 6),
  mapmaker(StickerGroup.places, 11, 8),
  mirrorMinutes(StickerGroup.style, 5, 4),
  closetCurator(StickerGroup.style, 10, 7),
  runwayStar(StickerGroup.style, 15, 10),
  curiousNose(StickerGroup.explore, 3, 2),
  explorer(StickerGroup.explore, 6, 4),
  noteDoctor(StickerGroup.explore, 10, 6),
  apprentice(StickerGroup.layering, 3),
  backstreet(StickerGroup.layering, 7, 6),
  master(StickerGroup.layering, 12, 9),
  clubMember(StickerGroup.club, 1),
  clubRegular(StickerGroup.club, 6, 5),
  clubHonorary(StickerGroup.club, 12, 11);

  const StickerTitle(this.group, this.need, [this._needBefore]);

  final StickerGroup? group;

  /// 필요한 스티커 수.
  final int need;

  /// 12-30에 기준을 올리기 전의 수. 그날까지 이만큼 모았으면 받은 타이틀로 남깁니다.
  final int? _needBefore;
  static const _raisedOn = 20261230;

  String get label => trOf(kStickerTitleTexts[this]!);

  /// [earned](스티커 → 받은 날)로 이 타이틀을 받은 날. 아직이면 null.
  int? reachedOn(Map<Sticker, int> earned) {
    final days = [
      for (final e in earned.entries)
        if (group == null || e.key.group == group) e.value,
    ]..sort();
    if (_needBefore case final n? when days.length >= n && days[n - 1] <= _raisedOn) {
      return days[n - 1];
    }
    return days.length < need ? null : days[need - 1];
  }

  /// 이 타이틀에 적을 스티커 수. 옛 기준으로 받았으면 그때의 수입니다.
  int needFor(Map<Sticker, int> earned) {
    final day = reachedOn(earned);
    if (day == null) return need;
    final had = earned.entries.where(
      (e) => (group == null || e.key.group == group) && e.value <= day,
    );
    return had.length < need ? _needBefore! : need;
  }

  static List<StickerTitle> earnedBy(Map<Sticker, int> earned) => [
    for (final t in values)
      if (t.reachedOn(earned) != null) t,
  ];

  /// 따로 고르지 않았을 때 쓰는 타이틀: 가장 최근에 받은 것. 같은 날이면 더 많이 모아야 하는 것.
  static StickerTitle? latest(Map<Sticker, int> earned) {
    StickerTitle? best;
    var bestDay = 0;
    for (final t in values) {
      final day = t.reachedOn(earned);
      if (day == null) continue;
      if (best == null || day > bestDay || (day == bestDay && t.need > best.need)) {
        (best, bestDay) = (t, day);
      }
    }
    return best;
  }
}

typedef StickerProgress = ({int have, int goal});

/// 아바타 옷 색(avatarOutfitColors 순서)과 어울리는 노트 계열. 톤온톤 장인 스티커가 씁니다.
const _outfitNotes = <int, Set<NoteKind>>{
  0: {NoteKind.musk, NoteKind.sweet}, // 아이보리
  1: {NoteKind.floral, NoteKind.fruity}, // 핑크
  2: {NoteKind.floral, NoteKind.fruity}, // 로즈
  3: {NoteKind.herbal, NoteKind.musk}, // 라벤더
  4: {NoteKind.aquatic, NoteKind.citrus}, // 스카이
  5: {NoteKind.green, NoteKind.herbal}, // 세이지
  6: {NoteKind.citrus, NoteKind.sweet}, // 버터
  7: {NoteKind.woody, NoteKind.amber, NoteKind.spicy, NoteKind.leather}, // 카멜
  8: {NoteKind.aquatic, NoteKind.smoky}, // 네이비
  9: {NoteKind.smoky, NoteKind.leather, NoteKind.woody}, // 차콜
};

/// 파스텔색 옷(핑크·라벤더·스카이·세이지·버터).
const _pastels = {1, 3, 4, 5, 6};

/// 숏컷·펌으로 세는 헤어 id(여성·남성).
const kShortHairs = {
  'pixie',
  'leaf_short',
  'short_straight',
  'buzz',
  'short_crop',
  'two_block',
  'high_top',
};
const kPermHairs = {
  'hippie_perm',
  'long_scurl',
  'layered_ccurl',
  'ccurl_bob',
  'french_bob',
  'afro',
  'soft_perm',
  'taper_coils',
  'twists',
};

/// 같은 스티커로 세는 룩(여성·남성 짝).
const _lookStickers = <LookCategory, Sticker>{
  LookCategory.office: Sticker.commuteRunway,
  LookCategory.maleBizCasual: Sticker.commuteRunway,
  LookCategory.guest: Sticker.bestGuest,
  LookCategory.maleDandy: Sticker.bestGuest,
  LookCategory.street: Sticker.sneakers,
  LookCategory.maleStreet: Sticker.sneakers,
  LookCategory.athletic: Sticker.gymBuddy,
  LookCategory.maleAthletic: Sticker.gymBuddy,
  LookCategory.date: Sticker.heartAlert,
  LookCategory.maleCasual: Sticker.heartAlert,
};

/// '집'으로 세는 장소.
const _homePlaces = {
  DiaryPlace.myRoom,
  DiaryPlace.bedroom,
  DiaryPlace.bathroom,
  DiaryPlace.dressRoom,
  DiaryPlace.vanity,
  DiaryPlace.entrance,
};
const _placeStickers = <DiaryPlace, Sticker>{
  DiaryPlace.cafe: Sticker.windowSeat,
  DiaryPlace.office: Sticker.mondayShield,
  DiaryPlace.park: Sticker.walkingScent,
  DiaryPlace.restaurant: Sticker.beforeDessert,
  DiaryPlace.sea: Sticker.withWaves,
  DiaryPlace.gallery: Sticker.besideArt,
  DiaryPlace.theater: Sticker.besideArt,
  DiaryPlace.travel: Sticker.insteadOfPassport,
  DiaryPlace.hanRiver: Sticker.cityNight,
  DiaryPlace.hotel: Sticker.cityNight,
};
const _dateTags = {'데이트', '친구들 모임', '가족 모임', '동아리', '소개팅', '기념일'};

/// 소나기는 비로 칩니다.
WeatherKind? _skyOf(SprayLog log) => switch (WeatherKind.ofLog(log)) {
  WeatherKind.storm => WeatherKind.rain,
  final kind => kind,
};

int _dayNumber(DateTime t) =>
    DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 86400000;

/// 날짜를 넘지 않은 개월 수(1월 31일 → 2월 28일은 0개월, 3월 1일부터 1개월).
int _monthsBetween(DateTime from, DateTime to) {
  final a = from.toLocal();
  final months = (to.year - a.year) * 12 + to.month - a.month;
  return to.day < a.day ? months - 1 : months;
}

/// 스티커마다 지금까지 모은 수. 숨은 스티커와 PRO 묶음도 모두 들어 있습니다.
/// PRO 묶음은 PRO일 때만 셉니다(PRO를 시작하면 지난 기록까지 셉니다).
Map<Sticker, StickerProgress> stickerProgress({
  required List<SprayLog> logs,
  required Map<String, Perfume> byId,
  required Set<String> collection,
  required Map<String, BottleSetting> bottles,
  required List<LayeringCombo> combos,
  required int verdicts,
  required CharacterTimeline characters,
  required ProState pro,
  required DateTime now,

  /// 지금 아바타가 남성인지. 도움말에 나오는 룩과 진행 수를 맞춥니다.
  bool male = false,
}) {
  final have = <Sticker, int>{};
  void add(Sticker s, [int n = 1]) => have[s] = (have[s] ?? 0) + n;
  void mark(Sticker s, bool done) {
    if (done) have[s] = 1;
  }

  final kindsOf = <String, Set<NoteKind>>{};
  Set<NoteKind> kinds(Perfume p) =>
      kindsOf[p.id] ??= {for (final n in p.signatureNotes) noteInfo(n).kind};
  final warmOf = <String, bool>{};
  bool warm(Perfume p) => warmOf[p.id] ??= isWarmScent(p);
  // 같은 태그가 수천 번 나오므로 한 번만 풀이합니다.
  final tagInfo = <String, ({String name, DiaryPlace? place, bool mood})>{};
  ({String name, DiaryPlace? place, bool mood}) infoOf(String tag) => tagInfo[tag] ??= () {
    final name = normalizeRecordTag(tag);
    return (
      name: name,
      place: DiaryPlace.tagged([name]),
      mood: categoryOfRecordTag(name) == RecordTagCategory.mood,
    );
  }();

  final past = [
    for (final l in logs)
      if (!l.sprayedAt.isAfter(now)) l,
  ]..sort((a, b) => a.sprayedAt.compareTo(b.sprayedAt));

  final moods = <String>{};
  final perfumesByDay = <int, Set<String>>{};
  final daysByMonth = <int, Set<int>>{};
  final skies = <WeatherKind>{};
  final rainByPerfume = <String, Set<int>>{};
  double? coldest, hottest;
  final daysAway = <DiaryPlace, Set<int>>{};
  final outfits = <String>{};
  final outfitColors = <int>{};
  final glasses = <String>{};
  final mainNotes = <String>{};
  final bottleLogs = <String, List<SprayLog>>{};
  final blendSeasons = <LookSeason>{};
  final blendKinds = <NoteKind>{};
  final wornDates = <(String, int)>{};
  // 시간순이므로 마지막으로 센 날짜만 기억하면 같은 날에 두 번 붙지 않습니다.
  final countedOn = <Sticker, int>{};
  void countDay(Sticker s, int day) {
    if (countedOn[s] == day) return;
    countedOn[s] = day;
    add(s);
  }

  final skiesByPerfume = <String, Set<WeatherKind>>{};
  final places = <DiaryPlace>{};
  final looksFemale = <LookCategory>{}, looksMale = <LookCategory>{};
  final hairs = <String>{};
  final hairColors = <int>{};
  final noteKinds = <NoteKind>{};
  final wears = <String, int>{};
  final brands = <String>{};
  final mixes = <String, int>{};
  final lastWorn = <String, int>{};
  final seasons = <LookSeason>{};
  var nextCharacter = 0;

  for (final l in past) {
    final ids = l.allPerfumeIds;
    final perfumes = [for (final id in ids) ?byId[id]];
    final at = l.sprayedAt;
    final day = _dayNumber(at);
    final season = switch (at.month) {
      3 || 4 || 5 => LookSeason.spring,
      6 || 7 || 8 => LookSeason.summer,
      9 || 10 || 11 => LookSeason.fall,
      _ => LookSeason.winter,
    };
    final infos = [for (final t in l.tags) infoOf(t)];
    final tags = {for (final t in infos) t.name};
    final sky = _skyOf(l);
    final temp = l.weatherTempC;
    final here = {for (final t in infos) ?t.place};

    // 일기장
    final photo = l.photoFile != null || l.photoBase64 != null || l.photoAsset != null;
    final memo = l.memo?.trim().isNotEmpty ?? false;
    if (photo) add(Sticker.photoStudio);
    if (memo) add(Sticker.oneLiner);
    if (photo && memo && tags.any((t) => t.isNotEmpty)) add(Sticker.fullPage);
    moods.addAll([
      for (final t in infos)
        if (t.mood) t.name,
    ]);
    if (l.occasion == Occasion.bedtime) countDay(Sticker.dreamCode, day);
    if (l.occasion == Occasion.beforeWork) countDay(Sticker.morningRitual, day);
    (perfumesByDay[day] ??= {}).addAll(ids);
    (daysByMonth[at.year * 12 + at.month] ??= {}).add(day);

    // 날씨
    if (sky != null) {
      skies.add(sky);
      if (sky == WeatherKind.rain) countDay(Sticker.rainRegular, day);
      for (final id in ids) {
        (skiesByPerfume[id] ??= {}).add(sky);
        if (sky == WeatherKind.rain) (rainByPerfume[id] ??= {}).add(day);
      }
      if (sky == WeatherKind.clear) countDay(Sticker.spoonOfSun, day);
      if (sky == WeatherKind.cloudy) countDay(Sticker.overClouds, day);
      mark(Sticker.firstSnow, sky == WeatherKind.snow);
    }
    if (temp != null && temp.isFinite) {
      if (coldest == null || temp < coldest) coldest = temp;
      if (hottest == null || temp > hottest) hottest = temp;
      if (temp < 10 && perfumes.any(warm)) countDay(Sticker.scentCoat, day);
      if (temp > 28 && perfumes.any((p) => !warm(p))) countDay(Sticker.humanAircon, day);
    }

    // 장소
    places.addAll(here);
    for (final p in here) {
      final sticker = _placeStickers[p];
      if (sticker != null) countDay(sticker, day);
      if (_homePlaces.contains(p)) {
        countDay(Sticker.noAudience, day);
      } else {
        (daysAway[p] ??= {}).add(day);
      }
    }
    if (tags.contains('여행')) countDay(Sticker.insteadOfPassport, day);

    // 스타일
    if (l.avatar case final avatar? when !avatar.filledIn) {
      final outfit = AvatarLook.of(avatar);
      outfits.add(outfit.id);
      if (outfit.fitsSeason(season)) countDay(Sticker.inSeason, day);
      final frame = avatar.glassesId;
      // 아바타 화면처럼 지금 표시할 수 있는 안경만 셉니다.
      if (frame != null && avatarGlasses.contains(frame)) glasses.add(frame);
      final category = outfit.category;
      (category.isMale ? looksMale : looksFemale).add(category);
      final look = _lookStickers[category];
      if (look != null) countDay(look, day);
      final worn = wornColorsOf(avatar);
      // 원피스처럼 하의가 따로 없는 옷은 상의 색 하나만 셉니다.
      final colors = {worn.top, if (outfit.art.bottomLab != null) worn.bottom};
      outfitColors.addAll(colors);
      if (colors.any(_pastels.contains)) countDay(Sticker.cottonCandy, day);
      final (id: hair, color: hairColor) = shownHeadOf(avatar);
      // 히잡은 머리 모양이 아니라 쓰는 것이라, 머리 모양과 염색에는 넣지 않습니다.
      if (hair != 'hijab') {
        hairs.add('${category.isMale}$hair');
        hairColors.add(hairColor);
      }
      if (kShortHairs.contains(hair)) countDay(Sticker.snip, day);
      if (kPermHairs.contains(hair)) countDay(Sticker.curlsAlive, day);
      final suits = {for (final c in colors) ...?_outfitNotes[c]};
      if (perfumes.any((p) => kinds(p).any(suits.contains))) add(Sticker.toneOnTone);
    }

    // 탐험
    for (final id in ids) {
      if (bottles.containsKey(id) || collection.contains(id)) (bottleLogs[id] ??= []).add(l);
    }
    for (final p in perfumes) {
      if (!wears.containsKey(p.id)) {
        mainNotes.addAll(p.signatureNotes);
        noteKinds.addAll(kinds(p).where((k) => k != NoteKind.other));
      }
      wears.update(p.id, (n) => n + 1, ifAbsent: () => 1);
      if (p.brand.trim().isNotEmpty) brands.add(p.brand.trim().toLowerCase());
    }

    // 레이어링
    if (l.isLayered && perfumes.length > 1) {
      have[Sticker.onePlusOne] = 1;
      add(Sticker.labJournal);
      blendSeasons.add(season);
      for (final p in perfumes) {
        blendKinds.addAll(kinds(p).where((k) => k != NoteKind.other));
      }
      if (perfumes.any(warm) && perfumes.any((p) => !warm(p))) add(Sticker.pushPull);
      if (perfumes.length >= 3) add(Sticker.trio);
      if (perfumes.any(
        (a) =>
            kinds(a).contains(NoteKind.floral) &&
            perfumes.any((b) => b.id != a.id && kinds(b).contains(NoteKind.woody)),
      )) {
        add(Sticker.flowerAndWood);
      }
      if (l.occasion == Occasion.beforeDate || tags.any(_dateTags.contains)) {
        add(Sticker.secretRecipe);
      }
      if (sky == WeatherKind.rain) countDay(Sticker.rainMix, day);
      if (here.any(_homePlaces.contains)) countDay(Sticker.roomPerfumer, day);
      final mix = ([for (final p in perfumes) p.id]..sort()).join('+');
      mixes.update(mix, (n) => n + 1, ifAbsent: () => 1);
    }

    // 잘 맞는·상극 캐릭터처럼 3일: 그때 만난 캐릭터를 기준으로, 상대 캐릭터의 노트와 같은 계열을 뿌린 날.
    // 15번째 기록으로 캐릭터를 만난 날도, 만난 다음의 기록이면 셉니다.
    // 캐릭터도 오래된 순서라 기록마다 처음부터 다시 찾을 필요가 없습니다.
    while (nextCharacter < characters.results.length &&
        at.isAfter(characters.results[nextCharacter].logs.last.sprayedAt)) {
      nextCharacter++;
    }
    if (nextCharacter > 0) {
      final then = characters.results[nextCharacter - 1].character;
      bool like(ScentCharacter c) => perfumes.any((p) => kinds(p).contains(c.noteArt.kind));
      if (like(then.match)) countDay(Sticker.likeMyMatch, day);
      if (like(then.opposite)) countDay(Sticker.oppositeDay, day);
    }

    // 숨은 스티커
    mark(Sticker.moonKnows, at.hour < 4);
    mark(Sticker.newYear, at.month == 1 && at.day == 1);
    mark(Sticker.elevenEleven, at.hour % 12 == 11 && at.minute == 11);
    final date = at.year * 10000 + at.month * 100 + at.day;
    for (final id in ids) {
      // 달과 날을 그대로 비교해 2월 29일이 3월 1일로 넘어가지 않게 합니다.
      mark(Sticker.sameDayLastYear, wornDates.contains((id, date - 10000)));
      wornDates.add((id, date));
      final before = lastWorn[id];
      mark(Sticker.longTimeNoSee, before != null && day - before >= 90);
      lastWorn[id] = day;
    }
    seasons.add(season);
  }

  int most(Iterable<int> counts) => counts.fold(0, (a, b) => b > a ? b : a);

  have[Sticker.firstPage] = past.length;
  have[Sticker.photoProof] = have[Sticker.photoStudio] ?? 0;
  have[Sticker.sevenPages] = past.length;
  have[Sticker.hundredth] = past.length;
  have[Sticker.yearOfScent] = past.length;
  have[Sticker.moodCollector] = moods.length;
  have[Sticker.weekPilgrim] = _longestVariedRun(perfumesByDay);
  have[Sticker.halfMonth] = most(daysByMonth.values.map((d) => d.length));
  have[Sticker.fullMonth] = have[Sticker.halfMonth]!;
  have[Sticker.scentEssay] = have[Sticker.oneLiner] ?? 0;

  have[Sticker.weatherFairy] = skies.length;
  have[Sticker.underUmbrella] = have[Sticker.rainRegular] ?? 0;
  have[Sticker.sunBank] = have[Sticker.spoonOfSun] ?? 0;
  have[Sticker.rainSeat] = most(rainByPerfume.values.map((d) => d.length));
  if (coldest != null && hottest != null) {
    have[Sticker.degreeTraveler] = (hottest - coldest).floor();
  }
  have[Sticker.anyWeather] = most(skiesByPerfume.values.map((s) => s.length));

  have[Sticker.everyStep] = places.length;
  have[Sticker.wholeMap] = places.length;
  have[Sticker.reservedSeat] = most(daysAway.values.map((d) => d.length));
  have[Sticker.twentyLooks] = outfits.length;
  have[Sticker.colorChip] = outfitColors.length;
  have[Sticker.glassesOn] = glasses.length;
  have[Sticker.dyeFree] = hairColors.length;
  have[Sticker.salonVip] = hairs.length;

  final males = LookCategory.forGender(male: true).length;
  final females = LookCategory.forGender(male: false).length;
  // 지금 아바타의 룩으로 셉니다. 다른 쪽을 이미 다 모았으면 그것으로도 붙습니다.
  final asMale = male ? looksFemale.length < females : looksMale.length == males;
  have[Sticker.wardrobe] = asMale ? looksMale.length : looksFemale.length;

  final full = collectionCount(collection, bottles, BottleKind.full);
  final samples = collectionCount(collection, bottles, BottleKind.sample);
  have[Sticker.shelfOpen] = collection.length;
  have[Sticker.tasteFairy] = samples;
  have[Sticker.fiveFingers] = full;
  have[Sticker.noseTour] = noteKinds.length;
  have[Sticker.signature] = most(wears.values);
  have[Sticker.brandWalk] = brands.length;
  have[Sticker.niceToMeetMe] = characters.results.length;
  have[Sticker.noteLibrary] = mainNotes.length;
  have[Sticker.equalLove] = wears.values.where((n) => n >= 10).length;
  have[Sticker.soulScent] = have[Sticker.signature]!;
  // 가진 향수마다 그 향수를 쓴 기록만 한 번씩 확인합니다. 병 정보를 적지 않았으면 향수 상세와 같은 기본 병으로 봅니다.
  for (final MapEntry(key: id, value: entries) in bottleLogs.entries) {
    final supply = bottleSupplyFor(id, entries, bottles[id] ?? const BottleSetting(), now);
    if (supply.empty && supply.used > 0) {
      have[Sticker.lastDrop] = 1;
      break;
    }
  }

  have[Sticker.fourSeasonBlend] = blendSeasons.length;
  have[Sticker.scentPalette] = blendKinds.length;
  have[Sticker.recipeNote] = combos.length;
  have[Sticker.keepTesting] = mixes.length;
  have[Sticker.signatureBlend] = most(mixes.values);

  final since = pro.since;
  final months = since == null || since.isAfter(now) ? 0 : _monthsBetween(since, now);
  have[Sticker.clubEntry] = 1;
  have[Sticker.threeMonths] = months;
  // 1년치를 미리 낸 연간 구독은 시작하자마자 붙습니다.
  have[Sticker.fourSeasonsTogether] = pro.plan == ProPlan.annual ? 12 : months;
  have[Sticker.tenBottles] = full;
  have[Sticker.twentyBottles] = full;
  have[Sticker.sampleRich] = samples;
  have[Sticker.shelfTooSmall] = collection.length;
  have[Sticker.wiseNose] = verdicts;
  have[Sticker.walletKeeper] = verdicts;
  final faces = {for (final r in characters.results) r.character}.length;
  have[Sticker.threeFaces] = faces;
  have[Sticker.eightFaces] = faces;
  have[Sticker.brandWorldTour] = brands.length;
  have[Sticker.fourSeasonsOfMe] = seasons.length;

  return {
    for (final s in Sticker.values)
      s: () {
        final goal = s == Sticker.wardrobe ? (asMale ? males : females) : s.goal;
        final n = s.group.pro && !pro.isPro ? 0 : have[s] ?? 0;
        return (have: n > goal ? goal : n, goal: goal);
      }(),
  };
}

/// 날마다 그 앞의 날들과 다른 향수를 고른 가장 긴 연속 일수(7일까지만 셉니다).
int _longestVariedRun(Map<int, Set<String>> byDay) {
  final goal = Sticker.weekPilgrim.goal;
  var best = 0;
  for (final start in byDay.keys) {
    // 하루에 여러 병을 뿌린 날도 있어, 날마다 다른 향수를 하나씩 골라낼 수 있는지 봅니다.
    final owner = <String, int>{};
    bool assign(int day, Set<String> tried) {
      for (final id in byDay[day]!) {
        if (!tried.add(id)) continue;
        final other = owner[id];
        if (other == null || assign(other, tried)) {
          owner[id] = day;
          return true;
        }
      }
      return false;
    }

    var length = 0;
    while (length < goal && byDay.containsKey(start + length) && assign(start + length, {})) {
      length++;
    }
    if (length > best) best = length;
    if (best == goal) break;
  }
  return best;
}

/// 스티커를 눌렀을 때 보이는 도움말. 없으면 null.
String? stickerHint(Sticker s, {ScentCharacter? character, bool male = false}) {
  String hairNames(Set<String> ids) => [
    for (final h in HairStyle.forGender(male: male))
      if (ids.contains(h.id)) h.label,
  ].join(' · ');
  switch (s) {
    case Sticker.snip:
      return hairNames(kShortHairs);
    case Sticker.curlsAlive:
      return hairNames(kPermHairs);
    case Sticker.wardrobe:
      return LookCategory.forGender(male: male).map((c) => c.label).join(' · ');
    case Sticker.likeMyMatch || Sticker.oppositeDay:
      if (character == null) return trOf(kHintMeetFirst);
      final other = s == Sticker.likeMyMatch ? character.match : character.opposite;
      return trOf(kHintLikeCharacter)
          .replaceAll('{c}', other.name)
          .replaceAll(
            '{n}',
            L.isEn
                ? other.noteArt.kind.label.toLowerCase().replaceAll(' · ', ' or ')
                : other.noteArt.kind.label,
          );
    default:
      final hint = kStickerHints[s] ?? kStickerGroupHints[s.group];
      return hint == null ? null : trOf(hint);
  }
}

bool isMaleAvatar(Avatar avatar) => AvatarLook.of(avatar).male;
