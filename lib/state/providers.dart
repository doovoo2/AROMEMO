import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/auth/auth_backend.dart';
import '../core/auth/firebase_auth_backend.dart';
import '../core/billing/billing_cache.dart';
import '../core/billing/billing_service.dart';
import '../core/i18n.dart';
import '../core/photo_picker.dart';
import '../core/theme/app_palette.dart';
import '../data/auth_user.dart';
import '../data/avatar.dart';
import '../data/bottle_supply.dart';
import '../data/layering_combo.dart';
import '../data/models.dart';
import '../data/pro_membership.dart';
import '../data/remote_catalog_repository.dart';
import '../data/sample_catalog.dart';
import '../data/store/diary_store.dart';

export '../data/store/diary_store.dart'
    show DiaryStore, PrefsDiaryStore, corruptBackupKey, decodeStoredList;

part 'billing_controller.dart';

/// main()에서 실제 인스턴스로 override 합니다.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('override sharedPreferencesProvider in main()'),
);

/// 다이어리 데이터 저장소. 기본은 shared_preferences 방식이고,
/// 기기에서는 main()이 SQLite 저장소(`DriftDiaryStore`)로 override 합니다.
final diaryStoreProvider = Provider<DiaryStore>(
  (ref) => PrefsDiaryStore(ref.watch(sharedPreferencesProvider)),
);

/// 샘플 기록 버튼을 보일지. 스토어에 올리는 앱에는 보이지 않습니다.
const showSampleTools = !kReleaseMode || kIsWeb;

/// 분사 기록(최신순). 읽고 쓰기는 [diaryStoreProvider]가 맡습니다
/// (기기: SQLite + 사진 파일, 웹·테스트: shared_preferences).
class LogsController extends Notifier<List<SprayLog>> {
  static const storageKey = PrefsDiaryStore.logsKey;
  static const photoKeyPrefix = PrefsDiaryStore.photoKeyPrefix;

  static String photoKeyFor(String logId) => PrefsDiaryStore.photoKeyFor(logId);

  @override
  List<SprayLog> build() => sortLogsNewestFirst(ref.watch(diaryStoreProvider).readLogs());

  void add(SprayLog log) => _save([log, ...state]);

  void remove(String id) => _save(state.where((l) => l.id != id));

  /// 번호가 같은 기록을 [log]로 바꿉니다. 그 사이 지운 기록이면 되살리지 않습니다.
  void update(SprayLog log) {
    if (state.every((l) => l.id != log.id)) return;
    _save([for (final l in state) l.id == log.id ? log : l]);
  }

  void clear() => _save(const []);

  /// 아바타가 남아 있지 않은 기록을 [avatar] 모습으로 굳힙니다(아바타를 바꾸기 직전에 부름).
  void keepAvatar(Avatar avatar) {
    if (state.every((l) => l.avatar != null)) return;
    _save([for (final l in state) l.withAvatar(avatar)]);
  }

  /// 화면 확인용 샘플 기록. 실제 일기에 섞이지 않게 [showSampleTools]일 때만 버튼을 보입니다.
  void addDemoData() {
    final now = DateTime.now();
    DateTime at(int daysAgo, int hour, int minute) =>
        DateTime(now.year, now.month, now.day - daysAgo, hour, minute);
    final demo = <SprayLog>[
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
    _save([
      ...demo,
      ...diarySampleLogs(now),
      ...state.where((l) => !l.id.startsWith('demo-') && !l.id.startsWith('diary-sample-')),
    ]);
  }

  void _save(Iterable<SprayLog> logs) {
    final next = sortLogsNewestFirst(logs);
    state = next;
    ref.read(diaryStoreProvider).writeLogs(next);
  }
}

final logsProvider = NotifierProvider<LogsController, List<SprayLog>>(LogsController.new);

/// 기록 탭 다이어리 예시 4건(사진·해시태그·한 줄 메모 포함). 마지막 건은 장소 태그가 없어 '내 방' 배경이 됩니다.
List<SprayLog> diarySampleLogs(DateTime now) {
  DateTime at(int daysAgo, int hour, int minute) =>
      DateTime(now.year, now.month, now.day - daysAgo, hour, minute);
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
  DateTime at(int daysAgo, int hour, int minute) =>
      DateTime(now.year, now.month, now.day - daysAgo, hour, minute);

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
  final raw = prefs.getString(LogsController.storageKey);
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
  await prefs.setString(LogsController.storageKey, jsonEncode([...existing, ...add]));
  await prefs.setBool(flagKey, true);
}

/// 사용자가 직접 등록한 향수(검색되지 않는 레어 향수 등).
class CustomPerfumesController extends Notifier<List<Perfume>> {
  bool get archived => false;

  String get storageKey =>
      archived ? PrefsDiaryStore.archivedPerfumesKey : PrefsDiaryStore.customPerfumesKey;

  @override
  List<Perfume> build() => ref.watch(diaryStoreProvider).readPerfumes(archived: archived);

  void add(Perfume perfume) => _save([
    for (final p in state)
      if (p.id != perfume.id) p,
    perfume,
  ]);

  void remove(String id) => _save([
    for (final p in state)
      if (p.id != id) p,
  ]);

  void _save(List<Perfume> perfumes) {
    state = perfumes;
    ref.read(diaryStoreProvider).writePerfumes(perfumes, archived: archived);
  }
}

final customPerfumesProvider = NotifierProvider<CustomPerfumesController, List<Perfume>>(
  CustomPerfumesController.new,
);

/// 내 레이어링 조합(최근에 저장한 것이 앞). 백업에 함께 담깁니다.
class LayeringCombosController extends Notifier<List<LayeringCombo>> {
  static const storageKey = PrefsDiaryStore.combosKey;

  @override
  List<LayeringCombo> build() => ref.watch(diaryStoreProvider).readCombos();

  /// 이 구성을 저장할 자리가 있는지. 이미 있는 구성은 바꾸기만 하므로 가득 차도 됩니다.
  bool canSave(List<String> perfumeIds) =>
      state.length < LayeringCombo.maxCount || state.any((c) => c.samePerfumes(perfumeIds));

  /// 같은 향수 구성이 이미 있으면 그 조합을 새 이름·부위로 바꿔 맨 앞으로 옮깁니다.
  /// 저장한(또는 바뀐) 조합을 돌려줍니다. 가득 찼으면 있던 조합을 지우지 않고 null.
  LayeringCombo? save({
    required List<String> perfumeIds,
    required String name,
    Map<String, Map<BodyPart, int>> points = const {},
    DateTime? now,
  }) {
    if (!canSave(perfumeIds)) return null;
    final existing = [
      for (final c in state)
        if (c.samePerfumes(perfumeIds)) c,
    ];
    final trimmed = name.trim();
    final at = now ?? DateTime.now();
    // 같은 순간에 두 번 저장해도(시계 해상도가 거친 기기 포함) ID가 겹쳐 앞 조합을 덮지 않게.
    var stamp = at.microsecondsSinceEpoch;
    while (state.any((c) => c.id == 'combo-$stamp')) {
      stamp++;
    }
    final combo = existing.isNotEmpty
        ? existing.first.copyWith(name: trimmed, points: points)
        : LayeringCombo(
            id: 'combo-$stamp',
            name: trimmed,
            perfumeIds: List.of(perfumeIds),
            points: points,
            createdAt: at,
          );
    _save([
      combo,
      for (final c in state)
        if (c.id != combo.id) c,
    ]);
    return combo;
  }

  void rename(String id, String name) =>
      _save([for (final c in state) c.id == id ? c.copyWith(name: name.trim()) : c]);

  void remove(String id) => _save([
    for (final c in state)
      if (c.id != id) c,
  ]);

  /// 방금 지운 [combo]를 지우기 전 자리([index])에 다시 넣습니다. 그사이 같은 구성을 다시 저장했거나
  /// 자리가 찼으면 아무것도 바꾸지 않고 false.
  bool restore(LayeringCombo combo, int index) {
    if (state.length >= LayeringCombo.maxCount ||
        state.any((c) => c.id == combo.id || c.samePerfumes(combo.perfumeIds))) {
      return false;
    }
    _save([...state]..insert(index.clamp(0, state.length), combo));
    return true;
  }

  void _save(List<LayeringCombo> combos) {
    state = combos;
    ref.read(diaryStoreProvider).writeCombos(combos);
  }
}

final layeringCombosProvider = NotifierProvider<LayeringCombosController, List<LayeringCombo>>(
  LayeringCombosController.new,
);

/// 목록에서 지웠지만 기록이 남아 있는 직접 등록 향수. 기록에 이름·병이 계속 보이도록 보관합니다.
class ArchivedPerfumesController extends CustomPerfumesController {
  @override
  bool get archived => true;
}

final archivedPerfumesProvider = NotifierProvider<ArchivedPerfumesController, List<Perfume>>(
  ArchivedPerfumesController.new,
);

/// 직접 등록 향수 지우기: 그 향수로 남긴 기록이나 저장된 레이어링 조합이 있으면 보관함으로 옮기고,
/// 없으면 완전히 지웁니다. 보관했으면 true. [read]에는 `ref.read`(위젯) 또는 `container.read`(테스트)를 넘깁니다.
bool deleteCustomPerfume(T Function<T>(ProviderListenable<T> provider) read, Perfume perfume) {
  final hasLogs = read(logsProvider).any((l) => l.allPerfumeIds.contains(perfume.id));
  final hasCombos = read(layeringCombosProvider).any((c) => c.perfumeIds.contains(perfume.id));
  final keepArchived = hasLogs || hasCombos;
  read(collectionProvider.notifier).remove(perfume.id);
  // 보관함에 먼저 넣고 목록에서 나중에 지웁니다. 그 사이 앱이 꺼져도 지난 기록이 이름을 잃지 않습니다.
  if (keepArchived) read(archivedPerfumesProvider.notifier).add(perfume);
  read(customPerfumesProvider.notifier).remove(perfume.id);
  if (!keepArchived) {
    // 완전히 지울 때는 찍어 둔 병 사진과 병 설정도 남기지 않습니다(백업에도 들어가지 않게).
    if (read(perfumePhotosProvider).containsKey(perfume.id)) {
      read(perfumePhotosProvider.notifier).set(perfume.id, null);
    }
    read(bottleSettingsProvider.notifier).remove(perfume.id);
  }
  return keepArchived;
}

/// 앱에서 고를 수 있는 전체 향수 = 샘플 카탈로그 + 직접 등록한 향수.
final catalogProvider = Provider<List<Perfume>>(
  (ref) => [...sampleCatalog, ...ref.watch(customPerfumesProvider)],
);

/// 기록 표시용 조회표: 고를 수 있는 향수 + 보관한 향수.
final catalogByIdProvider = Provider<Map<String, Perfume>>(
  (ref) => {
    for (final p in ref.watch(archivedPerfumesProvider)) p.id: p,
    for (final p in ref.watch(catalogProvider)) p.id: p,
  },
);

/// 내 컬렉션(보유 향수 id).
class CollectionController extends Notifier<Set<String>> {
  static const defaults = [
    'mfk_br540_extrait',
    'dior_miss_dior_parfum',
    'byredo_blanche',
    'creed_aventus',
    'tf_oud_wood',
  ];

  /// PRO가 끝나 컬렉션에서 풀린 향수(담은 순서). 다시 PRO가 되면 돌려놓습니다.
  static const releasedKey = 'collection_released_v1';

  static List<String> releasedOf(SharedPreferences prefs) =>
      {...?prefs.getStringList(releasedKey)?.map(currentPerfumeId)}.toList();

  /// 업데이트로 목록에서 빠져 지금은 고를 수 없는 향수(담은 순서).
  ///
  /// 화면에 보이지 않아 뺄 수도 없으므로 무료 한도에 세지 않습니다. 저장본과 백업에는 그대로 두어,
  /// 다시 목록에 들어오면 컬렉션에 보입니다.
  Set<String> _unlisted = const {};

  @override
  Set<String> build() {
    final saved = ref.watch(diaryStoreProvider).readCollection() ?? defaults.toSet();
    final (:listed, :unlisted) = _split(saved);
    _unlisted = unlisted;
    return listed;
  }

  /// 지금 고를 수 있는 향수(앱 목록 + 직접 등록)와 아닌 것으로 나눕니다.
  ({Set<String> listed, Set<String> unlisted}) _split(Iterable<String> ids) {
    final known = {
      for (final p in sampleCatalog) p.id,
      for (final p in ref.read(diaryStoreProvider).readPerfumes(archived: false)) p.id,
    };
    return (
      listed: {
        for (final id in ids)
          if (known.contains(id)) id,
      },
      unlisted: {
        for (final id in ids)
          if (!known.contains(id)) id,
      },
    );
  }

  /// PRO가 끝난 것이 확인되면 가장 최근에 담은 [kFreeCollectionLimit]개만 남깁니다(12-17 확정).
  ///
  /// 풀린 향수의 기록·사진·병 설정은 그대로입니다. 로그인 전환이나 결제 오류로 잠깐 무료가 된 사용자가
  /// 컬렉션을 잃지 않도록, 풀린 목록을 따로 두었다가 PRO로 돌아오면 되돌립니다.
  void applyLimit(ProState pro) {
    // 일기 저장소를 열지 못한 날의 컬렉션은 다음 실행에서 버려집니다. 여기에 되돌리면 풀린 목록만 잃습니다.
    if (ref.read(diaryStoreProvider).isFallback) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final released = releasedOf(prefs);
    if (pro.isPro) {
      ref.read(releasedNoticeProvider.notifier).close();
      if (released.isEmpty) return;
      final back = [
        for (final id in released)
          if (!state.contains(id) && !_unlisted.contains(id)) id,
      ];
      if (back.isNotEmpty) {
        final (:listed, :unlisted) = _split(back);
        _unlisted = {...unlisted, ..._unlisted};
        _save({...listed, ...state});
      }
      unawaited(_forgetReleased(prefs));
    } else if (pro.isConfirmedFree) {
      unawaited(_release(prefs));
    }
  }

  bool _releasing = false;

  Future<void> _release(SharedPreferences prefs) async {
    if (_releasing || state.length <= kFreeCollectionLimit) return;
    _releasing = true;
    try {
      final cut = state.take(state.length - kFreeCollectionLimit).toSet();
      // 풀린 목록을 먼저 저장합니다. 저장하지 못하면 컬렉션도 그대로 둡니다.
      if (!await prefs.setStringList(releasedKey, {...releasedOf(prefs), ...cut}.toList())) return;
      if (!ref.mounted || !ref.read(proProvider).isConfirmedFree) return;
      _save(state.difference(cut));
      ref.read(releasedNoticeProvider.notifier).show(cut.length);
    } finally {
      _releasing = false;
    }
  }

  /// 되돌린 컬렉션이 저장된 뒤에만 풀린 목록을 지웁니다(그사이 앱이 꺼져도 잃지 않게).
  Future<void> _forgetReleased(SharedPreferences prefs) async {
    final store = ref.read(diaryStoreProvider);
    await store.flush();
    if (!ref.mounted || store.lastWriteError != null || !ref.read(proProvider).isPro) return;
    // 다른 변경이 뒤에 줄을 섰으면 아직 저장 전입니다. 목록을 남겨 두면 다음에 다시 확인합니다.
    if (store.hasUnsavedWrites) return;
    await prefs.remove(releasedKey);
  }

  /// 새로 설치한 앱은 빈 컬렉션으로 시작합니다. 예시 향수 [defaults]로 무료 5칸이 이미 차 있으면
  /// 첫 향수부터 담을 수 없습니다. 예전부터 쓰던 기기(기록이나 저장된 컬렉션이 있음)는 건드리지 않습니다.
  static void startEmpty(DiaryStore store) {
    if (store.isFallback || store.readCollection() != null || store.readLogs().isNotEmpty) return;
    store.writeCollection(const {});
  }

  /// 추가되면 true, 빠지면 false.
  bool toggle(String id) {
    if (state.contains(id)) {
      remove(id); // 풀린 목록에서도 지워, 직접 뺀 향수가 PRO로 돌아올 때 되살아나지 않게 합니다.
      return false;
    }
    add(id);
    return true;
  }

  void add(String id) {
    if (state.contains(id)) return;
    _save({...state, id});
  }

  /// 방금 뺀 향수를 원래 순서로 돌려놓습니다(담은 순서는 PRO가 끝날 때 남길 향수를 정함).
  void putBack(String id, int index) {
    if (state.contains(id)) return;
    _save((state.toList()..insert(index.clamp(0, state.length), id)).toSet());
  }

  void remove(String id) {
    final prefs = ref.read(sharedPreferencesProvider);
    final released = releasedOf(prefs);
    if (released.contains(id)) {
      unawaited(
        prefs.setStringList(releasedKey, [
          for (final other in released)
            if (other != id) other,
        ]),
      );
    }
    if (!state.contains(id)) return;
    _save({...state}..remove(id));
  }

  void _save(Set<String> ids) {
    state = ids;
    if (_unlisted.any(ids.contains)) _unlisted = _unlisted.difference(ids);
    ref.read(diaryStoreProvider).writeCollection({..._unlisted, ...ids});
  }
}

/// 앱 화면이 떠 있는 동안 컬렉션을 무료 한도에 맞춥니다. 앱을 켰을 때, PRO 상태가 바뀔 때,
/// 백업을 불러와 컬렉션이 바뀔 때 확인합니다.
final collectionLimitProvider = Provider<void>((ref) {
  void check() => Future.microtask(() {
    if (ref.mounted) ref.read(collectionProvider.notifier).applyLimit(ref.read(proProvider));
  });
  ref.listen(proProvider, (_, _) => check());
  ref.listen(collectionProvider, (_, _) => check());
  check();
});

/// PRO가 끝나 컬렉션에서 풀린 향수 수. 사용자가 안내를 닫을 때까지(앱을 다시 켜도) 남습니다.
class ReleasedNoticeController extends Notifier<int> {
  static const _key = 'collection_released_notice_v1';

  @override
  int build() => ref.read(sharedPreferencesProvider).getInt(_key) ?? 0;

  void show(int count) {
    state = count;
    unawaited(ref.read(sharedPreferencesProvider).setInt(_key, count));
  }

  void close() {
    if (state == 0) return;
    state = 0;
    unawaited(ref.read(sharedPreferencesProvider).remove(_key));
  }
}

final releasedNoticeProvider = NotifierProvider<ReleasedNoticeController, int>(
  ReleasedNoticeController.new,
);

final collectionProvider = NotifierProvider<CollectionController, Set<String>>(
  CollectionController.new,
);

/// 향수별 병 설정(용량·시작 잔량). 설정하지 않은 향수는 100ml 새 병으로 봅니다.
class BottleSettingsController extends Notifier<Map<String, BottleSetting>> {
  @override
  Map<String, BottleSetting> build() => ref.watch(diaryStoreProvider).readBottleSettings();

  BottleSetting of(String perfumeId) => state[perfumeId] ?? const BottleSetting();

  void set(String perfumeId, BottleSetting setting) {
    final next = {...state, perfumeId: setting};
    state = next;
    ref.read(diaryStoreProvider).writeBottleSettings(next);
  }

  void remove(String perfumeId) {
    if (!state.containsKey(perfumeId)) return;
    final next = {...state}..remove(perfumeId);
    state = next;
    ref.read(diaryStoreProvider).writeBottleSettings(next);
  }
}

final bottleSettingsProvider =
    NotifierProvider<BottleSettingsController, Map<String, BottleSetting>>(
      BottleSettingsController.new,
    );

/// 향수 한 병의 남은 횟수와 소진 예상(해당 향수 병 설정·기록이 바뀌면 다시 셉니다).
final bottleSupplyProvider = Provider.autoDispose.family<BottleSupply, String>((ref, perfumeId) {
  final setting = ref.watch(
    bottleSettingsProvider.select((m) => m[perfumeId] ?? const BottleSetting()),
  );
  return bottleSupplyFor(perfumeId, ref.watch(logsProvider), setting, DateTime.now());
});

/// 나만의 아바타. null이면 아직 만들지 않은 상태(기본 아바타로 표시).
class AvatarController extends Notifier<Avatar?> {
  static const _key = 'avatar_v1';

  @override
  Avatar? build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(_key);
    if (raw == null) return null;
    try {
      return Avatar.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  void save(Avatar avatar) {
    // 다이어리의 지난 기록은 그때 모습으로 남깁니다.
    final previous = state;
    if (previous != null && previous != avatar) {
      ref.read(logsProvider.notifier).keepAvatar(previous);
    }
    state = avatar;
    ref.read(sharedPreferencesProvider).setString(_key, jsonEncode(avatar.toJson()));
  }
}

final avatarProvider = NotifierProvider<AvatarController, Avatar?>(AvatarController.new);

/// 글래스 품질: 표준·최소. 기본은 표준입니다.
/// '최고'는 폰이 뜨거워지고 끊겨서 없앴습니다(12-17). 예전에 '최고'로 저장한 값도 표준으로 읽습니다.
/// 패키지에 맡기면(null) 시트와 하단 바를 항상 '최고'로 그려 폰에서 끊겼습니다(2026-12-12 실제 폰 확인).
class GlassQualityController extends Notifier<GlassQuality> {
  static const storageKey = 'glass_quality';

  @override
  GlassQuality build() {
    final name = ref.watch(sharedPreferencesProvider).getString(storageKey);
    return name == GlassQuality.minimal.name ? GlassQuality.minimal : GlassQuality.standard;
  }

  void select(GlassQuality quality) {
    state = quality;
    ref.read(sharedPreferencesProvider).setString(storageKey, quality.name);
  }
}

final glassQualityProvider = NotifierProvider<GlassQualityController, GlassQuality>(
  GlassQualityController.new,
);

/// 앱 컬러 프리셋(플로럴·시트러스·우디·머스크). 기본은 플로럴.
class AppPresetController extends Notifier<AppPreset> {
  static const _key = 'app_preset_v1';

  @override
  AppPreset build() => AppPreset.fromName(ref.watch(sharedPreferencesProvider).getString(_key));

  void select(AppPreset preset) {
    state = preset;
    ref.read(sharedPreferencesProvider).setString(_key, preset.name);
  }
}

final appPresetProvider = NotifierProvider<AppPresetController, AppPreset>(AppPresetController.new);

/// 앱 표시 언어(한국어/English). 고른 적이 없으면 기기 언어를 따릅니다.
class AppLangController extends Notifier<AppLang> {
  static const storageKey = 'app_lang_v1';

  @override
  AppLang build() =>
      AppLang.fromName(ref.watch(sharedPreferencesProvider).getString(storageKey)) ??
      AppLang.deviceDefault;

  void select(AppLang lang) {
    state = lang;
    ref.read(sharedPreferencesProvider).setString(storageKey, lang.name);
  }
}

final appLangProvider = NotifierProvider<AppLangController, AppLang>(AppLangController.new);

/// 향수마다 사용자가 직접 찍거나 고른 '내 병 사진'(향수 id → base64).
/// 브랜드 제품 사진은 저작권이 있어 앱에 넣지 않고, 내가 가진 병을 찍어 붙이게 합니다.
class PerfumePhotosController extends Notifier<Map<String, String>> {
  static const storageKey = PrefsDiaryStore.perfumePhotosKey;

  @override
  Map<String, String> build() => ref.watch(diaryStoreProvider).readPerfumePhotos();

  /// [base64]가 null이면 사진을 지우고 병 일러스트로 되돌립니다.
  void set(String perfumeId, String? base64) {
    final next = {...state}..remove(perfumeId);
    if (base64 != null && base64.isNotEmpty) next[perfumeId] = base64;
    state = next;
    ref.read(diaryStoreProvider).writePerfumePhotos(next);
  }
}

final perfumePhotosProvider = NotifierProvider<PerfumePhotosController, Map<String, String>>(
  PerfumePhotosController.new,
);

/// 향수 한 병의 사진 바이트(없거나 깨졌으면 null). 같은 바이트를 다시 써서 이미지 캐시가 맞습니다.
final perfumePhotoBytesProvider = Provider.family<Uint8List?, String>(
  (ref, perfumeId) =>
      decodePhotoBase64(ref.watch(perfumePhotosProvider.select((photos) => photos[perfumeId]))),
);

final _firebaseBackendProvider = FutureProvider<AuthBackend>((_) => FirebaseAuthBackend.connect());

/// 인증 연결(Firebase·소셜 SDK 초기화) 완료 여부.
/// 연결 실패(설정 없음 등)도 완료로 봅니다.
final authReadyProvider = Provider<bool>((ref) => !ref.watch(_firebaseBackendProvider).isLoading);

/// 초기화가 끝나기 전에도 첫 화면과 게스트 기능을 사용할 수 있습니다.
final authBackendProvider = Provider<AuthBackend>(
  (ref) => ref.watch(_firebaseBackendProvider).value ?? const FirebaseAuthBackend.unavailable(),
);

/// 만 14세 이상 확인 여부(기기 설정에만 저장, 일기 백업 파일에 포함하지 않음).
class Age14Controller extends Notifier<bool> {
  static const storageKey = 'age14_confirmed_v1';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(storageKey) == true;

  Future<void> confirm() async {
    if (state) return;
    state = true;
    try {
      await ref.read(sharedPreferencesProvider).setBool(storageKey, true);
    } catch (_) {
      // 설정 저장에 실패해도 현재 세션의 확인 상태는 유지합니다.
    }
  }
}

final age14ConfirmedProvider = NotifierProvider<Age14Controller, bool>(Age14Controller.new);

/// 나이 확인 창에서 만 14세 미만이라고 답한 기기인지(기기 설정에만 저장, 백업에 포함하지 않음).
/// 이 기기에는 맞춤형 광고를 요청하지 않습니다.
class Under14Controller extends Notifier<bool> {
  static const storageKey = 'age14_declined_v1';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(storageKey) == true;

  Future<void> set(bool under14) async {
    if (state == under14) return;
    state = under14;
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      await (under14 ? prefs.setBool(storageKey, true) : prefs.remove(storageKey));
    } catch (_) {
      // 설정 저장에 실패해도 현재 세션의 답변은 유지합니다.
    }
  }
}

final under14Provider = NotifierProvider<Under14Controller, bool>(Under14Controller.new);

class AuthController extends Notifier<AuthState> {
  static const onboardingKey = 'onboarding_done_v1';
  static const _legacyKey = 'auth_session_v1';

  @override
  AuthState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final backend = ref.watch(authBackendProvider);
    final account = backend.current;
    final done = prefs.getBool(onboardingKey) == true;
    // 예전 세션은 복호화하지 않습니다. 저장소가 잠겨 있어도 키의 유무만 확인합니다.
    final migrate = prefs.containsKey(_legacyKey);
    if (migrate || (!done && account != null)) unawaited(_saveOnboarding(prefs));

    final subscription = backend.changes.listen(
      _accountChanged,
      onError: (Object _) => _accountChanged(null),
    );
    ref.onDispose(subscription.cancel);
    return AuthState(account: account, onboardingDone: done || migrate || account != null);
  }

  static Future<void> _saveOnboarding(SharedPreferences prefs) async {
    try {
      if (await prefs.setBool(onboardingKey, true) && prefs.containsKey(_legacyKey)) {
        await prefs.remove(_legacyKey);
      }
    } catch (_) {
      // 설정 쓰기에 실패해도 현재 세션은 유지하고 다음 실행 때 다시 이전합니다.
    }
  }

  void _accountChanged(AuthAccount? account) {
    if (account == state.account) return;
    if (account != null && !state.onboardingDone) {
      unawaited(_saveOnboarding(ref.read(sharedPreferencesProvider)));
    }
    state = AuthState(
      account: account,
      onboardingDone: state.onboardingDone || account != null,
      busyProvider: state.busyProvider,
    );
  }

  void continueAsGuest() {
    if (state.busyProvider != null || state.onboardingDone) return;
    state = const AuthState(onboardingDone: true);
    unawaited(_saveOnboarding(ref.read(sharedPreferencesProvider)));
  }

  Future<AuthOutcome> signIn(SocialProvider provider) {
    final backend = ref.read(authBackendProvider);
    if (!backend.supports(provider)) return Future.value(AuthOutcome.unavailable);
    return _run(provider, () => backend.signIn(provider));
  }

  Future<AuthOutcome> signOut() => _run(state.account?.provider, () async {
    await ref.read(authBackendProvider).signOut();
    return AuthOutcome.success;
  });

  Future<AuthOutcome> deleteAccount() {
    final backend = ref.read(authBackendProvider);
    if (state.account != backend.current) return Future.value(AuthOutcome.unavailable);
    return _run(state.account?.provider, backend.deleteAccount);
  }

  Future<AuthOutcome> _run(SocialProvider? provider, Future<AuthOutcome> Function() action) async {
    if (provider == null) return AuthOutcome.unavailable;
    if (state.busyProvider != null) return AuthOutcome.canceled;
    state = AuthState(
      account: state.account,
      onboardingDone: state.onboardingDone,
      busyProvider: provider,
    );
    try {
      return await action();
    } catch (_) {
      return AuthOutcome.unknown;
    } finally {
      if (ref.mounted) {
        state = AuthState(account: state.account, onboardingDone: state.onboardingDone);
      }
    }
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// 핵심 향수 DB·추천 로직의 백엔드 분리 & 암호화 로컬 캐시 리포지토리.
final remoteCatalogRepositoryProvider = Provider<RemoteCatalogRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return RemoteCatalogRepository(
    config: const CatalogApiConfig(),
    cache: EncryptedCatalogCache(prefs),
  );
});
