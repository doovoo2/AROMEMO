import 'package:shared_preferences/shared_preferences.dart';

import 'diary_store.dart';

/// 웹 미리보기: 파일과 SQLite를 쓰지 않고 예전 방식(shared_preferences)으로 저장합니다.
Future<DiaryStore> openDiaryStore(
  SharedPreferences prefs, {
  void Function(Object error, StackTrace stack)? onOpenFailed,
  Future<void> Function()? ensureBackupExcluded,
}) async => PrefsDiaryStore(prefs);
