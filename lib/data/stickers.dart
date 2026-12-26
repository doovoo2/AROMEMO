import '../core/i18n.dart';
import '../widgets/paper_doll_avatar.dart';
import '../widgets/signature_watercolor_avatar.dart';
import 'avatar.dart';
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

/// 스티커북: 기록을 남기다 보면 붙는 스티커 75장과 타이틀 25개.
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
/// [art]는 그림 종류와 이름입니다(lib/widgets/sticker_view.dart가 읽음).
enum Sticker {
  firstPage(StickerGroup.diary, 1, 'app'),
  photoProof(StickerGroup.diary, 1, 'photo:cafe_latte'),
  oneLiner(StickerGroup.diary, 1, 'icon:pen'),
  sevenPages(StickerGroup.diary, 7, 'note:peony'),
  moodCollector(StickerGroup.diary, 3, 'icon:heart'),
  dreamCode(StickerGroup.diary, 1, 'scene:bedroom'),
  weekPilgrim(StickerGroup.diary, 7, 'note:bergamot'),
  halfMonth(StickerGroup.diary, 15, 'text:15'),
  hundredth(StickerGroup.diary, 100, 'text:100'),
  photoStudio(StickerGroup.diary, 30, 'photo:sea_sunset'),

  spoonOfSun(StickerGroup.weather, 1, 'icon:sun'),
  underUmbrella(StickerGroup.weather, 1, 'icon:umb'),
  overClouds(StickerGroup.weather, 1, 'icon:cloud'),
  scentCoat(StickerGroup.weather, 1, 'look:office'),
  humanAircon(StickerGroup.weather, 1, 'note:mint'),
  weatherFairy(StickerGroup.weather, 4, 'icon:rainbow'),
  rainRegular(StickerGroup.weather, 5, 'icon:umb5'),
  anyWeather(StickerGroup.weather, 3, 'icon:bottle'),

  windowSeat(StickerGroup.places, 1, 'scene:cafe'),
  noAudience(StickerGroup.places, 1, 'scene:bedroom_cozy'),
  mondayShield(StickerGroup.places, 1, 'scene:city'),
  walkingScent(StickerGroup.places, 1, 'scene:park'),
  beforeDessert(StickerGroup.places, 1, 'scene:restaurant'),
  withWaves(StickerGroup.places, 1, 'scene:sea'),
  besideArt(StickerGroup.places, 1, 'scene:gallery'),
  insteadOfPassport(StickerGroup.places, 1, 'scene:travel'),
  everyStep(StickerGroup.places, 8, 'scene:hanriver'),

  commuteRunway(StickerGroup.style, 1, 'look:office'),
  bestGuest(StickerGroup.style, 1, 'look:guest'),
  sneakers(StickerGroup.style, 1, 'look:boyish'),
  heartAlert(StickerGroup.style, 1, 'look:date'),
  cottonCandy(StickerGroup.style, 1, 'look:pastel'),
  snip(StickerGroup.style, 1, 'look:short'),
  curlsAlive(StickerGroup.style, 1, 'look:perm'),
  dyeFree(StickerGroup.style, 2, 'look:dye'),
  wardrobe(StickerGroup.style, 6, 'look:closet'),
  salonVip(StickerGroup.style, 10, 'look:salon'),
  toneOnTone(StickerGroup.style, 5, 'look:match'),

  shelfOpen(StickerGroup.explore, 3, 'icon:bottle'),
  tasteFairy(StickerGroup.explore, 1, 'note:vanilla_pod'),
  fiveFingers(StickerGroup.explore, 5, 'icon:bottles5'),
  noseTour(StickerGroup.explore, 8, 'note:fig'),
  signature(StickerGroup.explore, 20, 'note:rose'),
  brandWalk(StickerGroup.explore, 7, 'note:iris'),
  niceToMeetMe(StickerGroup.explore, 1, 'note:cocoa'),

  onePlusOne(StickerGroup.layering, 1, 'notes:rose,sandalwood'),
  pushPull(StickerGroup.layering, 1, 'notes:vanilla_pod,lemon'),
  trio(StickerGroup.layering, 1, 'icon:swirl'),
  flowerAndWood(StickerGroup.layering, 1, 'notes:peony,cedarwood'),
  secretRecipe(StickerGroup.layering, 1, 'icon:letter'),
  rainMix(StickerGroup.layering, 1, 'icon:umbmix'),
  roomPerfumer(StickerGroup.layering, 1, 'icon:flask'),
  recipeNote(StickerGroup.layering, 3, 'icon:notebook'),
  keepTesting(StickerGroup.layering, 5, 'notes:fig,jasmine'),
  signatureBlend(StickerGroup.layering, 5, 'icon:blend'),

  clubEntry(StickerGroup.club, 1, 'icon:ticket'),
  threeMonths(StickerGroup.club, 3, 'icon:moon'),
  fourSeasonsTogether(StickerGroup.club, 12, 'notes:cherry_blossom,lemon,fig,cinnamon'),
  tenBottles(StickerGroup.club, 10, 'icon:bottles10'),
  sampleRich(StickerGroup.club, 15, 'note:amber_resin'),
  shelfTooSmall(StickerGroup.club, 30, 'icon:bottles30'),
  wiseNose(StickerGroup.club, 3, 'icon:check'),
  walletKeeper(StickerGroup.club, 10, 'icon:wallet'),
  seasonReview(StickerGroup.club, 1, 'icon:chart'),
  threeFaces(StickerGroup.club, 3, 'look:dye'),
  likeMyMatch(StickerGroup.club, 1, 'note:honey'),
  oppositeDay(StickerGroup.club, 1, 'note:grapefruit'),
  brandWorldTour(StickerGroup.club, 15, 'note:oud'),

  firstSnow(StickerGroup.hidden, 1, 'icon:snow'),
  moonKnows(StickerGroup.hidden, 1, 'icon:moon'),
  newYear(StickerGroup.hidden, 1, 'icon:sunrise'),
  longTimeNoSee(StickerGroup.hidden, 1, 'icon:hourglass'),
  fourSeasonsOfMe(StickerGroup.hidden, 4, 'icon:seasons'),
  eightFaces(StickerGroup.hidden, 8, 'icon:faces'),
  yearOfScent(StickerGroup.hidden, 365, 'text:365');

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
  collector(null, 25),
  maestro(null, 50),
  legend(null, 70),
  diaryRookie(StickerGroup.diary, 3),
  diaryKeeper(StickerGroup.diary, 6),
  diaryAuthor(StickerGroup.diary, 9),
  umbrellaNose(StickerGroup.weather, 3),
  weatherNose(StickerGroup.weather, 5),
  cloudFriend(StickerGroup.weather, 7),
  stroller(StickerGroup.places, 3),
  traveler(StickerGroup.places, 6),
  mapmaker(StickerGroup.places, 8),
  mirrorMinutes(StickerGroup.style, 4),
  closetCurator(StickerGroup.style, 7),
  runwayStar(StickerGroup.style, 10),
  curiousNose(StickerGroup.explore, 2),
  explorer(StickerGroup.explore, 4),
  noteDoctor(StickerGroup.explore, 6),
  apprentice(StickerGroup.layering, 3),
  backstreet(StickerGroup.layering, 6),
  master(StickerGroup.layering, 9),
  clubMember(StickerGroup.club, 1),
  clubRegular(StickerGroup.club, 5),
  clubHonorary(StickerGroup.club, 11);

  const StickerTitle(this.group, this.need);

  final StickerGroup? group;

  /// 필요한 스티커 수.
  final int need;

  String get label => trOf(kStickerTitleTexts[this]!);

  /// [earned](스티커 → 받은 날)로 이 타이틀을 받은 날. 아직이면 null.
  int? reachedOn(Map<Sticker, int> earned) {
    final days = [
      for (final e in earned.entries)
        if (group == null || e.key.group == group) e.value,
    ]..sort();
    return days.length < need ? null : days[need - 1];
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
const _lookStickers = <WcStyleCategory, Sticker>{
  WcStyleCategory.office: Sticker.commuteRunway,
  WcStyleCategory.maleBizCasual: Sticker.commuteRunway,
  WcStyleCategory.guest: Sticker.bestGuest,
  WcStyleCategory.maleDandy: Sticker.bestGuest,
  WcStyleCategory.boyish: Sticker.sneakers,
  WcStyleCategory.maleSporty: Sticker.sneakers,
  WcStyleCategory.date: Sticker.heartAlert,
  WcStyleCategory.maleCasual: Sticker.heartAlert,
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
  final rainyDays = <int>{};
  final skiesByPerfume = <String, Set<WeatherKind>>{};
  final places = <DiaryPlace>{};
  final looksFemale = <WcStyleCategory>{}, looksMale = <WcStyleCategory>{};
  final hairs = <String>{};
  final hairColors = <int>{};
  final noteKinds = <NoteKind>{};
  final wears = <String, int>{};
  final brands = <String>{};
  final mixes = <String, int>{};
  final lastWorn = <String, int>{};
  final seasons = <int>{};

  for (final l in past) {
    final perfumes = [for (final id in l.allPerfumeIds) ?byId[id]];
    final at = l.sprayedAt;
    final day = _dayNumber(at);
    final infos = [for (final t in l.tags) infoOf(t)];
    final tags = {for (final t in infos) t.name};
    final sky = _skyOf(l);
    final temp = l.weatherTempC;
    final here = {for (final t in infos) ?t.place};

    // 일기장
    if (l.photoFile != null || l.photoBase64 != null || l.photoAsset != null) {
      add(Sticker.photoStudio);
    }
    mark(Sticker.oneLiner, l.memo?.trim().isNotEmpty ?? false);
    moods.addAll([
      for (final t in infos)
        if (t.mood) t.name,
    ]);
    mark(Sticker.dreamCode, l.occasion == Occasion.bedtime);
    (perfumesByDay[day] ??= {}).addAll(l.allPerfumeIds);
    (daysByMonth[at.year * 12 + at.month] ??= {}).add(day);

    // 날씨
    if (sky != null) {
      skies.add(sky);
      if (sky == WeatherKind.rain) rainyDays.add(day);
      for (final id in l.allPerfumeIds) {
        (skiesByPerfume[id] ??= {}).add(sky);
      }
      mark(Sticker.spoonOfSun, sky == WeatherKind.clear);
      mark(Sticker.overClouds, sky == WeatherKind.cloudy);
      mark(Sticker.firstSnow, sky == WeatherKind.snow);
    }
    mark(Sticker.scentCoat, temp != null && temp < 10 && perfumes.any(warm));
    mark(Sticker.humanAircon, temp != null && temp > 28 && perfumes.any((p) => !warm(p)));

    // 장소
    places.addAll(here);
    for (final p in here) {
      final sticker = _placeStickers[p];
      if (sticker != null) have[sticker] = 1;
    }
    mark(Sticker.noAudience, here.any(_homePlaces.contains));
    mark(Sticker.insteadOfPassport, tags.contains('여행'));

    // 스타일
    if (l.avatar case final avatar?) {
      final category = SignatureWatercolorLayerSet.of(avatar).category;
      (category.isMale ? looksMale : looksFemale).add(category);
      final look = _lookStickers[category];
      if (look != null) have[look] = 1;
      final colors = {avatar.topColor, avatar.bottomColor};
      mark(Sticker.cottonCandy, colors.any(_pastels.contains));
      final hair = PaperDollSpec.of(avatar, BodyView.front).hair;
      hairs.add('${category.isMale}$hair');
      hairColors.add(avatar.hairColor);
      mark(Sticker.snip, kShortHairs.contains(hair));
      mark(Sticker.curlsAlive, kPermHairs.contains(hair));
      final suits = {for (final c in colors) ...?_outfitNotes[c]};
      if (perfumes.any((p) => kinds(p).any(suits.contains))) add(Sticker.toneOnTone);
    }

    // 탐험
    for (final p in perfumes) {
      noteKinds.addAll(kinds(p).where((k) => k != NoteKind.other));
      wears.update(p.id, (n) => n + 1, ifAbsent: () => 1);
      if (p.brand.trim().isNotEmpty) brands.add(p.brand.trim().toLowerCase());
    }

    // 레이어링
    if (l.isLayered && perfumes.length > 1) {
      have[Sticker.onePlusOne] = 1;
      mark(Sticker.pushPull, perfumes.any(warm) && perfumes.any((p) => !warm(p)));
      mark(Sticker.trio, perfumes.length >= 3);
      mark(
        Sticker.flowerAndWood,
        perfumes.any(
          (a) =>
              kinds(a).contains(NoteKind.floral) &&
              perfumes.any((b) => b.id != a.id && kinds(b).contains(NoteKind.woody)),
        ),
      );
      mark(Sticker.secretRecipe, l.occasion == Occasion.beforeDate || tags.any(_dateTags.contains));
      mark(Sticker.rainMix, sky == WeatherKind.rain);
      mark(Sticker.roomPerfumer, here.any(_homePlaces.contains));
      final mix = ([for (final p in perfumes) p.id]..sort()).join('+');
      mixes.update(mix, (n) => n + 1, ifAbsent: () => 1);
    }

    // 잘 맞는·상극 캐릭터처럼 하루: 그때 만난 캐릭터를 기준으로, 상대 캐릭터의 노트와 같은 계열을 뿌린 날.
    // 15번째 기록으로 캐릭터를 만난 날도, 만난 다음의 기록이면 셉니다.
    final then = characters.results
        .where((r) => at.isAfter(r.logs.last.sprayedAt))
        .lastOrNull
        ?.character;
    if (then != null) {
      bool like(ScentCharacter c) => perfumes.any((p) => kinds(p).contains(c.noteArt.kind));
      mark(Sticker.likeMyMatch, like(then.match));
      mark(Sticker.oppositeDay, like(then.opposite));
    }

    // 숨은 스티커
    mark(Sticker.moonKnows, at.hour < 4);
    mark(Sticker.newYear, at.month == 1 && at.day == 1);
    for (final id in l.allPerfumeIds) {
      final before = lastWorn[id];
      mark(Sticker.longTimeNoSee, before != null && day - before >= 90);
      lastWorn[id] = day;
    }
    seasons.add(at.month % 12 ~/ 3);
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

  have[Sticker.weatherFairy] = skies.length;
  have[Sticker.underUmbrella] = rainyDays.length;
  have[Sticker.rainRegular] = rainyDays.length;
  have[Sticker.anyWeather] = most(skiesByPerfume.values.map((s) => s.length));

  have[Sticker.everyStep] = places.length;
  have[Sticker.dyeFree] = hairColors.length;
  have[Sticker.salonVip] = hairs.length;

  final males = WcStyleCategory.maleCategories.length;
  final females = WcStyleCategory.femaleCategories.length;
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
        final goal = s == Sticker.wardrobe && asMale ? males : s.goal;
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
    for (final h in male ? WcHairstyle.forMale : WcHairstyle.all)
      if (ids.contains(h.id)) h.label,
  ].join(' · ');
  switch (s) {
    case Sticker.snip:
      return hairNames(kShortHairs);
    case Sticker.curlsAlive:
      return hairNames(kPermHairs);
    case Sticker.wardrobe:
      return (male ? WcStyleCategory.maleCategories : WcStyleCategory.femaleCategories)
          .map((c) => c.label)
          .join(' · ');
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

bool isMaleAvatar(Avatar avatar) => SignatureWatercolorLayerSet.of(avatar).category.isMale;
