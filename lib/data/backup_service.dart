import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n.dart';
import '../core/theme/app_palette.dart';
import '../state/next_wish_provider.dart';
import '../state/providers.dart';
import '../state/taste_card_providers.dart';
import 'avatar.dart';
import 'bottle_supply.dart';
import 'layering_combo.dart';
import 'models.dart';
import 'sample_logs.dart';
import 'store/diary_store.dart' show BackupPhotosUnavailable;
import 'taste_card.dart';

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
    this.extras = const {},
    this.photosIncluded = true,
    this.excludedPhotoCount = 0,
    this.skippedItemCount = 0,
    this.skippedLogCount = 0,
    this.exportDateKnown = true,
  });

  static const String schemaTag = 'fragrance_diary_backup';

  /// 뜻이 달라지는 항목을 새로 넣을 때만 올립니다. 올리면 예전 앱은 그 백업을 거부하고 업데이트를
  /// 안내합니다([BackupFromNewerApp]). 12-22 전에 만든 테스트 APK는 비밀번호를 확인하라고만 합니다.
  static const int currentVersion = 1;
  static const int maxRawChars = 15 * 1024 * 1024;
  // 카탈로그 전체와 직접 등록한 향수를 함께 담습니다. 용량 제한과 별개로 항목 수도 제한합니다.
  static const int maxLogs = 50000;
  static const int maxCollection = 50000;
  // 읽을 때도 검사합니다. 출시한 뒤에 올리면 예전 앱이 새 백업을 거절하므로 넉넉하게 둡니다.
  static const int maxCustomPerfumes = 2000;
  static const int maxPerfumePhotos = 2000;
  static const int maxCombos = 30;

  /// 사진까지 담은 백업인지. 사진을 뺀 백업을 복원할 때는 기기에 있던 사진을 지우지 않습니다.
  /// (이 값이 없던 예전 백업은 늘 사진을 담았으므로 true로 읽습니다.)
  final bool photosIncluded;

  /// 복원 시 읽을 수 없거나 한도를 넘어 제외되는 사진 수(기록 사진과 병 사진 합계).
  final int excludedPhotoCount;

  /// 파싱 중 제외한 망가진 비사진 항목 수([skippedLogCount] 포함).
  final int skippedItemCount;

  /// 그중 기록의 수.
  final int skippedLogCount;

  final DateTime exportedAt;

  /// 백업에 만든 날짜가 들어 있었는지. 없으면 [exportedAt]은 읽은 시각이라 화면에 보여 주지 않습니다.
  final bool exportDateKnown;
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

  /// 스티커북과 내 사진의 위치, 취향 카드와 다음 달 쪽지([extraKeys]).
  /// 이 값이 없던 예전 백업은 빈 값이고, 스티커는 복원한 기록에서 다시 셉니다.
  final Map<String, String> extras;

  static const Set<String> extraKeys = {
    TasteCardController.storageKey,
    NextWishController.storageKey,
    StickerBookController.storageKey,
    SeenStickersController.storageKey,
    StickerTitleController.storageKey,
    MyPhotoFrameController.storageKey,
    kShowMyPhotoKey,
  };
  static const int _maxExtraChars = 8000;

  static String? _checkedExtra(String key, String? value, {DateTime? now}) {
    if (key == NextWishController.storageKey) {
      final wishes = NextWishController.tryDecode(value);
      return wishes == null ? null : NextWishController.encode(wishes);
    }
    if (key != TasteCardController.storageKey) return value;
    final card = TasteCard.tryDecode(value, now: now);
    return card == null ? null : jsonEncode(card.toJson());
  }

  bool get _exceedsLimits =>
      logs.length > maxLogs ||
      collection.length > maxCollection ||
      bottleSettings.length > maxCollection ||
      customPerfumes.length > maxCustomPerfumes ||
      archivedPerfumes.length > maxCustomPerfumes ||
      layeringCombos.length > maxCombos ||
      perfumePhotos.length > maxPerfumePhotos;

  bool get _hasDuplicateIds =>
      logs.map((log) => log.id).toSet().length != logs.length ||
      customPerfumes.map((p) => p.id).toSet().length != customPerfumes.length ||
      archivedPerfumes.map((p) => p.id).toSet().length != archivedPerfumes.length ||
      layeringCombos.map((combo) => combo.id).toSet().length != layeringCombos.length;

  /// 현재 저장된 상태를 한 덩어리 백업 객체로 모읍니다(shared_preferences 저장 방식).
  factory DiaryBackupData.fromPrefs(SharedPreferences prefs, {DateTime? now}) {
    final store = PrefsDiaryStore(prefs);
    return DiaryBackupData._collect(store, prefs, store.readLogs(), now);
  }

  /// 원본 사진 경로는 앱 내부에서만 사용합니다. 파일에 경로를 직렬화하지 않습니다.
  factory DiaryBackupData.fileSnapshot(
    DiaryStore store,
    SharedPreferences prefs,
    List<SprayLog> verifiedLogs,
  ) {
    final data = DiaryBackupData._collect(store, prefs, verifiedLogs, null);
    if (data._exceedsLimits ||
        data._hasDuplicateIds ||
        (prefs.containsKey(_avatarKey) && data.avatar == null)) {
      throw const FormatException('Incomplete diary');
    }
    return data;
  }

  /// [store]에 저장된 상태를 백업 객체로 모읍니다. 파일로 저장된 사진까지 읽어 담습니다.
  static Future<DiaryBackupData> fromStore(
    DiaryStore store,
    SharedPreferences prefs, {
    DateTime? now,
  }) async {
    await store.flush();
    final photos = store.readPerfumePhotos();
    var remaining = maxRawChars;
    for (final photo in photos.values) {
      remaining -= photo.length;
    }
    if (photos.length <= maxPerfumePhotos && remaining >= 0) {
      try {
        final logs = await store.readLogsWithPhotoData(maxPhotoChars: remaining);
        return DiaryBackupData._collect(store, prefs, logs, now);
      } on BackupPhotosUnavailable {
        // 누락된 사진이 있는 백업으로 기존 기기 사진을 지우지 않습니다.
      }
    }
    return DiaryBackupData._collect(store, prefs, store.readLogs(), now, photosIncluded: false);
  }

  factory DiaryBackupData._collect(
    DiaryStore store,
    SharedPreferences prefs,
    List<SprayLog> logs,
    DateTime? now, {
    bool photosIncluded = true,
  }) {
    final current = store.readCollection() ?? CollectionController.defaults.toSet();
    // PRO가 끝나 풀린 향수도 담은 순서대로 함께 넣어, 폰을 바꾼 뒤 다시 PRO가 되면 돌아오게 합니다.
    final collection = CollectionController.withReleased(prefs, current);
    final bottleSettings = store.readBottleSettings();
    final customPerfumes = store.readPerfumes(archived: false);
    final archivedPerfumes = store.readPerfumes(archived: true);
    final perfumePhotos = photosIncluded ? store.readPerfumePhotos() : const <String, String>{};

    Avatar? avatar;
    final rawAvatar = prefs.getString(_avatarKey);
    if (rawAvatar != null) {
      try {
        avatar = Avatar.fromJson(jsonDecode(rawAvatar) as Map<String, dynamic>);
      } catch (_) {}
    }

    final layeringCombos = store.readCombos();

    final presetName = prefs.getString(_presetKey);
    final appPreset = presetName == null ? null : AppPreset.fromName(presetName);

    return DiaryBackupData(
      exportedAt: now ?? DateTime.now(),
      photosIncluded: photosIncluded,
      logs: logs,
      collection: collection,
      bottleSettings: bottleSettings,
      customPerfumes: customPerfumes,
      archivedPerfumes: archivedPerfumes,
      perfumePhotos: perfumePhotos,
      layeringCombos: layeringCombos,
      avatar: avatar,
      appPreset: appPreset,
      extras: {
        for (final key in extraKeys)
          // 빈 타이틀은 '쓰지 않기'라서 그대로 옮깁니다. 사진을 켰는지는 'true'/'false'로 적습니다.
          key: ?_checkedExtra(key, prefs.get(key)?.toString(), now: now),
      },
    );
  }

  /// 백업 JSON 문자열로 직렬화합니다.
  String toJsonString({bool includePhotos = true}) {
    includePhotos = includePhotos && photosIncluded;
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
      if (extras.isNotEmpty) 'extras': extras,
    };
    return jsonEncode(map);
  }

  /// 백업 JSON 문자열을 검증하고 파싱합니다. 형식이 잘못되면 [FormatException]을 던집니다.
  factory DiaryBackupData.parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw FormatException(tr('백업 텍스트가 비어 있어요.', 'The backup text is empty.'));
    }
    if (trimmed.length > maxRawChars) {
      throw FormatException(
        tr('백업 데이터가 너무 커서 불러올 수 없어요.', 'The backup data is too large to import.'),
      );
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw FormatException(
        tr(
          '붙여 넣은 글자가 백업이 아니거나 일부가 빠졌어요.',
          'This isn’t a backup, or part of it is missing.',
          '貼り付けた文字はバックアップではないか、一部が欠けています。',
        ),
      );
    }
    if (decoded is! Map) {
      throw FormatException(tr('백업 데이터 구조가 올바르지 않아요.', 'The backup data structure is not valid.'));
    }
    if (decoded['schema'] != schemaTag) {
      throw FormatException(tr('AROMEMO 백업 데이터가 아니에요.', 'This is not AROMEMO backup data.'));
    }
    final version = decoded['version'];
    if (version is int && version > currentVersion) throw BackupFromNewerApp();
    if (version is! int || version < 1) {
      throw FormatException(tr('지원하지 않는 백업 버전이에요.', 'This backup version is not supported.'));
    }

    final exportedAt = DateTime.tryParse('${decoded['exported_at'] ?? ''}');

    final photoFlag = decoded['photos_included'];
    if (decoded.containsKey('photos_included') && photoFlag is! bool) {
      throw FormatException(tr('백업 데이터 구조가 올바르지 않아요.', 'The backup data structure is not valid.'));
    }
    final photosIncluded = photoFlag != false;
    var excludedPhotoCount = 0;
    var skippedItemCount = 0;
    var skippedLogCount = 0;
    final logs = <SprayLog>[];
    final rawLogsValue = decoded['logs'];
    if (rawLogsValue is List) {
      if (rawLogsValue.length > maxLogs) {
        throw FormatException(tr('백업 기록 수가 허용 한도를 넘었어요.', 'Backup log count exceeds the limit.'));
      }
      for (final item in rawLogsValue) {
        if (item is! Map) {
          skippedLogCount++;
          continue;
        }
        final row = Map<String, dynamic>.from(item);
        if (row.containsKey('photo_base64') && row['photo_base64'] != null) {
          final photo = row['photo_base64'];
          if (!photosIncluded || photo is! String || !SprayLog.isValidPhotoBase64(photo)) {
            excludedPhotoCount++;
            row.remove('photo_base64');
          }
        }
        try {
          logs.add(SprayLog.fromJson(row));
        } catch (_) {
          skippedLogCount++;
        }
      }
    } else {
      // 기록이 0건인 정상 백업도 logs: []를 명시합니다.
      throw FormatException(tr('백업 데이터 구조가 올바르지 않아요.', 'The backup data structure is not valid.'));
    }

    final collection = <String>{};
    final rawCollection = decoded['collection'];
    if (rawCollection is List) {
      if (rawCollection.length > maxCollection) {
        throw FormatException(
          tr('백업 컬렉션 수가 허용 한도를 넘었어요.', 'Backup collection size exceeds the limit.'),
        );
      }
      for (final item in rawCollection) {
        if (item is String && item.isNotEmpty) {
          collection.add(currentPerfumeId(item));
        } else {
          skippedItemCount++;
        }
      }
    } else if (rawCollection != null) {
      skippedItemCount++;
    }

    final bottleSettings = <String, BottleSetting>{};
    final rawBottleSettings = decoded['bottle_settings'];
    if (rawBottleSettings is Map) {
      if (rawBottleSettings.length > maxCollection) {
        throw FormatException(
          tr('백업 병 설정 수가 허용 한도를 넘었어요.', 'Backup bottle settings exceed the limit.'),
        );
      }
      for (final entry in rawBottleSettings.entries) {
        if (entry.key is! String || entry.value is! Map) {
          skippedItemCount++;
          continue;
        }
        try {
          bottleSettings[entry.key as String] = BottleSetting.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        } catch (_) {
          skippedItemCount++;
        }
      }
    } else if (rawBottleSettings != null) {
      skippedItemCount++;
    }

    // 목록 하나를 [most]개까지 읽습니다. 읽지 못한 항목은 빼고 셉니다.
    List<T> readList<T>(Object? raw, int most, T Function(Map<String, dynamic> json) read) {
      final items = <T>[];
      if (raw is! List) {
        if (raw != null) skippedItemCount++;
        return items;
      }
      for (final item in raw) {
        if (items.length >= most) break;
        try {
          items.add(read(Map<String, dynamic>.from(item as Map)));
        } catch (_) {
          skippedItemCount++;
        }
      }
      return items;
    }

    List<Perfume> readPerfumes(Object? raw, String tooMany) {
      if (raw is List && raw.length > maxCustomPerfumes) throw FormatException(tooMany);
      return readList(raw, maxCustomPerfumes, Perfume.fromJson);
    }

    final customPerfumes = readPerfumes(
      decoded['custom_perfumes'],
      tr('백업 직접 등록 향수 수가 허용 한도를 넘었어요.', 'Backup custom perfume count exceeds the limit.'),
    );
    final archivedPerfumes = readPerfumes(
      decoded['archived_perfumes'],
      tr('백업 보관 향수 수가 허용 한도를 넘었어요.', 'Backup archived perfume count exceeds the limit.'),
    );

    final perfumePhotos = <String, String>{};
    final rawPerfumePhotos = decoded['perfume_photos'];
    if (rawPerfumePhotos is Map) {
      if (rawPerfumePhotos.length > maxPerfumePhotos) {
        throw FormatException(
          tr('백업 병 사진 수가 허용 한도를 넘었어요.', 'Backup bottle photo count exceeds the limit.'),
        );
      }
      for (final entry in rawPerfumePhotos.entries) {
        final photo = entry.value;
        if (entry.key is! String || (entry.key as String).isEmpty) {
          skippedItemCount++;
        } else if (!photosIncluded || photo is! String || !SprayLog.isValidPhotoBase64(photo)) {
          excludedPhotoCount++;
        } else {
          perfumePhotos[entry.key as String] = photo;
        }
      }
    } else if (rawPerfumePhotos != null) {
      skippedItemCount++;
    }

    final layeringCombos = readList(decoded['layering_combos'], maxCombos, LayeringCombo.fromJson);

    Avatar? avatar;
    final rawAvatar = decoded['avatar'];
    if (rawAvatar is Map) {
      try {
        avatar = Avatar.fromJson(Map<String, dynamic>.from(rawAvatar));
      } catch (_) {
        skippedItemCount++;
      }
    } else if (rawAvatar != null) {
      skippedItemCount++;
    }

    AppPreset? appPreset;
    final rawAppPreset = decoded['app_preset'];
    if (rawAppPreset is String) {
      if (AppPreset.values.any((preset) => preset.name == rawAppPreset)) {
        appPreset = AppPreset.fromName(rawAppPreset);
      } else {
        skippedItemCount++;
      }
    } else if (rawAppPreset != null) {
      skippedItemCount++;
    }

    final rawExtras = decoded['extras'];
    final extras = {
      if (rawExtras is Map)
        for (final key in extraKeys)
          if (rawExtras[key] case final String value when value.length <= _maxExtraChars)
            key: ?_checkedExtra(key, value),
    };

    final backup = DiaryBackupData(
      exportedAt: exportedAt ?? DateTime.now(),
      exportDateKnown: exportedAt != null,
      logs: logs,
      collection: collection,
      bottleSettings: withCurrentPerfumeIds(bottleSettings),
      customPerfumes: customPerfumes,
      archivedPerfumes: archivedPerfumes,
      perfumePhotos: withCurrentPerfumeIds(perfumePhotos),
      layeringCombos: layeringCombos,
      avatar: avatar,
      appPreset: appPreset,
      extras: extras,
      photosIncluded: photosIncluded,
      excludedPhotoCount: excludedPhotoCount,
      skippedItemCount: skippedItemCount + skippedLogCount,
      skippedLogCount: skippedLogCount,
    );
    if (backup._hasDuplicateIds) {
      throw FormatException(
        tr(
          '백업에 같은 ID의 항목이 여러 개 있어요.',
          'The backup contains duplicate item IDs.',
          'バックアップに同じIDの項目が複数あります。',
        ),
      );
    }
    return backup;
  }

  /// 검증된 백업 데이터를 [SharedPreferences]에 기록합니다(shared_preferences 저장 방식).
  Future<void> restoreToPrefs(SharedPreferences prefs) => restoreTo(PrefsDiaryStore(prefs), prefs);

  /// 검증된 백업 데이터를 [store]에 기록합니다(아바타·컬러 프리셋은 [prefs]).
  /// 사진을 뺀 백업([photosIncluded]가 false)이면 기기에 있던 기록 사진·내 병 사진은 그대로 둡니다.
  Future<void> restoreTo(
    DiaryStore store,
    SharedPreferences prefs, {
    void Function(String setting)? onPreferenceSaveError,
  }) async {
    // 일기를 열지 못해 임시 저장소를 쓰는 날에 불러오면, 다음에 원래 일기가 열릴 때 둘이 섞입니다.
    if (store.isFallback) throw StateError('Diary is not open');
    await store.replaceAllFromBackup(
      logs: logs,
      collection: collection,
      bottleSettings: bottleSettings,
      customPerfumes: customPerfumes,
      archivedPerfumes: archivedPerfumes,
      perfumePhotos: perfumePhotos,
      layeringCombos: layeringCombos,
      photosIncluded: photosIncluded,
      settings: settings,
    );
    // 여기서 앱이 꺼져도 다음에 열 때 마저 씁니다(openDiaryStore). 설정 오류는 일기 복원과 별개로 알립니다.
    final failed = await store.applyRestoredSettings(prefs);
    if (failed.contains(_avatarKey)) onPreferenceSaveError?.call('avatar');
    if (failed.contains(_presetKey)) onPreferenceSaveError?.call('theme');
  }

  static const _avatarKey = 'avatar_v1';
  static const _presetKey = 'app_preset_v1';

  /// 일기와 함께 바꿀 shared_preferences 값. 복원한 일기에 예시 다이어리가 섞이지 않게 하는 표시도 넣습니다.
  @visibleForTesting
  Map<String, Object?> get settings => {
    diarySamplesSeededKey: true,
    diaryTwoMonthSeededKey: true,
    // 백업 컬렉션에는 풀린 향수도 들어 있습니다. 이전 일기의 목록을 합치지 않고 새로 셉니다.
    CollectionController.releasedKey: null,
    CollectionController.releasedOrderKey: null,
    ReleasedNoticeController.storageKey: null,
    if (exportDateKnown) LastBackupAtController.storageKey: exportedAt.toIso8601String(),
    _avatarKey: avatar == null ? null : jsonEncode(avatar!.toJson()),
    _presetKey: ?appPreset?.name,
    StickerBookController.storageKey: extras[StickerBookController.storageKey],
    SeenStickersController.storageKey: extras[SeenStickersController.storageKey],
    StickerTitleController.storageKey: extras[StickerTitleController.storageKey],
    // 취향 카드나 쪽지가 없던 백업이면 지금 기기의 답을 그대로 둡니다.
    for (final key in [TasteCardController.storageKey, NextWishController.storageKey])
      key: ?_checkedExtra(key, extras[key]),
    // 사진을 뺀 백업은 기기에 있던 내 사진을 그대로 두므로 위치도 건드리지 않습니다.
    if (photosIncluded) ...{
      MyPhotoFrameController.storageKey: extras[MyPhotoFrameController.storageKey],
      kShowMyPhotoKey: extras[kShowMyPhotoKey] == 'false' ? false : null,
    },
  };
}

/// 백업을 불러와 화면까지 새 일기로 바꿉니다. 실패해도 저장된 대로 다시 읽습니다.
Future<void> restoreDiary(
  ProviderContainer container,
  DiaryBackupData backup, {
  void Function(String setting)? onPreferenceSaveError,
}) async {
  final restoring = container.read(restoringDiaryProvider.notifier)..set(true);
  try {
    await backup.restoreTo(
      container.read(diaryStoreProvider),
      container.read(sharedPreferencesProvider),
      onPreferenceSaveError: onPreferenceSaveError,
    );
  } finally {
    invalidateBackupProviders(container);
    restoring.set(false);
  }
}

/// 백업 복원 직후 모든 상태 프로바이더를 새 저장본으로 다시 읽어 화면에 즉시 반영합니다.
/// 복원은 비동기라 그사이 설정 시트가 닫힐 수 있으므로, 위젯이 아니라 컨테이너로 다시 읽힙니다.
void invalidateBackupProviders(ProviderContainer container) {
  container.invalidate(lastBackupAtProvider);
  container.invalidate(logsProvider);
  container.invalidate(bottleSettingsProvider);
  container.invalidate(customPerfumesProvider);
  container.invalidate(archivedPerfumesProvider);
  container.invalidate(releasedNoticeProvider);
  container.invalidate(collectionProvider);
  container.invalidate(perfumePhotosProvider);
  container.invalidate(layeringCombosProvider);
  container.invalidate(avatarProvider);
  container.invalidate(appPresetProvider);
  container.invalidate(myPhotoFrameProvider);
  container.invalidate(showMyPhotoProvider);
  container.invalidate(seenStickersProvider);
  container.invalidate(chosenStickerTitleProvider);
  container.invalidate(stickerBookProvider);
  container.invalidate(tasteCardProvider);
  container.invalidate(nextWishProvider);
}

/// 클립보드에 복사한 백업과, 그 백업에 사진이 들어 있는지.
typedef CopiedBackup = ({DiaryBackupData data, bool photosIncluded});

/// 백업을 클립보드로 복사합니다. 사진까지 담은 백업이 클립보드 한도(안드로이드는 약 1MB)를
/// 넘어 실패하면, 사진만 뺀 백업으로 한 번 더 시도합니다. 둘 다 실패하면 null.
Future<CopiedBackup?> copyBackupToClipboard(
  SharedPreferences prefs, {
  DiaryStore? store,
  DateTime? now,
  Future<void> Function(String text)? write,
}) async {
  final writer = write ?? _copyPrivately;
  final backup = await DiaryBackupData.fromStore(store ?? PrefsDiaryStore(prefs), prefs, now: now);
  if (backup._exceedsLimits || backup._hasDuplicateIds) {
    return null;
  }
  for (final includePhotos in [if (backup.photosIncluded) true, false]) {
    try {
      final text = backup.toJsonString(includePhotos: includePhotos);
      if (text.length > DiaryBackupData.maxRawChars) continue;
      await writer(text);
      return (data: backup, photosIncluded: includePhotos);
    } catch (_) {
      // 다음(사진 뺀 백업)으로 다시 시도합니다.
    }
  }
  return null;
}

/// 일기 백업을 클립보드에 넣습니다. Android는 '민감한 내용'으로 표시해, 복사 직후 뜨는 미리보기와
/// 키보드의 클립보드 기록에 일기가 보이지 않게 합니다. iPhone은 이런 표시가 없어 그대로 복사합니다.
Future<void> _copyPrivately(String text) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    await const MethodChannel('com.fragrancediary/native')
        .invokeMethod<void>('copySensitiveText', {'text': text});
  } else {
    await Clipboard.setData(ClipboardData(text: text));
  }
}

/// 이 앱보다 새 버전이 만든 백업. 비밀번호가 틀린 것과 구분해 업데이트하라고 안내합니다.
class BackupFromNewerApp extends FormatException {
  BackupFromNewerApp()
    : super(
        tr(
          '더 새로운 버전의 앱에서 만든 백업이에요. 앱을 업데이트한 뒤 다시 불러와 주세요.',
          'This backup was made by a newer version of the app. Update the app and load it again.',
          '新しいバージョンのアプリで作られたバックアップです。アプリを更新してから、もう一度読み込んでください。',
        ),
      );
}
