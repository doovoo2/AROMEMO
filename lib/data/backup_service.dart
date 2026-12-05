import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n.dart';
import '../core/theme/app_palette.dart';
import '../state/providers.dart';
import 'avatar.dart';
import 'bottle_supply.dart';
import 'layering_combo.dart';
import 'models.dart';

/// 기기 변경·재설치 시 사용자의 다이어리 데이터를 안전하게 옮기기 위한 JSON 백업 모델.
/// Android `allowBackup="false"`로 기기 외부 자동 유출을 막는 대신, 사용자가 직접
/// 백업 텍스트를 복사·복원할 수 있도록 제공합니다.
class DiaryBackupData {
  const DiaryBackupData({
    required this.exportedAt,
    required this.logs,
    required this.collection,
    required this.bottleSettings,
    required this.customPerfumes,
    required this.archivedPerfumes,
    required this.perfumePhotos,
    this.layeringCombos = const [],
    this.avatar,
    this.appPreset,
    this.photosIncluded = true,
  });

  static const String schemaTag = 'fragrance_diary_backup';
  static const int currentVersion = 1;

  /// 사진까지 담은 백업인지. 사진을 뺀 백업을 복원할 때는 기기에 있던 사진을 지우지 않습니다.
  /// (이 값이 없던 예전 백업은 늘 사진을 담았으므로 true로 읽습니다.)
  final bool photosIncluded;

  final DateTime exportedAt;
  final List<SprayLog> logs;
  final Set<String> collection;
  final Map<String, BottleSetting> bottleSettings;
  final List<Perfume> customPerfumes;
  final List<Perfume> archivedPerfumes;
  final Map<String, String> perfumePhotos;

  /// 내 레이어링 조합(이 값이 없던 예전 백업은 빈 목록).
  final List<LayeringCombo> layeringCombos;
  final Avatar? avatar;
  final AppPreset? appPreset;

  /// 현재 저장된 상태를 한 덩어리 백업 객체로 모읍니다.
  factory DiaryBackupData.fromPrefs(SharedPreferences prefs, {DateTime? now}) {
    final logs = <SprayLog>[];
    for (final l in decodeStoredList(prefs, LogsController.storageKey, SprayLog.fromJson)) {
      if (l.photoBase64 != null) {
        logs.add(l);
      } else {
        logs.add(l.withPhoto(prefs.getString(LogsController.photoKeyFor(l.id))));
      }
    }
    final collection = (prefs.getStringList('collection_v1') ?? const <String>[]).toSet();

    final bottleSettings = <String, BottleSetting>{};
    final rawSettings = prefs.getString('bottle_settings_v1');
    if (rawSettings != null) {
      try {
        final map = jsonDecode(rawSettings) as Map;
        for (final e in map.entries) {
          try {
            bottleSettings['${e.key}'] = BottleSetting.fromJson(
              Map<String, dynamic>.from(e.value as Map),
            );
          } catch (_) {}
        }
      } catch (_) {}
    }

    final customPerfumes = decodeStoredList(prefs, 'custom_perfumes_v1', Perfume.fromJson);
    final archivedPerfumes = decodeStoredList(
      prefs,
      'custom_perfumes_archived_v1',
      Perfume.fromJson,
    );

    final perfumePhotos = <String, String>{};
    final rawPhotos = prefs.getString(PerfumePhotosController.storageKey);
    if (rawPhotos != null) {
      try {
        final map = jsonDecode(rawPhotos) as Map;
        for (final e in map.entries) {
          if (e.value case final String v when v.isNotEmpty) {
            perfumePhotos['${e.key}'] = v;
          }
        }
      } catch (_) {}
    }

    Avatar? avatar;
    final rawAvatar = prefs.getString('avatar_v1');
    if (rawAvatar != null) {
      try {
        avatar = Avatar.fromJson(jsonDecode(rawAvatar) as Map<String, dynamic>);
      } catch (_) {}
    }

    final layeringCombos = decodeStoredList(
      prefs,
      LayeringCombosController.storageKey,
      LayeringCombo.fromJson,
    );

    final presetName = prefs.getString('app_preset_v1');
    final appPreset = presetName == null ? null : AppPreset.fromName(presetName);

    return DiaryBackupData(
      exportedAt: now ?? DateTime.now(),
      logs: logs,
      collection: collection,
      bottleSettings: bottleSettings,
      customPerfumes: customPerfumes,
      archivedPerfumes: archivedPerfumes,
      perfumePhotos: perfumePhotos,
      layeringCombos: layeringCombos,
      avatar: avatar,
      appPreset: appPreset,
    );
  }

  /// 백업 JSON 문자열로 직렬화합니다.
  String toJsonString({bool includePhotos = true}) {
    final map = <String, Object?>{
      'schema': schemaTag,
      'version': currentVersion,
      'exported_at': exportedAt.toIso8601String(),
      'photos_included': includePhotos,
      'logs': [
        for (final l in logs) includePhotos ? l.toJson() : (l.toJson()..remove('photo_base64')),
      ],
      'collection': collection.toList(),
      'bottle_settings': {for (final e in bottleSettings.entries) e.key: e.value.toJson()},
      'custom_perfumes': [for (final p in customPerfumes) p.toJson()],
      'archived_perfumes': [for (final p in archivedPerfumes) p.toJson()],
      if (includePhotos && perfumePhotos.isNotEmpty) 'perfume_photos': perfumePhotos,
      if (layeringCombos.isNotEmpty)
        'layering_combos': [for (final c in layeringCombos) c.toJson()],
      if (avatar != null) 'avatar': avatar!.toJson(),
      if (appPreset != null) 'app_preset': appPreset!.name,
    };
    return jsonEncode(map);
  }

  /// 백업 JSON 문자열을 검증하고 파싱합니다. 형식이 잘못되면 [FormatException]을 던집니다.
  factory DiaryBackupData.parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw FormatException(tr('백업 텍스트가 비어 있어요.', 'The backup text is empty.'));
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw FormatException(tr('올바른 JSON 형식이 아니에요.', 'This is not valid JSON.'));
    }
    if (decoded is! Map) {
      throw FormatException(tr('백업 데이터 구조가 올바르지 않아요.', 'The backup data structure is not valid.'));
    }
    if (decoded['schema'] != schemaTag) {
      throw FormatException(
        tr('Fragrance Diary 백업 데이터가 아니에요.', 'This is not Fragrance Diary backup data.'),
      );
    }
    final version = decoded['version'];
    if (version is! int || version < 1 || version > currentVersion) {
      throw FormatException(tr('지원하지 않는 백업 버전이에요.', 'This backup version is not supported.'));
    }

    final exportedAt = DateTime.tryParse('${decoded['exported_at'] ?? ''}') ?? DateTime.now();

    final logs = <SprayLog>[];
    if (decoded['logs'] is List) {
      for (final e in decoded['logs'] as List) {
        if (e is Map) {
          try {
            logs.add(SprayLog.fromJson(Map<String, dynamic>.from(e)));
          } catch (_) {}
        }
      }
    }

    final collection = <String>{};
    if (decoded['collection'] is List) {
      for (final e in decoded['collection'] as List) {
        if (e is String && e.isNotEmpty) collection.add(e);
      }
    }

    final bottleSettings = <String, BottleSetting>{};
    if (decoded['bottle_settings'] is Map) {
      for (final e in (decoded['bottle_settings'] as Map).entries) {
        if (e.value is Map) {
          try {
            bottleSettings['${e.key}'] = BottleSetting.fromJson(
              Map<String, dynamic>.from(e.value as Map),
            );
          } catch (_) {}
        }
      }
    }

    final customPerfumes = <Perfume>[];
    if (decoded['custom_perfumes'] is List) {
      for (final e in decoded['custom_perfumes'] as List) {
        if (e is Map) {
          try {
            customPerfumes.add(Perfume.fromJson(Map<String, dynamic>.from(e)));
          } catch (_) {}
        }
      }
    }

    final archivedPerfumes = <Perfume>[];
    if (decoded['archived_perfumes'] is List) {
      for (final e in decoded['archived_perfumes'] as List) {
        if (e is Map) {
          try {
            archivedPerfumes.add(Perfume.fromJson(Map<String, dynamic>.from(e)));
          } catch (_) {}
        }
      }
    }

    final perfumePhotos = <String, String>{};
    if (decoded['perfume_photos'] is Map) {
      for (final e in (decoded['perfume_photos'] as Map).entries) {
        if (e.value case final String v when v.isNotEmpty) {
          perfumePhotos['${e.key}'] = v;
        }
      }
    }

    final layeringCombos = <LayeringCombo>[];
    if (decoded['layering_combos'] is List) {
      for (final e in decoded['layering_combos'] as List) {
        if (e is Map) {
          try {
            layeringCombos.add(LayeringCombo.fromJson(Map<String, dynamic>.from(e)));
          } catch (_) {}
        }
      }
    }

    Avatar? avatar;
    if (decoded['avatar'] is Map) {
      try {
        avatar = Avatar.fromJson(Map<String, dynamic>.from(decoded['avatar'] as Map));
      } catch (_) {}
    }

    AppPreset? appPreset;
    if (decoded['app_preset'] is String) {
      appPreset = AppPreset.fromName(decoded['app_preset'] as String);
    }

    return DiaryBackupData(
      exportedAt: exportedAt,
      logs: logs,
      collection: collection,
      bottleSettings: bottleSettings,
      customPerfumes: customPerfumes,
      archivedPerfumes: archivedPerfumes,
      perfumePhotos: perfumePhotos,
      layeringCombos: layeringCombos,
      avatar: avatar,
      appPreset: appPreset,
      photosIncluded: decoded['photos_included'] != false,
    );
  }

  /// 검증된 백업 데이터를 [SharedPreferences]에 기록합니다.
  /// 사진을 뺀 백업([photosIncluded]가 false)이면 기기에 있던 기록 사진·내 병 사진은 그대로 둡니다.
  Future<void> restoreToPrefs(SharedPreferences prefs) async {
    // 1) 기존 분리 저장 사진 키 정리 후 새 기록 + 사진 저장
    final restoredIds = {for (final l in logs) l.id};
    for (final key in prefs.getKeys().toList()) {
      if (!key.startsWith(LogsController.photoKeyPrefix)) continue;
      final logId = key.substring(LogsController.photoKeyPrefix.length);
      if (photosIncluded || !restoredIds.contains(logId)) await prefs.remove(key);
    }
    for (final l in logs) {
      final photo = l.photoBase64;
      if (photo != null && photo.isNotEmpty) {
        await prefs.setString(LogsController.photoKeyFor(l.id), photo);
      }
    }
    await prefs.setString(
      LogsController.storageKey,
      jsonEncode([for (final l in logs) l.toJson()..remove('photo_base64')]),
    );
    await prefs.setBool(diarySamplesSeededKey, true);
    await prefs.setBool(diaryTwoMonthSeededKey, true);

    // 2) 내 컬렉션·병 설정·직접 등록 향수·내 병 사진
    await prefs.setStringList('collection_v1', collection.toList());
    await prefs.setString(
      'bottle_settings_v1',
      jsonEncode({for (final e in bottleSettings.entries) e.key: e.value.toJson()}),
    );
    await prefs.setString(
      'custom_perfumes_v1',
      jsonEncode([for (final p in customPerfumes) p.toJson()]),
    );
    await prefs.setString(
      'custom_perfumes_archived_v1',
      jsonEncode([for (final p in archivedPerfumes) p.toJson()]),
    );
    if (photosIncluded) {
      await prefs.setString(PerfumePhotosController.storageKey, jsonEncode(perfumePhotos));
    }
    await prefs.setString(
      LayeringCombosController.storageKey,
      jsonEncode([for (final c in layeringCombos) c.toJson()]),
    );

    // 3) 아바타·컬러 프리셋
    if (avatar != null) {
      await prefs.setString('avatar_v1', jsonEncode(avatar!.toJson()));
    } else {
      await prefs.remove('avatar_v1');
    }
    if (appPreset != null) {
      await prefs.setString('app_preset_v1', appPreset!.name);
    }
  }
}

/// 백업 복원 직후 모든 상태 프로바이더를 새 저장본으로 다시 읽어 화면에 즉시 반영합니다.
/// 복원은 비동기라 그사이 설정 시트가 닫힐 수 있으므로, 위젯이 아니라 컨테이너로 다시 읽힙니다.
void invalidateBackupProviders(ProviderContainer container) {
  container.invalidate(logsProvider);
  container.invalidate(collectionProvider);
  container.invalidate(bottleSettingsProvider);
  container.invalidate(customPerfumesProvider);
  container.invalidate(archivedPerfumesProvider);
  container.invalidate(perfumePhotosProvider);
  container.invalidate(layeringCombosProvider);
  container.invalidate(avatarProvider);
  container.invalidate(appPresetProvider);
}

/// 클립보드에 복사한 백업과, 그 백업에 사진이 들어 있는지.
typedef CopiedBackup = ({DiaryBackupData data, bool photosIncluded});

/// 백업을 클립보드로 복사합니다. 사진까지 담은 백업이 클립보드 한도(안드로이드는 약 1MB)를
/// 넘어 실패하면, 사진만 뺀 백업으로 한 번 더 시도합니다. 둘 다 실패하면 null.
Future<CopiedBackup?> copyBackupToClipboard(
  SharedPreferences prefs, {
  DateTime? now,
  Future<void> Function(String text)? write,
}) async {
  final writer = write ?? (text) => Clipboard.setData(ClipboardData(text: text));
  final backup = DiaryBackupData.fromPrefs(prefs, now: now);
  for (final includePhotos in const [true, false]) {
    try {
      await writer(backup.toJsonString(includePhotos: includePhotos));
      return (data: backup, photosIncluded: includePhotos);
    } catch (_) {
      // 다음(사진 뺀 백업)으로 다시 시도합니다.
    }
  }
  return null;
}
