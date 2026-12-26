import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show instantiateImageCodec;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/billing/billing_service.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/jpeg_metadata.dart';
import 'package:fragrance_diary/core/photo_picker.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/auth_user.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/diary_archive.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/note_descriptions.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/ads_controller.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/ad_banner.dart';
import 'package:fragrance_diary/widgets/brand_disclaimer.dart';
import 'package:fragrance_diary/widgets/scent_share_sheet.dart';
import 'package:fragrance_diary/widgets/spray_guide_diagram.dart';
import 'package:image_picker/image_picker.dart';
// 잠금 파일에 이미 있는 어댑터를 테스트에서만 씁니다.
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart'
    show ImagePickerOptions, ImagePickerPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_ads.dart';
import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

/// 2026-12-16 세 AI 교차 점검에서 확인한 문제의 재현 테스트.
const _a = 'creed_aventus';
const _b = 'byredo_blanche';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

class _SlowPicker extends ImagePickerPlatform {
  final done = Completer<XFile?>();

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) => done.future;
}

SprayLog _log(int i, {String? memo, String? place, DateTime? at, int sprays = 1}) => SprayLog(
  id: 'log-$i',
  perfumeId: _a,
  sprayedAt: at ?? DateTime(2026, 12, 1).subtract(Duration(hours: 5 * i)),
  occasion: Occasion.beforeWork,
  points: {BodyPart.neckL: sprays},
  memo: memo,
  weatherPlace: place,
);

/// 회전 값(6)과 GPS 위도가 든 EXIF를 가진 최소 JPEG.
Uint8List _jpegWithGps() {
  final tiff = [
    ...ascii.encode('II'), 0x2A, 0, 8, 0, 0, 0, //
    2, 0, // 회전, GPS 칸 2개
    0x12, 0x01, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, //
    0x25, 0x88, 4, 0, 1, 0, 0, 0, 38, 0, 0, 0, //
    0, 0, 0, 0, //
    1, 0, 1, 0, 2, 0, 2, 0, 0, 0, 0x4E, 0, 0, 0, 0, 0, 0, 0, //
    37, 0, 0, 0, 1, 0, 0, 0,
  ];
  final app1 = [...ascii.encode('Exif'), 0, 0, ...tiff];
  final length = app1.length + 2;
  return Uint8List.fromList([
    0xFF, 0xD8, //
    0xFF, 0xE0, 0, 4, 1, 1, // JFIF 자리
    0xFF, 0xE1, length >> 8, length & 255, ...app1, //
    0xFF, 0xDB, 0, 4, 7, 7, // 양자화 표 자리
    0xFF, 0xDA, 0, 4, 9, 9, 1, 2, 3, 0xFF, 0xD9,
  ]);
}

/// 실제 기기처럼 화면 크기와 MediaQuery를 함께 바꿉니다.
void setScreen(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

/// 실제로 열리는 사진에 위치 EXIF를 넣은 것.
Uint8List _photoWithGps() {
  final source = File('assets/diary/cafe_latte.jpg').readAsBytesSync();
  final tag = _jpegWithGps();
  return Uint8List.fromList([
    ...source.sublist(0, 2),
    ...tag.sublist(8, tag.length - 17),
    ...source.sublist(2),
  ]);
}

Widget _host(ProviderContainer c, Widget home) => UncontrolledProviderScope(
  container: c,
  child: MaterialApp(
    theme: AppTheme.light(AppPreset.floral),
    builder: (_, child) => Material(type: MaterialType.transparency, child: child),
    home: home,
  ),
);

Widget _opener(void Function(BuildContext) open) => Builder(
  builder: (context) => Scaffold(
    body: TextButton(onPressed: () => open(context), child: const Text('open')),
  ),
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory root;
  late SharedPreferences prefs;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('cross_audit');
    SharedPreferences.setMockInitialValues({
      AppLangController.storageKey: 'ko',
      AuthController.onboardingKey: true,
    });
    prefs = await SharedPreferences.getInstance();
  });
  tearDown(() {
    L.current = AppLang.ko;
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });

  // 테스트가 같은 파일을 두 연결로 볼 때만 잠김이 생기므로 서로 기다리게 합니다(앱은 연결이 하나).
  const waitForLock = 'PRAGMA busy_timeout = 10000';
  Future<DriftDiaryStore> open() => DriftDiaryStore.open(
    db: DiaryDatabase(
      NativeDatabase.createInBackground(
        File('${root.path}/diary.db'),
        setup: (db) => db.execute(waitForLock),
      ),
    ),
    photoDir: Directory('${root.path}/photos'),
  );

  ProviderContainer scope({DiaryStore? store, bool pro = false}) {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        if (store != null) diaryStoreProvider.overrideWithValue(store),
        proOverride(pro ? paid : free),
        weatherProvider.overrideWith(_StaticWeather.new),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('저장', () {
    test('아바타를 바꿔도 기록 1,000건을 한 번에 저장하고, 바로 남긴 새 기록도 곧 저장된다', () async {
      final s = await open();
      addTearDown(s.close);
      final c = scope(store: s);
      c.read(avatarProvider.notifier).save(const Avatar(nickname: 'old'));
      s.writeLogs([for (var i = 0; i < 1000; i++) _log(i)]);
      await s.flush();
      c.invalidate(logsProvider);

      final watch = Stopwatch()..start();
      c.read(avatarProvider.notifier).save(const Avatar(nickname: 'new'));
      c.read(logsProvider.notifier).add(_log(5000, at: DateTime(2026, 12, 2)));
      await s.flush();
      // 한 건씩 커밋하면 이 PC에서 10초가 넘습니다.
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
      expect(s.lastWriteError, isNull);

      final again = await open();
      addTearDown(again.close);
      expect(again.readLogs(), hasLength(1001));
      expect(again.readLogs().first.id, 'log-5000');
      expect(again.readLogs().where((l) => l.avatar?.nickname == 'old'), hasLength(1000));
    });

    test('전체 삭제는 중간 상태 없이 한 번에 끝나고 사진 파일도 지운다', () async {
      final s = await open();
      addTearDown(s.close);
      final photo = base64Encode(File('assets/diary/cafe_latte.jpg').readAsBytesSync());
      s.writeLogs([for (var i = 0; i < 1000; i++) i < 3 ? _log(i).withPhoto(photo) : _log(i)]);
      await s.flush();
      expect(Directory('${root.path}/photos').listSync(), hasLength(3));

      scope(store: s).read(logsProvider.notifier).clear();
      final counts = <int>{};
      final probe = DiaryDatabase(
        NativeDatabase(File('${root.path}/diary.db'), setup: (db) => db.execute(waitForLock)),
      );
      addTearDown(probe.close);
      for (var i = 0; i < 8; i++) {
        counts.add((await probe.select(probe.logRows).get()).length);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await s.flush();
      counts.add((await probe.select(probe.logRows).get()).length);
      expect(counts.difference({0, 1000}), isEmpty);
      expect(counts, contains(0));
      expect(Directory('${root.path}/photos').listSync(), isEmpty);
    });

    test('한꺼번에 바꿔도 이미 붙은 사진은 그대로 남는다', () async {
      final first = await open();
      final photo = base64Encode(File('assets/diary/cafe_latte.jpg').readAsBytesSync());
      first.writeLogs([_log(1).withPhoto(photo), _log(2)]);
      await first.close();

      final s = await open();
      s.writeLogs([for (final l in s.readLogs()) l.withAvatar(const Avatar(nickname: 'x'))]);
      await s.close();
      final again = await open();
      addTearDown(again.close);
      final kept = again.readLogs().firstWhere((l) => l.id == 'log-1');
      expect(kept.avatar?.nickname, 'x');
      expect(File(kept.photoFile!).existsSync(), isTrue);
    });

    test('직접 등록한 향수를 완전히 지우면 병 사진과 병 설정도 지운다', () async {
      final s = await open();
      final c = scope(store: s);
      final p = Perfume.fromJson({'id': 'custom-1', 'name': 'Mine', 'is_custom': true});
      c.read(customPerfumesProvider.notifier).add(p);
      c.read(perfumePhotosProvider.notifier).set(p.id, base64Encode([1, 2, 3, 4]));
      c.read(bottleSettingsProvider.notifier).set(p.id, const BottleSetting(ml: 50, startLevel: 1));
      await s.flush();
      expect(deleteCustomPerfume(c.read, p), isFalse);
      await s.close();

      final again = await open();
      addTearDown(again.close);
      expect(again.readPerfumePhotos(), isEmpty);
      expect(again.readBottleSettings(), isEmpty);
      expect(Directory('${root.path}/photos').listSync(), isEmpty);
    });

    test('기록이 남아 보관하는 향수는 병 사진을 유지한다', () {
      final c = scope();
      final p = Perfume.fromJson({'id': 'custom-1', 'name': 'Mine', 'is_custom': true});
      c.read(customPerfumesProvider.notifier).add(p);
      c.read(perfumePhotosProvider.notifier).set(p.id, 'AQID');
      c
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'l',
              perfumeId: p.id,
              sprayedAt: DateTime(2026, 12, 1),
              occasion: Occasion.bedtime,
              points: const {BodyPart.neckL: 1},
            ),
          );
      expect(deleteCustomPerfume(c.read, p), isTrue);
      expect(c.read(perfumePhotosProvider), contains(p.id));
    });
  });

  group('백업', () {
    test('병 사진 ID가 빈 옛 백업을 불러온 뒤 만든 암호화 백업도 다시 열린다', () async {
      final s = await open();
      addTearDown(s.close);
      final jpeg = base64Encode(File('assets/diary/cafe_latte.jpg').readAsBytesSync());
      final input = DiaryBackupData.parse(
        jsonEncode({
          'schema': DiaryBackupData.schemaTag,
          'version': 1,
          'logs': <Object>[],
          'perfume_photos': {'': jpeg, _a: jpeg},
        }),
      );
      expect(input.skippedItemCount, 1);
      await input.restoreTo(s, prefs);
      // 예전 앱이 이미 저장해 둔 빈 ID.
      s.writePerfumePhotos({'': jpeg, _a: jpeg});
      await s.flush();

      final data = DiaryBackupData.fileSnapshot(s, prefs, s.verifiedFileBackupLogs());
      final file = File('${root.path}/a.aromemo');
      await DiaryArchive.write(file, data, 'test-only-12345');
      final back = await DiaryArchive.read(file, 'test-only-12345', photoDir: root);
      expect(back.perfumePhotos.keys, [_a]);
    });

    test('40자가 넘는 지역 이름은 저장할 때부터 잘라 파일 백업이 된다', () async {
      final weather = WeatherSnapshot(
        locationName: 'Llanfairpwllgwyngyllgogerychwyrndrobwllllantysilio',
        tempC: 4,
        humidity: 50,
        windKmh: 3,
        kind: WeatherKind.clear,
        isLiveLocation: true,
        fetchedAt: DateTime(2026, 12, 1),
      );
      final place = weather.recordPlace!;
      expect(place.length, SprayLog.weatherPlaceMaxLength);
      final s = await open();
      addTearDown(s.close);
      s.writeLogs([_log(1, place: place)]);
      await s.flush();
      final data = DiaryBackupData.fileSnapshot(s, prefs, s.verifiedFileBackupLogs());
      final file = File('${root.path}/b.aromemo');
      await DiaryArchive.write(file, data, 'test-only-12345');
      expect(
        (await DiaryArchive.read(file, 'test-only-12345', photoDir: root)).logs.single.weatherPlace,
        place,
      );
    });
  });

  group('사진 부가 정보', () {
    test('촬영 위치를 지우고 회전 값과 그림 데이터는 남긴다', () async {
      final picked = await processPickedPhotoBytes(_jpegWithGps());
      final saved = base64Decode(picked.base64!);
      expect(saved, [
        0xFF, 0xD8, //
        0xFF, 0xE0, 0, 4, 1, 1, //
        0xFF, 0xE1, 0, 34, ...ascii.encode('Exif'), 0, 0, //
        0x4D, 0x4D, 0, 0x2A, 0, 0, 0, 8, 0, 1, //
        1, 0x12, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0, 0, 0, 0, 0, //
        0xFF, 0xDB, 0, 4, 7, 7, //
        0xFF, 0xDA, 0, 4, 9, 9, 1, 2, 3, 0xFF, 0xD9,
      ]);
      expect(stripJpegMetadata(saved).length, saved.length);
    });

    test('실제 사진은 그대로 열리고, 모르는 형식·잘린 파일은 건드리지 않는다', () async {
      final tagged = _photoWithGps();
      expect(stripJpegMetadata(tagged).length, lessThan(tagged.length));
      final codec = await instantiateImageCodec(stripJpegMetadata(tagged));
      addTearDown(codec.dispose);
      final image = (await codec.getNextFrame()).image;
      addTearDown(image.dispose);
      expect(image.width, greaterThan(0));

      final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
      expect(stripJpegMetadata(png), same(png));
      final cut = Uint8List.sublistView(_jpegWithGps(), 0, 20);
      expect(stripJpegMetadata(cut), same(cut));
    });
  });

  group('기록 시트', () {
    Future<ProviderContainer> openSheet(WidgetTester tester, {required bool pro}) async {
      final c = scope(pro: pro);
      c
          .read(layeringCombosProvider.notifier)
          .save(
            perfumeIds: const [_a, _b],
            name: 'AB',
            points: const {
              _a: {BodyPart.clothes: 1},
              _b: {BodyPart.neckL: 1},
            },
          );
      setScreen(tester, const Size(390, 900));
      await tester.pumpWidget(_host(c, _opener(showRecordSheet)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('AB'));
      await tester.pumpAndSettle();
      return c;
    }

    Future<void> settleToast(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    }

    testWidgets('무료 사용자가 조합을 길게 눌러 불러와도 PRO 안내가 뜬다', (tester) async {
      await openSheet(tester, pro: false);
      await tester.longPress(find.text('AB'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('불러오기'));
      await tester.pumpAndSettle();
      expect(find.text(PaywallFeature.layering.headline), findsOneWidget);
      expect(find.text('저장 · 2회'), findsNothing);
    });

    testWidgets('완료를 누르지 않은 태그도 저장하고, 사진을 받는 중에는 저장을 미룬다', (tester) async {
      final picker = _SlowPicker();
      final before = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = picker;
      addTearDown(() => ImagePickerPlatform.instance = before);

      final c = await openSheet(tester, pro: true);
      await tester.tap(find.text('AB'));
      await settleToast(tester);

      await tester.ensureVisible(find.text('+ 직접 쓰기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ 직접 쓰기'));
      await tester.pumpAndSettle();
      final tagField = find.byWidgetPredicate(
        (w) => w is TextField && (w.decoration?.hintText ?? '').contains('태그'),
      );
      await tester.ensureVisible(tagField);
      await tester.enterText(tagField, '성수동');
      final slot = find.text('사진 붙이기');
      await tester.ensureVisible(slot);
      await tester.pumpAndSettle();
      await tester.tap(slot);
      await tester.pumpAndSettle();
      await tester.tap(find.text('앨범에서 선택'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('저장 · 2회'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.read(logsProvider), isEmpty);
      expect(find.textContaining('사진을 불러오는 중이에요'), findsOneWidget);

      picker.done.complete(XFile.fromData(_photoWithGps()));
      await settleToast(tester);
      await tester.tap(find.text('저장 · 2회'));
      await settleToast(tester);
      final log = c.read(logsProvider).single;
      expect(log.photoBase64, isNotNull);
      expect(log.tags, contains('성수동'));
    });
  });

  group('화면', () {
    testWidgets('잠긴 전체 기간 통계의 실제 숫자를 화면 낭독기가 읽지 않는다', (tester) async {
      final semantics = tester.ensureSemantics();
      final c = scope();
      c.read(logsProvider.notifier).add(_log(1, at: DateTime(2025), sprays: 37));
      setScreen(tester, const Size(390, 844));
      await tester.pumpWidget(_host(c, _opener(showScentStatsSheet)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('전체 🔒'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('37')), findsNothing);
      semantics.dispose();
    });

    for (final (size, scale) in const [(Size(340, 330), 2.0), (Size(360, 740), 1.8)]) {
      testWidgets('$size 글자 $scale배에서 통계·홈이 넘치지 않는다', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        setScreen(tester, size);
        for (final lang in AppLang.values) {
          L.current = lang;
          final c = scope(pro: true);
          final now = DateTime.now();
          c.read(logsProvider.notifier).add(_log(1, at: now));
          await tester.pumpWidget(_host(c, _opener(showScentStatsSheet)));
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '통계 ${lang.name}');
          await tester.pumpWidget(const SizedBox());
          if (size.height > 700) {
            await tester.pumpWidget(_host(c, const AppShell()));
            await tester.pump(const Duration(seconds: 2));
            expect(tester.takeException(), isNull, reason: '홈 ${lang.name}');
            await tester.pumpWidget(const SizedBox());
          }
        }
      });
    }

    testWidgets('상세 화면 아래쪽 그림은 보일 때만 움직이고, 시트가 덮으면 멈춘다', (tester) async {
      setScreen(tester, const Size(360, 740));
      final c = scope(pro: true);
      await tester.pumpWidget(_host(c, PerfumeDetailScreen(perfume: sampleCatalog.first)));
      await tester.pump(const Duration(seconds: 2));
      final diagram = find.byType(SprayGuideDiagram);
      bool moving() => TickerMode.valuesOf(tester.element(diagram)).enabled;
      expect(tester.getTopLeft(diagram).dy, greaterThan(740));
      expect(moving(), isFalse);

      await tester.ensureVisible(diagram);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(moving(), isTrue);

      unawaited(
        showModalBottomSheet<void>(
          context: tester.element(diagram),
          builder: (_) => const SizedBox(height: 100),
        ),
      );
      await tester.pump();
      expect(moving(), isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('일기를 열지 못하면 앱을 지우지 말라고 안내한다', (tester) async {
      setScreen(tester, const Size(360, 740));
      final c = scope(store: PrefsDiaryStore(prefs, isFallback: true));
      await tester.pumpWidget(_host(c, const AppShell()));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('일기를 열지 못했어요'), findsOneWidget);
      await tester.tap(find.text('확인'));
      await tester.pump();
      expect(find.textContaining('일기를 열지 못했어요'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('같은 날 카드를 두 번 공유해도 파일 이름이 다르다', (tester) async {
      const channel = MethodChannel('com.fragrancediary/native');
      final names = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'sharePng') {
          names.add((call.arguments as Map<Object?, Object?>)['filename']! as String);
        }
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      setScreen(tester, const Size(390, 844));
      await tester.pumpWidget(
        _host(scope(), _opener((context) => showLogShareCardSheet(context, log: _log(1)))),
      );
      for (var turn = 1; turn <= 2; turn++) {
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.ios_share_rounded));
        for (var i = 0; i < 40 && names.length < turn; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        }
        await tester.pump(const Duration(seconds: 4));
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
      }
      expect(names, hasLength(2));
      expect(names.first, isNot(names.last));
      for (final name in names) {
        // Android는 이름을 64자에서 자르므로, 구분하는 글자가 그 안에 있어야 합니다.
        expect(name.length, lessThanOrEqualTo(64));
      }
    });

    testWidgets('펼친 화면에서 받은 광고는 접으면 폭에 맞춰 다시 받고, 횟수를 제한한다', (tester) async {
      final ads = FakeAdsService()..autoCompleteBanner = true;
      final auth = FakeAuthBackend();
      final billing = FakeBilling()..enabled = false;
      addTearDown(auth.close);
      addTearDown(billing.updates.close);
      await prefs.setBool(AuthController.onboardingKey, true);
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          billingServiceProvider.overrideWithValue(billing),
          proOverride(free),
          adsEnabledProvider.overrideWithValue(true),
          adsServiceProvider.overrideWithValue(ads),
        ],
      );
      addTearDown(c.dispose);
      setScreen(tester, const Size(700, 800));
      await tester.pumpWidget(_host(c, const Scaffold(body: Column(children: [AdBanner()]))));
      await tester.pumpAndSettle();
      expect(ads.bannerRequests, hasLength(1));

      setScreen(tester, const Size(360, 800));
      await tester.pumpAndSettle();
      expect(ads.bannerRequests, hasLength(2));
      expect(ads.bannerRequests.last.width, lessThan(360));
      expect(ads.bannerRequests.first.handle.disposeCalls, 1);
      expect(find.text('TEST AD'), findsOneWidget);

      for (final width in [340.0, 320.0, 300.0, 280.0, 260.0]) {
        setScreen(tester, Size(width, 800));
        await tester.pumpAndSettle();
      }
      expect(ads.bannerRequests.length, lessThanOrEqualTo(4));
    });
  });

  group('로그인과 PRO', () {
    Future<void> flush() async {
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    (ProviderContainer, FakeAuthBackend, FakeBilling, FakeAdsService) boot({
      required BillingIdSource idSource,
    }) {
      final auth = FakeAuthBackend();
      final billing = FakeBilling();
      final ads = FakeAdsService();
      addTearDown(auth.close);
      addTearDown(billing.updates.close);
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          billingServiceProvider.overrideWithValue(billing),
          billingIdSourceProvider.overrideWithValue(idSource),
          adsEnabledProvider.overrideWithValue(true),
          adsServiceProvider.overrideWithValue(ads),
        ],
      );
      addTearDown(c.dispose);
      c.listen(adsProvider, (_, _) {});
      return (c, auth, billing, ads);
    }

    test('기존 PRO 사용자가 로그인하면 확인이 끝날 때까지 광고를 준비하지 않는다', () async {
      await prefs.remove(AuthController.onboardingKey);
      final gate = Completer<String?>();
      final (c, auth, _, ads) = boot(idSource: (_) => gate.future);
      await flush();
      expect(c.read(proSourceProvider), ProSource.none); // 로그인 화면에서는 결제를 켜지 않음
      expect(c.read(authProvider).onboardingDone, isFalse);
      expect(ads.consentUpdateCalls, 0);
      auth.emit(const AuthAccount(uid: 'kakao:12345', provider: SocialProvider.kakao));
      await flush();
      expect(c.read(authProvider).onboardingDone, isTrue);
      expect(c.read(proSourceProvider), ProSource.none);
      expect(ads.consentUpdateCalls, 0);
      expect(ads.initializeCalls, 0);
    });

    test('게스트로 산 PRO는 로그인 연결 중에도 꺼지지 않는다', () async {
      final gate = Completer<String?>();
      final (c, auth, billing, _) = boot(idSource: (_) => gate.future);
      await flush();
      billing.current = paid;
      await c.read(billingProvider.notifier).refresh();
      expect(c.read(isProProvider), isTrue);
      auth.emit(const AuthAccount(uid: 'kakao:12345', provider: SocialProvider.kakao));
      await flush();
      expect(c.read(isProProvider), isTrue);
    });
  });

  group('언어', () {
    test('직접 등록한 향수의 메모는 모든 언어에서 그대로, 기본 문구는 번역해서 보인다', () {
      Perfume custom(String description) => Perfume.fromJson({
        'id': 'custom-1',
        'is_custom': true,
        'family': '머스크',
        'description': description,
      });
      for (final lang in AppLang.values) {
        L.current = lang;
        expect(custom('My favorite').descriptionLocal, 'My favorite');
        expect(custom('직접 등록한 향수예요.').descriptionLocal, Perfume.customDefaultDescription);
      }
    });

    test('노트 설명·상표 고지는 일본어 화면에서 일본어로 나온다', () {
      L.current = AppLang.ja;
      final kana = RegExp('[ぁ-んァ-ヶ]');
      final notes = {
        for (final p in sampleCatalog) ...[...p.top, ...p.middle, ...p.base],
      };
      final missing = [
        for (final note in notes)
          if (!kana.hasMatch(noteDescription(note))) note,
      ];
      expect(missing, isEmpty);
      expect(BrandDisclaimer.message, matches(kana));
    });
  });

  test('샘플 기록 버튼은 스토어 앱에 나오지 않게 한 조건으로 묶여 있다', () {
    for (final path in [
      'lib/features/home/home_screen.dart',
      'lib/features/history/history_screen.dart',
      'lib/features/settings/settings_sheet.dart',
    ]) {
      expect(File(path).readAsStringSync(), contains('showSampleTools'), reason: path);
    }
    expect(
      File('lib/state/providers.dart').readAsStringSync(),
      contains('const showSampleTools = !kReleaseMode || kIsWeb;'),
    );
  });
}
