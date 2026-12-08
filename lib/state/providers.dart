import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n.dart';
import '../core/photo_picker.dart';
import '../core/secure_storage_codec.dart';
import '../core/theme/app_palette.dart';
import '../data/auth_user.dart';
import '../data/avatar.dart';
import '../data/bottle_supply.dart';
import '../data/layering_combo.dart';
import '../data/models.dart';
import '../data/pro_membership.dart';
import '../data/remote_catalog_repository.dart';
import '../data/sample_catalog.dart';

/// main()에서 실제 인스턴스로 override 합니다.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('override sharedPreferencesProvider in main()'),
);

/// 저장된 JSON 목록을 항목별로 읽습니다.
///
/// 망가진 항목만 건너뛰고 나머지는 살립니다. 하나라도 건너뛰었으면 원본 문자열을
/// `<key>_corrupt_backup`에 한 번 보관해 나중에 되살릴 수 있게 합니다.
/// 예전에는 한 항목만 망가져도 목록 전체가 비어 보였고, 다음 저장 때 빈 목록으로 덮어써
/// 기록이 모두 사라질 수 있었습니다.
List<T> decodeStoredList<T>(
  SharedPreferences prefs,
  String key,
  T Function(Map<String, dynamic> json) parse,
) {
  final raw = prefs.getString(key);
  if (raw == null) return [];
  final out = <T>[];
  var dropped = false;
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {}
  if (decoded is List) {
    for (final e in decoded) {
      try {
        out.add(parse(Map<String, dynamic>.from(e as Map)));
      } catch (_) {
        dropped = true;
      }
    }
  } else {
    dropped = true;
  }
  if (dropped) {
    final backupKey = corruptBackupKey(key);
    if (prefs.getString(backupKey) == null) prefs.setString(backupKey, raw);
  }
  return out;
}

/// 읽지 못한 저장본을 보관하는 자리.
String corruptBackupKey(String key) => '${key}_corrupt_backup';

/// 분사 기록(최신순). Phase 0은 기기 안(shared_preferences)에 JSON으로 저장하고,
/// Phase 1에서 drift(SQLite)로 옮깁니다.
class LogsController extends Notifier<List<SprayLog>> {
  static const storageKey = 'spray_logs_v1';
  static const _key = storageKey;

  /// 첨부 사진은 기록 목록 JSON과 따로, 기록마다 한 칸(`spray_photo_v1_<기록 id>`)에 저장합니다.
  /// 사진을 목록 안에 넣어 두면 기록을 하나 더하거나 지울 때마다 모든 사진(장당 수백 KB)을
  /// 다시 인코딩·전송·저장해야 해서, 사진이 쌓일수록 저장할 때 화면이 멈칫했습니다.
  static const photoKeyPrefix = 'spray_photo_v1_';

  static String photoKeyFor(String logId) => '$photoKeyPrefix$logId';

  @override
  List<SprayLog> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final logs = <SprayLog>[];
    var inlinePhotos = false;
    for (final l in decodeStoredList(prefs, _key, SprayLog.fromJson)) {
      if (l.photoBase64 != null) {
        inlinePhotos = true;
        logs.add(l);
      } else {
        logs.add(l.withPhoto(prefs.getString(photoKeyFor(l.id))));
      }
    }
    final sorted = _sorted(logs);
    // 사진이 목록 안에 들어 있던 예전 저장본은 한 번 나눠 저장합니다.
    if (inlinePhotos) _persist(prefs, sorted);
    return sorted;
  }

  void add(SprayLog log) => _save([log, ...state]);

  void remove(String id) => _save(state.where((l) => l.id != id));

  void clear() => _save(const []);

  /// 화면 확인용 샘플 기록.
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

  List<SprayLog> _sorted(Iterable<SprayLog> logs) =>
      logs.toList()..sort((a, b) => b.sprayedAt.compareTo(a.sprayedAt));

  void _save(Iterable<SprayLog> logs) {
    final prefs = ref.read(sharedPreferencesProvider);
    final next = _sorted(logs);
    final kept = {for (final l in next) l.id};
    for (final l in state) {
      if (l.photoBase64 != null && !kept.contains(l.id)) prefs.remove(photoKeyFor(l.id));
    }
    state = next;
    _persist(prefs, next);
  }

  /// 바뀐 사진만 쓰고, 목록 JSON에는 사진을 빼고 저장합니다.
  static void _persist(SharedPreferences prefs, List<SprayLog> logs) {
    for (final l in logs) {
      final photo = l.photoBase64;
      if (photo == null) continue;
      final key = photoKeyFor(l.id);
      if (prefs.getString(key) != photo) prefs.setString(key, photo);
    }
    prefs.setString(_key, jsonEncode([for (final l in logs) l.toJson()..remove('photo_base64')]));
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
  DateTime at(int daysAgo, int hour, int minute) {
    final d = now.subtract(Duration(days: daysAgo));
    return DateTime(d.year, d.month, d.day, hour, minute);
  }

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
Future<void> seedDiarySamplesOnce(SharedPreferences prefs, {DateTime? now}) =>
    _seedSamplesOnce(prefs, diarySamplesSeededKey, diarySampleLogs(now ?? DateTime.now()));

/// 주차·월별 넘김을 바로 체험할 수 있도록 두 달치(주차별 2건) 샘플을 한 번만 추가합니다.
Future<void> seedTwoMonthDiarySamplesOnce(SharedPreferences prefs, {DateTime? now}) =>
    _seedSamplesOnce(prefs, diaryTwoMonthSeededKey, twoMonthExtraSampleLogs(now ?? DateTime.now()));

Future<void> _seedSamplesOnce(
  SharedPreferences prefs,
  String flagKey,
  List<SprayLog> samples,
) async {
  if (prefs.getBool(flagKey) ?? false) return;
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
  String get storageKey => 'custom_perfumes_v1';

  @override
  List<Perfume> build() =>
      decodeStoredList(ref.watch(sharedPreferencesProvider), storageKey, Perfume.fromJson);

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
    ref
        .read(sharedPreferencesProvider)
        .setString(storageKey, jsonEncode([for (final p in perfumes) p.toJson()]));
  }
}

final customPerfumesProvider = NotifierProvider<CustomPerfumesController, List<Perfume>>(
  CustomPerfumesController.new,
);

/// 내 레이어링 조합(최근에 저장한 것이 앞). 백업에 함께 담깁니다.
class LayeringCombosController extends Notifier<List<LayeringCombo>> {
  static const storageKey = 'layering_combos_v1';

  @override
  List<LayeringCombo> build() =>
      decodeStoredList(ref.watch(sharedPreferencesProvider), storageKey, LayeringCombo.fromJson);

  /// 같은 향수 구성이 이미 있으면 그 조합을 새 이름·부위로 바꿔 맨 앞으로 옮깁니다.
  /// 저장한(또는 바뀐) 조합을 돌려줍니다.
  LayeringCombo save({
    required List<String> perfumeIds,
    required String name,
    Map<String, Map<BodyPart, int>> points = const {},
    DateTime? now,
  }) {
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
    _save(
      [
        combo,
        for (final c in state)
          if (c.id != combo.id) c,
      ].take(LayeringCombo.maxCount).toList(),
    );
    return combo;
  }

  void rename(String id, String name) =>
      _save([for (final c in state) c.id == id ? c.copyWith(name: name.trim()) : c]);

  void remove(String id) => _save([
    for (final c in state)
      if (c.id != id) c,
  ]);

  void _save(List<LayeringCombo> combos) {
    state = combos;
    ref
        .read(sharedPreferencesProvider)
        .setString(storageKey, jsonEncode([for (final c in combos) c.toJson()]));
  }
}

final layeringCombosProvider = NotifierProvider<LayeringCombosController, List<LayeringCombo>>(
  LayeringCombosController.new,
);

/// 목록에서 지웠지만 기록이 남아 있는 직접 등록 향수. 기록에 이름·병이 계속 보이도록 보관합니다.
class ArchivedPerfumesController extends CustomPerfumesController {
  @override
  String get storageKey => 'custom_perfumes_archived_v1';
}

final archivedPerfumesProvider = NotifierProvider<ArchivedPerfumesController, List<Perfume>>(
  ArchivedPerfumesController.new,
);

/// 직접 등록 향수 지우기: 그 향수로 남긴 기록이 있으면 보관함으로 옮기고, 없으면 완전히 지웁니다.
/// 보관했으면 true. [read]에는 `ref.read`(위젯) 또는 `container.read`(테스트)를 넘깁니다.
bool deleteCustomPerfume(T Function<T>(ProviderListenable<T> provider) read, Perfume perfume) {
  final hasLogs = read(logsProvider).any((l) => l.allPerfumeIds.contains(perfume.id));
  read(collectionProvider.notifier).remove(perfume.id);
  read(customPerfumesProvider.notifier).remove(perfume.id);
  if (hasLogs) read(archivedPerfumesProvider.notifier).add(perfume);
  return hasLogs;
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
  static const _key = 'collection_v1';
  static const _defaults = [
    'mfk_br540_extrait',
    'dior_miss_dior_parfum',
    'byredo_blanche',
    'creed_aventus',
    'tf_oud_wood',
  ];

  @override
  Set<String> build() =>
      (ref.watch(sharedPreferencesProvider).getStringList(_key) ?? _defaults).toSet();

  /// 추가되면 true, 빠지면 false.
  bool toggle(String id) {
    final next = {...state};
    final added = next.add(id);
    if (!added) next.remove(id);
    _save(next);
    return added;
  }

  void add(String id) {
    if (state.contains(id)) return;
    _save({...state, id});
  }

  void remove(String id) {
    if (!state.contains(id)) return;
    _save({...state}..remove(id));
  }

  void _save(Set<String> ids) {
    state = ids;
    ref.read(sharedPreferencesProvider).setStringList(_key, ids.toList());
  }
}

final collectionProvider = NotifierProvider<CollectionController, Set<String>>(
  CollectionController.new,
);

/// 향수별 병 설정(용량·시작 잔량). 설정하지 않은 향수는 100ml 새 병으로 봅니다.
class BottleSettingsController extends Notifier<Map<String, BottleSetting>> {
  static const _key = 'bottle_settings_v1';

  @override
  Map<String, BottleSetting> build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const {};
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {}
    if (decoded is! Map) return const {};
    // 망가진 향수 하나 때문에 다른 향수의 병 설정까지 잃지 않도록 하나씩 읽습니다.
    final out = <String, BottleSetting>{};
    for (final e in decoded.entries) {
      try {
        out['${e.key}'] = BottleSetting.fromJson(Map<String, dynamic>.from(e.value as Map));
      } catch (_) {}
    }
    return out;
  }

  BottleSetting of(String perfumeId) => state[perfumeId] ?? const BottleSetting();

  void set(String perfumeId, BottleSetting setting) {
    final next = {...state, perfumeId: setting};
    state = next;
    ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode({for (final e in next.entries) e.key: e.value.toJson()}));
  }
}

final bottleSettingsProvider =
    NotifierProvider<BottleSettingsController, Map<String, BottleSetting>>(
      BottleSettingsController.new,
    );

/// 향수 한 병의 남은 횟수와 소진 예상(기록이 바뀌면 다시 셉니다).
final bottleSupplyProvider = Provider.family<BottleSupply, String>((ref, perfumeId) {
  final setting = ref.watch(bottleSettingsProvider)[perfumeId] ?? const BottleSetting();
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
    state = avatar;
    ref.read(sharedPreferencesProvider).setString(_key, jsonEncode(avatar.toJson()));
  }
}

final avatarProvider = NotifierProvider<AvatarController, Avatar?>(AvatarController.new);

/// 글래스 품질. null이면 패키지가 기기에 맞춰 고릅니다.
/// Phase 0에서 보급형 기기의 프레임을 비교하려고 사용자가 바꿀 수 있게 둡니다.
class GlassQualityController extends Notifier<GlassQuality?> {
  static const _key = 'glass_quality';

  @override
  GlassQuality? build() {
    final name = ref.watch(sharedPreferencesProvider).getString(_key);
    for (final q in GlassQuality.values) {
      if (q.name == name) return q;
    }
    return null;
  }

  void select(GlassQuality? quality) {
    state = quality;
    final prefs = ref.read(sharedPreferencesProvider);
    if (quality == null) {
      prefs.remove(_key);
    } else {
      prefs.setString(_key, quality.name);
    }
  }
}

final glassQualityProvider = NotifierProvider<GlassQualityController, GlassQuality?>(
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
  static const storageKey = 'perfume_photos_v1';

  @override
  Map<String, String> build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(storageKey);
    if (raw == null) return const {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          if (e.value case final String photo when photo.isNotEmpty) e.key: photo,
      };
    } catch (_) {
      return const {};
    }
  }

  /// [base64]가 null이면 사진을 지우고 병 일러스트로 되돌립니다.
  void set(String perfumeId, String? base64) {
    final next = {...state}..remove(perfumeId);
    if (base64 != null && base64.isNotEmpty) next[perfumeId] = base64;
    state = next;
    ref.read(sharedPreferencesProvider).setString(storageKey, jsonEncode(next));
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

/// My Fragrance Diary PRO 구독·평생권 상태(로컬 암호화 저장).
class ProMembershipController extends Notifier<ProState> {
  static const storageKey = 'pro_membership_v1';

  @override
  ProState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = SecureStorageCodec.decryptString(prefs, prefs.getString(storageKey));
    if (raw == null || raw.isEmpty) return const ProState();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return ProState.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return const ProState();
  }

  void activate(ProPlan plan, {DateTime? now}) {
    final next = plan.isPaid
        ? ProState(plan: plan, activatedAt: now ?? DateTime.now())
        : const ProState();
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    final encrypted = SecureStorageCodec.encryptString(prefs, jsonEncode(next.toJson()));
    prefs.setString(storageKey, encrypted);
  }

  void resetToFree() => activate(ProPlan.free);
}

final proProvider = NotifierProvider<ProMembershipController, ProState>(
  ProMembershipController.new,
);

/// 현재 사용자가 PRO 권한을 가지고 있는지(광고 삭제 · 무제한 컬렉션 · 레이어링 · 전체 통계 해금).
final isProProvider = Provider<bool>((ref) => ref.watch(proProvider.select((s) => s.isPro)));

/// 소셜 로그인(Google · Apple · 네이버 · 카카오) 및 게스트 세션 상태(암호화 저장).
class AuthController extends Notifier<AuthState> {
  static const storageKey = 'auth_session_v1';

  @override
  AuthState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = SecureStorageCodec.decryptString(prefs, prefs.getString(storageKey));
    if (raw == null || raw.isEmpty) return const AuthState();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return AuthState.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return const AuthState();
  }

  void signInWith(
    SocialProvider provider, {
    String? displayName,
    String? email,
    bool isPreviewSession = false,
    DateTime? now,
  }) {
    final ts = now ?? DateTime.now();
    final user = AuthUser(
      uid: '${provider.code}_${ts.millisecondsSinceEpoch}',
      provider: provider,
      displayName:
          displayName ??
          switch (provider) {
            SocialProvider.google => 'Google Member',
            SocialProvider.apple => 'Apple Member',
            SocialProvider.naver => '네이버 회원',
            SocialProvider.kakao => '카카오 회원',
            SocialProvider.line => 'LINE ユーザー',
            SocialProvider.facebook => 'Facebook Member',
            SocialProvider.x => 'X Member',
            SocialProvider.guest => 'Guest',
          },
      email: email,
      signedInAt: ts,
      isPreviewSession: isPreviewSession,
    );
    _persist(AuthState(user: user, onboardingDone: true));
  }

  void continueAsGuest({DateTime? now}) {
    final ts = now ?? DateTime.now();
    _persist(
      AuthState(
        user: AuthUser(
          uid: 'guest_${ts.millisecondsSinceEpoch}',
          provider: SocialProvider.guest,
          displayName: 'Guest',
          signedInAt: ts,
        ),
        onboardingDone: true,
      ),
    );
  }

  void signOut() {
    _persist(const AuthState(user: null, onboardingDone: true));
  }

  /// 계정 삭제. 로그아웃과 달리 이 기기에 저장된 계정 정보(이름·이메일·로그인 수단)를 통째로 지웁니다.
  /// 기록·사진·컬렉션은 계정이 아니라 기기에 있는 데이터라 그대로 둡니다.
  ///
  /// Phase 1에서 실제 인증 서버를 붙이면, 서버의 계정·구독 연결 삭제를 여기서 먼저 호출하고
  /// 성공했을 때만 아래를 실행해야 합니다(실패하면 false를 돌려 화면에서 다시 시도하게).
  Future<bool> deleteAccount() async {
    if (!state.isSignedIn) return false;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(storageKey);
    // 화면은 게스트 상태로 이어 가고, 지운 흔적만 남깁니다(계정 정보는 저장하지 않음).
    _persist(const AuthState(user: null, onboardingDone: true));
    return true;
  }

  void _persist(AuthState next) {
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    final encrypted = SecureStorageCodec.encryptString(prefs, jsonEncode(next.toJson()));
    prefs.setString(storageKey, encrypted);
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
