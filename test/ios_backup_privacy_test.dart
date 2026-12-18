import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/billing/billing_cache.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/mobile_secure_storage.dart';
import 'package:fragrance_diary/core/secure_storage_codec.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/data/store/ios_backup_exclusion.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.fragrancediary/native');
const _samplePhoto = 'ZmFrZV9pb3NfYmFja3VwX3Bob3Rv';

SprayLog _sampleLog(String id, {String? photo}) => SprayLog(
  id: id,
  perfumeId: 'creed_aventus',
  sprayedAt: DateTime(2026, 12, 18, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.neckL: 1},
  tags: const ['상쾌함'],
  memo: '메모 $id',
  photoBase64: photo,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('iOS 자동 클라우드 백업 제외 설정', () {
    test('AppDelegate.swift는 시작 시와 채널 호출에서 SQLite(WAL·SHM)와 사진 폴더를 백업에서 제외한다', () {
      final swift = File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(swift, contains('com.fragrancediary/native'));
      expect(swift, contains('engineBridge.applicationRegistrar.messenger()'));
      expect(swift, contains('excludeDiaryFromBackup'));
      expect(swift, contains('excludeDiaryStorageFromBackup()'));
      expect(swift, contains('.applicationSupportDirectory'));
      expect(swift, contains('values.isExcludedFromBackup = true'));
      expect(swift, contains('"photos"'));
      for (final name in const [
        'aromemo_diary.sqlite',
        'aromemo_diary.sqlite-wal',
        'aromemo_diary.sqlite-shm',
        'aromemo_diary.sqlite-journal',
      ]) {
        expect(swift, contains(name));
      }
      expect(swift, isNot(contains('print(')));
      expect(swift, isNot(contains('NSLog(')));
    });

    test('excludeIosDiaryFromBackup은 iOS에서만 채널을 호출하고 오류 시 예외를 던지지 않는다', () async {
      final calls = <String>[];
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));

      messenger.setMockMethodCallHandler(_channel, (call) async {
        calls.add(call.method);
        return true;
      });

      expect(await excludeIosDiaryFromBackup(isIosOverride: false), isTrue);
      expect(calls, isEmpty);

      expect(await excludeIosDiaryFromBackup(isIosOverride: true), isTrue);
      expect(calls, ['excludeDiaryFromBackup']);

      messenger.setMockMethodCallHandler(_channel, (call) async => false);
      expect(await excludeIosDiaryFromBackup(isIosOverride: true), isFalse);

      messenger.setMockMethodCallHandler(
        _channel,
        (call) async => throw PlatformException(code: 'io_error'),
      );
      expect(await excludeIosDiaryFromBackup(isIosOverride: true), isFalse);

      messenger.setMockMethodCallHandler(_channel, null);
      expect(await excludeIosDiaryFromBackup(isIosOverride: true), isFalse);
    });

    test('DriftDiaryStore는 열기·사진 폴더 재생성·백업 복원 뒤 백업 제외 훅을 다시 호출한다', () async {
      final tmp = Directory.systemTemp.createTempSync('aromemo_ios_backup_test');
      addTearDown(() {
        try {
          tmp.deleteSync(recursive: true);
        } catch (_) {}
      });
      final photoDir = Directory('${tmp.path}${Platform.pathSeparator}photos');
      var hookCalls = 0;
      var failHook = false;
      final store = await DriftDiaryStore.open(
        db: DiaryDatabase(NativeDatabase(File('${tmp.path}${Platform.pathSeparator}diary.sqlite'))),
        photoDir: photoDir,
        onStorageDirReady: () async {
          hookCalls++;
          if (failHook) throw StateError('simulated hook error');
        },
      );
      addTearDown(store.close);
      expect(hookCalls, 1);

      // 사진 폴더가 지워져도 사진을 쓸 때 다시 만들고 백업 제외 훅을 호출합니다.
      photoDir.deleteSync(recursive: true);
      expect(photoDir.existsSync(), isFalse);
      store.writeLogs([_sampleLog('log_1', photo: _samplePhoto)]);
      await store.flush();
      expect(photoDir.existsSync(), isTrue);
      expect(hookCalls, 2);

      // 백업 복원 뒤에도 제외 훅이 다시 실행되고, 훅 오류가 복원을 깨지 않습니다.
      failHook = true;
      await store.replaceAllFromBackup(
        logs: [_sampleLog('log_2', photo: _samplePhoto)],
        customPerfumes: const [],
        archivedPerfumes: const [],
        layeringCombos: const [],
        collection: const {'creed_aventus'},
        bottleSettings: const {},
        perfumePhotos: const {},
        photosIncluded: true,
      );
      expect(hookCalls, 3);
      expect(store.readLogs().map((l) => l.id), ['log_2']);
    });
  });

  group('iOS 기기 키 보안 저장소와 복원 엇갈림 보호', () {
    test('모바일 보안 저장소는 iOS에서 기기 전용·비동기화 키체인 옵션을 사용한다', () {
      expect(mobileDeviceKeyAndroidOptions.toMap()['resetOnError'], 'false');
      expect(
        mobileDeviceKeyIosOptions.accessibility,
        KeychainAccessibility.first_unlock_this_device,
      );
      expect(mobileDeviceKeyIosOptions.synchronizable, isFalse);
      expect(mobileDeviceKeyIosOptions.toMap()['accessibility'], 'first_unlock_this_device');
      expect(mobileDeviceKeyIosOptions.toMap()['synchronizable'], 'false');
      expect(
        mobileDeviceKeyVault.iOptions.accessibility,
        KeychainAccessibility.first_unlock_this_device,
      );
      expect(mobileDeviceKeyVault.iOptions.synchronizable, isFalse);
    });

    test('같은 iPhone 재설치(빈 prefs + 기존 키체인 키)에서는 기존 키를 유지하고 잠금을 해제한다', () async {
      final existingKey = base64UrlEncode(List.generate(32, (i) => i + 1));
      String? keychainValue = existingKey;
      var writes = 0;

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final ok = await SecureStorageCodec.protectDeviceKey(
        prefs,
        read: () async => keychainValue,
        write: (value) async {
          writes++;
          keychainValue = value;
        },
      );
      expect(ok, isTrue);
      expect(SecureStorageCodec.locked(prefs), isFalse);
      expect(writes, 0);
      expect(keychainValue, existingKey);
    });

    test('다른 iPhone 복원(복원된 prefs 암호문 + 빈 키체인)에서는 풀 수 없는 캐시만 지우고 새 키로 연다', () async {
      SharedPreferences.setMockInitialValues({});
      final oldPrefs = await SharedPreferences.getInstance();
      String? oldKeychain;
      expect(
        await SecureStorageCodec.protectDeviceKey(
          oldPrefs,
          read: () async => oldKeychain,
          write: (v) async => oldKeychain = v,
        ),
        isTrue,
      );
      final encrypted = SecureStorageCodec.encryptString(oldPrefs, '{"active":true}');

      // 새 기기: NSUserDefaults는 복원됐지만 ThisDeviceOnly 키체인 키는 비어 있습니다.
      SharedPreferences.setMockInitialValues({
        '_mfd_sec_protected_v1': true,
        BillingCache.proKey: encrypted,
      });
      final newPrefs = await SharedPreferences.getInstance();
      String? newKeychain;
      var writes = 0;

      await newPrefs.setStringList('collection_v1_test', ['a', 'b']);
      final ok = await SecureStorageCodec.protectDeviceKey(
        newPrefs,
        read: () async => newKeychain,
        write: (v) async {
          writes++;
          newKeychain = v;
        },
      );
      expect(ok, isTrue);
      expect(SecureStorageCodec.locked(newPrefs), isFalse);
      expect(writes, 1);
      expect(newKeychain, isNotNull);
      // 옛 키로 만든 PRO 캐시는 지우고(스토어에서 다시 확인), 암호화하지 않은 설정은 그대로 둔다.
      expect(newPrefs.containsKey(BillingCache.proKey), isFalse);
      expect(newPrefs.getStringList('collection_v1_test'), ['a', 'b']);
      final next = SecureStorageCodec.encryptString(newPrefs, 'new');
      expect(SecureStorageCodec.decryptString(newPrefs, next), 'new');
    });
  });

  group('설정 안내 문구와 보안 저장소 잠금 배너', () {
    testWidgets('iOS와 Android 설정 시트가 각 플랫폼의 백업 범위를 3개 언어로 정확히 안내한다', (tester) async {
      final korean = RegExp(r'[가-힣]');
      final cases = <({TargetPlatform platform, AppLang lang, String expected})>[
        (platform: TargetPlatform.iOS, lang: AppLang.ko, expected: 'iCloud 자동 백업에서 제외돼 있어요'),
        (
          platform: TargetPlatform.iOS,
          lang: AppLang.en,
          expected: 'excluded from automatic iCloud backup',
        ),
        (platform: TargetPlatform.iOS, lang: AppLang.ja, expected: 'iCloudの自動バックアップから除外されています'),
        (
          platform: TargetPlatform.android,
          lang: AppLang.ko,
          expected: '기록과 사진의 자동 클라우드 백업은 꺼져 있어요',
        ),
        (
          platform: TargetPlatform.android,
          lang: AppLang.en,
          expected: 'Automatic cloud backup of your logs and photos is off',
        ),
        (platform: TargetPlatform.android, lang: AppLang.ja, expected: '記録と写真の自動クラウドバックアップはオフです'),
      ];

      for (final c in cases) {
        debugDefaultTargetPlatformOverride = c.platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        SharedPreferences.setMockInitialValues({'app_lang_v1': c.lang.name});
        final prefs = await SharedPreferences.getInstance();
        L.current = c.lang;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              diaryStoreProvider.overrideWithValue(PrefsDiaryStore(prefs)),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () => showSettingsSheet(context),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('open'));
        await tester.pump(const Duration(milliseconds: 600));

        final found = find.textContaining(c.expected);
        expect(found, findsOneWidget, reason: '${c.platform} / ${c.lang}');
        if (c.lang != AppLang.ko) {
          final widget = tester.widget<Text>(found);
          expect(korean.hasMatch(widget.data ?? ''), isFalse, reason: '${c.platform} / ${c.lang}');
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('보안 저장소 잠금 배너는 좁은 iOS 화면(320px)에서도 넘침 없이 표시된다', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({
        '_mfd_sec_protected_v1': true,
        'app_lang_v1': 'en',
        'onboarding_done_v1': true,
      });
      final prefs = await SharedPreferences.getInstance();
      // 기기가 잠겨 키체인을 읽지 못한 경우(없음이 아니라 읽기 오류)만 잠금 상태가 된다.
      final unlocked = await SecureStorageCodec.protectDeviceKey(
        prefs,
        read: () async => throw StateError('device locked'),
        write: (_) async {},
      );
      expect(unlocked, isFalse);
      expect(SecureStorageCodec.locked(prefs), isTrue);

      final errors = <FlutterErrorDetails>[];
      final prevOnError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = prevOnError);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            diaryStoreProvider.overrideWithValue(PrefsDiaryStore(prefs)),
          ],
          child: const FragranceDiaryApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.textContaining('Secure storage is unavailable'), findsOneWidget);
      expect(find.textContaining('Unlock your device and reopen the app'), findsOneWidget);
      expect(find.textContaining('reinstall'), findsNothing);
      expect(errors, isEmpty);
    });
  });
}
