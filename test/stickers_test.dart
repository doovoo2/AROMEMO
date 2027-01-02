import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_art_types.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/notes.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/record_tags.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/sticker_text.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/features/stickers/sticker_earned_sheet.dart';
import 'package:fragrance_diary/widgets/title_plate.dart';

import 'support/character_logs.dart';

/// 스티커 100장의 조건과 타이틀 25개. 모두 기기 안의 기록으로만 셉니다.
void main() {
  tearDown(() => L.current = AppLang.ko);

  final now = DateTime(2026, 12, 27, 12);
  const free = ProState(source: ProSource.store);
  ProState pro(String product, {DateTime? since}) =>
      ProState(active: true, productId: product, since: since, source: ProSource.store);
  final lifetime = pro('aromemo_pro_lifetime');

  Map<Sticker, StickerProgress> count(
    List<SprayLog> logs, {
    Set<String> collection = const {},
    Map<String, BottleSetting> bottles = const {},
    List<LayeringCombo> combos = const [],
    int verdicts = 0,
    ProState state = free,
    DateTime? at,
    bool male = false,
    Map<String, Perfume>? perfumes,
  }) => stickerProgress(
    logs: logs,
    byId: perfumes ?? catalogMap,
    collection: collection,
    bottles: bottles,
    combos: combos,
    verdicts: verdicts,
    characters: characterTimeline(logs, perfumes ?? catalogMap, at ?? now),
    pro: state,
    now: at ?? now,
    male: male,
  );
  Set<Sticker> earned(Map<Sticker, StickerProgress> progress) => {
    for (final e in progress.entries)
      if (e.value.have >= e.value.goal) e.key,
  };

  var serial = 0;
  SprayLog entry(
    DateTime at, {
    String id = freshId,
    List<String> layered = const [],
    Occasion occasion = Occasion.goingOut,
    List<String> tags = const [],
    String? memo,
    double? temp,
    String? sky,
    Avatar? avatar,
    String? photo,
  }) => SprayLog(
    id: 'e${serial++}',
    perfumeId: id,
    layeredPerfumeIds: layered,
    sprayedAt: at,
    occasion: occasion,
    points: const {BodyPart.wristL: 1},
    tags: tags,
    memo: memo,
    weatherTempC: temp,
    weatherKind: sky,
    avatar: avatar,
    photoAsset: photo,
  );
  Set<Sticker> one(SprayLog log, {ProState state = free}) =>
      earned(count([log], state: state)).difference({Sticker.firstPage, Sticker.clubEntry});
  final noon = DateTime(2026, 6, 10, 12);

  Avatar look(LookCategory category) =>
      const Avatar().copyWith(lookId: AvatarLook.forCategory(category).first.id);

  // 마지막 기록 하나로 목표 바로 아래에서 달성으로 바뀌어야 합니다.
  void boundary(
    Sticker sticker,
    List<SprayLog> logs, {
    Map<String, BottleSetting> bottles = const {},
    Map<String, Perfume>? perfumes,
  }) {
    StickerProgress check(List<SprayLog> entries) => count(
      entries,
      state: sticker.group.pro ? lifetime : free,
      bottles: bottles,
      perfumes: perfumes,
    )[sticker]!;
    expect(check(logs.sublist(0, logs.length - 1)).have, sticker.goal - 1, reason: sticker.name);
    expect(check(logs).have, sticker.goal, reason: sticker.name);
    if (sticker.group.pro) {
      expect(count(logs, perfumes: perfumes)[sticker]!.have, 0, reason: sticker.name);
    }
  }

  DateTime day(int i) => DateTime(2026, 6, i + 1, 9);

  test('스티커 100장·타이틀 25개, PRO는 27장이고 문구와 그림이 모두 있다', () {
    expect(Sticker.values, hasLength(100));
    expect(StickerTitle.values, hasLength(25));
    expect(StickerTitle.values.map((t) => t.need), [
      10,
      30,
      60,
      90,
      4,
      8,
      13,
      3,
      6,
      10,
      4,
      8,
      11,
      5,
      10,
      15,
      3,
      6,
      10,
      3,
      7,
      12,
      1,
      6,
      12,
    ]);
    expect(Sticker.values.where((s) => s.group.pro), hasLength(27));
    expect(kFreeStickerCount, 73);
    expect(StickerGroup.values.map((g) => g.stickers.length), [14, 11, 12, 16, 11, 13, 14, 9]);
    expect(kStickerTexts.keys.toSet(), Sticker.values.toSet());
    expect(kStickerTitleTexts.keys.toSet(), StickerTitle.values.toSet());
    for (final title in StickerTitle.values) {
      final size = title.group?.stickers.length ?? Sticker.values.length;
      expect(title.need, lessThanOrEqualTo(size), reason: title.name);
    }
    // 무료로 모을 수 있는 전체 타이틀은 세 개.
    expect(StickerTitle.values.where((t) => t.group == null && t.need <= kFreeStickerCount), [
      StickerTitle.lover,
      StickerTitle.collector,
      StickerTitle.maestro,
    ]);
    bool has(String path) => File(path).existsSync();
    for (final s in Sticker.values) {
      final at = s.art.indexOf(':');
      final (kind, name) = at < 0 ? (s.art, '') : (s.art.substring(0, at), s.art.substring(at + 1));
      final files = switch (kind) {
        'app' => ['assets/app_icon.webp'],
        'photo' => ['assets/diary/$name.jpg'],
        'scene' => ['assets/scenes/scene_$name.jpg'],
        'look' => ['assets/stickers/look_$name.webp', 'assets/stickers/look_m_$name.webp'],
        'icon' => ['assets/stickers/icon_$name.webp'],
        'note' || 'notes' => [for (final n in name.split(',')) 'assets/notes/nb_$n.webp'],
        'text' => const <String>[],
        _ => fail('모르는 그림: ${s.art}'),
      };
      for (final f in files) {
        expect(has(f), isTrue, reason: '${s.name}: $f');
      }
    }
    // 타이틀 25개의 그림이 모두 존재하고 서로 다르다.
    final titleAssets = <String>{};
    for (final t in StickerTitle.values) {
      final path = TitlePlate.assetOf(t);
      expect(has(path), isTrue, reason: '${t.name}: $path');
      expect(titleAssets.add(path), isTrue, reason: '타이틀 그림이 겹침: ${t.name} -> $path');
    }
    // 쓰지 않는 그림을 넣지 않습니다.
    final used = {for (final s in Sticker.values) s.art};
    for (final f in Directory('assets/stickers').listSync().whereType<File>()) {
      final rel = f.path.replaceAll(r'\', '/');
      if (titleAssets.contains(rel)) continue;
      final name = f.uri.pathSegments.last.replaceAll('.webp', '');
      final art = name.startsWith('icon_')
          ? 'icon:${name.substring(5)}'
          : 'look:${name.replaceFirst('look_m_', '').replaceFirst('look_', '')}';
      expect(used, contains(art), reason: name);
    }
  });

  test('세 언어 문구: 빈 칸·한글이 없고 손글씨는 두 줄, 이름은 겹치지 않는다', () {
    final hangul = RegExp('[가-힣]');
    for (final lang in AppLang.values) {
      L.current = lang;
      final names = <String>{};
      for (final s in Sticker.values) {
        for (final text in [s.label, s.line, s.how(), s.how(male: true)]) {
          expect(text.trim(), isNotEmpty, reason: '${lang.name} ${s.name}');
          if (lang != AppLang.ko) expect(text, isNot(matches(hangul)), reason: s.name);
        }
        expect(s.line.split('\n'), hasLength(2), reason: '${lang.name} ${s.name}');
        expect(s.line, isNot(contains('…')), reason: '손글씨 글꼴에 없는 글자: ${s.name}');
        expect(names.add(s.label), isTrue, reason: '이름이 겹침: ${s.label}');
      }
      final titles = <String>{};
      for (final t in StickerTitle.values) {
        expect(titles.add(t.label), isTrue);
        if (lang != AppLang.ko) expect(t.label, isNot(matches(hangul)));
      }
    }
  });

  test('빈 일기장에는 아무것도 붙지 않는다', () {
    expect(earned(count(const [])), isEmpty);
    expect(earned(count(const [], state: lifetime)), {Sticker.clubEntry});
  });

  test('일기장: 첫 기록·사진·메모·기분·취침 전', () {
    expect(earned(count([entry(noon)])), {Sticker.firstPage});
    final complete = [
      for (var i = 0; i < 50; i++)
        entry(noon, photo: 'assets/diary/cafe_latte.jpg', memo: '비누 냄새', tags: ['집']),
    ];
    boundary(Sticker.photoProof, complete.take(5).toList());
    boundary(Sticker.photoStudio, complete);
    boundary(Sticker.oneLiner, complete.take(10).toList());
    boundary(Sticker.scentEssay, complete);
    boundary(Sticker.fullPage, [
      entry(noon, photo: 'a', memo: '  ', tags: ['집']),
      entry(noon, photo: 'a', memo: '향기'),
      entry(noon, memo: '향기', tags: ['집']),
      ...complete.take(20),
    ]);
    expect(count([entry(noon, memo: '  ')])[Sticker.oneLiner]!.have, 0);
    boundary(Sticker.dreamCode, [
      for (var i = 0; i < 7; i++) entry(day(i), occasion: Occasion.bedtime),
    ]);
    boundary(Sticker.moodCollector, [
      for (final tag in RecordTagCategory.mood.presets.take(7)) entry(noon, tags: [tag]),
    ]);
    boundary(Sticker.morningRitual, [
      entry(day(0), occasion: Occasion.beforeWork),
      for (var i = 0; i < 30; i++) entry(day(i), occasion: Occasion.beforeWork),
    ]);
    final seven = [for (var i = 0; i < 7; i++) entry(DateTime(2026, 6, 1 + i, 9))];
    expect(earned(count(seven)), containsAll([Sticker.firstPage, Sticker.sevenPages]));
    // 내일 날짜로 적은 기록은 아직 세지 않습니다.
    expect(earned(count([entry(DateTime(2026, 12, 28, 9))])), isEmpty);
  });

  test('일주일 향수 순례: 7일을 이어 날마다 다른 향수', () {
    final ids = sampleCatalog.take(7).map((p) => p.id).toList();
    int run(List<(int, List<String>)> days) => count([
      for (final (day, worn) in days)
        for (final id in worn) entry(DateTime(2026, 6, day, 9), id: id),
    ])[Sticker.weekPilgrim]!.have;
    expect(
      run([
        for (var i = 0; i < 7; i++) (1 + i, [ids[i]]),
      ]),
      7,
    );
    expect(
      run([
        for (var i = 0; i < 7; i++) (1 + i, [ids[i % 6]]),
      ]),
      6,
      reason: '같은 향수가 한 번 더',
    );
    expect(
      run([
        for (var i = 0; i < 7; i++) (i < 3 ? 1 + i : 2 + i, [ids[i]]),
      ]),
      4,
      reason: '하루 쉼',
    );
    // 첫날 두 병을 뿌렸으면 그중 하나만 그날 것으로 쳐도 됩니다.
    expect(
      run([
        (1, [ids[0], ids[1]]),
        (2, [ids[0]]),
        for (var i = 2; i < 7; i++) (1 + i, [ids[i]]),
      ]),
      7,
    );
  });

  test('보름의 성실함은 한 달 안에서 센다', () {
    List<SprayLog> days(int from, int count) => [
      for (var i = 0; i < count; i++) entry(DateTime(2026, 6, from + i, 9)),
    ];
    boundary(Sticker.fullMonth, [...days(31, 12), ...days(1, 25)]);
    expect(count(days(1, 15))[Sticker.halfMonth]!.have, 15);
    expect(count(days(20, 15))[Sticker.halfMonth]!.have, 11, reason: '6월 11일 + 7월 4일');
    expect(count([...days(1, 8), ...days(1, 8)])[Sticker.halfMonth]!.have, 8, reason: '같은 날');
  });

  test('날씨: 하늘 다섯 가지, 소나기는 비로 센다', () {
    final clear = [for (var i = 0; i < 30; i++) entry(day(i), sky: 'clear')];
    boundary(Sticker.spoonOfSun, clear.take(7).toList());
    boundary(Sticker.sunBank, clear);
    boundary(Sticker.overClouds, [for (var i = 0; i < 5; i++) entry(day(i), sky: 'cloudy')]);
    expect(one(entry(noon, sky: 'snow')), {Sticker.firstSnow});
    expect(one(entry(noon)), isEmpty, reason: '날씨가 없는 기록');
    // 같은 날 두 번 적어도 비 오는 날은 하루입니다.
    final rain = [
      for (var i = 0; i < 4; i++) entry(DateTime(2026, 6, 1 + i, 9), sky: 'rain'),
      entry(DateTime(2026, 6, 4, 20), sky: 'storm'),
    ];
    expect(count(rain)[Sticker.rainRegular]!.have, 4);
    boundary(Sticker.underUmbrella, rain.take(3).toList());
    boundary(Sticker.rainSeat, [
      ...rain,
      entry(day(4), id: warmId, sky: 'rain'),
      entry(day(5), sky: 'storm'),
    ]);
    boundary(Sticker.rainRegular, [
      ...rain,
      for (var i = 4; i < 10; i++) entry(day(i), sky: 'rain'),
    ]);
    final kinds = [
      for (final (i, k) in ['clear', 'cloudy', 'rain', 'snow', 'fog'].indexed)
        entry(DateTime(2026, 6, 1 + i, 9), sky: k),
    ];
    expect(earned(count(kinds)), containsAll([Sticker.weatherFairy, Sticker.anyWeather]));
  });

  test('날씨: 10도 아래의 포근한 향, 28도 넘는 날의 산뜻한 향', () {
    expect(isWarmScent(catalogMap[warmId]!), isTrue);
    expect(isWarmScent(catalogMap[freshId]!), isFalse);
    boundary(Sticker.scentCoat, [
      entry(noon, id: warmId, temp: 10),
      entry(noon, temp: 9),
      for (var i = 0; i < 5; i++) entry(day(i), id: warmId, temp: 9.9),
    ]);
    boundary(Sticker.humanAircon, [
      entry(noon, temp: 28),
      entry(noon, id: warmId, temp: 30),
      for (var i = 0; i < 5; i++) entry(day(i), temp: 28.1),
    ]);
    boundary(Sticker.degreeTraveler, [
      entry(noon, temp: -3.5),
      entry(noon, temp: 21.4),
      entry(noon, temp: 21.5),
    ]);
  });

  test('장소: 같은 날은 한 번, 단골 자리는 집 밖의 한 장소만 센다', () {
    final expected = {
      '카페': Sticker.windowSeat,
      '집': Sticker.noAudience,
      '회사': Sticker.mondayShield,
      '공원': Sticker.walkingScent,
      '레스토랑': Sticker.beforeDessert,
      '바다': Sticker.withWaves,
      '여행': Sticker.insteadOfPassport,
    };
    for (final MapEntry(key: tag, value: sticker) in expected.entries) {
      boundary(sticker, [
        entry(day(0), tags: [tag]),
        for (var i = 0; i < sticker.goal; i++) entry(day(i), tags: [tag]),
      ]);
    }
    boundary(Sticker.cityNight, [
      entry(day(0), tags: ['호텔', '야경']),
      for (var i = 0; i < 5; i++) entry(day(i), tags: [i.isEven ? '한강' : '호텔']),
    ]);
    boundary(Sticker.wholeMap, [
      for (final tag in RecordTagCategory.place.presets) entry(noon, tags: [tag]),
    ]);
    boundary(Sticker.reservedSeat, [
      for (var i = 0; i < 30; i++) entry(day(i), tags: ['집']),
      entry(day(0), tags: ['카페']),
      entry(day(29), tags: ['도서관']),
      for (var i = 0; i < 30; i++) entry(day(i), tags: ['카페']),
    ]);
    for (final tag in ['전시회', '공연장']) {
      expect(
        count([
          entry(noon, tags: [tag]),
        ])[Sticker.besideArt]!.have,
        1,
      );
    }
  });

  test('스타일: 그 룩으로 남긴 기록, 남성 룩은 짝으로 센다', () {
    for (final (female, male, sticker) in const [
      (LookCategory.office, LookCategory.maleBizCasual, Sticker.commuteRunway),
      (LookCategory.guest, LookCategory.maleDandy, Sticker.bestGuest),
      (LookCategory.street, LookCategory.maleStreet, Sticker.sneakers),
      (LookCategory.athletic, LookCategory.maleAthletic, Sticker.gymBuddy),
      (LookCategory.date, LookCategory.maleCasual, Sticker.heartAlert),
    ]) {
      for (final category in [female, male]) {
        boundary(sticker, [
          entry(day(0), avatar: look(category)),
          for (var i = 0; i < sticker.goal; i++) entry(day(i), avatar: look(category)),
        ]);
      }
      expect(
        sticker.how(male: true) == sticker.how(),
        sticker == Sticker.gymBuddy || sticker == Sticker.sneakers,
      );
    }
    // 아바타가 없는 예전 기록은 세지 않습니다.
    expect(count([entry(noon)])[Sticker.salonVip]!.have, 0);
    final women = [
      for (final c in LookCategory.forGender(male: false)) entry(noon, avatar: look(c)),
    ];
    final men = [for (final c in LookCategory.forGender(male: true)) entry(noon, avatar: look(c))];
    expect(earned(count(women)), contains(Sticker.wardrobe));
    expect(earned(count(men)), contains(Sticker.wardrobe));
    expect(count(men)[Sticker.wardrobe]!.goal, LookCategory.forGender(male: true).length);
    // 도움말에 나오는 룩(지금 아바타)과 목표 수가 처음부터 맞고, 다른 쪽을 다 모았으면 그대로 붙어 있습니다.
    final males = LookCategory.forGender(male: true).length;
    expect(count(const [], male: true)[Sticker.wardrobe], (have: 0, goal: males));
    expect(count([women.first, men.first, men[1]])[Sticker.wardrobe], (
      have: 1,
      goal: LookCategory.forGender(male: false).length,
    ));
    expect(count([women.first, women[1], men.first], male: true)[Sticker.wardrobe], (
      have: 1,
      goal: males,
    ));
    expect(earned(count(women, male: true)), contains(Sticker.wardrobe));
  }, skip: AvatarLook.all.length < AvatarLook.planned.length ? '새 옷 그림이 다 들어오면 켜집니다' : false);

  test('숏컷·펌·머리색', () {
    // 머리는 얼굴마다 달라서, 그 머리가 있는 얼굴로 봅니다.
    Avatar hair(String id) => [
      for (final male in [false, true])
        for (final f in FaceStyle.forGender(male: male))
          if (HairStyle.forFace(f).any((h) => h.id == id))
            Avatar(male: male, faceId: f.id, hairId: id),
    ].first;
    boundary(Sticker.snip, [for (var i = 0; i < 5; i++) entry(day(i), avatar: hair('two_block'))]);
    boundary(Sticker.curlsAlive, [
      for (var i = 0; i < 5; i++) entry(day(i), avatar: hair('hippie_perm')),
    ]);
    final ids = {
      for (final h in [...HairStyle.women, ...HairStyle.men]) h.id,
    };
    expect(ids, containsAll({...kShortHairs, ...kPermHairs}));
    boundary(Sticker.dyeFree, [
      for (var i = 0; i < 5; i++) entry(noon, avatar: Avatar(hairColor: i)),
    ]);
  });

  test('스타일: 옷·위아래 색·안경은 서로 다른 것만 세고 계절은 기록한 달을 따른다', () {
    final outfits = [for (final c in LookCategory.values) ...AvatarLook.forCategory(c)];
    boundary(Sticker.twentyLooks, [
      for (final outfit in outfits.take(20)) entry(noon, avatar: Avatar(lookId: outfit.id)),
    ]);
    final dyeable = outfits.firstWhere((l) => l.art.topLab != null && l.art.bottomLab != null);
    Avatar colors(int top, int bottom) =>
        Avatar(lookId: dyeable.id, topColor: top, bottomColor: bottom);
    expect(Sticker.colorChip.goal, avatarOutfitColors.length);
    boundary(Sticker.colorChip, [
      for (var i = 0; i < 9; i++) entry(noon, avatar: colors(i, 0)),
      entry(noon, avatar: colors(0, 9)),
    ]);
    boundary(Sticker.cottonCandy, [
      for (var i = 0; i < 5; i++) entry(day(i), avatar: colors(0, 1)),
    ]);
    expect(Sticker.glassesOn.goal, avatarGlasses.length);
    boundary(Sticker.glassesOn, [
      for (final id in ['unknown', null, avatarGlasses.first, ...avatarGlasses])
        entry(noon, avatar: Avatar(glassesId: id)),
    ]);
    final summer = outfits.firstWhere(
      (l) => l.fitsSeason(LookSeason.summer) && !l.fitsSeason(LookSeason.winter),
    );
    final avatar = Avatar(lookId: summer.id);
    boundary(Sticker.inSeason, [
      entry(DateTime(2026, 2, 28), avatar: avatar),
      entry(day(0), avatar: avatar),
      for (var i = 0; i < 50; i++) entry(day(i), avatar: avatar),
    ]);
  });

  test('탐험: 담은 향수·샘플·한 향수 30번·브랜드 10곳', () {
    final ids = sampleCatalog.take(6).map((p) => p.id).toList();
    final sample = {ids[5]: const BottleSetting(kind: BottleKind.sample)};
    final got = count(const [], collection: ids.toSet(), bottles: sample);
    expect(earned(got), {Sticker.shelfOpen, Sticker.tasteFairy, Sticker.fiveFingers});
    final many = [for (var i = 0; i < 30; i++) entry(DateTime(2026, 6, 1 + i, 9))];
    expect(earned(count(many)), contains(Sticker.signature));
    final brands = <String, String>{for (final p in sampleCatalog) p.brand: p.id};
    final ten = [for (final id in brands.values.take(10)) entry(noon, id: id)];
    boundary(Sticker.brandWalk, ten);
  });

  test('향수 다섯 개를 열 번씩, 한 향수는 백 번, 샘플은 마지막 한 방울까지', () {
    final hundred = [for (var i = 0; i < 100; i++) entry(day(i))];
    boundary(Sticker.soulScent, hundred);
    boundary(Sticker.equalLove, [
      for (final id in freshIds)
        for (var i = 0; i < 10; i++) entry(day(i), id: id),
    ]);
    const sample = BottleSetting(ml: 1, kind: BottleKind.sample);
    boundary(Sticker.lastDrop, hundred.take(10).toList(), bottles: {freshId: sample});
    boundary(
      Sticker.lastDrop,
      hundred.take(50).toList(),
      bottles: {freshId: const BottleSetting(ml: 5)},
    );
    expect(count(hundred)[Sticker.lastDrop]!.have, 0, reason: '병 정보 없음');
    expect(
      count(hundred, bottles: {freshId: sample.newBottle(day(91))})[Sticker.lastDrop]!.have,
      0,
      reason: '새 병을 연 뒤에 쓴 양만 셉니다',
    );
    expect(
      count(
        [...hundred.take(9), entry(DateTime(2027))],
        bottles: {freshId: sample},
      )[Sticker.lastDrop]!.have,
      0,
    );
  });

  test('병 정보를 적지 않은 본품도 기본 병(100ml)으로 다 쓴 것을 센다', () {
    final total = const BottleSetting().totalSprays;
    final logs = [for (var i = 0; i < total; i++) entry(day(i % 200))];
    int have(List<SprayLog> entries, Set<String> collection) =>
        count(entries, collection: collection)[Sticker.lastDrop]!.have;
    expect(have(logs.sublist(1), {freshId}), 0);
    expect(have(logs, {freshId}), 1);
    expect(have(logs, const {}), 0, reason: '가진 향수가 아니면 세지 않습니다');
  });

  test('원피스는 옷 색을 하나만 세고, 히잡은 머리 모양과 염색에 넣지 않는다', () {
    final onePiece = AvatarLook.all.where((l) => l.art.topLab != null && l.art.bottomLab == null);
    expect(onePiece, isNotEmpty);
    for (final outfit in onePiece) {
      final worn = const Avatar().copyWith(lookId: outfit.id, topColor: 1);
      final colors = count([entry(noon, avatar: worn)])[Sticker.colorChip]!.have;
      expect(colors, 1, reason: outfit.id);
    }
    final plain = look(LookCategory.daily);
    final hijab = plain.copyWith(headwearId: 'hijab', headwearColor: 5);
    final covered = count([entry(noon, avatar: hijab)]);
    expect(covered[Sticker.salonVip]!.have, 0);
    expect(covered[Sticker.dyeFree]!.have, 0);
    final both = count([entry(noon, avatar: hijab), entry(noon, avatar: plain)]);
    expect(both[Sticker.salonVip]!.have, 1);
    expect(both[Sticker.dyeFree]!.have, 1);
  });

  test('노트 사전은 이름을, 팔레트는 레이어링한 노트 계열을 센다', () {
    final names = noteDictionary.keys.take(30).toList();
    final kinds = <NoteKind, String>{
      for (final e in noteDictionary.entries)
        if (e.value.kind != NoteKind.other) e.value.kind: e.key,
    };
    final notes = kinds.values.take(10).toList();
    final perfumes = {
      for (final name in {...names, ...notes})
        name: Perfume.fromJson({
          'id': name,
          'signature': [name],
        }),
    };
    boundary(Sticker.noteLibrary, [
      entry(noon, id: names.first),
      for (final name in names) entry(noon, id: name),
    ], perfumes: perfumes);
    boundary(Sticker.scentPalette, [
      entry(noon, id: notes.last),
      for (final note in notes.skip(1)) entry(noon, id: notes.first, layered: [note]),
    ], perfumes: perfumes);
  });

  test('레이어링은 계절·기록 수·날짜 수를 나눠 센다', () {
    boundary(Sticker.fourSeasonBlend, [
      entry(DateTime(2026, 9)),
      for (final m in [1, 2, 3, 6, 9]) entry(DateTime(2026, m, 1), layered: [warmId]),
    ]);
    final many = [
      for (var i = 0; i < 50; i++) entry(noon, layered: [warmId], tags: ['집'], sky: 'rain'),
    ];
    boundary(Sticker.labJournal, many);
    final progress = count(many, state: lifetime);
    expect(progress[Sticker.roomPerfumer]!.have, 1);
    expect(progress[Sticker.rainMix]!.have, 1);
    expect(progress[Sticker.pushPull]!.have, 3);
    expect(progress[Sticker.signatureBlend]!.have, 10);
  });

  test('스무 병의 서재는 PRO 본품만 센다', () {
    final ids = sampleCatalog.take(21).map((p) => p.id).toList();
    StickerProgress shelf(int n, ProState state) => count(
      const [],
      collection: ids.take(n).toSet(),
      bottles: {ids.first: const BottleSetting(kind: BottleKind.sample)},
      state: state,
    )[Sticker.twentyBottles]!;
    expect(shelf(20, lifetime), (have: 19, goal: 20));
    expect(shelf(21, lifetime), (have: 20, goal: 20));
    expect(shelf(21, free).have, 0);
  });

  test('11시 11분은 오전과 오후 모두, 작년 오늘은 연달아 같은 달 같은 날만', () {
    for (final hour in [11, 23]) {
      boundary(Sticker.elevenEleven, [
        entry(DateTime(2026, 6, 1, hour, 10)),
        entry(DateTime(2026, 6, 1, 12, 11)),
        entry(DateTime(2026, 6, 1, hour, 11)),
      ]);
    }
    boundary(Sticker.sameDayLastYear, [
      entry(DateTime(2024, 2, 29)),
      entry(DateTime(2025, 3, 1)),
      entry(DateTime(2024, 5, 1)),
      entry(DateTime(2026, 5, 1)),
      entry(DateTime(2025, 5, 1), id: warmId),
      entry(DateTime(2026, 3, 1), id: warmId, layered: [freshId]),
    ]);
  });

  test('레이어링·PRO 클럽은 PRO일 때만 세고, 시작하면 지난 기록까지 센다', () {
    final mixes = [
      for (var i = 0; i < 5; i++)
        entry(
          day(i),
          id: warmId,
          layered: [freshId],
          tags: ['집'],
          occasion: Occasion.beforeDate,
          sky: 'rain',
        ),
    ];
    const layering = {
      Sticker.onePlusOne,
      Sticker.pushPull,
      Sticker.secretRecipe,
      Sticker.rainMix,
      Sticker.roomPerfumer,
    };
    expect(earned(count(mixes)).where((s) => s.group.pro), isEmpty);
    expect(earned(count(mixes, state: lifetime)), containsAll(layering));
    expect(
      earned(
        count([
          for (var i = 0; i < 3; i++) entry(noon, id: warmId, layered: [freshId, 'pdm_delina']),
        ], state: lifetime),
      ),
      contains(Sticker.trio),
    );
    expect(count(const [], verdicts: 15)[Sticker.walletKeeper]!.have, 0);
    expect(
      earned(count(const [], verdicts: 15, state: lifetime)),
      containsAll([Sticker.wiseNose, Sticker.walletKeeper]),
    );
    final combos = [
      for (var i = 0; i < 5; i++)
        LayeringCombo(id: '$i', name: '', perfumeIds: const [warmId, freshId], createdAt: noon),
    ];
    expect(earned(count(const [], combos: combos, state: lifetime)), contains(Sticker.recipeNote));
  });

  test('PRO 기간: 연간은 사계절을 바로, 월간·평생은 1년 뒤', () {
    Set<Sticker> club(ProState state, DateTime at) =>
        earned(count(const [], state: state, at: at))
            .where((s) => s.group == StickerGroup.club)
            .toSet();
    final start = DateTime(2026, 5, 31, 10);
    // iPhone에서 산 연간 구독은 상품 이름이 다르지만 똑같이 바로 받습니다.
    for (final product in [ProPlan.annual.productId, 'aromemo_pro_annual']) {
      expect(club(pro(product, since: start), start), {
        Sticker.clubEntry,
        Sticker.fourSeasonsTogether,
      }, reason: product);
    }
    for (final product in [
      ProPlan.monthly.productId,
      'aromemo_pro_monthly',
      ProPlan.lifetime.productId,
    ]) {
      final state = pro(product, since: start);
      expect(club(state, start), {Sticker.clubEntry});
      expect(club(state, DateTime(2026, 8, 30)), {Sticker.clubEntry});
      expect(club(state, DateTime(2026, 8, 31, 11)), {Sticker.clubEntry, Sticker.threeMonths});
      expect(club(state, DateTime(2027, 5, 31, 11)), {
        Sticker.clubEntry,
        Sticker.threeMonths,
        Sticker.fourSeasonsTogether,
      });
    }
    // 산 날을 모르거나 휴대폰 날짜가 앞서 있어도 미리 붙지 않습니다.
    expect(club(pro(ProPlan.monthly.productId), start), {Sticker.clubEntry});
    expect(club(pro(ProPlan.monthly.productId, since: DateTime(2030)), start), {Sticker.clubEntry});
  });

  test('숨은 스티커: 첫눈·자정 넘어·새해·오랜만·사계절', () {
    expect(one(entry(DateTime(2026, 6, 10, 3, 59))), {Sticker.moonKnows});
    expect(one(entry(DateTime(2026, 6, 10, 4))), isEmpty);
    expect(one(entry(DateTime(2026, 1, 1, 9))), {Sticker.newYear});
    List<SprayLog> gap(int days) => [
      entry(DateTime(2026, 3, 2, 9)),
      entry(DateTime(2026, 3, 2 + days, 9)),
    ];
    expect(earned(count(gap(90))), contains(Sticker.longTimeNoSee));
    expect(earned(count(gap(89))), isNot(contains(Sticker.longTimeNoSee)));
    final seasons = [
      for (final m in [1, 4, 7, 10]) entry(DateTime(2026, m, 5, 9)),
    ];
    expect(earned(count(seasons)), contains(Sticker.fourSeasonsOfMe));
    // 12월·1월·2월은 모두 겨울.
    final winter = [
      entry(DateTime(2025, 12, 5, 9)),
      entry(DateTime(2026, 1, 5, 9)),
      entry(DateTime(2026, 2, 5, 9)),
    ];
    expect(count(winter)[Sticker.fourSeasonsOfMe]!.have, 1);
  });

  test('향기 캐릭터: 첫 만남, 잘 맞는 캐릭터와 상극 캐릭터처럼 사흘(PRO)', () {
    final logs = logsFor(ScentCharacter.values.first, from: DateTime(2026, 9, 1));
    final timeline = characterTimeline(logs, catalogMap, now);
    final first = timeline.results.single;
    expect(earned(count(logs)), contains(Sticker.niceToMeetMe));
    String idWith(NoteKind kind, NoteKind without) => sampleCatalog.firstWhere((p) {
      final kinds = p.signatureNotes.map((n) => noteInfo(n).kind).toSet();
      return kinds.contains(kind) && !kinds.contains(without);
    }).id;
    final match = first.character.match.noteArt.kind;
    final opposite = first.character.opposite.noteArt.kind;
    expect(match, isNot(opposite));
    final after = first.end.add(const Duration(days: 1, hours: 9));
    Set<Sticker> day(String id) => earned(
      count([
        ...logs,
        for (var i = 0; i < 3; i++) entry(after.add(Duration(days: i)), id: id),
      ], state: lifetime),
    ).intersection({Sticker.likeMyMatch, Sticker.oppositeDay});
    expect(day(idWith(match, opposite)), {Sticker.likeMyMatch});
    expect(day(idWith(opposite, match)), {Sticker.oppositeDay});
    // 캐릭터를 만나기 전의 기록은 세지 않습니다.
    expect(earned(count(logs, state: lifetime)), isNot(contains(Sticker.likeMyMatch)));
  });

  test('30일이 지나 15번째 기록으로 캐릭터를 만난 날에도, 그다음 기록이면 단짝처럼 보낸 하루로 센다', () {
    final start = DateTime(2026, 11, 1, 9);
    final fifteen = DateTime(2026, 12, 20, 9);
    final logs = [for (var i = 0; i < 14; i++) entry(start.add(Duration(days: i))), entry(fifteen)];
    final met = characterTimeline(logs, catalogMap, now).results.single;
    expect(met.end, DateTime(2026, 12, 21));
    final match = met.character.match.noteArt.kind;
    final id = sampleCatalog
        .firstWhere((p) => p.signatureNotes.any((n) => noteInfo(n).kind == match))
        .id;
    final after = fifteen.add(const Duration(hours: 2));
    final entries = [
      ...logs,
      entry(after, id: id),
      entry(after.add(const Duration(hours: 1)), id: id),
    ];
    expect(count(entries, state: lifetime)[Sticker.likeMyMatch]!.have, 1);
    boundary(Sticker.likeMyMatch, [
      ...entries,
      entry(DateTime(2026, 12, 21), id: id),
      entry(DateTime(2026, 12, 22), id: id),
    ]);
    // 캐릭터를 정한 15번째 기록까지는 세지 않습니다.
    expect(earned(count(logs, state: lifetime)), isNot(contains(Sticker.likeMyMatch)));
  });

  test('타이틀: 받은 날과 가장 최근 타이틀', () {
    final diary = StickerGroup.diary.stickers;
    final earned = {diary[0]: 20270601, diary[1]: 20270603, diary[2]: 20270602, diary[3]: 20270601};
    expect(StickerTitle.diaryRookie.reachedOn(earned), 20270603);
    expect(StickerTitle.diaryKeeper.reachedOn(earned), isNull);
    expect(StickerTitle.latest(earned), StickerTitle.diaryRookie);
    final more = {...earned, for (final s in StickerGroup.places.stickers.take(4)) s: 20270701};
    expect(StickerTitle.latest(more), StickerTitle.stroller);
    expect(StickerTitle.earnedBy(more), [StickerTitle.diaryRookie, StickerTitle.stroller]);
    expect(StickerTitle.latest(const {}), isNull);
  });

  test('기준을 올리기 전(12-30)에 받은 타이틀은 그대로 남고, 그 뒤에는 새 기준으로 센다', () {
    final diary = StickerGroup.diary.stickers;
    Map<Sticker, int> three(int day) => {diary[0]: 20261201, diary[1]: 20261202, diary[2]: day};
    final before = three(20261230);
    expect(StickerTitle.earnedBy(before), [StickerTitle.diaryRookie]);
    expect(StickerTitle.latest(before), StickerTitle.diaryRookie);
    expect(StickerTitle.diaryRookie.reachedOn(before), 20261230);
    expect(StickerTitle.diaryRookie.needFor(before), 3);
    // 나중에 네 번째가 붙어도 받은 날은 바뀌지 않고, 새로 받은 것으로 치지 않습니다.
    final more = {...before, diary[3]: 20270105};
    expect(StickerTitle.diaryRookie.reachedOn(more), 20261230);
    expect(StickerNews.of(before, more)!.title, isNull);
    final after = three(20261231);
    expect(StickerTitle.earnedBy(after), isEmpty);
    expect(StickerTitle.diaryRookie.needFor(after), 4);
    expect(StickerTitle.diaryRookie.reachedOn({...after, diary[3]: 20270105}), 20270105);
  });

  test('새 스티커 알림: 타이틀이 있으면 창, 없으면 한 줄, 한꺼번에 많으면 한 번만', () {
    final weather = StickerGroup.weather.stickers;
    final five = {for (final s in weather.take(5)) s: 20270601};
    Map<Sticker, int> plus(Iterable<Sticker> more) => {...five, for (final s in more) s: 20270602};
    expect(StickerNews.of(five, five), isNull);
    final single = StickerNews.of(five, plus([Sticker.oneLiner]))!;
    expect(single.title, isNull);
    expect(single.message, contains(Sticker.oneLiner.label));
    final titled = StickerNews.of(five, plus([Sticker.oneLiner, weather[5]]))!;
    expect(titled.title, StickerTitle.weatherNose);
    expect(titled.stickers, [weather[5], Sticker.oneLiner]);
    final many = StickerNews.of(five, plus(StickerGroup.places.stickers))!;
    expect(many.title, isNull);
    expect(many.message, contains('12장'));
    // PRO를 시작한 순간은 몇 장이 붙어도 입장 스티커로 맞이합니다.
    final joined = StickerNews.of(five, plus(StickerGroup.club.stickers))!;
    expect(joined.stickers.first, Sticker.clubEntry);
    expect(joined.title, StickerTitle.clubMember);
  });

  test('도움말: 헤어·룩 이름과 지금 캐릭터의 짝을 알려 주고, 숨은 스티커는 비밀로 둔다', () {
    for (final lang in AppLang.values) {
      L.current = lang;
      expect(stickerHint(Sticker.snip), isNotEmpty);
      expect(stickerHint(Sticker.snip, male: true), isNot(stickerHint(Sticker.snip)));
      expect(stickerHint(Sticker.likeMyMatch), isNotEmpty);
      for (final c in ScentCharacter.values) {
        final hint = stickerHint(Sticker.likeMyMatch, character: c)!;
        expect(hint, contains(c.match.name));
        expect(hint, isNot(contains('{')));
        if (lang == AppLang.en) expect(hint, allOf(endsWith(' notes.'), isNot(contains('·'))));
        if (lang != AppLang.ko) expect(hint, isNot(matches(RegExp('[가-힣]'))));
      }
      for (final s in StickerGroup.hidden.stickers) {
        expect(stickerHint(s), isNull, reason: s.name);
      }
    }
  });

  test('기록이 아주 많아도 금방 센다', () {
    final ids = sampleCatalog.map((p) => p.id).toList();
    final logs = [
      for (var i = 0; i < 5000; i++)
        entry(
          DateTime(2020, 1, 1 + i ~/ 2, 9 + i % 2),
          id: ids[i * 7 % ids.length],
          layered: i % 5 == 0 ? [ids[i * 11 % ids.length]] : const [],
          tags: const ['카페', '차분함'],
          avatar: const Avatar(),
          sky: 'clear',
        ),
    ];
    final bottles = {for (final id in ids) id: const BottleSetting()};
    count(logs, state: lifetime, bottles: bottles);
    final watch = Stopwatch()..start();
    count(logs, state: lifetime, bottles: bottles);
    // ignore: avoid_print
    print('5,000개 기록 스티커 계산 ${watch.elapsedMilliseconds}ms');
    expect(watch.elapsedMilliseconds, lessThan(1500));
  });
}
