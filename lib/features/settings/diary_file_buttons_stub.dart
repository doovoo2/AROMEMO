import 'package:material_ui/material_ui.dart';

import '../../data/backup_service.dart';

Widget diaryFileButtons(Future<void> Function(DiaryBackupData) restore) => const SizedBox.shrink();

Future<bool> takeInterruptedBackup() async => false;
