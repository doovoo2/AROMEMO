import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/firebase_auth_backend.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/data/store/diary_store.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';

class _PendingRestoreStore extends PrefsDiaryStore {
  _PendingRestoreStore(super.prefs, this.shouldFail);

  final bool shouldFail;
  final Completer<void> restoreGate = Completer<void>();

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
  }) async {
    await restoreGate.future;
    if (shouldFail) throw StateError('restore failed');
    await super.replaceAllFromBackup(
      logs: logs,
      collection: collection,
      bottleSettings: bottleSettings,
      customPerfumes: customPerfumes,
      archivedPerfumes: archivedPerfumes,
      perfumePhotos: perfumePhotos,
      layeringCombos: layeringCombos,
      photosIncluded: photosIncluded,
    );
  }
}

Future<void> _runRestoreDialogTest(WidgetTester tester, {required bool shouldFail}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final store = _PendingRestoreStore(prefs, shouldFail);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      diaryStoreProvider.overrideWithValue(store),
      ...authTestOverrides(const FirebaseAuthBackend.unavailable()),
    ],
  );
  addTearDown(container.dispose);
  L.current = AppLang.ko;
  const backup =
      '{"schema":"fragrance_diary_backup","version":1,'
      '"exported_at":"2026-12-12T00:00:00.000", "logs":[], "collection":[],'
      '"bottle_settings":{}, "custom_perfumes":[], "archived_perfumes":[]}';
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async => call.method == 'Clipboard.getData' ? {'text': backup} : null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(AppPreset.values.first),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showSettingsSheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  final loadBackup = find.text(tr('백업 불러오기', 'Load a backup'));
  await tester.ensureVisible(loadBackup);
  await tester.tap(loadBackup);
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  await tester.tap(find.text(tr('클립보드 붙여넣기', 'Paste from clipboard')));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  await tester.tap(find.text(tr('다음', 'Next')));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  await tester.tap(find.text(tr('복원하기', 'Restore')));
  await tester.pump();
  expect(find.text(tr('백업을 복원하고 있어요…', 'Restoring backup…', 'バックアップを復元しています…')), findsOneWidget);

  store.restoreGate.complete();
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  expect(find.text(tr('백업을 복원하고 있어요…', 'Restoring backup…', 'バックアップを復元しています…')), findsNothing);
  expect(loadBackup, findsOneWidget, reason: '설정 시트가 열린 상태여야 한다');
  if (shouldFail) {
    expect(find.textContaining('백업을 저장하지 못했어요'), findsOneWidget);
  } else {
    expect(find.textContaining('복원했어요'), findsOneWidget);
  }
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('클립보드 읽기 실패 뒤 이전 백업을 잘못 복원하지 않는다', (tester) async {
    L.current = AppLang.ko;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') throw PlatformException(code: 'unavailable');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(const FirebaseAuthBackend.unavailable()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.values.first),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showSettingsSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final load = find.text('백업 불러오기');
    await tester.ensureVisible(load);
    await tester.tap(load);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), DiaryBackupData.fromPrefs(prefs).toJsonString());
    await tester.pumpAndSettle();
    expect(find.textContaining('복원 예정'), findsOneWidget);
    await tester.tap(find.text('클립보드 붙여넣기'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('복원 예정'), findsNothing);
    expect(find.text('클립보드를 읽지 못했어요.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '다음')).onPressed, isNull);
  });

  tearDown(() => L.current = AppLang.ko);

  testWidgets('복원 성공은 진행 창만 닫고 설정 시트와 완료 안내를 남긴다', (tester) async {
    await _runRestoreDialogTest(tester, shouldFail: false);
  });

  testWidgets('복원 실패는 진행 창만 닫고 설정 시트와 오류 안내를 남긴다', (tester) async {
    await _runRestoreDialogTest(tester, shouldFail: true);
  });
  testWidgets('복원 확인 창에서 망가진 항목 수와 제외 사진 수를 구분해 표시한다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(const FirebaseAuthBackend.unavailable()),
      ],
    );
    addTearDown(container.dispose);
    L.current = AppLang.ko;
    final log = SprayLog(
      id: 'bad-photo',
      perfumeId: 'creed_aventus',
      sprayedAt: DateTime(2026, 12, 12),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.neckL: 1},
      tags: const [],
      memo: null,
      photoBase64: '%%%bad%%%',
    );
    final backup = jsonEncode({
      'schema': DiaryBackupData.schemaTag,
      'version': DiaryBackupData.currentVersion,
      'exported_at': DateTime(2026, 12, 12).toIso8601String(),
      'photos_included': true,
      'logs': [
        <String, Object?>{'id': 'broken-log'},
        log.toJson(),
      ],
      'collection': [null],
      'bottle_settings': {'broken': 'not a map'},
      'custom_perfumes': [<String, Object?>{}],
      'archived_perfumes': <Object?>[],
      'perfume_photos': {'broken': '%%%bad%%%'},
      'layering_combos': [<String, Object?>{}],
    });
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData' ? {'text': backup} : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.values.first),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showSettingsSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final loadBackup = find.text(tr('백업 불러오기', 'Load a backup'));
    await tester.ensureVisible(loadBackup);
    await tester.tap(loadBackup);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.tap(find.text(tr('클립보드 붙여넣기', 'Paste from clipboard')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.textContaining('항목 5건 제외'), findsOneWidget);
    expect(find.textContaining('사진 2장 제외'), findsOneWidget);
  });
  testWidgets('복원 확인 창에 제외될 초과 크기 사진 수를 표시한다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(const FirebaseAuthBackend.unavailable()),
      ],
    );
    addTearDown(container.dispose);
    L.current = AppLang.ko;

    final oversized = base64Encode(Uint8List(SprayLog.maxPhotoBytes + 1));
    final log = SprayLog(
      id: 'too-large',
      perfumeId: 'creed_aventus',
      sprayedAt: DateTime(2026, 12, 12),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.neckL: 1},
      tags: const [],
      memo: null,
      photoBase64: oversized,
    );
    final backup = jsonEncode({
      'schema': DiaryBackupData.schemaTag,
      'version': DiaryBackupData.currentVersion,
      'exported_at': DateTime(2026, 12, 12).toIso8601String(),
      'photos_included': true,
      'logs': [log.toJson()],
      'collection': <String>[],
      'bottle_settings': <String, Object?>{},
      'custom_perfumes': <Object?>[],
      'archived_perfumes': <Object?>[],
      'perfume_photos': {'custom_test_1': oversized},
    });
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData' ? {'text': backup} : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.values.first),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showSettingsSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final loadBackup = find.text(tr('백업 불러오기', 'Load a backup'));
    await tester.ensureVisible(loadBackup);
    await tester.tap(loadBackup);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.tap(find.text(tr('클립보드 붙여넣기', 'Paste from clipboard')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.textContaining('사진 2장 제외'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
