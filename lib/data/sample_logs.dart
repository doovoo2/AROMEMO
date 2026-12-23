import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'store/diary_store.dart';

// 화면 확인용 예시 기록. 스토어에 올리는 앱에는 들어가지 않습니다(main.dart·설정의 '테스트 데이터').

/// [now]의 며칠 전 몇 시 몇 분.
DateTime Function(int daysAgo, int hour, int minute) _daysBefore(DateTime now) =>
    (daysAgo, hour, minute) => DateTime(now.year, now.month, now.day - daysAgo, hour, minute);

/// 설정의 '샘플 기록 넣기'에서 [diarySampleLogs]와 함께 넣는 최근 5일치.
List<SprayLog> demoLogs(DateTime now) {
  final at = _daysBefore(now);
  return [
    SprayLog(
      id: 'demo-1',
      perfumeId: 'dior_miss_dior_parfum',
      sprayedAt: now.subtract(const Duration(minutes: 40)),
      occasion: Occasion.suggestFor(now),
      points: const {BodyPart.neckL: 1, BodyPart.neckR: 1, BodyPart.wristL: 1},
      tags: const ['설레임', '데이트', '카페'],
      memo: '달콤한 장미 향이 기분 좋았던 오후',
    ),
    SprayLog(
      id: 'demo-2',
      perfumeId: 'mm_lazy_sunday',
      sprayedAt: at(1, 22, 30),
      occasion: Occasion.bedtime,
      points: const {BodyPart.chest: 1, BodyPart.hair: 1},
      tags: const ['힐링', '혼자 시간', '집'],
      memo: '포근한 이불 속에서 잠들기 전',
    ),
    SprayLog(
      id: 'demo-3',
      perfumeId: 'lelabo_santal33',
      sprayedAt: at(1, 7, 50),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.collarboneL: 1, BodyPart.collarboneR: 1},
      tags: const ['차분함', '출근·업무', '회사·학교'],
    ),
    SprayLog(
      id: 'demo-4',
      perfumeId: 'tf_lost_cherry',
      sprayedAt: at(2, 18, 40),
      occasion: Occasion.beforeDate,
      points: const {BodyPart.neckL: 1, BodyPart.wristR: 1, BodyPart.clothes: 1},
      tags: const ['설레임', '친구들 모임', '레스토랑'],
      memo: '저녁 모임에서 향수 이름 물어봄!',
    ),
    SprayLog(
      id: 'demo-5',
      perfumeId: 'jm_wood_sage',
      sprayedAt: at(3, 9, 10),
      occasion: Occasion.afterShower,
      points: const {BodyPart.nape: 1, BodyPart.wristL: 1, BodyPart.wristR: 1, BodyPart.mist: 1},
      tags: const ['상쾌함', '동아리', '공원'],
    ),
    SprayLog(
      id: 'demo-6',
      perfumeId: 'creed_aventus',
      sprayedAt: at(4, 7, 35),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.neckR: 2, BodyPart.elbowL: 1},
      tags: const ['자신감', '출근·업무'],
    ),
    SprayLog(
      id: 'demo-7',
      perfumeId: 'mfk_br540_extrait',
      sprayedAt: at(5, 19, 20),
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 1, BodyPart.earR: 1},
      tags: const ['행복함', '기념일', '전시회'],
      memo: '한 번만 뿌려도 잔향이 오래감',
    ),
  ];
}

/// 기록 탭 다이어리 예시 4건(사진·해시태그·한 줄 메모 포함). 마지막 건은 장소 태그가 없어 '내 방' 배경이 됩니다.
List<SprayLog> diarySampleLogs(DateTime now) {
  final at = _daysBefore(now);
  return [
    SprayLog(
      id: 'diary-sample-1',
      perfumeId: 'dior_miss_dior_parfum',
      sprayedAt: at(3, 14, 20),
      occasion: Occasion.beforeDate,
      points: const {BodyPart.neckL: 1, BodyPart.wristL: 1, BodyPart.wristR: 1},
      tags: const ['설레임', '데이트', '카페'],
      memo: '라떼 하트처럼 몽글몽글했던 데이트 ♡',
      photoAsset: 'assets/diary/cafe_latte.jpg',
    ),
    SprayLog(
      id: 'diary-sample-2',
      perfumeId: 'jm_wood_sage',
      sprayedAt: at(5, 10, 30),
      occasion: Occasion.goingOut,
      points: const {BodyPart.collarboneL: 1, BodyPart.collarboneR: 1},
      tags: const ['상쾌함', '혼자 시간', '공원'],
      memo: '낙엽 밟으며 걷기, 우디 향 딱 좋아',
      photoAsset: 'assets/diary/park_autumn.jpg',
    ),
    SprayLog(
      id: 'diary-sample-3',
      perfumeId: 'byredo_gypsy_water',
      sprayedAt: at(7, 17, 40),
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 1, BodyPart.neckR: 1, BodyPart.mist: 1},
      tags: const ['힐링', '여행', '바다'],
      memo: '노을 보며 한 번 더, 바닷바람 찰떡',
      photoAsset: 'assets/diary/sea_sunset.jpg',
    ),
    SprayLog(
      id: 'diary-sample-4',
      perfumeId: 'mm_lazy_sunday',
      sprayedAt: at(1, 22, 40),
      occasion: Occasion.bedtime,
      points: const {BodyPart.chest: 1, BodyPart.wristR: 1},
      tags: const ['차분함', '혼자 시간'],
      memo: '담요 속 책 한 권, 포근한 머스크',
      photoAsset: 'assets/diary/room_book.jpg',
    ),
  ];
}

const diarySamplesSeededKey = 'diary_samples_seeded_v1';
const diaryTwoMonthSeededKey = 'diary_samples_two_month_v1';

/// 두 달치(약 9주, 주차별 2건) 확장 예시 다이어리 14건(기본 4건과 합쳐 총 18건).
List<SprayLog> twoMonthExtraSampleLogs(DateTime now) {
  final at = _daysBefore(now);
  return [
    // 2주 전 (2건)
    SprayLog(
      id: 'diary-2m-01',
      perfumeId: 'byredo_blanche',
      sprayedAt: at(10, 8, 30),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.neckL: 1, BodyPart.wristR: 1},
      tags: const ['상쾌함', '출근', '회사·학교'],
      memo: '깨끗한 비누 향으로 월요일 시작',
      photoAsset: 'assets/diary/room_book.jpg',
    ),
    SprayLog(
      id: 'diary-2m-02',
      perfumeId: 'tf_lost_cherry',
      sprayedAt: at(13, 19, 15),
      occasion: Occasion.beforeDate,
      points: const {BodyPart.collarboneL: 1, BodyPart.earR: 1},
      tags: const ['설레임', '데이트', '레스토랑'],
      memo: '촛불 아래 달콤 쌉싸름한 체리 무드',
      photoAsset: 'assets/diary/cafe_latte.jpg',
    ),
    // 3주 전 (2건)
    SprayLog(
      id: 'diary-2m-03',
      perfumeId: 'jm_pear_freesia',
      sprayedAt: at(17, 13, 10),
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 1, BodyPart.neckR: 1},
      tags: const ['행복함', '친구들 모임', '카페'],
      memo: '햇살 창가에서 프리지아 향기 솔솔',
      photoAsset: 'assets/diary/cafe_latte.jpg',
    ),
    SprayLog(
      id: 'diary-2m-04',
      perfumeId: 'diptyque_philosykos',
      sprayedAt: at(20, 15, 25),
      occasion: Occasion.goingOut,
      points: const {BodyPart.collarboneL: 1, BodyPart.wristR: 1},
      tags: const ['힐링', '혼자 시간', '전시회'],
      memo: '고요한 미술관과 무화과 잎 향기',
      photoAsset: 'assets/diary/park_autumn.jpg',
    ),
    // 4주 전 (2건)
    SprayLog(
      id: 'diary-2m-05',
      perfumeId: 'lelabo_santal33',
      sprayedAt: at(24, 9, 5),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.chest: 1, BodyPart.wristL: 1},
      tags: const ['자신감', '출근', '회사·학교'],
      memo: '중요한 발표 날, 차분한 샌달우드',
    ),
    SprayLog(
      id: 'diary-2m-06',
      perfumeId: 'ysl_libre_edp',
      sprayedAt: at(27, 18, 40),
      occasion: Occasion.goingOut,
      points: const {BodyPart.neckL: 1, BodyPart.neckR: 1},
      tags: const ['설레임', '친구들 모임', '레스토랑'],
      memo: '금요일 저녁 라벤더 바닐라 잔향',
      photoAsset: 'assets/diary/sea_sunset.jpg',
    ),
    // 5주 전 (2건 — 이전 달!)
    SprayLog(
      id: 'diary-2m-07',
      perfumeId: 'mfk_br540_extrait',
      sprayedAt: at(32, 16, 0),
      occasion: Occasion.beforeDate,
      points: const {BodyPart.wristL: 1, BodyPart.earL: 1},
      tags: const ['행복함', '데이트', '전시회'],
      memo: '한 번만 뿌려도 몽환적인 앰버 잔향',
      photoAsset: 'assets/diary/room_book.jpg',
    ),
    SprayLog(
      id: 'diary-2m-08',
      perfumeId: 'creed_aventus',
      sprayedAt: at(35, 11, 20),
      occasion: Occasion.goingOut,
      points: const {BodyPart.collarboneR: 1, BodyPart.wristR: 1},
      tags: const ['상쾌함', '가족 모임', '공원'],
      memo: '주말 산책길에 톡 쏘는 파인애플',
      photoAsset: 'assets/diary/park_autumn.jpg',
    ),
    // 6주 전 (2건)
    SprayLog(
      id: 'diary-2m-09',
      perfumeId: 'tf_oud_wood',
      sprayedAt: at(39, 21, 30),
      occasion: Occasion.bedtime,
      points: const {BodyPart.chest: 1, BodyPart.wristL: 1},
      tags: const ['차분함', '혼자 시간', '침실'],
      memo: '선선한 밤 공기엔 깊은 우드 향',
      photoAsset: 'assets/diary/room_book.jpg',
    ),
    SprayLog(
      id: 'diary-2m-10',
      perfumeId: 'adp_colonia',
      sprayedAt: at(42, 14, 15),
      occasion: Occasion.goingOut,
      points: const {BodyPart.neckL: 1, BodyPart.collarboneR: 1, BodyPart.mist: 1},
      tags: const ['힐링', '여행', '바다'],
      memo: '바닷바람과 시트러스가 완벽한 조합',
      photoAsset: 'assets/diary/sea_sunset.jpg',
    ),
    // 7주 전 (2건)
    SprayLog(
      id: 'diary-2m-11',
      perfumeId: 'dior_miss_dior_parfum',
      sprayedAt: at(47, 13, 50),
      occasion: Occasion.beforeDate,
      points: const {BodyPart.neckR: 1, BodyPart.wristL: 1},
      tags: const ['설레임', '데이트', '카페'],
      memo: '달콤한 딸기 꽃향기 가득한 오후',
      photoAsset: 'assets/diary/cafe_latte.jpg',
    ),
    SprayLog(
      id: 'diary-2m-12',
      perfumeId: 'chanel_bleu_edp',
      sprayedAt: at(50, 17, 10),
      occasion: Occasion.goingOut,
      points: const {BodyPart.collarboneL: 1, BodyPart.collarboneR: 1},
      tags: const ['자신감', '동아리', '야구장'],
      memo: '저녁 직관! 시원한 우디 시트러스',
    ),
    // 8주 전 (2건 — 두 달 전!)
    SprayLog(
      id: 'diary-2m-13',
      perfumeId: 'jm_wood_sage',
      sprayedAt: at(55, 10, 40),
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
      tags: const ['상쾌함', '혼자 시간', '공원'],
      memo: '바람 좋은 아침, 가볍게 산책하며',
      photoAsset: 'assets/diary/park_autumn.jpg',
    ),
    SprayLog(
      id: 'diary-2m-14',
      perfumeId: 'mm_lazy_sunday',
      sprayedAt: at(58, 22, 10),
      occasion: Occasion.afterShower,
      points: const {BodyPart.chest: 1, BodyPart.nape: 1},
      tags: const ['힐링', '혼자 시간', '침실'],
      memo: '샤워 후 뽀송한 린넨 머스크 향기',
      photoAsset: 'assets/diary/room_book.jpg',
    ),
  ];
}

/// 앱을 처음 열 때 한 번만 예시 다이어리 4건을 저장소에 넣습니다(main에서 호출).
Future<void> seedDiarySamplesOnce(SharedPreferences prefs, {DateTime? now, DiaryStore? store}) =>
    _seedSamplesOnce(
      prefs,
      diarySamplesSeededKey,
      diarySampleLogs(now ?? DateTime.now()),
      store: store,
    );

/// 주차·월별 넘김을 바로 체험할 수 있도록 두 달치(주차별 2건) 샘플을 한 번만 추가합니다.
Future<void> seedTwoMonthDiarySamplesOnce(
  SharedPreferences prefs, {
  DateTime? now,
  DiaryStore? store,
}) => _seedSamplesOnce(
  prefs,
  diaryTwoMonthSeededKey,
  twoMonthExtraSampleLogs(now ?? DateTime.now()),
  store: store,
);

Future<void> _seedSamplesOnce(
  SharedPreferences prefs,
  String flagKey,
  List<SprayLog> samples, {
  DiaryStore? store,
}) async {
  if (prefs.getBool(flagKey) ?? false) return;
  // SQLite 저장소를 쓰는 기기에서는 저장소에 넣습니다(완료 표시만 shared_preferences).
  if (store != null && store is! PrefsDiaryStore) {
    final existing = store.readLogs();
    final ids = {for (final l in existing) l.id};
    store.writeLogs(
      sortLogsNewestFirst([
        ...existing,
        for (final l in samples)
          if (!ids.contains(l.id)) l,
      ]),
    );
    await store.flush();
    await prefs.setBool(flagKey, true);
    return;
  }
  final existing = <Object?>[];
  final raw = prefs.getString(PrefsDiaryStore.logsKey);
  if (raw != null) {
    try {
      existing.addAll(jsonDecode(raw) as List);
    } catch (_) {
      // 저장본을 읽지 못하면 예시를 넣지 않습니다. 덮어쓰면 사용자 기록이 사라질 수 있어요.
      return;
    }
  }
  final ids = {
    for (final e in existing)
      if (e is Map) e['id'],
  };
  final add = [
    for (final l in samples)
      if (!ids.contains(l.id)) l.toJson(),
  ];
  await prefs.setString(PrefsDiaryStore.logsKey, jsonEncode([...existing, ...add]));
  await prefs.setBool(flagKey, true);
}
