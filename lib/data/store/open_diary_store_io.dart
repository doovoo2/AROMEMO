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

/// 일기 파일을 여는 방법.
///
/// 앱이 아주 짧은 사이에 두 번 켜지면(예: 업데이트 직후 갤럭시가 앱을 다시 여는 순간 사용자도 아이콘을 누름)
/// 같은 파일을 동시에 열게 됩니다. SQLite는 기본으로 기다리지 않아 늦은 쪽이 "database is locked"로 실패하고
/// 빈 일기가 보였으므로, 먼저 쓰는 쪽이 끝날 때까지 기다리게 합니다.
///
/// [DriftNativeOptions.setup]은 다른 isolate로 넘어가므로 아무 변수도 잡지 않게 맨 바깥에 둡니다.
final diaryNativeOptions = DriftNativeOptions(
  databaseDirectory: getApplicationSupportDirectory,
  setup: (db) => db.execute('PRAGMA busy_timeout = 5000'),
);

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
    db = DiaryDatabase(driftDatabase(name: 'aromemo_diary', native: diaryNativeOptions));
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
