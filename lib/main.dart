import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/crash_reporting.dart';
import 'core/i18n.dart';
import 'core/secure_storage_codec.dart';
import 'data/store/open_diary_store.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final crashReporting = CrashReporting.instance.initialize();
  unawaited(crashReporting);
  // 노트 그림(Fluent Emoji 3D, MIT)의 라이선스 고지를 '오픈소스 라이선스' 화면에 올립니다.
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/licenses/fluentui_emoji_LICENSE.txt');
    yield LicenseEntryWithLineBreaks([
      tr('Fluent Emoji (Microsoft) · 노트 그림', 'Fluent Emoji (Microsoft) · note pictures'),
    ], text);
    final ofl = await rootBundle.loadString('assets/licenses/NanumPenScript_OFL.txt');
    yield LicenseEntryWithLineBreaks([
      tr('Nanum Pen Script · 다이어리 손글씨', 'Nanum Pen Script · diary handwriting'),
    ], ofl);
    // 로고 글씨(Montserrat · Allura)도 SIL OFL이라 고지를 함께 올립니다.
    for (final (name, file) in const [
      ('Montserrat', 'Montserrat_OFL.txt'),
      ('Allura', 'Allura_OFL.txt'),
    ]) {
      final fontLicense = await rootBundle.loadString('assets/licenses/$file');
      yield LicenseEntryWithLineBreaks([
        tr('$name · 로고 글씨', '$name · logo lettering', '$name · ロゴ文字'),
      ], fontLicense);
    }
    final photos = await rootBundle.loadString('assets/licenses/sample_photos_CREDITS.txt');
    yield LicenseEntryWithLineBreaks([
      tr(
        '예시 사진 (CC0 · Unsplash/Wikimedia Commons)',
        'Sample photos (CC0 · Unsplash/Wikimedia Commons)',
      ),
    ], photos);
  });
  // 글래스 셰이더를 미리 데워 첫 화면에서 깜빡이지 않게 합니다.
  // 저장된 기록 읽기와는 서로 기다릴 필요가 없어 함께 진행합니다(앱 시작이 그만큼 빨라짐).
  final (_, prefs) = await (LiquidGlassWidgets.initialize(), SharedPreferences.getInstance()).wait;
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    const vault = FlutterSecureStorage(aOptions: AndroidOptions(resetOnError: false));
    const key = 'aromemo_device_key_v1';
    await SecureStorageCodec.protectDeviceKey(
      prefs,
      read: () => vault.read(key: key),
      write: (value) => vault.write(key: key, value: value),
    );
  }
  // 디버그·웹 미리보기에서는 주차·월별 넘김 체험용 두 달치 예시 다이어리를 1회 시딩하고,
  // 실제 스토어 출시용 네이티브 릴리스 빌드에서는 사용자의 실제 기록이 섞이지 않도록 깨끗하게 시작합니다.
  // 기록 저장소: 기기는 SQLite + 사진 파일(예전 저장본은 처음 한 번 옮김), 웹은 예전 방식 그대로.
  final store = await openDiaryStore(
    prefs,
    // 보고를 켠 사용자에 한해 오류 종류만 보냅니다(본문은 crash_reporting.dart에서 버림).
    onOpenFailed: (error, stack) => unawaited(
      crashReporting.then((_) => CrashReporting.instance.report(error, stack, fatal: false)),
    ),
  );
  const billingTest = bool.fromEnvironment('AROMEMO_BILLING_TEST');
  if (!billingTest && (!kReleaseMode || kIsWeb)) {
    await seedDiarySamplesOnce(prefs, store: store);
    await seedTwoMonthDiarySamplesOnce(prefs, store: store);
  } else {
    CollectionController.startEmpty(store);
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        diaryStoreProvider.overrideWithValue(store),
      ],
      child: LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: const FragranceDiaryApp(),
      ),
    ),
  );
}
