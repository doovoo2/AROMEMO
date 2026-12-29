import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/record_tags.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/stickers.dart';

import 'support/character_logs.dart';

/// 같은 한 해를 보내고 옷장만 다른 무료 사용자 두 명을 비교합니다.
void main() {
  for (final male in [false, true]) {
    final who = male ? '남성' : '여성';
    test('무료 $who 아바타로 주 5~6일 기록하면 스티커가 조금씩 모인다', () {
      final counts = _year(male: male);
      // ignore: avoid_print
      print('$who 스티커 (1주·1개월·3개월·6개월·1년) $counts');
      expect(counts[0], lessThanOrEqualTo(10));
      expect(counts[1], inInclusiveRange(8, 28));
      expect(counts.last, inInclusiveRange(45, kFreeStickerCount - 1));
    });
  }
}

List<int> _year({required bool male}) {
  final random = Random(20261230);
  final style = Random(1227);
  final ids = catalogMap.keys.toList()..shuffle(Random(100));
  final shelf = ids.take(8).toList();
  var next = shelf.length;
  final samples = <String, BottleSetting>{
    for (final id in shelf.skip(5)) id: const BottleSetting(kind: BottleKind.sample),
  };
  final used = <String, int>{};
  final looks = [for (final c in LookCategory.forGender(male: male)) ...AvatarLook.forCategory(c)];
  final faces = FaceStyle.forGender(male: male);
  final face = faces.first;
  final hair = HairStyle.forFace(face);
  Avatar dress() => Avatar(
    male: male,
    faceId: face.id,
    hairId: hair[style.nextInt(hair.length)].id,
    hairColor: style.nextInt(avatarHairColors.length),
    lookId: looks[style.nextInt(looks.length)].id,
    topColor: style.nextInt(avatarOutfitColors.length),
    bottomColor: style.nextInt(avatarOutfitColors.length),
    glassesId: style.nextInt(4) == 0 ? avatarGlasses[style.nextInt(avatarGlasses.length)] : null,
  );
  // 서울의 추운 겨울과 장마철을 흉내 낸 월별 값입니다.
  const temperatures = [-2, 1, 7, 13, 19, 23, 26, 27, 22, 15, 7, 0];
  const wet = [.13, .14, .20, .23, .25, .31, .49, .41, .26, .18, .22, .16];
  const moments = [
    Occasion.beforeWork,
    Occasion.beforeWork,
    Occasion.beforeWork,
    Occasion.goingOut,
    Occasion.goingOut,
    Occasion.beforeDate,
    Occasion.bedtime,
    Occasion.afterShower,
    Occasion.afterWorkout,
  ];
  final logs = <SprayLog>[];
  final earned = <Sticker>{};
  final counts = <int>[];
  late Avatar avatar;
  late Set<int> days;
  for (var i = 0; i < 365; i++) {
    if (i % 7 == 0) {
      avatar = dress();
      days = ([0, 1, 2, 3, 4, 5, 6]..shuffle(random)).take(5 + random.nextInt(2)).toSet();
    }
    // 석 달마다 본품 한 병을 바꾸고, 샘플은 다 쓴 다음 날 바꿉니다.
    if (i > 0 && i % 90 == 0) shelf[random.nextInt(5)] = ids[next++];
    for (var slot = 5; slot < 8; slot++) {
      final id = shelf[slot];
      if ((used[id] ?? 0) >= samples[id]!.totalSprays) {
        shelf[slot] = ids[next++];
        samples[shelf[slot]] = const BottleSetting(kind: BottleKind.sample);
      }
    }
    final date = DateTime(2026, 1, i + 1);
    if (days.contains(i % 7)) {
      final m = date.month - 1;
      final temp = temperatures[m] + random.nextDouble() * 12 - 6;
      final sky = random.nextDouble() < wet[m]
          ? (temp < 1 ? 'snow' : 'rain')
          : ['clear', 'clear', 'partlyCloudy', 'cloudy', 'cloudy', 'fog'][random.nextInt(6)];
      final occasion = moments[random.nextInt(moments.length)];
      final hour = switch (occasion) {
        Occasion.beforeWork => 8,
        Occasion.bedtime => 23,
        Occasion.afterShower => 21,
        _ => 10 + random.nextInt(10),
      };
      final tags = <String>[];
      if (random.nextDouble() < .6) {
        final places = RecordTagCategory.place.presets;
        final moods = RecordTagCategory.mood.presets;
        tags.add(
          random.nextDouble() < .72
              ? ['집', '회사·학교', '카페'][random.nextInt(3)]
              : places[random.nextInt(places.length)],
        );
        if (random.nextBool()) tags.add(moods[random.nextInt(moods.length)]);
      }
      final id = shelf[random.nextInt(8)];
      final sprays = 1 + random.nextInt(3);
      used[id] = (used[id] ?? 0) + sprays;
      logs.add(
        SprayLog(
          id: 'day$i',
          perfumeId: id,
          sprayedAt: DateTime(2026, 1, i + 1, hour, random.nextInt(60)),
          points: {BodyPart.wristL: sprays},
          occasion: occasion,
          tags: tags,
          avatar: avatar,
          photoAsset: random.nextDouble() < .25 ? 'assets/diary/cafe_latte.jpg' : null,
          memo: random.nextDouble() < .4 ? '오늘의 향' : null,
          weatherKind: sky,
          weatherTempC: temp,
        ),
      );
    }
    if (const {7, 31, 90, 181, 365}.contains(i + 1)) {
      final now = DateTime(2026, 1, i + 2);
      final progress = stickerProgress(
        logs: logs,
        byId: catalogMap,
        collection: shelf.toSet(),
        bottles: samples,
        combos: const [],
        verdicts: 0,
        characters: characterTimeline(logs, catalogMap, now),
        pro: const ProState(source: ProSource.store),
        now: now,
        male: male,
      );
      earned.addAll(progress.keys.where((s) => progress[s]!.have == progress[s]!.goal));
      expect(earned.where((s) => s.group.pro), isEmpty);
      counts.add(earned.length);
    }
  }
  return counts;
}
