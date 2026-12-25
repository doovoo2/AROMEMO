import 'dart:async';
import 'dart:io';

import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'diary_database.dart';
import 'diary_store.dart';
import 'drift_diary_store.dart';
import 'ios_backup_exclusion.dart';

/// 기기: SQLite 저장소를 열고, 예전 저장본이 있으면 한 번 옮깁니다.
///
/// 저장소를 열지 못하면(드문 경우) 앱이 멈추지 않도록 예전 방식으로 이번 실행만 버팁니다.
/// 그때 쓴 기록은 다음에 저장소가 열리면 받아들입니다.
/// [onOpenFailed]에는 열지 못한 이유를 넘깁니다(충돌 보고용).
Future<DiaryStore> openDiaryStore(
  SharedPreferences prefs, {
  void Function(Object error, StackTrace stack)? onOpenFailed,
}) async {
  DiaryDatabase? db;
  try {
    await excludeIosDiaryFromBackup();
    final dir = await getApplicationSupportDirectory();
    db = DiaryDatabase(
      driftDatabase(
        name: 'aromemo_diary',
        native: DriftNativeOptions(databaseDirectory: getApplicationSupportDirectory),
      ),
    );
    final store = await DriftDiaryStore.open(
      db: db,
      photoDir: Directory('${dir.path}${Platform.pathSeparator}photos'),
      legacyPrefs: prefs,
      onStorageDirReady: excludeIosDiaryFromBackup,
    );
    await excludeIosDiaryFromBackup();
    // 지난번 복원이 도중에 끊겼으면 아바타·테마를 마저 쓰고, 쓰이지 않게 된 사진은 뒤에서 치웁니다.
    await store.applyRestoredSettings(prefs);
    unawaited(store.clearUnusedPhotos());
    return store;
  } catch (e, st) {
    if (kDebugMode) debugPrint('SQLite 저장소를 열지 못해 예전 방식으로 씁니다: $e\n$st');
    try {
      await db?.close();
    } catch (_) {}
    onOpenFailed?.call(e, st);
    return PrefsDiaryStore(prefs, isFallback: true);
  }
}
