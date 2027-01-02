import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode, listEquals, setEquals;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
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
import '../data/log_sticker.dart';
import '../data/models.dart';
import '../data/pro_membership.dart';
import '../data/sample_catalog.dart';
import '../data/sample_logs.dart';
import '../data/sample_verdict.dart';
import '../data/scent_character.dart';
import '../data/stickers.dart';
import '../data/store/diary_store.dart';

export '../data/store/diary_store.dart'
    show DiaryStore, PrefsDiaryStore, corruptBackupKey, decodeStoredList;

part 'billing_controller.dart';
part 'diary_prompts.dart';
part 'log_stickers.dart';
part 'sticker_book.dart';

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

  List<SprayLog>? _beforeStickers;

  @override
  List<SprayLog> build() {
    _beforeStickers = null;
    return sortLogsNewestFirst(ref.watch(diaryStoreProvider).readLogs());
  }

  void add(SprayLog log) => _save([log, ...state]);

  /// 메모리에는 바로 반영합니다. 성공 안내는 기록과 사진을 기기에 쓴 뒤에만 허용합니다.
  Future<bool> addAndWait(SprayLog log) {
    if (state.any((l) => l.id == log.id)) return Future.value(false);
    add(log);
    return _waitForSave(log);
  }

  Future<bool> updateAndWait(SprayLog log) {
    final current = state.where((l) => l.id == log.id).firstOrNull;
    if (current == null) return Future.value(false);
    if (!listEquals(current.stickers, log.stickers)) log = log.withStickers(current.stickers);
    update(log);
    return _waitForSave(log);
  }

  /// 열린 카드가 오래됐더라도 최신 일기의 스티커만 바꿉니다. 다른 편집이 먼저 끝났으면 덮지 않습니다.
  Future<bool> saveStickers(
    String id,
    List<LogSticker> stickers, {
    List<LogSticker>? expected,
  }) async {
    final index = state.indexWhere((l) => l.id == id);
    if (index < 0 || stickers.length > LogSticker.maxPerLog) return false;
    final before = state[index];
    if (expected != null && !listEquals(before.stickers, expected)) return false;
    final next = before.withStickers(stickers);
    if (next.stickers.length != stickers.length) return false;
    if (listEquals(before.stickers, next.stickers)) return true;
    final store = ref.read(diaryStoreProvider);
    if (store.isFallback) return false;
    try {
      _replaceStickers(index, next);
      if (await _waitForSave(next, stickersOnly: true)) return true;
    } catch (_) {
      // 동기 쓰기 실패도 아래에서 같은 방식으로 되돌립니다.
    }
    if (!ref.mounted || ref.read(diaryStoreProvider) != store) return false;
    final at = state.indexWhere((l) => l.id == id);
    if (at >= 0 && listEquals(state[at].stickers, next.stickers)) {
      try {
        _replaceStickers(at, state[at].withStickers(before.stickers));
        await store.flush();
      } catch (_) {
        // 화면은 이미 이전 자리입니다. 저장 실패는 호출한 화면에서 알립니다.
      }
    }
    return false;
  }

  void _replaceStickers(int index, SprayLog log) {
    // 시각과 순서는 그대로입니다. 사진과 나머지 기록은 같은 객체를 써서 SQLite 한 행만 바꿉니다.
    _beforeStickers ??= state;
    final next = List.of(state)..[index] = log;
    state = next;
    ref.read(diaryStoreProvider).writeLogs(next);
  }

  /// 질문을 띄운 뒤 바뀐 메모나 사진을 덮어쓰지 않도록 최신 기록에 답만 붙입니다.
  Future<bool> saveWearCheck(String logId, WearCheck? check) {
    final log = state.where((l) => l.id == logId).firstOrNull;
    if (log == null || log.isLayered) return Future.value(false);
    if (check != null &&
        (ref.read(bottleSettingsProvider)[log.perfumeId]?.kind != BottleKind.sample ||
            check.answeredAt.isBefore(log.sprayedAt))) {
      return Future.value(false);
    }
    return updateAndWait(log.withCheck(check));
  }

  Future<bool> _waitForSave(SprayLog log, {bool stickersOnly = false}) async {
    final store = ref.read(diaryStoreProvider);
    if (store.isFallback) return false;
    try {
      // 연속 저장은 아직 쓰지 못한 앞 기록까지 다음 작업으로 넘길 수 있습니다.
      // 그사이에 같은 기록을 고치거나 지웠으면 이전 내용으로 성공을 알리지 않습니다.
      while (true) {
        final before = state;
        await store.flush();
        if (!ref.mounted || store.lastWriteError != null) return false;
        if (stickersOnly) {
          final now = state.where((l) => l.id == log.id).firstOrNull;
          if (now == null || !listEquals(now.stickers, log.stickers)) return false;
        } else if (!state.contains(log)) {
          return false;
        }
        if (!store.hasUnsavedWrites) return true;
        if (identical(before, state)) return false;
      }
    } catch (_) {
      return false;
    }
  }

  void remove(String id) => _save(state.where((l) => l.id != id));

  /// 번호가 같은 기록을 [log]로 바꿉니다. 그 사이 지운 기록이면 되살리지 않습니다.
  void update(SprayLog log) {
    if (state.every((l) => l.id != log.id)) return;
    _save([for (final l in state) l.id == log.id ? log : l]);
  }

  /// [before]를 [edited]로 고친 것을 되돌립니다. 안내가 떠 있는 사이에 저장한 살까 말까 답과 다시 물을
  /// 시간은 되돌리지 않습니다(고치면서 바뀐 것만 되돌립니다).
  void undoEdit(SprayLog before, SprayLog edited) {
    final now = state.where((l) => l.id == before.id).firstOrNull;
    if (now == null) return;
    var log = before.withStickers(now.stickers);
    final sameScent = !now.isLayered && !before.isLayered && now.perfumeId == before.perfumeId;
    final check = now.check;
    if (sameScent &&
        !identical(check, edited.check) &&
        !(check?.answeredAt.isBefore(before.sprayedAt) ?? false)) {
      log = log.withCheck(check);
    }
    if (now.askAfterMinutes case final minutes? when minutes != edited.askAfterMinutes) {
      log = log.withAskAfter(minutes);
    }
    update(log);
  }

  void clear() => _save(const []);

  /// 아바타가 남아 있지 않은 기록을 [avatar] 모습으로 굳힙니다(아바타를 바꾸기 직전에 부름).
  /// 꾸미기 전에 쓴 기록이라 그날 그 옷을 입은 것은 아니므로, 스티커에서 세지 않게 표시해 둡니다.
  void keepAvatar(Avatar avatar) {
    if (state.every((l) => l.avatar != null)) return;
    final look = avatar.copyWith(filledIn: true);
    _save([for (final l in state) l.withAvatar(look)]);
  }

  /// 화면 확인용 샘플 기록. 실제 일기에 섞이지 않게 [showSampleTools]일 때만 버튼을 보입니다.
  void addDemoData() {
    final now = DateTime.now();
    _save([
      ...demoLogs(now),
      ...diarySampleLogs(now),
      ...state.where((l) => !l.id.startsWith('demo-') && !l.id.startsWith('diary-sample-')),
    ]);
  }

  void _save(Iterable<SprayLog> logs) {
    final next = sortLogsNewestFirst(logs);
    _beforeStickers = null;
    state = next;
    ref.read(diaryStoreProvider).writeLogs(next);
  }
}

final logsProvider = NotifierProvider<LogsController, List<SprayLog>>(LogsController.new);

/// 사용자가 직접 등록한 향수(검색되지 않는 레어 향수 등).
class CustomPerfumesController extends Notifier<List<Perfume>> {
  bool get archived => false;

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

/// 처음 샘플로 담기 전에 이미 있던 기록 수. 새 병을 열어도 바꾸지 않고 백업하지 않습니다.
class SampleProBaseline extends Notifier<Map<String, int>> {
  static const storageKey = 'sample_pro_baseline_v1';

  @override
  Map<String, int> build() {
    final raw = ref.watch(sharedPreferencesProvider).get(storageKey);
    if (raw is String) {
      try {
        if (jsonDecode(raw) case final Map<String, dynamic> values) {
          return {
            for (final entry in values.entries)
              if (entry.value case final int n when n >= 0) entry.key: n,
          };
        }
      } on FormatException {
        // 읽지 못하면 기존 샘플과 같이 0부터 셉니다.
      }
    }
    return const {};
  }

  Future<void> remember(Map<String, int> counts) async {
    state = {...counts, ...state};
    try {
      await ref.read(sharedPreferencesProvider).setString(storageKey, jsonEncode(state));
    } catch (_) {
      // 설정 저장 실패가 향수 담기와 기록을 막지 않게 합니다.
    }
  }
}

final sampleProBaselineProvider = NotifierProvider<SampleProBaseline, Map<String, int>>(
  SampleProBaseline.new,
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
  static const releasedOrderKey = 'collection_released_order_v1';

  static List<String> releasedOf(SharedPreferences prefs) =>
      {...?prefs.getStringList(releasedKey)?.map(currentPerfumeId)}.toList();

  /// 샘플은 더 오래전에 담았어도 본품보다 오래 남을 수 있습니다. 원래 순서에 맞춰
  /// 풀린 향수만 끼워 넣고, 사용자가 다시 담은 향수는 현재 순서를 우선합니다.
  static Set<String> withReleased(SharedPreferences prefs, Set<String> current) {
    final missing = releasedOf(prefs).toSet().difference(current);
    if (missing.isEmpty) return current;
    final order = prefs.getStringList(releasedOrderKey)?.map(currentPerfumeId).toList();
    if (order == null) return {...missing, ...current}; // 본품만 있던 버전
    final rank = {for (var i = 0; i < order.length; i++) order[i]: i};
    final back = [
      ...missing.where((id) => !rank.containsKey(id)),
      ...order.where(missing.contains),
    ];
    final merged = <String>{};
    var i = 0;
    for (final id in current) {
      while (i < back.length && (rank[back[i]] ?? -1) < (rank[id] ?? order.length)) {
        merged.add(back[i++]);
      }
      merged.add(id);
    }
    return merged..addAll(back.skip(i));
  }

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

  /// PRO가 끝난 것이 확인되면 종류별 한도 안에서 최근에 담은 향수를 남깁니다.
  ///
  /// 풀린 향수의 기록·사진·병 설정은 그대로입니다. 로그인 전환이나 결제 오류로 잠깐 무료가 된 사용자가
  /// 컬렉션을 잃지 않도록, 풀린 목록을 따로 두었다가 PRO로 돌아오면 되돌립니다.
  void applyLimit(ProState pro) {
    if (ref.read(restoringDiaryProvider)) return;
    // 일기 저장소를 열지 못한 날의 컬렉션은 다음 실행에서 버려집니다. 여기에 되돌리면 풀린 목록만 잃습니다.
    if (ref.read(diaryStoreProvider).isFallback) return;
    final prefs = ref.read(sharedPreferencesProvider);
    if (pro.isPro) {
      ref.read(releasedNoticeProvider.notifier).close();
      if (releasedOf(prefs).isEmpty) return;
      final current = {..._unlisted, ...state};
      final merged = withReleased(prefs, current);
      if (merged.length > current.length) {
        final (:listed, :unlisted) = _split(merged);
        _unlisted = unlisted;
        _save(listed);
      }
      unawaited(_forgetReleased(prefs));
    } else if (pro.isConfirmedFree) {
      unawaited(_release(prefs));
    }
  }

  bool _releasing = false;

  bool get _mayRelease =>
      ref.mounted && ref.read(proProvider).isConfirmedFree && !ref.read(restoringDiaryProvider);

  Set<String> _excess() {
    final settings = ref.read(bottleSettingsProvider);
    final left = {for (final kind in BottleKind.values) kind: freeLimitFor(kind)};
    final keep = <String>{};
    for (final id in state.toList().reversed) {
      final kind = settings[id]?.kind ?? BottleKind.full;
      if (left[kind]! == 0) continue;
      left[kind] = left[kind]! - 1;
      keep.add(id);
    }
    return state.difference(keep);
  }

  Future<void> _release(SharedPreferences prefs) async {
    if (_releasing || _excess().isEmpty) return;
    _releasing = true;
    try {
      while (ref.mounted) {
        final cut = _excess();
        if (cut.isEmpty) return;
        // 풀린 목록을 먼저 저장합니다. 쓰는 동안 종류나 담긴 목록이 바뀌면 다시 셉니다.
        final order = withReleased(prefs, {..._unlisted, ...state});
        if (!await prefs.setStringList(releasedOrderKey, order.toList())) return;
        if (!_mayRelease) return;
        if (!setEquals(cut, _excess())) continue;
        final released = {...releasedOf(prefs), ...cut};
        if (!await prefs.setStringList(releasedKey, released.toList())) return;
        if (!_mayRelease) return;
        if (!setEquals(cut, _excess())) continue;
        _save(state.difference(cut));
        ref.read(releasedNoticeProvider.notifier).show(cut.length);
        return;
      }
    } catch (_) {
      // 기기에 풀린 목록을 남기지 못하면 다음 확인 때 다시 시도합니다.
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
    if (await prefs.remove(releasedKey) && ref.mounted && ref.read(proProvider).isPro) {
      await prefs.remove(releasedOrderKey);
    }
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
    return add(id);
  }

  bool canAdd(String id, {BottleKind? kind}) => ref
      .read(proProvider)
      .canAddToCollection(state, id, settings: ref.read(bottleSettingsProvider), kind: kind);

  /// 종류를 따로 고르지 않으면 예전에 설정한 종류를 유지합니다.
  bool add(String id) => addAs(id, ref.read(bottleSettingsProvider)[id]?.kind ?? BottleKind.full);

  bool addAs(String id, BottleKind kind) => addAll({id: kind}).isEmpty;

  bool changeKind(String id, BottleKind kind) => state.contains(id) && addAs(id, kind);

  /// 입력 순서로 담고, 종류별 자리가 없어 담지 못한 ID를 돌려줍니다.
  ///
  /// 새로 담는 샘플이 지난 기록만으로 이미 빈 것이면 새 샘플로 보고 지금부터 셉니다.
  Set<String> addAll(Map<String, BottleKind> choices) {
    final pro = ref.read(proProvider);
    final settings = {...ref.read(bottleSettingsProvider)};
    final ids = {...state};
    final skipped = <String>{};
    final baselines = <String, int>{};
    var changed = false;
    for (final MapEntry(key: id, value: kind) in choices.entries) {
      if (!pro.canAddToCollection(ids, id, settings: settings, kind: kind)) {
        skipped.add(id);
        continue;
      }
      final before = settings[id] ?? const BottleSetting();
      var next = before.kind == kind ? before : before.copyWith(kind: kind);
      if (before.kind == BottleKind.sample && kind == BottleKind.full && !ids.contains(id)) {
        next = before.toNewFullBottle(ref.read(diaryClockProvider)());
      }
      if (kind == BottleKind.sample && !ids.contains(id)) {
        final now = ref.read(diaryClockProvider)();
        if (bottleSupplyFor(id, ref.read(logsProvider), next, now).empty) {
          next = next.newBottle(now);
        }
      }
      if ((kind == BottleKind.sample || before.kind == BottleKind.sample) &&
          !ref.read(sampleProBaselineProvider).containsKey(id)) {
        // 구버전·복원 샘플은 이전부터 세던 기록을 유지합니다. 본품으로 바꿀 때도 0을 기억합니다.
        baselines[id] = before.kind == BottleKind.sample
            ? 0
            : ref.read(logsProvider).where((log) => log.totalFor(id) > 0).length;
      }
      if (next != before) {
        settings[id] = next;
        changed = true;
      }
      ids.add(id);
    }
    // 종류를 먼저 써야 중간에 앱이 꺼져도 새 샘플이 본품 한 칸을 밀어내지 않습니다.
    if (changed) ref.read(bottleSettingsProvider.notifier)._save(settings);
    if (ids.length != state.length) _save(ids);
    if (baselines.isNotEmpty) {
      unawaited(ref.read(sampleProBaselineProvider.notifier).remember(baselines));
    }
    return skipped;
  }

  /// 방금 뺀 향수를 원래 순서로 돌려놓습니다(담은 순서는 PRO가 끝날 때 남길 향수를 정함).
  void putBack(String id, int index) {
    if (state.contains(id) || !canAdd(id)) return;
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
  ref.listen(bottleSettingsProvider, (_, _) => check());
  ref.listen(restoringDiaryProvider, (_, restoring) => restoring ? null : check());
  check();
});

/// 백업을 불러오는 중인지. 그동안 결제 응답이 오면 바뀌기 전 컬렉션에 한도를 맞춰, 새 일기에 예전 향수가
/// 남았습니다(12-30). 다 불러온 뒤에 새 컬렉션으로 한 번 맞춥니다.
class RestoringDiary extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final restoringDiaryProvider = NotifierProvider<RestoringDiary, bool>(RestoringDiary.new);

/// PRO가 끝나 컬렉션에서 풀린 향수 수. 사용자가 안내를 닫을 때까지(앱을 다시 켜도) 남습니다.
class ReleasedNoticeController extends Notifier<int> {
  static const storageKey = 'collection_released_notice_v1';

  @override
  int build() => ref.read(sharedPreferencesProvider).getInt(storageKey) ?? 0;

  void show(int count) {
    state = count;
    unawaited(ref.read(sharedPreferencesProvider).setInt(storageKey, count));
  }

  void close() {
    if (state == 0) return;
    state = 0;
    unawaited(ref.read(sharedPreferencesProvider).remove(storageKey));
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

  bool set(String perfumeId, BottleSetting setting) {
    final price = setting.price;
    if (price != null && !BottlePrice.isValidAmount(price.amount)) return false;
    if (!_canSetKind(perfumeId, setting.kind)) return false;
    _save({...state, perfumeId: setting});
    return true;
  }

  bool _canSetKind(String id, BottleKind kind) =>
      (state[id]?.kind ?? BottleKind.full) == kind ||
      !ref.read(collectionProvider).contains(id) ||
      ref.read(collectionProvider.notifier).canAdd(id, kind: kind);

  void _save(Map<String, BottleSetting> next) {
    state = next;
    ref.read(diaryStoreProvider).writeBottleSettings(next);
  }

  void remove(String perfumeId) {
    if (!state.containsKey(perfumeId) || !_canSetKind(perfumeId, BottleKind.full)) return;
    _save({...state}..remove(perfumeId));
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

/// 나이 확인 창에서 만 14세 미만이라고 답했거나 스토어가 그렇게 알린 기기인지(기기 설정에만 저장,
/// 백업에 포함하지 않음).
/// 이 기기에서는 사용 숫자와 오류 보고를 보내지 않고, 새 옷 소식(광고성 정보)도 받지 않습니다.
class Under14Controller extends Notifier<bool> {
  static const storageKey = 'age14_declined_v1';

  /// 나이대가 아니라 '만 14세 미만'이라는 결과만 남깁니다. 다음에 인터넷 없이 열어도 지켜야 하기 때문입니다.
  static const storeKey = 'age14_store_v1';

  static bool saved(SharedPreferences prefs) =>
      prefs.get(storageKey) == true || prefs.get(storeKey) == true;

  bool _answered = false;
  bool _byStore = false;

  /// 스토어가 알린 나이는 본인 답보다 앞섭니다. 스토어가 다르게 알려야 풀립니다.
  bool get byStore => _byStore;

  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    _answered = prefs.get(storageKey) == true;
    _byStore = prefs.get(storeKey) == true;
    return _answered || _byStore;
  }

  Future<void> set(bool under14) async {
    if (_answered == under14) return;
    _answered = under14;
    await _save(storageKey, under14);
  }

  Future<void> setByStore(bool under14) async {
    if (_byStore == under14) return;
    _byStore = under14;
    await _save(storeKey, under14);
  }

  Future<void> _save(String key, bool under14) async {
    state = _answered || _byStore;
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      await (under14 ? prefs.setBool(key, true) : prefs.remove(key));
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
