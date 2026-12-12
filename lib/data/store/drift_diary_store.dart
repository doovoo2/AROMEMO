import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:shared_preferences/shared_preferences.dart';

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
class DriftDiaryStore implements DiaryStore {
  DriftDiaryStore._(this._db, this._photoDir);

  final DiaryDatabase _db;
  final Directory _photoDir;

  static const migratedKey = 'prefs_migrated_at';
  static const _collectionSetKey = 'collection_set';

  List<SprayLog> _logs = const [];

  /// 기록 id → 사진 파일 이름(없으면 null). 읽지 못한 줄은 건드리지 않도록 아는 id만 둡니다.
  final Map<String, String?> _logPhotoNames = {};
  List<Perfume> _perfumes = const [];
  List<Perfume> _archived = const [];
  List<LayeringCombo> _combos = const [];
  Set<String>? _collection;
  Map<String, BottleSetting> _bottles = const {};
  Map<String, String> _perfumePhotos = const {};
  final Map<String, String> _perfumePhotoNames = {};

  Future<void> _pending = Future.value();

  /// 뒤에서 쓰다가 난 마지막 오류(없으면 null). 테스트와 진단용.
  @override
  Object? lastWriteError;

  @override
  void clearLastWriteError() => lastWriteError = null;

  /// 저장소를 엽니다. [legacyPrefs]를 주면 예전 저장본을 한 번 옮기고 그 자리를 비웁니다.
  static Future<DriftDiaryStore> open({
    required DiaryDatabase db,
    required Directory photoDir,
    SharedPreferences? legacyPrefs,
  }) async {
    await photoDir.create(recursive: true);
    final store = DriftDiaryStore._(db, photoDir);
    if (legacyPrefs != null) await store._migrateFromPrefs(legacyPrefs);
    await store._load();
    return store;
  }

  Future<void> close() async {
    await flush();
    await _db.close();
  }

  // ── 옮기기 ────────────────────────────────────────────────────────────────

  Future<String?> _meta(String key) async {
    final row = await (_db.select(_db.metaRows)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _setMeta(String key, String value) => _db
      .into(_db.metaRows)
      .insertOnConflictUpdate(MetaRowsCompanion.insert(key: key, value: value));

  Future<void> _migrateFromPrefs(SharedPreferences prefs) async {
    final legacy = PrefsDiaryStore(prefs);
    if (await _meta(migratedKey) != null) {
      await _absorbStragglers(prefs, legacy);
      return;
    }
    final logs = legacy.readLogs();
    final perfumes = legacy.readPerfumes(archived: false);
    final archived = legacy.readPerfumes(archived: true);
    final combos = legacy.readCombos();
    final collection = legacy.readCollection();
    final bottles = legacy.readBottleSettings();
    final perfumePhotos = legacy.readPerfumePhotos();

    // 사진 파일을 먼저 씁니다. 중간에 실패하면 표에는 아무것도 들어가지 않고 다음 실행에 다시 합니다.
    final logPhotoNames = <String, String?>{
      for (final l in logs)
        if (l.photoBase64 case final photo?) l.id: await _writePhoto('log', l.id, photo),
    };
    final perfumePhotoNames = <String, String>{};
    for (final e in perfumePhotos.entries) {
      final name = await _writePhoto('bottle', e.key, e.value);
      if (name != null) perfumePhotoNames[e.key] = name;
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
      final haveLogs = {
        for (final row in await (_db.selectOnly(_db.logRows)..addColumns([_db.logRows.id])).get())
          row.read(_db.logRows.id),
      };
      for (final l in legacy.readLogs()) {
        if (haveLogs.contains(l.id)) continue;
        final photo = l.photoBase64;
        logRows.add(_logRow(l, photo == null ? null : await _writePhoto('log', l.id, photo)));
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
      final haveIds = {
        for (final r in await _db.select(_db.bottleRows).get()) r.perfumeId,
      };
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
      final haveIds = {
        for (final r in await _db.select(_db.perfumePhotoRows).get()) r.perfumeId,
      };
      for (final e in legacy.readPerfumePhotos().entries) {
        if (!haveIds.add(e.key)) continue;
        final name = await _writePhoto('bottle', e.key, e.value);
        if (name != null) {
          perfumePhotoRows.add(PerfumePhotoRowsCompanion.insert(perfumeId: e.key, file: name));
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
      try {
        final log = SprayLog.fromJson(Map<String, dynamic>.from(jsonDecode(row.body) as Map));
        final name = row.photoFile;
        final file = name == null ? null : _safeFile(name);
        final hasFile = file != null && file.existsSync();
        _logPhotoNames[row.id] = hasFile ? name : null;
        logs.add(hasFile ? log.withPhotoFile(file.path) : log);
      } catch (_) {
        // 읽지 못한 줄은 그대로 둡니다(지우지 않음). 나중에 되살릴 수 있습니다.
      }
    }
    _logs = sortLogsNewestFirst(logs);

    final perfumes = <Perfume>[];
    final archived = <Perfume>[];
    for (final row in perfumeRows) {
      try {
        final p = Perfume.fromJson(Map<String, dynamic>.from(jsonDecode(row.body) as Map));
        (row.archived ? archived : perfumes).add(p);
      } catch (_) {}
    }
    _perfumes = perfumes;
    _archived = archived;

    final combos = <LayeringCombo>[];
    for (final row in comboRows) {
      try {
        combos.add(LayeringCombo.fromJson(Map<String, dynamic>.from(jsonDecode(row.body) as Map)));
      } catch (_) {}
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
      } catch (_) {}
    }
    _bottles = bottles;

    final photos = <String, String>{};
    for (final row in perfumePhotoRows) {
      final file = _safeFile(row.file);
      if (file == null || !file.existsSync()) continue;
      try {
        photos[row.perfumeId] = base64Encode(await file.readAsBytes());
        _perfumePhotoNames[row.perfumeId] = row.file;
      } catch (_) {}
    }
    _perfumePhotos = photos;
  }

  @override
  List<SprayLog> readLogs() => _logs;

  @override
  Future<List<SprayLog>> readLogsWithPhotoData() async {
    await flush();
    final out = <SprayLog>[];
    for (final l in _logs) {
      final path = l.photoFile;
      if (l.photoBase64 != null || path == null) {
        out.add(l);
        continue;
      }
      final file = _safeFile(_nameOf(path));
      if (file == null) {
        out.add(l);
        continue;
      }
      try {
        out.add(l.withPhoto(base64Encode(await file.readAsBytes())));
      } catch (_) {
        out.add(l);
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
    _pending = _pending.then((_) => op()).catchError((Object e, StackTrace st) {
      lastWriteError = e;
      if (kDebugMode) debugPrint('DriftDiaryStore 저장 실패: $e\n$st');
    });
  }

  @override
  Future<void> flush() => _pending;

  @override
  void writeLogs(List<SprayLog> next) {
    final previous = {for (final l in _logs) l.id: l};
    final changed = [
      for (final l in next)
        if (!identical(previous[l.id], l)) l,
    ];
    final nextIds = {for (final l in next) l.id};
    final removed = [
      for (final id in previous.keys)
        if (!nextIds.contains(id)) id,
    ];
    _logs = List.unmodifiable(next);
    if (changed.isEmpty && removed.isEmpty) return;
    _enqueue(() async {
      final stale = <String>{};
      final rows = <LogRowsCompanion>[];
      for (final l in changed) {
        final old = _logPhotoNames[l.id];
        String? name;
        if (l.photoBase64 case final photo?) {
          name = await _writePhoto('log', l.id, photo);
        } else if (l.photoFile case final path?) {
          final candidate = _nameOf(path);
          name = _safePhotoFileName.hasMatch(candidate) ? candidate : null;
        }
        if (old != null && old != name) stale.add(old);
        _logPhotoNames[l.id] = name;
        rows.add(_logRow(l, name));
      }
      for (final id in removed) {
        final old = _logPhotoNames.remove(id);
        if (old != null) stale.add(old);
      }
      await _db.transaction(() async {
        await _db.batch((b) {
          b.insertAllOnConflictUpdate(_db.logRows, rows);
          if (removed.isNotEmpty) b.deleteWhere(_db.logRows, (t) => t.id.isIn(removed));
        });
      });
      // 표에서 빠진 뒤에 파일을 지웁니다. 다른 기록이 같은 파일을 쓰고 있으면 남깁니다.
      stale.removeAll(_logPhotoNames.values.nonNulls);
      for (final name in stale) {
        await _deleteQuietly(name);
      }
    });
  }

  @override
  void writePerfumes(List<Perfume> perfumes, {required bool archived}) {
    final copy = List<Perfume>.unmodifiable(perfumes);
    if (archived) {
      _archived = copy;
    } else {
      _perfumes = copy;
    }
    _enqueue(
      () => _db.transaction(() async {
        await (_db.delete(_db.perfumeRows)..where((t) => t.archived.equals(archived))).go();
        await _db.batch(
          (b) => b.insertAll(_db.perfumeRows, _perfumeRowsOf(copy, archived: archived)),
        );
      }),
    );
  }

  @override
  void writeCombos(List<LayeringCombo> combos) {
    final copy = List<LayeringCombo>.unmodifiable(combos);
    _combos = copy;
    _enqueue(
      () => _db.transaction(() async {
        await _db.delete(_db.comboRows).go();
        await _db.batch((b) => b.insertAll(_db.comboRows, _comboRowsOf(copy)));
      }),
    );
  }

  @override
  void writeCollection(Set<String> ids) {
    final copy = Set<String>.unmodifiable(ids);
    _collection = copy;
    _enqueue(
      () => _db.transaction(() async {
        await _db.delete(_db.collectionRows).go();
        await _db.batch((b) => b.insertAll(_db.collectionRows, _collectionRowsOf(copy)));
        await _setMeta(_collectionSetKey, '1');
      }),
    );
  }

  @override
  void writeBottleSettings(Map<String, BottleSetting> settings) {
    final copy = Map<String, BottleSetting>.unmodifiable(settings);
    _bottles = copy;
    _enqueue(
      () => _db.transaction(() async {
        await _db.delete(_db.bottleRows).go();
        await _db.batch((b) => b.insertAll(_db.bottleRows, _bottleRowsOf(copy)));
      }),
    );
  }

  @override
  void writePerfumePhotos(Map<String, String> photos) {
    final previous = _perfumePhotos;
    final copy = Map<String, String>.unmodifiable(photos);
    _perfumePhotos = copy;
    _enqueue(() async {
      final stale = <String>{};
      for (final id in previous.keys) {
        if (copy.containsKey(id)) continue;
        final old = _perfumePhotoNames.remove(id);
        if (old != null) stale.add(old);
        await (_db.delete(_db.perfumePhotoRows)..where((t) => t.perfumeId.equals(id))).go();
      }
      for (final e in copy.entries) {
        if (previous[e.key] == e.value && _perfumePhotoNames.containsKey(e.key)) continue;
        final name = await _writePhoto('bottle', e.key, e.value);
        final old = _perfumePhotoNames[e.key];
        if (old != null && old != name) stale.add(old);
        if (name == null) {
          _perfumePhotoNames.remove(e.key);
          await (_db.delete(_db.perfumePhotoRows)..where((t) => t.perfumeId.equals(e.key))).go();
        } else {
          _perfumePhotoNames[e.key] = name;
          await _db
              .into(_db.perfumePhotoRows)
              .insertOnConflictUpdate(
                PerfumePhotoRowsCompanion.insert(perfumeId: e.key, file: name),
              );
        }
      }
      stale.removeAll(_perfumePhotoNames.values);
      for (final name in stale) {
        await _deleteQuietly(name);
      }
    });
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
  static const int _maxPhotoBytes = 1024 * 1024; // 1 MB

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
  /// 이름에 내용 해시를 넣어, 같은 기록의 사진이 바뀌면 파일 이름도 바뀝니다(이미지 캐시가 헷갈리지 않게).
  Future<String?> _writePhoto(String kind, String id, String base64Photo) async {
    if (base64Photo.length > SprayLog.maxPhotoBase64Chars) return null;
    Uint8List bytes;
    try {
      bytes = base64Decode(base64Photo);
    } catch (_) {
      return null;
    }
    if (bytes.isEmpty || bytes.length > _maxPhotoBytes) return null;
    final safeId = id.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_');
    final short = safeId.length > 48 ? safeId.substring(0, 48) : safeId;
    final name = '${kind}_${short}_${_hash(utf8.encode(id))}_${_hash(bytes)}.img';
    final file = _safeFile(name);
    if (file == null) return null;
    if (!file.existsSync() || file.lengthSync() != bytes.length) {
      await file.writeAsBytes(bytes, flush: true);
    }
    return name;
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
