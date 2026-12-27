import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier, debugPrint, kDebugMode, Listenable;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/photo_picker.dart';

import '../bottle_supply.dart';
import '../layering_combo.dart';
import '../models.dart';
import 'diary_database.dart';
import 'diary_store.dart';

/// SQLite(drift) + 사진 파일 저장소.
///
/// - 기록은 한 건이 한 줄이라, 기록을 더하거나 지울 때 그 줄만 씁니다
///   (예전에는 기록 전체를 JSON 한 덩어리로 다시 썼습니다).
/// - 사진은 `photos/` 폴더의 파일로 두고 이름만 적습니다. 화면은 그 파일을 필요할 때 읽습니다.
/// - 열 때 전체를 한 번 읽어 두고, 읽기는 그 값을 바로 돌려줍니다. 쓰기는 순서대로 뒤에서 처리합니다.
class DriftDiaryStore extends ChangeNotifier implements DiaryStore {
  DriftDiaryStore._(this._db, this._photoDir, this._onStorageDirReady);

  final DiaryDatabase _db;
  final Directory _photoDir;
  final Future<void> Function()? _onStorageDirReady;

  static const migratedKey = 'prefs_migrated_at';
  static const _collectionSetKey = 'collection_set';

  List<SprayLog> _logs = const [];

  /// 기록 id → 사진 파일 이름(없으면 null). 읽지 못한 줄은 건드리지 않도록 아는 id만 둡니다.
  Map<String, String?> _logPhotoNames = {};
  List<Perfume> _perfumes = const [];
  List<Perfume> _archived = const [];
  List<LayeringCombo> _combos = const [];
  Set<String>? _collection;
  Map<String, BottleSetting> _bottles = const {};
  Map<String, String> _perfumePhotos = const {};
  Map<String, String> _perfumePhotoNames = {};

  Future<void> _pending = Future.value();
  Object? _lastWriteError;
  int _revision = 0;
  int _perfumesRevision = 0;
  int _archivedRevision = 0;
  int _combosRevision = 0;
  int _collectionRevision = 0;
  int _bottlesRevision = 0;

  final Map<String, SprayLog?> _dirtyLogs = {};
  final Map<String, int> _dirtyLogRevisions = {};
  final Set<bool> _dirtyPerfumeTables = {};
  final Map<bool, int> _dirtyPerfumeRevisions = {};
  int? _dirtyCombosRevision;
  int? _dirtyCollectionRevision;
  int? _dirtyBottlesRevision;

  /// 이 앱이 읽지 못한 줄의 id. 저장할 때 지우지 않습니다(향수의 키는 보관함 여부).
  final Set<String> _unreadableLogs = {};
  final Map<bool, Set<String>> _unreadablePerfumes = {false: {}, true: {}};
  final Set<String> _unreadableCombos = {};
  final Set<String> _unreadableBottles = {};

  /// 파일을 열지 못한 '내 병 사진'의 향수 id. 새 사진을 붙이거나 지우면 빠집니다.
  final Set<String> _unreadableBottlePhotos = {};

  /// 사진 파일 이름이 올바르지 않아 사진을 붙이지 못한 기록.
  final Set<String> _badPhotoLogs = {};

  /// 복원할 때 ID가 겹친 읽지 못한 원본의 앞머리. 지우지 않고 남겨 두며 앱은 읽지 않습니다.
  static const _setAsidePrefix = 'unreadable:';

  /// 예전 저장 방식에서 옮기지 못한 사진의 원본을 남겨 둔 자리의 앞머리.
  static const _unmigratedPhotoPrefix = 'legacy_unreadable_photo_v1_';

  /// 사진이 든 백업으로 복원해, 옮기지 못한 예전 사진을 더 묻지 않아도 되는 표시.
  static const _legacyPhotosReplacedKey = 'legacy_photos_replaced';

  /// 복원한 일기에 딸린 설정을 shared_preferences에 다 쓸 때까지 적어 두는 자리.
  static const _restoredSettingsKey = 'restored_settings';
  final Map<String, String?> _dirtyPerfumePhotos = {};
  final Map<String, int> _dirtyPerfumePhotoRevisions = {};

  /// 뒤에서 쓰다가 난 마지막 오류(없으면 null). 테스트와 진단용.
  @override
  Object? get lastWriteError => _lastWriteError;

  @override
  bool get isFallback => false;

  @override
  int get unreadableLogCount => _unreadableLogs.length;

  @override
  Listenable get writeErrorListenable => this;

  @override
  bool get hasUnsavedWrites =>
      _dirtyLogs.isNotEmpty ||
      _dirtyPerfumeTables.isNotEmpty ||
      _dirtyCombosRevision != null ||
      _dirtyCollectionRevision != null ||
      _dirtyBottlesRevision != null ||
      _dirtyPerfumePhotos.isNotEmpty;

  void _setWriteError(Object? error) {
    if (identical(_lastWriteError, error)) return;
    _lastWriteError = error;
    notifyListeners();
  }

  void _recordWriteError(Object error, StackTrace stackTrace) {
    _setWriteError(error);
    // SQLite 오류 원문에는 메모·지역명 등 바인딩한 값이 포함될 수 있습니다.
    if (kDebugMode) debugPrint('DriftDiaryStore 저장 실패: ${error.runtimeType}\n$stackTrace');
  }

  /// 저장소를 엽니다. [legacyPrefs]를 주면 예전 저장본을 한 번 옮기고 그 자리를 비웁니다.
  static Future<DriftDiaryStore> open({
    required DiaryDatabase db,
    required Directory photoDir,
    SharedPreferences? legacyPrefs,
    Future<void> Function()? onStorageDirReady,
  }) async {
    await photoDir.create(recursive: true);
    final store = DriftDiaryStore._(db, photoDir, onStorageDirReady);
    await store._notifyStorageDirReady();
    if (legacyPrefs != null) await store._migrateFromPrefs(legacyPrefs);
    await store._mergeReplacedPerfumes();
    await store._load();
    if (legacyPrefs != null && await store._meta(_legacyPhotosReplacedKey) == null) {
      store._noteUnmigratedPhotos(legacyPrefs);
    }
    return store;
  }

  /// 옮기지 못한 사진도 파일 백업에서 빠지는 것으로 셉니다. 그 기록을 지웠거나 새 사진을 붙였으면 세지 않습니다.
  void _noteUnmigratedPhotos(SharedPreferences prefs) {
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(_unmigratedPhotoPrefix)) continue;
      final rest = key.substring(_unmigratedPhotoPrefix.length);
      if (rest.startsWith('log_')) {
        _badPhotoLogs.add(rest.substring('log_'.length));
        continue;
      }
      final perfumeId = currentPerfumeId(rest.substring(rest.indexOf('_') + 1));
      if (!_perfumePhotos.containsKey(perfumeId)) _unreadableBottlePhotos.add(perfumeId);
    }
  }

  Future<void> _notifyStorageDirReady() async {
    final hook = _onStorageDirReady;
    if (hook == null) return;
    try {
      await hook();
    } catch (_) {}
  }

  Future<void> close() async {
    await flush();
    await _db.close();
    super.dispose();
  }

  /// 복원 뒤에, 그리고 앱을 열 때 부릅니다(지난번 복원이 설정을 쓰기 전에 끊겼으면 마저 씀).
  @override
  Future<Set<String>> applyRestoredSettings(SharedPreferences prefs) async {
    try {
      final raw = await _meta(_restoredSettingsKey);
      if (raw == null) return const {};
      final failed = await writeSettings(prefs, jsonDecode(raw) as Map<String, dynamic>);
      // 쓰지 못한 것은 화면에서 알립니다. 남겨 두면 나중에 사용자가 바꾼 아바타를 덮어씁니다.
      await (_db.delete(_db.metaRows)..where((t) => t.key.equals(_restoredSettingsKey))).go();
      return failed;
    } catch (_) {
      return const {}; // 적어 둔 것이 남아 있으므로 다음에 앱을 열 때 다시 합니다.
    }
  }

  /// 아무 기록도 가리키지 않는 사진 파일을 지웁니다(복원하거나 저장하다 앱이 꺼지면 남음).
  ///
  /// 읽지 못한 기록이나 따로 남겨 둔 원본의 사진도 이름이 DB에 있으므로 지우지 않습니다. 다른 저장과 차례로
  /// 하므로 방금 붙인 사진도 안전합니다. DB에 사진이 하나도 없으면 DB만 잃은 것일 수 있어 그대로 둡니다.
  Future<void> clearUnusedPhotos() {
    _enqueue(() async {
      try {
        final used = await _referencedPhotoNames();
        if (used.isEmpty) return;
        await _deletePhotosExcept(used, [
          await for (final entry in _photoDir.list(followLinks: false))
            if (entry is File) _nameOf(entry.path),
        ]);
      } catch (_) {
        // 치우지 못한 사진은 다음에 앱을 열 때 다시 봅니다.
      }
    });
    return flush();
  }

  // ── 옮기기 ────────────────────────────────────────────────────────────────

  Future<String?> _meta(String key) async {
    final row = await (_db.select(_db.metaRows)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _setMeta(String key, String value) => _db
      .into(_db.metaRows)
      .insertOnConflictUpdate(MetaRowsCompanion.insert(key: key, value: value));

  Map<String, String> _rawLegacyLogPhotos(SharedPreferences prefs) {
    final raw = prefs.getString(PrefsDiaryStore.logsKey);
    if (raw == null) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const {};
      return {
        for (final item in decoded)
          if (item is Map && item['id'] is String && item['photo_base64'] is String)
            item['id'] as String: item['photo_base64'] as String,
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> _preserveUnmigratedPhoto(
    SharedPreferences prefs,
    String kind,
    String id,
    String original,
  ) async {
    final key = '$_unmigratedPhotoPrefix${kind}_$id';
    if (!await prefs.setString(key, original)) {
      throw StateError('Could not preserve an unreadable $kind photo for $id.');
    }
  }

  Future<String?> _prepareLegacyPhoto(
    SharedPreferences prefs,
    String kind,
    String id,
    String original,
  ) async {
    Uint8List bytes;
    try {
      bytes = base64Decode(original);
    } catch (_) {
      await _preserveUnmigratedPhoto(prefs, kind, id, original);
      return null;
    }
    if (bytes.isEmpty) {
      await _preserveUnmigratedPhoto(prefs, kind, id, original);
      return null;
    }
    if (bytes.length <= SprayLog.maxPhotoBytes) return original;
    final resized = await shrinkPngPhotoToLimit(bytes);
    if (resized != null && resized.length <= SprayLog.maxPhotoBytes) return base64Encode(resized);
    await _preserveUnmigratedPhoto(prefs, kind, id, original);
    return null;
  }

  Future<Map<String, String?>> _writeLegacyLogPhotos(
    SharedPreferences prefs,
    List<SprayLog> logs,
    Map<String, String> rawInlinePhotos,
  ) async {
    final names = <String, String?>{};
    for (final log in logs) {
      final original =
          rawInlinePhotos[log.id] ??
          log.photoBase64 ??
          prefs.getString(PrefsDiaryStore.photoKeyFor(log.id));
      if (original == null || original.isEmpty) continue;
      final prepared = await _prepareLegacyPhoto(prefs, 'log', log.id, original);
      if (prepared == null) {
        names[log.id] = null;
        continue;
      }
      final name = await _writePhoto('log', log.id, prepared);
      if (name == null) await _preserveUnmigratedPhoto(prefs, 'log', log.id, original);
      names[log.id] = name;
    }
    return names;
  }

  /// 두 번 등록됐던 향수의 컬렉션·병 설정·병 사진을 남긴 향수로 옮깁니다([replacedPerfumeIds]).
  /// 양쪽에 다 있으면 남긴 향수의 값을 씁니다. 기록과 조합의 본문은 읽을 때 바꿉니다.
  Future<void> _mergeReplacedPerfumes() => _db.transaction(() async {
    for (final MapEntry(key: from, value: to) in replacedPerfumeIds.entries) {
      for (final table in const ['collection_rows', 'bottle_rows', 'perfume_photo_rows']) {
        await _db.customStatement(
          'UPDATE OR IGNORE $table SET perfume_id = ? WHERE perfume_id = ?',
          [to, from],
        );
        await _db.customStatement('DELETE FROM $table WHERE perfume_id = ?', [from]);
      }
      await _db.customStatement('UPDATE log_rows SET perfume_id = ? WHERE perfume_id = ?', [
        to,
        from,
      ]);
    }
  });

  Future<void> _migrateFromPrefs(SharedPreferences prefs) async {
    final legacy = PrefsDiaryStore(prefs);
    if (await _meta(migratedKey) != null) {
      await _absorbStragglers(prefs, legacy);
      return;
    }
    final rawLogPhotos = _rawLegacyLogPhotos(prefs);
    final logs = legacy.readLogs();
    final perfumes = legacy.readPerfumes(archived: false);
    final archived = legacy.readPerfumes(archived: true);
    final combos = legacy.readCombos();
    final collection = legacy.readCollection();
    final bottles = legacy.readBottleSettings();
    final perfumePhotos = legacy.readPerfumePhotos();

    // 사진 파일을 먼저 씁니다. 파일 쓰기가 실패하면 DB와 예전 키는 그대로 남아 다음 실행에 재시도합니다.
    final logPhotoNames = await _writeLegacyLogPhotos(prefs, logs, rawLogPhotos);
    final perfumePhotoNames = <String, String>{};
    for (final e in perfumePhotos.entries) {
      final prepared = await _prepareLegacyPhoto(prefs, 'bottle', e.key, e.value);
      if (prepared == null) continue;
      final name = await _writePhoto('bottle', e.key, prepared);
      if (name == null) {
        await _preserveUnmigratedPhoto(prefs, 'bottle', e.key, e.value);
      } else {
        perfumePhotoNames[e.key] = name;
      }
    }

    await _db.transaction(() async {
      await _db.batch((b) {
        b.insertAllOnConflictUpdate(_db.logRows, [
          for (final l in logs) _logRow(l, logPhotoNames[l.id]),
        ]);
        b.insertAllOnConflictUpdate(_db.perfumeRows, [
          ..._perfumeRowsOf(perfumes, archived: false),
          ..._perfumeRowsOf(archived, archived: true),
        ]);
        b.insertAllOnConflictUpdate(_db.comboRows, _comboRowsOf(combos));
        if (collection != null) {
          b.insertAllOnConflictUpdate(_db.collectionRows, _collectionRowsOf(collection));
        }
        b.insertAllOnConflictUpdate(_db.bottleRows, _bottleRowsOf(bottles));
        b.insertAllOnConflictUpdate(_db.perfumePhotoRows, [
          for (final e in perfumePhotoNames.entries)
            PerfumePhotoRowsCompanion.insert(perfumeId: e.key, file: e.value),
        ]);
      });
      // 옮긴 수가 맞는지 확인하고 나서야 '옮김' 표시를 남깁니다. 다르면 전부 되돌립니다.
      final stored = await _db.logRows.count().getSingle();
      final distinct = {for (final l in logs) l.id}.length;
      if (stored < distinct) {
        throw StateError('기록 $distinct건 가운데 $stored건만 옮겨졌습니다.');
      }
      if (collection != null) await _setMeta(_collectionSetKey, '1');
      await _setMeta(migratedKey, DateTime.now().toIso8601String());
    });

    // 여기까지 왔으면 SQLite에 모두 들어갔습니다. 예전 자리(사진 포함)를 비웁니다.
    for (final key in prefs.getKeys().toList()) {
      if (PrefsDiaryStore.ownsKey(key)) await prefs.remove(key);
    }
  }

  /// 옮긴 뒤에도 예전 자리에 기록·향수·조합·설정이 남아 있으면(저장소를 열지 못해 예전 방식으로 쓴 날이 있었던 경우)
  /// 없는 항목만 받아들이고 그 자리를 비웁니다.
  Future<void> _absorbStragglers(SharedPreferences prefs, PrefsDiaryStore legacy) async {
    final ownedKeys = [
      for (final k in prefs.getKeys())
        if (PrefsDiaryStore.ownsKey(k)) k,
    ];
    if (ownedKeys.isEmpty) return;

    final logRows = <LogRowsCompanion>[];
    if (prefs.getString(PrefsDiaryStore.logsKey) != null) {
      final rawInlinePhotos = _rawLegacyLogPhotos(prefs);
      final haveLogs = {
        for (final row in await (_db.selectOnly(_db.logRows)..addColumns([_db.logRows.id])).get())
          row.read(_db.logRows.id),
      };
      final missingLogs = [
        for (final log in legacy.readLogs())
          if (!haveLogs.contains(log.id)) log,
      ];
      final photoNames = await _writeLegacyLogPhotos(prefs, missingLogs, rawInlinePhotos);
      for (final log in missingLogs) {
        logRows.add(_logRow(log, photoNames[log.id]));
      }
    }

    final perfumeRows = <PerfumeRowsCompanion>[];
    if (prefs.getString(PrefsDiaryStore.customPerfumesKey) != null ||
        prefs.getString(PrefsDiaryStore.archivedPerfumesKey) != null) {
      final existing = await _db.select(_db.perfumeRows).get();
      final haveIds = {for (final r in existing) r.id};
      var nextPos = existing.isEmpty
          ? 0
          : existing.map((r) => r.position).reduce((a, b) => a > b ? a : b) + 1;
      for (final archived in const [false, true]) {
        for (final p in legacy.readPerfumes(archived: archived)) {
          if (haveIds.add(p.id)) {
            perfumeRows.add(
              PerfumeRowsCompanion.insert(
                id: p.id,
                archived: archived,
                position: nextPos++,
                body: jsonEncode(p.toJson()),
              ),
            );
          }
        }
      }
    }

    final comboRows = <ComboRowsCompanion>[];
    if (prefs.getString(PrefsDiaryStore.combosKey) != null) {
      final existing = await _db.select(_db.comboRows).get();
      final haveIds = {for (final r in existing) r.id};
      var nextPos = existing.isEmpty
          ? 0
          : existing.map((r) => r.position).reduce((a, b) => a > b ? a : b) + 1;
      for (final c in legacy.readCombos()) {
        if (haveIds.add(c.id)) {
          comboRows.add(
            ComboRowsCompanion.insert(id: c.id, position: nextPos++, body: jsonEncode(c.toJson())),
          );
        }
      }
    }

    final legacyCollection = legacy.readCollection();
    final shouldImportCollection =
        legacyCollection != null && await _meta(_collectionSetKey) == null;

    final bottleRows = <BottleRowsCompanion>[];
    if (prefs.getString(PrefsDiaryStore.bottleSettingsKey) != null) {
      final haveIds = {for (final r in await _db.select(_db.bottleRows).get()) r.perfumeId};
      for (final e in legacy.readBottleSettings().entries) {
        if (haveIds.add(e.key)) {
          bottleRows.add(
            BottleRowsCompanion.insert(perfumeId: e.key, body: jsonEncode(e.value.toJson())),
          );
        }
      }
    }

    final perfumePhotoRows = <PerfumePhotoRowsCompanion>[];
    if (prefs.getString(PrefsDiaryStore.perfumePhotosKey) != null) {
      final haveIds = {for (final r in await _db.select(_db.perfumePhotoRows).get()) r.perfumeId};
      for (final e in legacy.readPerfumePhotos().entries) {
        if (!haveIds.add(e.key)) continue;
        final prepared = await _prepareLegacyPhoto(prefs, 'bottle', e.key, e.value);
        if (prepared == null) continue;
        final name = await _writePhoto('bottle', e.key, prepared);
        if (name != null) {
          perfumePhotoRows.add(PerfumePhotoRowsCompanion.insert(perfumeId: e.key, file: name));
        } else {
          await _preserveUnmigratedPhoto(prefs, 'bottle', e.key, e.value);
        }
      }
    }

    await _db.transaction(() async {
      await _db.batch((b) {
        if (logRows.isNotEmpty) b.insertAllOnConflictUpdate(_db.logRows, logRows);
        if (perfumeRows.isNotEmpty) b.insertAllOnConflictUpdate(_db.perfumeRows, perfumeRows);
        if (comboRows.isNotEmpty) b.insertAllOnConflictUpdate(_db.comboRows, comboRows);
        if (shouldImportCollection) {
          b.insertAllOnConflictUpdate(_db.collectionRows, _collectionRowsOf(legacyCollection));
        }
        if (bottleRows.isNotEmpty) b.insertAllOnConflictUpdate(_db.bottleRows, bottleRows);
        if (perfumePhotoRows.isNotEmpty) {
          b.insertAllOnConflictUpdate(_db.perfumePhotoRows, perfumePhotoRows);
        }
      });
      if (shouldImportCollection) await _setMeta(_collectionSetKey, '1');
    });

    for (final key in ownedKeys) {
      await prefs.remove(key);
    }
  }

  // ── 읽기 ──────────────────────────────────────────────────────────────────

  Future<void> _load() async {
    final (
      logRowList,
      perfumeRows,
      comboRows,
      collectionSetMeta,
      bottleRows,
      perfumePhotoRows,
    ) = await (
      _db.select(_db.logRows).get(),
      (_db.select(_db.perfumeRows)..orderBy([(t) => OrderingTerm(expression: t.position)])).get(),
      (_db.select(_db.comboRows)..orderBy([(t) => OrderingTerm(expression: t.position)])).get(),
      _meta(_collectionSetKey),
      _db.select(_db.bottleRows).get(),
      _db.select(_db.perfumePhotoRows).get(),
    ).wait;

    final logs = <SprayLog>[];
    for (final row in logRowList) {
      if (row.id.startsWith(_setAsidePrefix)) continue;
      try {
        final log = SprayLog.fromJson(Map<String, dynamic>.from(jsonDecode(row.body) as Map));
        final name = row.photoFile;
        final file = name == null ? null : _safeFile(name);
        if (log.id != row.id) _unreadableLogs.add(row.id);
        if (name != null && file == null) _badPhotoLogs.add(row.id);
        final hasFile = file != null && file.existsSync();
        // DB가 사진을 가리키는데 파일만 없으면 완전한 백업으로 내보낼 수 없습니다.
        _logPhotoNames[row.id] = file == null ? null : name;
        logs.add(hasFile ? log.withPhotoFile(file.path) : log);
      } catch (_) {
        // 읽지 못한 줄은 그대로 둡니다(지우지 않음). 나중에 되살릴 수 있습니다.
        _unreadableLogs.add(row.id);
      }
    }
    _logs = sortLogsNewestFirst(logs);

    // 읽지 못한 줄은 id를 기억해 두고, 다음 저장 때 지우지 않습니다(고친 앱에서 되살릴 수 있게).
    final perfumes = <Perfume>[];
    final archived = <Perfume>[];
    for (final row in perfumeRows) {
      try {
        final p = Perfume.fromJson(Map<String, dynamic>.from(jsonDecode(row.body) as Map));
        (row.archived ? archived : perfumes).add(p);
      } catch (_) {
        _unreadablePerfumes[row.archived]!.add(row.id);
      }
    }
    _perfumes = perfumes;
    _archived = archived;

    final combos = <LayeringCombo>[];
    for (final row in comboRows) {
      try {
        combos.add(LayeringCombo.fromJson(Map<String, dynamic>.from(jsonDecode(row.body) as Map)));
      } catch (_) {
        _unreadableCombos.add(row.id);
      }
    }
    _combos = combos;

    if (collectionSetMeta != null) {
      final rows = await (_db.select(
        _db.collectionRows,
      )..orderBy([(t) => OrderingTerm(expression: t.position)])).get();
      _collection = {for (final r in rows) r.perfumeId};
    }

    final bottles = <String, BottleSetting>{};
    for (final row in bottleRows) {
      try {
        bottles[row.perfumeId] = BottleSetting.fromJson(
          Map<String, dynamic>.from(jsonDecode(row.body) as Map),
        );
      } catch (_) {
        _unreadableBottles.add(row.perfumeId);
      }
    }
    _bottles = bottles;

    final photos = <String, String>{};
    for (final row in perfumePhotoRows) {
      final file = _safeFile(row.file);
      if (file == null) continue;
      _perfumePhotoNames[row.perfumeId] = row.file;
      try {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty && bytes.length <= SprayLog.maxPhotoBytes) {
          photos[row.perfumeId] = base64Encode(bytes);
        }
      } catch (_) {}
    }
    _perfumePhotos = photos;
    _unreadableBottlePhotos
      ..clear()
      ..addAll([
        for (final row in perfumePhotoRows)
          if (!photos.containsKey(row.perfumeId)) row.perfumeId,
      ]);
  }

  /// 파일 백업에 담을 기록. 저장이 끝난 원본만 쓰고, 기록 사진은 만들 때 한 장씩 읽습니다.
  ///
  /// 담을 수 없는 것이 있으면 [BackupPhotosUnavailable]에 무엇인지 담아 던집니다.
  /// 사용자가 보고 "빼고 저장"을 고르면 [skipGaps]로 그것만 빼고 돌려줍니다.
  List<SprayLog> verifiedFileBackupLogs({bool skipGaps = false}) {
    if (hasUnsavedWrites || lastWriteError != null) throw const BackupPhotosUnavailable();
    final out = <SprayLog>[];
    final withoutPhoto = <SprayLog>[];
    for (final log in _logs) {
      final name = _logPhotoNames[log.id];
      final file = name == null ? null : _safeFile(name);
      if (file != null && _isReadablePhoto(file)) {
        out.add(log.withPhotoFile(file.path));
      } else if (name != null ||
          log.photoFile != null ||
          log.photoBase64 != null ||
          _badPhotoLogs.contains(log.id)) {
        withoutPhoto.add(log);
        out.add(_withoutInlinePhoto(log, null));
      } else {
        out.add(log);
      }
    }
    final gaps = BackupGaps(
      photoLogs: withoutPhoto,
      bottlePhotos: _unreadableBottlePhotos.length,
      logs: _unreadableLogs.length,
      others:
          _unreadablePerfumes.values.fold(0, (sum, ids) => sum + ids.length) +
          _unreadableCombos.length +
          _unreadableBottles.length,
    );
    if (!gaps.isEmpty && !skipGaps) throw BackupPhotosUnavailable(gaps);
    return out;
  }

  static bool _isReadablePhoto(File file) {
    try {
      final stat = file.statSync();
      return stat.type == FileSystemEntityType.file &&
          stat.size > 0 &&
          stat.size <= SprayLog.maxPhotoBytes;
    } on FileSystemException {
      return false;
    }
  }

  /// 파일 백업에 들어갈 사진의 크기 합(바이트). 한도에 가까워지면 미리 알리는 데 씁니다.
  Future<int> photoBytes() async {
    var total = 0;
    for (final photo in _perfumePhotos.values) {
      total += photo.length ~/ 4 * 3;
    }
    for (final name in _logPhotoNames.values.nonNulls.toList()) {
      final stat = await _safeFile(name)?.stat();
      if (stat != null && stat.type == FileSystemEntityType.file) total += stat.size;
    }
    return total;
  }

  @override
  List<SprayLog> readLogs() => _logs;

  @override
  Future<List<SprayLog>> readLogsWithPhotoData({int? maxPhotoChars}) async {
    await flush();
    if (_perfumePhotoNames.length != _perfumePhotos.length || _dirtyPerfumePhotos.isNotEmpty) {
      throw const BackupPhotosUnavailable();
    }
    final out = <SprayLog>[];
    for (final l in _logs) {
      final path = l.photoFile;
      if (path == null && l.photoBase64 == null && _logPhotoNames[l.id] != null) {
        throw const BackupPhotosUnavailable();
      }
      if (l.photoBase64 != null || path == null) {
        if (maxPhotoChars != null) {
          maxPhotoChars -= l.photoBase64?.length ?? 0;
          if (maxPhotoChars < 0) throw const BackupPhotosUnavailable();
        }
        out.add(l);
        continue;
      }
      final file = _safeFile(_nameOf(path));
      if (file == null) throw const BackupPhotosUnavailable();
      try {
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty || bytes.length > SprayLog.maxPhotoBytes) {
          throw const BackupPhotosUnavailable();
        }
        if (maxPhotoChars != null) {
          maxPhotoChars -= ((bytes.length + 2) ~/ 3) * 4;
          if (maxPhotoChars < 0) throw const BackupPhotosUnavailable();
        }
        out.add(l.withPhoto(base64Encode(bytes)));
      } on FileSystemException {
        throw const BackupPhotosUnavailable();
      }
    }
    return out;
  }

  @override
  List<Perfume> readPerfumes({required bool archived}) => archived ? _archived : _perfumes;

  @override
  List<LayeringCombo> readCombos() => _combos;

  @override
  Set<String>? readCollection() => _collection;

  @override
  Map<String, BottleSetting> readBottleSettings() => _bottles;

  @override
  Map<String, String> readPerfumePhotos() => _perfumePhotos;

  // ── 쓰기 ──────────────────────────────────────────────────────────────────

  void _enqueue(Future<void> Function() op) {
    _pending = _pending.then((_) async {
      try {
        await op();
      } catch (error, stackTrace) {
        _recordWriteError(error, stackTrace);
      }
    });
  }

  void _enqueueDirtyWrites() {
    // 복원보다 앞선 작업이 복원 뒤에 접수된 변경까지 저장 완료로 처리하지 않도록 합니다.
    final through = _revision;
    _enqueue(() => _persistDirtyWrites(through));
  }

  @override
  Future<void> flush() => _pending;

  @override
  Future<void> retryFailedWrites() {
    _enqueueDirtyWrites();
    return flush();
  }

  /// 사진을 새로 쓰지 않는 기록 변경은 한 번에 저장합니다.
  ///
  /// 아바타 굳히기·전체 삭제처럼 수천 건이 한꺼번에 바뀔 때 한 건씩 커밋하면 수십 초가 걸리고,
  /// 그 사이에 앱이 꺼지면 뒤에 남긴 기록까지 잃습니다. 실패하면 호출한 쪽이 한 건씩 다시 저장합니다.
  Future<void> _persistPlainLogs(int through) async {
    final changes = <({String id, SprayLog? log, int revision, String? oldName, String? name})>[];
    for (final MapEntry(key: id, value: log) in _dirtyLogs.entries) {
      final revision = _dirtyLogRevisions[id];
      if (revision == null || revision > through || log?.photoBase64 != null) continue;
      final oldName = _logPhotoNames[id];
      changes.add((
        id: id,
        log: log,
        revision: revision,
        oldName: oldName,
        name: log == null ? null : _existingPhotoName(log, oldName),
      ));
    }
    if (changes.length < 2) return;

    try {
      await _db.transaction(() async {
        await _db.batch((batch) {
          for (final c in changes) {
            if (c.log == null) batch.deleteWhere(_db.logRows, (t) => t.id.equals(c.id));
          }
          batch.insertAllOnConflictUpdate(_db.logRows, [
            for (final c in changes)
              if (c.log case final log?) _logRow(log, c.name),
          ]);
        });
      });
    } catch (_) {
      return;
    }

    for (final c in changes) {
      if (c.log == null) {
        _logPhotoNames.remove(c.id);
      } else {
        _logPhotoNames[c.id] = c.name;
      }
      if (_dirtyLogRevisions[c.id] == c.revision) {
        _dirtyLogs.remove(c.id);
        _dirtyLogRevisions.remove(c.id);
      }
    }
    for (final c in changes) {
      if (c.oldName case final old? when old != c.name) await _deletePhotoIfUnreferenced(old);
    }
  }

  /// 새 사진 데이터가 없는 기록이 가리킬 사진 파일 이름.
  String? _existingPhotoName(SprayLog log, String? oldName) {
    final path = log.photoFile;
    if (path == null) return null;
    final candidate = _nameOf(path);
    return _safeFile(candidate)?.existsSync() == true ? candidate : oldName;
  }

  Future<void> _persistDirtyWrites(int through) async {
    await _persistPlainLogs(through);
    for (final id in _dirtyLogs.keys.toList()) {
      final revision = _dirtyLogRevisions[id];
      if (revision == null || revision > through || !_dirtyLogs.containsKey(id)) continue;
      try {
        await _persistLog(id, _dirtyLogs[id], revision);
      } catch (error, stackTrace) {
        _recordWriteError(error, stackTrace);
      }
    }

    // 목록과 보관함이 함께 바뀌었으면 한 번에 저장합니다. 따로 저장하면 목록에서 지운 것만 남고
    // 보관함에 넣지 못했을 때, 그 향수로 남긴 기록이 이름을 잃습니다.
    final perfumeTables = {
      for (final archived in _dirtyPerfumeTables)
        if (_dirtyPerfumeRevisions[archived] case final revision? when revision <= through)
          archived: (revision, archived ? _archived : _perfumes),
    };
    if (perfumeTables.isNotEmpty) {
      try {
        await _db.transaction(() async {
          await _db.batch((b) {
            for (final MapEntry(key: archived, value: (_, values)) in perfumeTables.entries) {
              b.deleteWhere(
                _db.perfumeRows,
                (t) => t.archived.equals(archived) & t.id.isNotIn(_unreadablePerfumes[archived]!),
              );
              b.insertAllOnConflictUpdate(
                _db.perfumeRows,
                _perfumeRowsOf(values, archived: archived),
              );
            }
          });
        });
        for (final MapEntry(key: archived, value: (revision, values)) in perfumeTables.entries) {
          // 같은 id로 다시 쓴 줄은 이제 읽을 수 있습니다.
          _unreadablePerfumes[archived]!.removeAll([for (final p in values) p.id]);
          if (_dirtyPerfumeRevisions[archived] == revision) {
            _dirtyPerfumeTables.remove(archived);
            _dirtyPerfumeRevisions.remove(archived);
          }
        }
      } catch (error, stackTrace) {
        _recordWriteError(error, stackTrace);
      }
    }

    final comboRevision = _dirtyCombosRevision;
    if (comboRevision != null && comboRevision <= through) {
      final values = _combos;
      try {
        await _db.transaction(() async {
          await (_db.delete(_db.comboRows)..where((t) => t.id.isNotIn(_unreadableCombos))).go();
          await _db.batch((b) => b.insertAllOnConflictUpdate(_db.comboRows, _comboRowsOf(values)));
        });
        _unreadableCombos.removeAll([for (final c in values) c.id]);
        if (_dirtyCombosRevision == comboRevision) _dirtyCombosRevision = null;
      } catch (error, stackTrace) {
        _recordWriteError(error, stackTrace);
      }
    }

    // 샘플을 담을 때는 병 설정과 컬렉션이 연달아 바뀝니다. 둘 다 이 작업에 들어온 뒤
    // 함께 커밋해야 종류만 저장에 실패해 다음 실행에 본품 한도가 잘못 적용되지 않습니다.
    final collectionRevision = _dirtyCollectionRevision;
    final bottlesRevision = _dirtyBottlesRevision;
    if ((collectionRevision != null || bottlesRevision != null) &&
        (collectionRevision == null || collectionRevision <= through) &&
        (bottlesRevision == null || bottlesRevision <= through)) {
      final collection = _collection ?? const <String>{};
      final bottles = _bottles;
      try {
        await _db.transaction(() async {
          if (bottlesRevision != null) {
            await (_db.delete(
              _db.bottleRows,
            )..where((t) => t.perfumeId.isNotIn(_unreadableBottles))).go();
            await _db.batch(
              (b) => b.insertAllOnConflictUpdate(_db.bottleRows, _bottleRowsOf(bottles)),
            );
          }
          if (collectionRevision != null) {
            await _db.delete(_db.collectionRows).go();
            await _db.batch((b) => b.insertAll(_db.collectionRows, _collectionRowsOf(collection)));
            await _setMeta(_collectionSetKey, '1');
          }
        });
        if (_dirtyCollectionRevision == collectionRevision) _dirtyCollectionRevision = null;
        if (bottlesRevision != null) _unreadableBottles.removeAll(bottles.keys);
        if (_dirtyBottlesRevision == bottlesRevision) _dirtyBottlesRevision = null;
      } catch (error, stackTrace) {
        _recordWriteError(error, stackTrace);
      }
    }

    await _persistDirtyPerfumePhotos(through);
    if (!hasUnsavedWrites) _setWriteError(null);
  }

  Future<void> _persistLog(String id, SprayLog? log, int revision) async {
    final oldName = _logPhotoNames[id];
    if (log == null) {
      await _db.transaction(() async {
        await (_db.delete(_db.logRows)..where((t) => t.id.equals(id))).go();
      });
      _logPhotoNames.remove(id);
      if (_dirtyLogRevisions[id] == revision) {
        _dirtyLogs.remove(id);
        _dirtyLogRevisions.remove(id);
      }
      if (oldName != null) await _deletePhotoIfUnreferenced(oldName);
      return;
    }

    final createdFiles = <String>{};
    var name = oldName;
    Object? photoError;
    if (log.photoBase64 != null) {
      try {
        final written = await _writePhoto('log', id, log.photoBase64!, newFiles: createdFiles);
        if (written == null) {
          photoError = StateError('The selected log photo is not valid.');
        } else {
          name = written;
        }
      } catch (error) {
        photoError = error;
      }
    } else {
      name = _existingPhotoName(log, oldName);
    }

    try {
      await _db.transaction(() async {
        await _db.into(_db.logRows).insertOnConflictUpdate(_logRow(log, name));
      });
    } catch (_) {
      for (final created in createdFiles) {
        await _deleteQuietly(created);
      }
      rethrow;
    }

    _logPhotoNames[id] = name;
    if (photoError == null && _dirtyLogRevisions[id] == revision) {
      _dirtyLogs.remove(id);
      _dirtyLogRevisions.remove(id);
    } else if (photoError != null) {
      for (final created in createdFiles) {
        await _deleteQuietly(created);
      }
      _recordWriteError(photoError, StackTrace.current);
    }
    if (oldName != null && oldName != name) await _deletePhotoIfUnreferenced(oldName);
  }

  Future<void> _persistDirtyPerfumePhotos(int through) async {
    if (_dirtyPerfumePhotos.isEmpty) return;
    final revisions = {
      for (final entry in _dirtyPerfumePhotoRevisions.entries)
        if (entry.value <= through) entry.key: entry.value,
    };
    final requested = {for (final id in revisions.keys) id: _dirtyPerfumePhotos[id]};
    final prepared = <String, ({String? value, String? name})>{};
    final createdById = <String, Set<String>>{};
    for (final id in requested.keys) {
      final value = requested[id];
      if (value == null) {
        prepared[id] = (value: null, name: null);
        continue;
      }
      final itemCreatedFiles = <String>{};
      try {
        final name = await _writePhoto('bottle', id, value, newFiles: itemCreatedFiles);
        if (name == null) throw StateError('The selected bottle photo is not valid.');
        createdById[id] = itemCreatedFiles;
        prepared[id] = (value: value, name: name);
      } catch (error, stackTrace) {
        for (final created in itemCreatedFiles) {
          await _deleteQuietly(created);
        }
        _recordWriteError(error, stackTrace);
      }
    }
    if (prepared.isEmpty) return;

    Future<void> writeRows(Map<String, ({String? value, String? name})> actions) async {
      await _db.transaction(() async {
        await _db.batch((batch) {
          for (final entry in actions.entries) {
            if (entry.value.name == null) {
              batch.deleteWhere(_db.perfumePhotoRows, (table) => table.perfumeId.equals(entry.key));
            }
          }
          final rows = [
            for (final entry in actions.entries)
              if (entry.value.name != null)
                PerfumePhotoRowsCompanion.insert(perfumeId: entry.key, file: entry.value.name!),
          ];
          if (rows.isNotEmpty) batch.insertAllOnConflictUpdate(_db.perfumePhotoRows, rows);
        });
      });
    }

    final committedPhotos = Map<String, String>.from(_perfumePhotos);
    final stale = <String>{};
    void applyCommitted(String id, ({String? value, String? name}) action) {
      final oldName = _perfumePhotoNames[id];
      if (action.name == null) {
        _perfumePhotoNames.remove(id);
      } else {
        _perfumePhotoNames[id] = action.name!;
      }
      if (oldName != null && oldName != action.name) stale.add(oldName);
      _unreadableBottlePhotos.remove(id);
      if (_dirtyPerfumePhotoRevisions[id] == revisions[id]) {
        if (action.value == null) {
          committedPhotos.remove(id);
        } else {
          committedPhotos[id] = action.value!;
        }
        _dirtyPerfumePhotos.remove(id);
        _dirtyPerfumePhotoRevisions.remove(id);
      }
    }

    try {
      await writeRows(prepared);
      for (final entry in prepared.entries) {
        applyCommitted(entry.key, entry.value);
      }
    } catch (_) {
      for (final entry in prepared.entries) {
        try {
          await writeRows({entry.key: entry.value});
          applyCommitted(entry.key, entry.value);
        } catch (error, stackTrace) {
          for (final created in createdById[entry.key] ?? const <String>{}) {
            await _deleteQuietly(created);
          }
          _recordWriteError(error, stackTrace);
        }
      }
    }

    _perfumePhotos = Map.unmodifiable(committedPhotos);
    for (final name in stale) {
      await _deletePhotoIfUnreferenced(name);
    }
  }

  @override
  void writeLogs(List<SprayLog> next) {
    final previous = {for (final log in _logs) log.id: log};
    final nextById = {for (final log in next) log.id: log};
    for (final log in next) {
      if (identical(previous[log.id], log) && !_dirtyLogs.containsKey(log.id)) continue;
      final revision = ++_revision;
      _dirtyLogs[log.id] = log;
      _dirtyLogRevisions[log.id] = revision;
    }
    for (final id in {...previous.keys, ..._dirtyLogs.keys}) {
      if (nextById.containsKey(id)) continue;
      if (!previous.containsKey(id) && !_dirtyLogs.containsKey(id)) continue;
      final revision = ++_revision;
      _dirtyLogs[id] = null;
      _dirtyLogRevisions[id] = revision;
    }
    _logs = List.unmodifiable(next);
    if (_dirtyLogs.isNotEmpty) _enqueueDirtyWrites();
  }

  @override
  void writePerfumes(List<Perfume> perfumes, {required bool archived}) {
    final copy = List<Perfume>.unmodifiable(perfumes);
    if (archived) {
      _archived = copy;
      _archivedRevision = ++_revision;
    } else {
      _perfumes = copy;
      _perfumesRevision = ++_revision;
    }
    _dirtyPerfumeTables.add(archived);
    _dirtyPerfumeRevisions[archived] = archived ? _archivedRevision : _perfumesRevision;
    _enqueueDirtyWrites();
  }

  @override
  void writeCombos(List<LayeringCombo> combos) {
    _combos = List.unmodifiable(combos);
    _combosRevision = ++_revision;
    _dirtyCombosRevision = _combosRevision;
    _enqueueDirtyWrites();
  }

  @override
  void writeCollection(Set<String> ids) {
    _collection = Set.unmodifiable(ids);
    _collectionRevision = ++_revision;
    _dirtyCollectionRevision = _collectionRevision;
    _enqueueDirtyWrites();
  }

  @override
  void writeBottleSettings(Map<String, BottleSetting> settings) {
    _bottles = Map.unmodifiable(settings);
    _bottlesRevision = ++_revision;
    _dirtyBottlesRevision = _bottlesRevision;
    _enqueueDirtyWrites();
  }

  @override
  void writePerfumePhotos(Map<String, String> photos) {
    final previous = Map<String, String>.from(_perfumePhotos);
    for (final entry in _dirtyPerfumePhotos.entries) {
      if (entry.value == null) {
        previous.remove(entry.key);
      } else {
        previous[entry.key] = entry.value!;
      }
    }
    final accepted = <String, String>{};
    for (final entry in photos.entries) {
      if (SprayLog.isValidPhotoBase64(entry.value)) {
        accepted[entry.key] = entry.value;
      } else if (previous[entry.key] != null) {
        accepted[entry.key] = previous[entry.key]!;
      }
    }
    for (final id in {...previous.keys, ...accepted.keys}) {
      final oldValue = previous[id];
      final nextValue = accepted[id];
      if (oldValue == nextValue && previous.containsKey(id) == accepted.containsKey(id)) continue;
      final revision = ++_revision;
      _dirtyPerfumePhotos[id] = accepted[id];
      _dirtyPerfumePhotoRevisions[id] = revision;
    }
    if (_dirtyPerfumePhotos.isNotEmpty) _enqueueDirtyWrites();
  }

  @override
  Future<void> replaceAllFromBackup({
    required List<SprayLog> logs,
    required Set<String> collection,
    required Map<String, BottleSetting> bottleSettings,
    required List<Perfume> customPerfumes,
    required List<Perfume> archivedPerfumes,
    required Map<String, String> perfumePhotos,
    required List<LayeringCombo> layeringCombos,
    required bool photosIncluded,
    Map<String, Object?> settings = const {},
  }) {
    final cutoff = _revision;
    final copiedLogs = List<SprayLog>.unmodifiable(logs);
    final logsAtRequest = List<SprayLog>.unmodifiable(_logs);
    final copiedCollection = Set<String>.unmodifiable(collection);
    final copiedBottles = Map<String, BottleSetting>.unmodifiable(bottleSettings);
    final copiedPerfumes = List<Perfume>.unmodifiable(customPerfumes);
    final copiedArchived = List<Perfume>.unmodifiable(archivedPerfumes);
    final copiedPhotos = Map<String, String>.unmodifiable(perfumePhotos);
    final copiedCombos = List<LayeringCombo>.unmodifiable(layeringCombos);
    final task = _pending.then(
      (_) => _replaceAllFromBackup(
        logs: copiedLogs,
        collection: copiedCollection,
        bottleSettings: copiedBottles,
        customPerfumes: copiedPerfumes,
        archivedPerfumes: copiedArchived,
        perfumePhotos: copiedPhotos,
        layeringCombos: copiedCombos,
        photosIncluded: photosIncluded,
        settings: settings,
        cutoff: cutoff,
        logsAtRequest: logsAtRequest,
      ),
    );
    _pending = task.then<void>((_) {}, onError: (Object error, StackTrace stackTrace) {});
    return task;
  }

  Future<void> _replaceAllFromBackup({
    required List<SprayLog> logs,
    required Set<String> collection,
    required Map<String, BottleSetting> bottleSettings,
    required List<Perfume> customPerfumes,
    required List<Perfume> archivedPerfumes,
    required Map<String, String> perfumePhotos,
    required List<LayeringCombo> layeringCombos,
    required bool photosIncluded,
    required Map<String, Object?> settings,
    required int cutoff,
    required List<SprayLog> logsAtRequest,
  }) async {
    final createdFiles = <String>{};
    try {
      final oldFileNames = {..._logPhotoNames.values.nonNulls, ..._perfumePhotoNames.values};
      final knownLogIds = _logPhotoNames.keys.toList();
      final targetNames = <String, String?>{};
      final targetLogs = <SprayLog>[];
      final targetLogRows = <LogRowsCompanion>[];
      for (final log in logs) {
        String? photoName;
        if (photosIncluded && log.photoBase64 != null) {
          photoName = await _writePhoto('log', log.id, log.photoBase64!, newFiles: createdFiles);
          if (photoName == null) throw StateError('The backup contains an invalid log photo.');
        } else if (photosIncluded && log.photoFile != null) {
          photoName = await _takePhoto(log.id, File(log.photoFile!), newFiles: createdFiles);
        } else if (!photosIncluded) {
          photoName = _logPhotoNames[log.id];
        }
        targetNames[log.id] = photoName;
        final safeFile = photoName == null ? null : _safeFile(photoName);
        targetLogs.add(
          _withoutInlinePhoto(
            log,
            photosIncluded || safeFile?.existsSync() == true ? safeFile?.path : null,
          ),
        );
        targetLogRows.add(_logRow(log, photoName));
      }
      final nextLogs = sortLogsNewestFirst(targetLogs);
      final nextCollection = Set<String>.unmodifiable(collection);
      final nextBottles = Map<String, BottleSetting>.unmodifiable(bottleSettings);
      final nextPerfumes = List<Perfume>.unmodifiable(customPerfumes);
      final nextArchived = List<Perfume>.unmodifiable(archivedPerfumes);
      final nextCombos = List<LayeringCombo>.unmodifiable(layeringCombos);
      final nextPhotos = Map<String, String>.from(photosIncluded ? perfumePhotos : _perfumePhotos);
      final nextPhotoNames = <String, String>{};
      if (!photosIncluded) nextPhotoNames.addAll(_perfumePhotoNames);
      final perfumePhotoRows = <PerfumePhotoRowsCompanion>[];
      if (photosIncluded) {
        for (final entry in nextPhotos.entries) {
          final name = await _writePhoto('bottle', entry.key, entry.value, newFiles: createdFiles);
          if (name == null) throw StateError('The backup contains an invalid bottle photo.');
          nextPhotoNames[entry.key] = name;
          perfumePhotoRows.add(PerfumePhotoRowsCompanion.insert(perfumeId: entry.key, file: name));
        }
      }
      final perfumeRows = [
        ..._perfumeRowsOf(nextPerfumes, archived: false),
        ..._perfumeRowsOf(nextArchived, archived: true),
      ];
      final comboRows = _comboRowsOf(nextCombos);
      final collectionRows = _collectionRowsOf(nextCollection);
      final bottleRows = _bottleRowsOf(nextBottles);
      final committedPhotos = Map<String, String>.unmodifiable(nextPhotos);
      final committedLogNames = Map<String, String?>.from(targetNames);
      final committedPerfumeNames = Map<String, String>.from(nextPhotoNames);

      // 읽지 못한 원본과 ID가 겹치면 지우거나 덮어쓰지 않고, 이름표만 바꿔 옆에 남겨 둡니다.
      // 예전에는 여기서 복원 전체가 실패해, 온전한 백업이 있어도 되돌릴 방법이 없었습니다.
      final setAside = _unreadableLogs.intersection(targetNames.keys.toSet());

      await _db.transaction(() async {
        for (final id in setAside) {
          await _db.customStatement('UPDATE OR REPLACE log_rows SET id = ? WHERE id = ?', [
            '$_setAsidePrefix$id',
            id,
          ]);
        }
        await _db.batch((batch) {
          // 한 문장에 넣을 수 있는 변수 수에 한도가 있어 나눠 지웁니다.
          for (var i = 0; i < knownLogIds.length; i += 500) {
            final ids = knownLogIds.sublist(i, math.min(i + 500, knownLogIds.length));
            batch.deleteWhere(_db.logRows, (table) => table.id.isIn(ids));
          }
          batch.insertAll(_db.logRows, targetLogRows);
          batch.deleteWhere(_db.perfumeRows, (table) => const Constant(true));
          batch.insertAll(_db.perfumeRows, perfumeRows);
          batch.deleteWhere(_db.comboRows, (table) => const Constant(true));
          batch.insertAll(_db.comboRows, comboRows);
          batch.deleteWhere(_db.collectionRows, (table) => const Constant(true));
          batch.insertAll(_db.collectionRows, collectionRows);
          batch.deleteWhere(_db.bottleRows, (table) => const Constant(true));
          batch.insertAll(_db.bottleRows, bottleRows);
          if (photosIncluded) {
            batch.deleteWhere(_db.perfumePhotoRows, (table) => const Constant(true));
            batch.insertAll(_db.perfumePhotoRows, perfumePhotoRows);
          }
        });
        await _setMeta(_collectionSetKey, '1');
        if (photosIncluded) await _setMeta(_legacyPhotosReplacedKey, '1');
        if (settings.isNotEmpty) await _setMeta(_restoredSettingsKey, jsonEncode(settings));
      });

      // DB 커밋 이후에는 메모리 참조만 교체합니다. 이후 사진 삭제는 실패해도 복원을 취소하지 않습니다.
      final baselineById = {for (final log in logsAtRequest) log.id: log};
      final currentById = {for (final log in _logs) log.id: log};
      final mergedById = {for (final log in nextLogs) log.id: log};
      for (final id in {...baselineById.keys, ...currentById.keys, ..._dirtyLogs.keys}) {
        final before = baselineById[id];
        final current = currentById[id];
        if (identical(before, current)) {
          final revision = _dirtyLogRevisions[id];
          if (revision != null && revision > cutoff) {
            _dirtyLogRevisions.remove(id);
            _dirtyLogs.remove(id);
          }
          continue;
        }
        // 실제 변경분은 복원 뒤에 대기 중인 writeLogs가 DB에 반영합니다.
        if (current == null) {
          mergedById.remove(id);
        } else {
          mergedById[id] = current;
        }
      }
      _logs = sortLogsNewestFirst(mergedById.values.toList());
      // 다음 쓰기가 성공할 때까지 실제 DB가 참조하는 복원 사진 이름을 유지합니다.
      _logPhotoNames = committedLogNames;
      if (_collectionRevision <= cutoff) _collection = nextCollection;
      if (_bottlesRevision <= cutoff) _bottles = nextBottles;
      if (_perfumesRevision <= cutoff) _perfumes = nextPerfumes;
      if (_archivedRevision <= cutoff) _archived = nextArchived;
      if (_combosRevision <= cutoff) _combos = nextCombos;
      _perfumePhotos = committedPhotos;
      _perfumePhotoNames = committedPerfumeNames;
      _clearDirtyThrough(cutoff);
      _setWriteError(null);
      // 향수·조합·병 설정은 통째로 바뀌었으니, 읽지 못한 줄은 ID가 겹치지 않은 기록에만 남습니다.
      _unreadableLogs.removeAll(setAside);
      _unreadablePerfumes[false]!.clear();
      _unreadablePerfumes[true]!.clear();
      _unreadableCombos.clear();
      _unreadableBottles.clear();
      if (photosIncluded) {
        _unreadableBottlePhotos.clear();
        _badPhotoLogs.clear();
      }

      final stale = oldFileNames.difference({
        ..._logPhotoNames.values.nonNulls,
        ...nextPhotoNames.values,
      });
      if (stale.isNotEmpty) {
        try {
          await _deletePhotosExcept(await _referencedPhotoNames(), stale);
        } catch (_) {}
      }
      await _notifyStorageDirReady();
    } catch (_) {
      for (final name in createdFiles) {
        await _deleteQuietly(name);
      }
      rethrow;
    }
  }

  void _clearDirtyThrough(int cutoff) {
    for (final id in _dirtyLogRevisions.keys.toList()) {
      if (_dirtyLogRevisions[id]! <= cutoff) {
        _dirtyLogRevisions.remove(id);
        _dirtyLogs.remove(id);
      }
    }
    for (final archived in _dirtyPerfumeRevisions.keys.toList()) {
      if (_dirtyPerfumeRevisions[archived]! <= cutoff) {
        _dirtyPerfumeRevisions.remove(archived);
        _dirtyPerfumeTables.remove(archived);
      }
    }
    if (_dirtyCombosRevision case final value? when value <= cutoff) _dirtyCombosRevision = null;
    if (_dirtyCollectionRevision case final value? when value <= cutoff) {
      _dirtyCollectionRevision = null;
    }
    if (_dirtyBottlesRevision case final value? when value <= cutoff) {
      _dirtyBottlesRevision = null;
    }
    for (final id in _dirtyPerfumePhotoRevisions.keys.toList()) {
      if (_dirtyPerfumePhotoRevisions[id]! <= cutoff) {
        _dirtyPerfumePhotoRevisions.remove(id);
        _dirtyPerfumePhotos.remove(id);
      }
    }
  }

  static SprayLog _withoutInlinePhoto(SprayLog log, String? filePath) {
    final body = log.toJson()..remove('photo_base64');
    return SprayLog.fromJson(Map<String, dynamic>.from(body)).withPhotoFile(filePath);
  }
  // ── 줄 만들기 ─────────────────────────────────────────────────────────────

  static LogRowsCompanion _logRow(SprayLog l, String? photoName) => LogRowsCompanion.insert(
    id: l.id,
    perfumeId: l.perfumeId,
    sprayedAt: l.sprayedAt.millisecondsSinceEpoch,
    body: jsonEncode(l.toJson()..remove('photo_base64')),
    photoFile: Value(photoName),
  );

  static List<PerfumeRowsCompanion> _perfumeRowsOf(List<Perfume> list, {required bool archived}) {
    // 같은 id가 두 번 있으면 뒤의 것만 남깁니다(기본 키가 겹치지 않게).
    final byId = {for (final p in list) p.id: p};
    var i = 0;
    return [
      for (final p in byId.values)
        PerfumeRowsCompanion.insert(
          id: p.id,
          archived: archived,
          position: i++,
          body: jsonEncode(p.toJson()),
        ),
    ];
  }

  static List<ComboRowsCompanion> _comboRowsOf(List<LayeringCombo> list) {
    final byId = {for (final c in list) c.id: c};
    var i = 0;
    return [
      for (final c in byId.values)
        ComboRowsCompanion.insert(id: c.id, position: i++, body: jsonEncode(c.toJson())),
    ];
  }

  static List<CollectionRowsCompanion> _collectionRowsOf(Set<String> ids) {
    var i = 0;
    return [for (final id in ids) CollectionRowsCompanion.insert(perfumeId: id, position: i++)];
  }

  static List<BottleRowsCompanion> _bottleRowsOf(Map<String, BottleSetting> settings) => [
    for (final e in settings.entries)
      BottleRowsCompanion.insert(perfumeId: e.key, body: jsonEncode(e.value.toJson())),
  ];

  // ── 사진 파일 ─────────────────────────────────────────────────────────────

  static final _safePhotoFileName = RegExp(r'^[A-Za-z0-9_-]+\.img$');

  /// 사진 폴더 안의 안전한 평면 파일 이름(`*.img`)만 허용합니다(경로 이탈 방지).
  File? _safeFile(String name) {
    if (!_safePhotoFileName.hasMatch(name)) return null;
    final candidate = File('${_photoDir.path}${Platform.pathSeparator}$name');
    final root = _photoDir.absolute.path;
    final abs = candidate.absolute.path;
    final prefix = root.endsWith(Platform.pathSeparator) ? root : '$root${Platform.pathSeparator}';
    if (!abs.startsWith(prefix)) return null;
    return candidate;
  }

  static String _nameOf(String path) => path.substring(path.lastIndexOf(RegExp(r'[\\/]')) + 1);

  /// 사진을 파일로 쓰고 이름을 돌려줍니다. 읽을 수 없는 사진이거나 너무 크면 null.
  /// 기존 파일은 절대 덮어쓰지 않고, 같은 이름이 손상되어 있으면 다른 이름을 고릅니다.
  Future<String?> _writePhoto(
    String kind,
    String id,
    String base64Photo, {
    Set<String>? newFiles,
  }) async {
    if (base64Photo.length > SprayLog.maxPhotoBase64Chars) return null;
    Uint8List bytes;
    try {
      bytes = base64Decode(base64Photo);
    } catch (_) {
      return null;
    }
    if (bytes.isEmpty || bytes.length > SprayLog.maxPhotoBytes) return null;
    return _storePhoto(kind, id, bytes, newFiles: newFiles);
  }

  /// 백업에서 풀어 둔 기록 사진을 사진 폴더로 옮기고 이름을 돌려줍니다.
  Future<String> _takePhoto(String id, File staged, {required Set<String> newFiles}) async {
    final bytes = await staged.readAsBytes();
    if (bytes.isEmpty || bytes.length > SprayLog.maxPhotoBytes) {
      throw StateError('The backup contains an invalid log photo.');
    }
    final name = await _storePhoto('log', id, bytes, newFiles: newFiles, staged: staged);
    return name ?? (throw StateError('The backup contains an invalid log photo.'));
  }

  /// [staged]가 있으면 새로 쓰지 않고 그 파일을 옮깁니다(사진이 많아도 저장 공간을 두 배로 쓰지 않음).
  Future<String?> _storePhoto(
    String kind,
    String id,
    Uint8List bytes, {
    Set<String>? newFiles,
    File? staged,
  }) async {
    if (!_photoDir.existsSync()) {
      await _photoDir.create(recursive: true);
      await _notifyStorageDirReady();
    }
    final safeId = id.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_');
    final short = safeId.length > 48 ? safeId.substring(0, 48) : safeId;
    final base = '${kind}_${short}_${_hash(utf8.encode(id))}_${_hash(bytes)}';
    for (var suffix = 0; suffix <= 100; suffix++) {
      final name = '$base${suffix == 0 ? '' : '_$suffix'}.img';
      final file = _safeFile(name);
      if (file == null) return null;
      final type = FileSystemEntity.typeSync(file.path, followLinks: false);
      if (type != FileSystemEntityType.notFound) {
        if (type == FileSystemEntityType.file) {
          try {
            final existingBytes = file.readAsBytesSync();
            if (existingBytes.length == bytes.length && _sameBytes(existingBytes, bytes)) {
              return name;
            }
          } catch (_) {}
        }
        continue;
      }
      if (staged != null) {
        try {
          await staged.rename(file.path);
          newFiles?.add(name);
          return name;
        } on FileSystemException {
          // 임시 폴더가 다른 저장 공간에 있으면 옮길 수 없습니다. 아래에서 새로 씁니다.
        }
      }
      await file.create(exclusive: true);
      newFiles?.add(name);
      await file.writeAsBytes(bytes, flush: true);
      return name;
    }
    throw FileSystemException('Could not allocate a unique photo file.', _photoDir.path);
  }

  /// DB의 어느 줄이든(읽지 못한 기록 포함) 가리키는 사진 이름.
  Future<Set<String>> _referencedPhotoNames() async {
    final logs = _db.selectOnly(_db.logRows)
      ..addColumns([_db.logRows.photoFile])
      ..where(_db.logRows.photoFile.isNotNull());
    final bottles = _db.selectOnly(_db.perfumePhotoRows)..addColumns([_db.perfumePhotoRows.file]);
    return {
      for (final row in await logs.get()) _nameOf(row.read(_db.logRows.photoFile)!),
      for (final row in await bottles.get()) _nameOf(row.read(_db.perfumePhotoRows.file)!),
    };
  }

  Future<void> _deletePhotoIfUnreferenced(String name) async {
    try {
      final candidate = _safeFile(name);
      if (candidate == null || !candidate.existsSync()) return;
      final referencedByLogs = await (_db.select(
        _db.logRows,
      )..where((t) => t.photoFile.equals(name))).get();
      if (referencedByLogs.isNotEmpty) return;
      final referencedByBottles = await (_db.select(
        _db.perfumePhotoRows,
      )..where((t) => t.file.equals(name))).get();
      if (referencedByBottles.isNotEmpty) return;
      if (_wantedByPendingLog(name)) return;
      await candidate.delete();
    } catch (_) {}
  }

  /// 아직 저장하지 않은 기록이 이 사진을 가리키는지(되돌리기).
  bool _wantedByPendingLog(String name) => _dirtyLogs.values.any((log) {
    final path = log?.photoFile;
    return path != null && _nameOf(path) == name;
  });

  /// [names] 가운데 [used]에 없는 사진을 지웁니다. 수천 장이어도 DB를 한 번만 읽으면 됩니다.
  Future<void> _deletePhotosExcept(Set<String> used, Iterable<String> names) async {
    for (final name in names) {
      if (!used.contains(name) && !_wantedByPendingLog(name)) await _deleteQuietly(name);
    }
  }

  static bool _sameBytes(List<int> left, List<int> right) {
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }

  Future<void> _deleteQuietly(String name) async {
    try {
      final file = _safeFile(name);
      if (file != null && file.existsSync()) await file.delete();
    } catch (_) {}
  }

  /// FNV-1a 32비트(파일 이름용, 보안 용도 아님).
  static String _hash(List<int> bytes) {
    var h = 0x811c9dc5;
    for (final b in bytes) {
      h = ((h ^ b) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }
}
