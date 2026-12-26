import 'dart:convert';

import 'package:flutter/foundation.dart' show ChangeNotifier, Listenable, ValueNotifier;

import 'package:shared_preferences/shared_preferences.dart';

import '../bottle_supply.dart';
import '../layering_combo.dart';
import '../models.dart';

/// 백업에 온전히 담을 수 없을 때 던집니다. 말없이 빼고 저장하지 않습니다.
class BackupPhotosUnavailable implements Exception {
  const BackupPhotosUnavailable([this.gaps]);

  /// 담을 수 없는 것. null이면 저장되지 않은 변경이 있거나 저장하는 동안 사진이 바뀐 경우입니다.
  final BackupGaps? gaps;
}

/// 파일 백업에 담을 수 없는 것. 무엇이 빠지는지 보여 주고 사용자가 "빼고 저장"을 고르게 합니다.
class BackupGaps {
  const BackupGaps({
    this.photoLogs = const [],
    this.bottlePhotos = 0,
    this.logs = 0,
    this.others = 0,
  });

  /// 사진을 찾거나 읽지 못한 기록(글과 횟수는 담깁니다).
  final List<SprayLog> photoLogs;

  /// 읽지 못한 '내 병 사진' 수.
  final int bottlePhotos;

  /// 읽지 못한 기록 수.
  final int logs;

  /// 읽지 못한 직접 등록 향수·조합·병 설정 수.
  final int others;

  bool get isEmpty => photoLogs.isEmpty && bottlePhotos == 0 && logs == 0 && others == 0;
}

/// 다이어리 데이터(기록·사진·컬렉션·직접 등록 향수·조합·병 설정)를 읽고 쓰는 자리.
///
/// 화면 상태는 읽기를 기다리지 않도록, 읽기는 모두 바로 돌려줍니다.
/// - [PrefsDiaryStore]: shared_preferences에 JSON으로 저장(웹 미리보기·테스트, 예전 방식).
/// - `DriftDiaryStore`: SQLite(drift) + 사진 파일(Android·iOS).
///
/// 언어·테마·아바타·로그인 같은 작은 설정은 여기가 아니라 shared_preferences에 그대로 둡니다.
abstract class DiaryStore {
  /// 저장된 기록. 첨부 사진은 `photoBase64` 또는 `photoFile`로 붙어 있습니다.
  List<SprayLog> readLogs();

  /// 기록 전체를 [next]로 맞춥니다(바뀐 것만 씁니다).
  void writeLogs(List<SprayLog> next);

  /// 백업용: 파일로 저장된 사진까지 `photoBase64`로 채운 기록.
  /// [maxPhotoChars]를 넘거나 사진을 읽을 수 없으면 [BackupPhotosUnavailable]을 던집니다.
  Future<List<SprayLog>> readLogsWithPhotoData({int? maxPhotoChars});

  List<Perfume> readPerfumes({required bool archived});
  void writePerfumes(List<Perfume> perfumes, {required bool archived});

  List<LayeringCombo> readCombos();
  void writeCombos(List<LayeringCombo> combos);

  /// 한 번도 저장한 적이 없으면 null(처음 쓰는 사람에게 기본 컬렉션을 보여 주기 위함).
  Set<String>? readCollection();
  void writeCollection(Set<String> ids);

  Map<String, BottleSetting> readBottleSettings();
  void writeBottleSettings(Map<String, BottleSetting> settings);

  /// 향수 id → 내 병 사진(base64).
  Map<String, String> readPerfumePhotos();
  void writePerfumePhotos(Map<String, String> photos);

  /// 아직 쓰는 중인 저장이 끝날 때까지 기다립니다.
  Future<void> flush();

  /// 뒤에서 쓰다가 난 마지막 오류(없으면 null).
  Object? get lastWriteError => null;

  /// 아직 기기에 쓰지 못한 변경이 있는지. [flush] 뒤에도 그사이 새 변경이 들어오면 true일 수 있습니다.
  bool get hasUnsavedWrites => false;

  /// 기기의 일기 저장소를 열지 못해 이번 실행만 임시로 쓰는 저장소인지.
  bool get isFallback => false;

  /// 저장소에는 있지만 이 앱이 읽지 못해 화면과 백업에서 빠진 기록 수.
  int get unreadableLogCount => 0;

  /// 저장 오류가 바뀔 때 알립니다.
  Listenable get writeErrorListenable => _noWriteErrorChanges;

  /// 실패한 최신 메모리 값을 다시 저장합니다.
  Future<void> retryFailedWrites() async {}

  Map<String, Object?> _restoredSettings = const {};

  /// 마지막 복원이 넘긴 설정을 [prefs]에 쓰고 잊습니다. 쓰지 못한 키를 돌려줍니다.
  Future<Set<String>> applyRestoredSettings(SharedPreferences prefs) {
    final settings = _restoredSettings;
    _restoredSettings = const {};
    return writeSettings(prefs, settings);
  }

  /// 백업의 다이어리 데이터를 한 번에 교체합니다.
  ///
  /// [settings]는 아바타·테마처럼 여기가 아니라 shared_preferences에 둘 값입니다. 일기와 함께 적어 두기만
  /// 하고, 쓰는 것은 [applyRestoredSettings]가 합니다.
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
  }) async {
    writeLogs(logs);
    writeBottleSettings(bottleSettings);
    writePerfumes(customPerfumes, archived: false);
    writePerfumes(archivedPerfumes, archived: true);
    writeCollection(collection);
    if (photosIncluded) writePerfumePhotos(perfumePhotos);
    writeCombos(layeringCombos);
    await flush();
    // 일기 데이터를 쓰지 못한 경우에는 백업 날짜나 풀린 목록을 바꾸지 않습니다.
    if (hasUnsavedWrites || lastWriteError != null) throw StateError('Diary restore failed');
    _restoredSettings = settings;
  }
}

/// [settings]를 [prefs]에 씁니다(값이 null이면 지움). 쓰지 못한 키를 돌려줍니다.
Future<Set<String>> writeSettings(SharedPreferences prefs, Map<String, Object?> settings) async {
  final failed = <String>{};
  for (final MapEntry(:key, :value) in settings.entries) {
    try {
      final ok = await switch (value) {
        final String text => prefs.setString(key, text),
        final bool on => prefs.setBool(key, on),
        _ => prefs.remove(key),
      };
      if (!ok) failed.add(key);
    } catch (_) {
      failed.add(key);
    }
  }
  return failed;
}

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

/// 최신 기록이 앞에 오게 정렬합니다.
List<SprayLog> sortLogsNewestFirst(Iterable<SprayLog> logs) =>
    logs.toList()..sort((a, b) => b.sprayedAt.compareTo(a.sprayedAt));

final _noWriteErrorChanges = ChangeNotifier();

/// shared_preferences에 JSON으로 저장하는 예전 방식.
class PrefsDiaryStore extends DiaryStore {
  PrefsDiaryStore(this.prefs, {this.isFallback = false});

  final SharedPreferences prefs;

  @override
  final bool isFallback;

  static const logsKey = 'spray_logs_v1';

  /// 첨부 사진은 기록 목록 JSON과 따로, 기록마다 한 칸(`spray_photo_v1_<기록 id>`)에 저장합니다.
  /// 사진을 목록 안에 넣어 두면 기록을 하나 더하거나 지울 때마다 모든 사진(장당 수백 KB)을
  /// 다시 인코딩·전송·저장해야 해서, 사진이 쌓일수록 저장할 때 화면이 멈칫했습니다.
  static const photoKeyPrefix = 'spray_photo_v1_';
  static const customPerfumesKey = 'custom_perfumes_v1';
  static const archivedPerfumesKey = 'custom_perfumes_archived_v1';
  static const combosKey = 'layering_combos_v1';
  static const collectionKey = 'collection_v1';
  static const bottleSettingsKey = 'bottle_settings_v1';
  static const perfumePhotosKey = 'perfume_photos_v1';

  // SharedPreferences는 메모리부터 바꾸므로 캐시를 읽는 것으로 저장 성공을 확인할 수 없습니다.
  final _pending = <String, Future<void>>{};
  final _failed = <String, Object?>{};
  final _errors = ValueNotifier<Object?>(null);
  @override
  Listenable get writeErrorListenable => _errors;
  @override
  Object? get lastWriteError => _errors.value;
  @override
  bool get hasUnsavedWrites => _pending.isNotEmpty || _failed.isNotEmpty;

  void _write(String key, Object? value) {
    final write = Future<bool>.sync(
      () => switch (value) {
        final String text => prefs.setString(key, text),
        final List<String> ids => prefs.setStringList(key, ids),
        null => prefs.remove(key),
        _ => throw ArgumentError(),
      },
    );
    late final Future<void> pending;
    pending = write.catchError((Object _) => false).then((ok) {
      // 같은 키에 새 쓰기가 대기 중이면 가장 나중 값으로 판단합니다.
      if (_pending[key] != pending) return;
      _pending.remove(key);
      final hadError = _failed.isNotEmpty;
      if (ok) {
        _failed.remove(key);
      } else {
        _failed[key] = value;
      }
      if (hadError != _failed.isNotEmpty) {
        _errors.value = _failed.isEmpty ? null : StateError('Diary write failed');
      }
    });
    _pending[key] = pending;
  }

  @override
  Future<void> retryFailedWrites() {
    for (final entry in _failed.entries) {
      if (!_pending.containsKey(entry.key)) _write(entry.key, entry.value);
    }
    return flush();
  }

  static String photoKeyFor(String logId) => '$photoKeyPrefix$logId';

  /// 이 저장 방식이 쓰는 키인지(SQLite로 옮긴 뒤 지울 대상).
  static bool ownsKey(String key) =>
      key.startsWith(photoKeyPrefix) ||
      const {
        logsKey,
        customPerfumesKey,
        archivedPerfumesKey,
        combosKey,
        collectionKey,
        bottleSettingsKey,
        perfumePhotosKey,
      }.contains(key);

  @override
  List<SprayLog> readLogs() {
    final logs = <SprayLog>[];
    var inlinePhotos = false;
    for (final l in decodeStoredList(prefs, logsKey, SprayLog.fromJson)) {
      if (l.photoBase64 != null) {
        inlinePhotos = true;
        logs.add(l);
      } else {
        logs.add(l.withPhoto(prefs.getString(photoKeyFor(l.id))));
      }
    }
    final sorted = sortLogsNewestFirst(logs);
    // 사진이 목록 안에 들어 있던 예전 저장본은 한 번 나눠 저장합니다.
    if (inlinePhotos) _persistLogs(sorted);
    return sorted;
  }

  @override
  void writeLogs(List<SprayLog> next) {
    final withPhoto = {
      for (final l in next)
        if (l.photoBase64 != null) l.id,
    };
    for (final key in prefs.getKeys().toList()) {
      if (!key.startsWith(photoKeyPrefix)) continue;
      if (!withPhoto.contains(key.substring(photoKeyPrefix.length))) _write(key, null);
    }
    _persistLogs(next);
  }

  /// 바뀐 사진만 쓰고, 목록 JSON에는 사진을 빼고 저장합니다.
  void _persistLogs(List<SprayLog> logs) {
    for (final l in logs) {
      final photo = l.photoBase64;
      if (photo == null) continue;
      final key = photoKeyFor(l.id);
      if (prefs.getString(key) != photo) _write(key, photo);
    }
    _write(logsKey, jsonEncode([for (final l in logs) l.toJson()..remove('photo_base64')]));
  }

  @override
  Future<List<SprayLog>> readLogsWithPhotoData({int? maxPhotoChars}) async {
    final logs = readLogs();
    if (maxPhotoChars != null) {
      int remaining = maxPhotoChars;
      for (final log in logs) {
        remaining -= log.photoBase64?.length ?? 0;
        if (remaining < 0) throw const BackupPhotosUnavailable();
      }
    }
    return logs;
  }

  @override
  List<Perfume> readPerfumes({required bool archived}) =>
      decodeStoredList(prefs, archived ? archivedPerfumesKey : customPerfumesKey, Perfume.fromJson);

  @override
  void writePerfumes(List<Perfume> perfumes, {required bool archived}) => _write(
    archived ? archivedPerfumesKey : customPerfumesKey,
    jsonEncode([for (final p in perfumes) p.toJson()]),
  );

  @override
  List<LayeringCombo> readCombos() => decodeStoredList(prefs, combosKey, LayeringCombo.fromJson);

  @override
  void writeCombos(List<LayeringCombo> combos) =>
      _write(combosKey, jsonEncode([for (final c in combos) c.toJson()]));

  @override
  Set<String>? readCollection() =>
      prefs.getStringList(collectionKey)?.map(currentPerfumeId).toSet();

  @override
  void writeCollection(Set<String> ids) => _write(collectionKey, ids.toList());

  @override
  Map<String, BottleSetting> readBottleSettings() =>
      decodeBottleSettings(prefs.getString(bottleSettingsKey));

  @override
  void writeBottleSettings(Map<String, BottleSetting> settings) => _write(
    bottleSettingsKey,
    jsonEncode({for (final e in settings.entries) e.key: e.value.toJson()}),
  );

  @override
  Map<String, String> readPerfumePhotos() {
    final raw = prefs.getString(perfumePhotosKey);
    if (raw == null) return const {};
    try {
      final map = jsonDecode(raw) as Map;
      return withCurrentPerfumeIds({
        for (final e in map.entries)
          if (e.value case final String photo when photo.isNotEmpty) '${e.key}': photo,
      });
    } catch (_) {
      return const {};
    }
  }

  @override
  void writePerfumePhotos(Map<String, String> photos) =>
      _write(perfumePhotosKey, jsonEncode(photos));

  @override
  Future<void> flush() async {
    await Future.wait(_pending.values.toList());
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
    final current = {for (final log in readLogs()) log.id: log};
    return super.replaceAllFromBackup(
      logs: [
        for (final log in logs)
          if (!photosIncluded && log.photoBase64 == null)
            log.withPhoto(current[log.id]?.photoBase64)
          else
            log,
      ],
      collection: collection,
      bottleSettings: bottleSettings,
      customPerfumes: customPerfumes,
      archivedPerfumes: archivedPerfumes,
      perfumePhotos: perfumePhotos,
      layeringCombos: layeringCombos,
      photosIncluded: photosIncluded,
      settings: settings,
    );
  }
}

/// 병 설정 JSON(향수 id → 설정)을 읽습니다.
/// 망가진 향수 하나 때문에 다른 향수의 병 설정까지 잃지 않도록 하나씩 읽습니다.
Map<String, BottleSetting> decodeBottleSettings(String? raw) {
  if (raw == null) return const {};
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {}
  if (decoded is! Map) return const {};
  final out = <String, BottleSetting>{};
  for (final e in decoded.entries) {
    try {
      out['${e.key}'] = BottleSetting.fromJson(Map<String, dynamic>.from(e.value as Map));
    } catch (_) {}
  }
  return withCurrentPerfumeIds(out);
}
