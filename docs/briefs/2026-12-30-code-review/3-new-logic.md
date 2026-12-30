# 범위 3 — 아바타·스티커·향기 캐릭터·통계와 샘플 계산

2026-12-30 · Astra high · 기준 `daa70b8` · 이전 기준 `8b9f378` 및 의상 교체 직전 `4d3e798`

P0·P1은 확인되지 않았습니다. 아래는 P2 10건입니다. 괄호 속 영문자는 뒤에 붙인 재현 시험입니다. 두 가지 이미지 실패를 한 항목에 묶었습니다. 실제 사용자 기록은 쓰지 않았습니다. 모자 패치는 적용하지 않고 지정된 패치와 `D:\aromemo-avatar`의 적용본을 읽었습니다.

## 3-01 · P2 · 재현함 (E) — 적지 않은 장소가 착향 패턴에 나옵니다

- 위치 `lib/data/scent_stats.dart:229–230`, `lib/data/diary_place.dart:88–99`, `lib/features/history/scent_stats_sheet.dart:390–395`
- 장소 태그 없이 ‘출근 전’으로 한 번 기록하면 통계에 ‘#현관’이 나옵니다. 외출 전은 드레스룸, 약속 전은 화장대가 됩니다. 이런 기록이 많으면 실제로 자주 적은 장소가 밀립니다. 주간 통계에도 같은 계산이 쓰입니다.
- 근거는 `DiaryPlace.fromTags(l.tags, occasion: l.occasion)`이 장소가 없을 때 배경 그림용 `forOccasion`을 돌려주고, `placeCounts[place]`가 이를 매번 세는 것입니다. 캐릭터는 `lib/data/scent_character.dart:222–224`에서 실제 태그만 셉니다.
- 최소 수정은 통계에서만 `DiaryPlace.tagged(l.tags)`가 null이 아닐 때 세는 것입니다. 장소를 고르지 않은 사람에게 장소 배지가 사라집니다. 일기 장면에 필요한 기본 배경은 그대로 둡니다.

## 3-02 · P2 · 재현함 (D) — 프루티 향이 그린·티로 집계됩니다

- 위치 `lib/data/scent_stats.dart:170–176,245`, `lib/data/catalog_expand_1000_b.dart:104–118`, `lib/features/history/scent_stats_sheet.dart:190–224`, `lib/widgets/scent_share_sheet.dart:956–986`
- 아자로 포에버 원티드 엘릭서 한 건의 계열은 ‘프루티 레더 스파이시’입니다. 통계와 결산 카드에 쓰는 결과는 그린·티 100%입니다. 내장 카탈로그 2,010종 중 계열명에서 ‘프루티’를 지우면 그린·아로마·허벌·티가 하나도 남지 않는데 그린·티로 분류된 향수가 40종입니다. 이는 계열명 검사 수치입니다.
- `f.contains('티')`가 ‘프루티’ 끝에도 맞아 마지막 스파이시·프루티 분기까지 가지 않습니다.
- 최소 수정은 티 검사에만 `f.replaceAll('프루티', '').contains('티')`를 쓰는 것입니다. 다른 계열 키워드의 우선순위는 유지합니다. ‘프루티 마린’은 아쿠아틱으로 바뀔 수 있고, 실제 ‘그린티’나 ‘블랙티’를 잃지 않는지 같이 확인합니다.

## 3-03 · P2 · 재현함 (K) — 향조가 7개 이상이면 도넛에서 일부가 빠집니다

- 위치 `lib/data/scent_stats.dart:272–280`, `lib/features/history/scent_stats_sheet.dart:200–204,244–269`, `lib/widgets/scent_share_sheet.dart:969,1232–1239`
- 실제 카탈로그에서 8개 계열마다 하나씩 뽑아 한 번씩 기록했습니다. 차트에 들어간 값은 12.5%짜리 6개, 합계 75%입니다. 화면은 4분의 1이 바탕색으로 남고, 별도 바탕을 깔지 않는 공유 카드에서는 그 부분이 비게 됩니다.
- `sortedFamilies.take(6)`으로 줄인 뒤 분모는 전체 `totalFamily`를 사용합니다. 그리기는 `2π × item.share`만큼씩 합니다. 공유 카드의 글자 목록은 별도로 상위 3개만 보입니다.
- 최소 수정은 8개까지 모두 반환하고 목록 높이가 문제라면 목록만 제한하는 것입니다. 작은 화면에서 항목이 두 줄 더 늘 수 있습니다. 6개에 맞춰 분모를 바꾸면 중심에 보이는 1위 비율이 부풀려집니다.

## 3-04 · P2 · 재현함 (F) — 옛 레이어링 기록에서 총 분사 2회가 순위에는 3회로 나옵니다

- 위치 `lib/data/scent_stats.dart:238–242,254–268`, `lib/data/models.dart:890–893,941–947,1152–1166`, `lib/features/history/scent_stats_sheet.dart:132,287–292,345–359`
- 향수별 내역이 없는 옛 기록 한 건을 JSON으로 읽었습니다. 두 향수에 총 2회인 기록이 메인 2회와 보조 1회로 표시됩니다. 비율도 2/3와 1/3로 계산됩니다.
- 옛 기록에서는 `pointsFor`가 메인에 합계를 주고 보조에는 빈 값을 줍니다. 그런데 `sprayByPerfume[id] ?? wearByPerfume[id] ?? 0`이 보조 향수의 기록 수를 다시 분사 수로 넣습니다. 편집기도 `lib/features/record/record_sheet.dart:1060–1069`에서 옛 조합을 보존합니다.
- 최소 수정은 횟수 순위와 비율에는 `sprayByPerfume[id] ?? 0`만 쓰고 횟수를 모르는 보조 향수는 순위에서 빼는 것입니다. 향수 종류 수·사용 기록 수·레이어링 조합은 보존합니다. 옛 기록에만 있는 보조 향수가 순위에서 사라지는 점은 따로 안내할 수 있습니다.

## 3-05 · P2 · 재현함 (C) — 첫 캐릭터가 늦게 나온 날의 추가 기록이 표시 기간 밖에서 들어옵니다

- 위치 `lib/data/scent_character.dart:161–164,178–192,497–518`, `lib/state/diary_prompts.dart:233–239`, `lib/features/character/scent_character_screen.dart:116–118`
- 12월 14건, 1월 31일 09시 15번째 기록, 같은 날 18시 추가 한 건, 2월 14건을 넣고 3월 1일에 확인했습니다. 화면에 넘긴 결과는 ‘2월의 향기 캐릭터’, ‘2월 1일 ~ 2월 28일’, 15건입니다. 첫 원소는 1월 31일 18시입니다.
- 첫 기록 후 30일 안에 15개가 안 모이면 `used = kCharacterMinLogs`로 자르고 다음 시작일은 `last.day + 1`로 잡습니다. 다음 묶음에는 `usable.skip(used)` 중 `isBefore(end)`인 기록이 모두 들어갑니다.
- 최소 수정은 첫 결과를 15건으로 유지하고, 다음 묶음의 실제 시작을 그날 남은 기록의 첫 시각까지 앞당겨 표시하는 것입니다. 월말 마감 기준은 별도로 유지합니다. 예시에서는 1월 31일부터로 보입니다. 단순히 하한 필터만 넣으면 추가 기록이 빠집니다. 첫 결과에 그날 기록을 전부 합치면 이미 본 첫 캐릭터와 단짝 스티커 기준이 바뀝니다.

## 3-06 · P2 · 재현함 (A) — 한 벌짜리 옷의 원래 색을 하의 색으로 한 번 더 셉니다

- 위치 `lib/data/avatar_looks.dart:1202–1207`, `lib/data/stickers.dart:514–524`, `lib/data/sticker_text.dart:467–470`, `lib/features/avatar/avatar_editor_screen.dart:554–569`
- 니트 원피스 `w_black_knit`을 색 번호 0~8로만 바꿔 9건을 남기면 세 언어에서 10색 모두 입어야 한다는 ‘컬러칩 수집가’가 10/10입니다. 하의 색을 고를 수 없는 옷은 140벌 중 6벌입니다.
- 이 옷은 `bottomLab == null`, 원래 색은 위아래 모두 9입니다. 편집과 정면 합성은 원피스 전체에 고른 색만 적용하지만 `wornColorsOf`는 하의로 9를 반환합니다. `{worn.top, worn.bottom}`은 톤온톤 장인 판정에도 쓰입니다.
- 최소 수정은 스티커 계산에서 `{worn.top, if (outfit.art.bottomLab != null) worn.bottom}`으로 세는 것입니다. 공통 함수를 바꾸면 `lib/widgets/avatar_sprite.dart:45`의 뒷모습 색도 달라집니다. 진행 수는 줄 수 있어도 이미 받은 스티커는 유지합니다.

## 3-07 · P2 · 재현함 (B) — 히잡 색을 바꾸면 머리색 스티커를 받습니다

- 위치 `lib/data/stickers.dart:518–520`, `lib/data/avatar_looks.dart:1030–1036`, `lib/data/sticker_text.dart:417–419,435–437,846–849`, `lib/features/avatar/avatar_editor_screen.dart:696–714`
- 머리색과 머리 모양을 고정하고 히잡 색만 5개로 바꾸면 ‘염색은 자유’가 5/5입니다. 한국어·영어·일본어 설명과 도움말은 모두 머리색입니다. ‘미용실 VIP’에서도 히잡 자체가 머리 모양 한 종류로 들어갑니다.
- `shownHeadOf`는 히잡일 때 `(id: worn, color: a.headwearColor)`를 반환합니다. 스티커는 이 값을 바로 `hairs`와 `hairColors`에 넣습니다. 편집기는 두 색을 별도 필드에 씁니다. 모자 적용본은 일반 모자의 경우 실제 헤어를 돌려주지만 히잡은 같습니다.
- 최소 수정은 보이는 헤어만 세는 기준에 따라 `hair != 'hijab'`일 때만 두 집합에 넣는 것입니다. 이미 받은 스티커는 남기고 진행 중 수만 재계산합니다. 계속 히잡을 쓰는 사람도 색으로 참여하도록 의도한 경우 세 언어에 히잡 포함을 명시하는 편이 좋습니다.

## 3-08 · P2 · 재현함 (G) — 기본 본품은 다 써도 ‘한 병 다 쓰기’에 반영되지 않습니다

- 위치 `lib/data/stickers.dart:528–531,647–653`, `lib/state/providers.dart:480–495,602–606`, `lib/data/sticker_text.dart:558–560`
- 본품을 담고 병 설정은 그대로 둔 채 2회씩 500건을 기록하면 기본 100ml가 소진됩니다. 향수 상세는 다 쓴 것으로 보지만 ‘한 병 다 쓰기’는 0/1입니다. 세 언어에 병 정보를 따로 입력해야 한다는 조건은 없습니다.
- 기본 본품은 `next == before`라 설정 맵에 항목이 생기지 않습니다. 상세는 `m[perfumeId] ?? const BottleSetting()`을 쓰지만 스티커는 `bottles.containsKey(id)`인 기록만 모읍니다. 기존 시험 `test/stickers_test.dart:505`는 설정 없는 100건으로 기본 병의 소진 경계까지는 가지 않습니다.
- 최소 수정은 현재 컬렉션의 기본 본품도 모아, 설정이 없으면 상세와 같은 기본값으로 계산하는 것입니다. 기본 100ml를 실제 용량으로 보지 않기로 한다면 조건에 설정 필요를 알려야 합니다. 전자에서는 오래 쓴 본품이 업데이트 당일 달성될 수 있습니다.

## 3-09 · P2 · 재현함 (H) — 앞 샘플의 ‘나중에’가 새 샘플 안내도 가립니다

- 위치 `lib/data/bottle_supply.dart:345,359–365`, `lib/state/diary_prompts.dart:128–133,144–152`, `lib/features/home/sample_end_card.dart:23–27,81–85`
- 1ml 샘플을 10회 쓰고 홈에서 ‘나중에’를 누릅니다. 향수 상세의 ‘정하기’에서 같은 샘플이 또 있다고 선택하고, 다음 1ml도 10회 씁니다. 질문이 남지 않았고 새 샘플의 잔량이 0이어도 홈 안내는 null입니다. 향수 상세의 ‘정하기’는 여전히 쓸 수 있습니다.
- `lib/features/catalog/my_bottle_card.dart:529–535`와 `lib/features/catalog/sample_end_sheet.dart:87–92`는 새 샘플의 `openedAt`을 바꿉니다. 하지만 닫은 카드의 키는 `'$perfumeId:$used'`뿐이라 새 샘플에도 일치합니다.
- 최소 수정은 `EndedSample`에 현재 병의 개봉 시각을 전달해 키에 넣는 것입니다. 개봉 시각이 없는 경우 기존 키를 유지하면 이전 설치에서 닫은 최초 카드가 다시 뜨는 것을 줄입니다. 개봉 시각이 있는 이전 저장분은 한 번 다시 보일 수 있습니다.

## 3-10 · P2 · 재현함 (I·L) — 그림을 한 번 못 읽으면 일부가 빠진 모습이나 빈 화면이 남습니다

- 위치 `lib/widgets/avatar_sprite.dart:171–189,206–215,340–353,366–369`, `lib/widgets/avatar_compose.dart:219–223`. 모자 적용본 `D:\aromemo-avatar\lib\widgets\avatar_sprite.dart:142–144,234,365–371`, `avatar_compose.dart:244`
- 실제 앱 그림을 로드하는 중 테스트에서 지정된 파일 한 번만 실패시켰습니다. 수염 마스크의 경우 같은 조합과 크기로 다시 요청해도 읽기가 총 1번이었습니다. 필수 옷의 경우 같은 위젯을 다시 빌드해도 읽기가 총 1번이고 불투명도는 0이었습니다. 실패가 실제 폰에서 얼마나 잦은지는 모릅니다.
- 부품 실패는 null로 변환됩니다. `parts.take(4).contains(null)`만 검사하므로 요청했던 수염 마스크가 없어도 수염 없이 합성한 결과가 완성 캐시에 남습니다. 목도리와 미커밋 모자도 같은 경로입니다. 필수 부품 실패는 캐시에서 빠지지만 위젯은 `image == null`일 때 그대로 돌아가고 다음 빌드에서 `spec == _spec && width == _width`가 재시도를 막습니다. 옷을 바꾸는 중이라면 직전 그림이 남을 수도 있습니다.
- 최소 수정은 요청 경로가 있는 부품이 null이면 완성 캐시에 넣지 않고, 현재 위젯에서 해당 조합에 한해 재시도를 한 번 허용하는 것입니다. 그 뒤에도 실패하면 대체 표시를 합니다. 경로 자체가 없는 부품은 계속 건너뜁니다. 매 빌드마다 재시도하면 손상 파일에서 반복 부하가 생깁니다. 모자의 같은 실패는 코드로만 확인했습니다.


## 재현 시험 전문

이 워크트리의 `test/_review_tmp/logic_test.dart`입니다. 각 문제의 괄호 안 문자가 시험 이름 첫 글자입니다.

```dart
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/avatar_sprite.dart';
import 'package:material_ui/material_ui.dart';

import '../support/character_logs.dart';
import '../support/screen_boot.dart';

void main() {
  final now = DateTime(2027, 3, 1);
  const free = ProState(source: ProSource.store);
  SprayLog entry(int i, {Avatar? avatar, bool layered = false}) => SprayLog(
    id: 'e$i',
    perfumeId: warmId,
    sprayedAt: DateTime(2027, 2, 1, 9, i),
    occasion: Occasion.beforeWork,
    avatar: avatar,
    points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
    layeredPerfumeIds: layered ? [freshId] : const [],
  );
  Map<Sticker, StickerProgress> progress(List<SprayLog> logs) => stickerProgress(
    logs: logs,
    byId: catalogMap,
    collection: {warmId},
    bottles: const {},
    combos: const [],
    verdicts: 0,
    characters: characterTimeline(logs, catalogMap, now),
    pro: free,
    now: now,
  );
  ScentStatsReport stats(List<SprayLog> logs) => computeScentStats(
    logs: logs,
    catalogById: catalogMap,
    ownedIds: {warmId},
    range: StatsRange.allTime,
    now: now,
  );

  test('A - 변경한 원피스의 원래 색은 별도 하의가 아니다', () {
    final one = AvatarLook.all.where((l) => l.art.bottomLab == null);
    print('single pieces: ${one.length}');
    final logs = [
      for (var i = 0; i < 9; i++)
        entry(
          i,
          avatar: Avatar(lookId: 'w_black_knit', topColor: i),
        ),
    ];
    expect(progress(logs)[Sticker.colorChip]!.have, 9);
  });

  test('B - 히잡 색만 바꿔 머리 염색 스티커를 받지 않는다', () {
    final logs = [
      for (var i = 0; i < 5; i++)
        entry(
          i,
          avatar: Avatar(headwearId: 'hijab', headwearColor: i),
        ),
    ];
    expect(progress(logs)[Sticker.dyeFree]!.have, lessThan(5));
  });

  test('C - 15번째 기록을 남긴 날 추가한 기록도 표시 기간 안에 있다', () {
    final logs = [
      ...everyDay(from: DateTime(2026, 12), count: 14),
      log(DateTime(2027, 1, 31, 9)),
      log(DateTime(2027, 1, 31, 18)),
      ...everyDay(from: DateTime(2027, 2), count: 14),
    ];
    final r = characterTimeline(logs, catalogMap, now).results.last;
    print([r.title, r.periodLabel, r.logs.length, r.logs.first.sprayedAt]);
    expect(r.logs.where((l) => l.sprayedAt.isBefore(r.start)), isEmpty);
  });

  test('D - 프루티 레더 스파이시는 차 계열이 아니다', () {
    final mis = catalogMap.values.where(
      (p) =>
          p.family.contains('프루티') &&
          classifyFamilyDna(p.family).$1 == '그린·티' &&
          !RegExp('그린|아로마|허벌|티').hasMatch(p.family.replaceAll('프루티', '')),
    );
    print(['fruity classified tea', mis.length, catalogMap.length]);
    final r = stats([log(now, id: 'azzaro_forever_wanted')]);
    expect(r.familyDna.single.keyKo, '스파이시·프루티');
  });

  test('E - 장소를 적지 않은 출근 전 기록', () {
    expect(stats([entry(0)]).topPlaces, isEmpty);
  });

  test('F - 옛 레이어링의 총 분사와 향수별 분사가 맞는다', () {
    final old = SprayLog.fromJson(entry(0, layered: true).toJson());
    final r = stats([old]);
    expect(r.topPerfumes.fold<int>(0, (n, p) => n + p.sprayCount), r.totalSprays);
  });

  test('G - 기본 100ml를 다 썼을 때', () {
    final logs = List.generate(500, (i) => entry(i));
    expect(bottleSupplyFor(warmId, logs, const BottleSetting(), now).empty, isTrue);
    expect(progress(logs)[Sticker.lastDrop]!.have, 1);
  });

  testWidgets('H - 새 샘플의 안내는 지난 샘플과 별개', (tester) async {
    final c = await bootScreen(
      tester,
      const SizedBox(),
      pro: free,
      collection: {warmId},
      overrides: [diaryClockProvider.overrideWithValue(() => now)],
    );
    const sample = BottleSetting(kind: BottleKind.sample, ml: 1);
    final settings = c.read(bottleSettingsProvider.notifier);
    settings.set(warmId, sample);
    void use(int from) {
      for (int i = from; i < from + 5; i++) {
        c.read(logsProvider.notifier).add(entry(i));
      }
    }

    use(0);
    final first = c.read(endedSampleProvider)!;
    await c.read(sampleEndDismissedProvider.notifier).dismiss(first);
    settings.set(warmId, sample.newBottle(DateTime(2027, 2, 1, 10)));
    use(120);
    expect(c.read(openWearChecksProvider), isEmpty);
    expect(c.read(bottleSupplyProvider(warmId)).empty, isTrue);
    expect(c.read(endedSampleProvider)?.used, 10);
  });

  testWidgets('I - 수염 마스크 일시 실패 뒤 같은 조합 재요청', (tester) async {
    const a = Avatar(male: true, faceId: 'clean', beardId: 'goatee');
    final mask = AvatarSpec.of(a).assets[6]!;
    final m = tester.binding.defaultBinaryMessenger;
    int requests = 0;
    m.allMessagesHandler = (channel, handler, data) {
      if (channel == 'flutter/assets' &&
          data != null &&
          utf8.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)) == mask &&
          ++requests == 1) {
        return Future.value(null);
      }
      return m.delegate.send(channel, data);
    };
    addTearDown(() => m.allMessagesHandler = null);
    await tester.runAsync(() async {
      await AvatarSprite.precache(a, width: 100, dpr: 1);
      expect(requests, 1);
      await AvatarSprite.precache(a, width: 100, dpr: 1);
    });
    expect(requests, 2);
  });

  test('J - 0, 1, 3100개에서 기록 중복·누락 점검', () {
    for (final n in [0, 1, 3100]) {
      final logs = everyDay(from: DateTime(2018, 1), count: n);
      final t = characterTimeline(logs, catalogMap, now);
      final done = t.results.expand((r) => r.logs).map((l) => l.id).toSet();
      expect(done.length + t.waitingLogs, n);
      expect(stats(logs).totalLogs, n);
      expect(progress(logs).length, 100);
    }
  });
  test('K - 향조 8개를 같은 횟수로 쓰면 점유율도 전부 나타난다', () {
    final byFamily = {for (final p in catalogMap.values) classifyFamilyDna(p.family).$1: p};
    expect(byFamily, hasLength(8));
    final r = stats([
      for (final (i, p) in byFamily.values.indexed) log(DateTime(2027, 2, 1 + i), id: p.id),
    ]);
    print([r.familyDna.length, r.familyDna.map((f) => f.share).toList()]);
    expect(r.familyDna.fold<double>(0, (n, f) => n + f.share), closeTo(1, 0.001));
  });

  testWidgets('L - 필수 옷이 한 번 실패했을 때 같은 위젯 재빌드', (tester) async {
    const a = Avatar(lookId: 'w_black_knit');
    final asset = AvatarSpec.of(a).assets.first!;
    final m = tester.binding.defaultBinaryMessenger;
    int requests = 0;
    m.allMessagesHandler = (channel, handler, data) {
      if (channel == 'flutter/assets' &&
          data != null &&
          utf8.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)) == asset &&
          ++requests == 1) {
        return Future.value(null);
      }
      return m.delegate.send(channel, data);
    };
    addTearDown(() => m.allMessagesHandler = null);
    Widget view() => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: AvatarSprite(avatar: a, width: 99, height: 198)),
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(view());
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await tester.pumpWidget(view());
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 300));
    });
    final opacity = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    print([requests, opacity.opacity]);
    expect(opacity.opacity, 1);
  });

  testWidgets('M - 같은 조합 동시 요청은 한 번만 읽는다', (tester) async {
    const a = Avatar(lookId: 'w_gauze_dress', hairColor: 8);
    final asset = AvatarSpec.of(a).assets.first!;
    final m = tester.binding.defaultBinaryMessenger;
    int requests = 0;
    m.allMessagesHandler = (channel, handler, data) {
      if (channel == 'flutter/assets' &&
          data != null &&
          utf8.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)) == asset) {
        requests++;
      }
      return m.delegate.send(channel, data);
    };
    addTearDown(() => m.allMessagesHandler = null);
    await tester.runAsync(() async {
      await Future.wait(List.generate(12, (_) => AvatarSprite.precache(a, width: 100, dpr: 1)));
    });
    expect(requests, 1);
  });
}
```

## 실행한 검증과 결과

- 이 워크트리에서 `flutter pub get --offline` 후 `flutter test --no-pub <파일> -r expanded`로 한 번에 한 파일씩 실행했습니다. 아래 수는 각 파일의 최종 실행 기준입니다.
- 기존 시험 8개 파일 합계는 **123개 통과, 0개 건너뜀, 0개 실패**입니다. `test/stickers_test.dart` 28개, `test/avatar_compose_test.dart` 11개, `test/diary_scene_test.dart` 8개, `test/avatar_headwear_test.dart` 9개, `test/scent_character_test.dart` 24개, `test/sample_end_test.dart` 22개, `test/bottle_weather_guide_test.dart` 11개, `test/sample_diary_test.dart` 10개입니다.
- 추가 시험은 **2개 통과, 0개 건너뜀, 11개 실패**입니다. A~I, K, L은 기대 동작과 어긋나 실패했습니다. I와 L은 부품 종류별로 같은 그림 읽기 문제를 확인합니다. J와 M은 통과했습니다.
- `8b9f378` 이후 변경과 호출부, 저장·복원 시 사용하는 값, 결과 화면과 공유 카드에 넘기는 값, 세 언어 설명을 비교했습니다. 앱 소스와 기존 테스트는 수정하지 않았습니다.

## 그 밖에 살펴본 곳

- 옛 스티커 75개 식별자가 모두 남아 있고, 직전 의상 45벌 중 사라진 16벌에 새 옷 연결이 있습니다. 현재 140벌의 자료, 옛 안경과 체형 값 처리, 100장 구성(무료 73장·PRO 27장), 타이틀과 기한 조건에서 위 항목 외에 확인한 문제는 없습니다.
- J에서 0건·1건·3,100건의 캐릭터 집계 완료 수와 대기 수 합계, 통계 기록 수, 스티커 100개의 진행 결과를 확인했습니다. M에서 같은 모습과 크기로 동시에 12회 요청했을 때 확인한 옷 파일은 한 번만 읽었습니다. 기존 그림 합성 시험은 세 크기에서 통과했습니다.
- 모자 12개 임시 파일과 적용본에서 모자 종류와 색을 구별하는 캐시 키, 히잡과 일반 모자 처리, 랜덤 착용 제한을 확인했습니다. 3-10과 같은 실패 경로 외에 별도 문제를 확인하지 못했습니다. 기존 머리 장식 시험은 커밋된 히잡 코드 기준입니다.
- 샘플의 답변 3회 판정, 예시 기록, 한 번 쓸 때 값, 분사 안내 범위, 날씨 추천의 빈 목록과 순위 처리에서 추가로 확인한 문제는 없습니다. 날씨·분사 안내, 샘플 답변 수와 시각, 달이 바뀔 때의 사용 금액은 기존 시험에서도 확인했습니다.

## 확인하지 못한 것

- 실기기·에뮬레이터, Android·iOS 빌드, 실서비스, 실제 사용자 백업 복원, 기기 시간대 이동과 미국 서머타임 전환은 시험하지 않았습니다. 전체 테스트와 정적 분석도 실행하지 않았습니다.
- 실제 폰의 최대 메모리와 그림 읽기 실패 빈도는 측정하지 않았습니다. I와 L은 시험에서 첫 읽기를 실패시켰습니다. 미커밋 모자는 코드를 읽어 확인했고 실행하거나 임시 그림의 품질을 평가하지 않았습니다.
