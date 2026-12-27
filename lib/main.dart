import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/crash_reporting.dart';
import 'core/i18n.dart';
import 'core/local_file_image.dart';
import 'core/mobile_secure_storage.dart';
import 'core/secure_storage_codec.dart';
import 'core/usage/usage.dart';
import 'data/sample_logs.dart';
import 'data/store/open_diary_store.dart';
import 'features/record/lost_record.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final usage = openUsageSession();
  final preferences = SharedPreferences.getInstance();
  final crashReporting = preferences.then((prefs) {
    CrashReporting.instance.setUnder14(prefs.get(Under14Controller.storageKey) == true);
    return CrashReporting.instance.initialize();
  });
  unawaited(crashReporting);
  // 노트 그림(Fluent Emoji 3D, MIT)의 라이선스 고지를 '오픈소스 라이선스' 화면에 올립니다.
  LicenseRegistry.addLicense(() async* {
    // 로고 글씨(Montserrat · Allura)도 SIL OFL이라 고지를 함께 올립니다.
    for (final (title, file) in [
      (
        tr('Fluent Emoji (Microsoft) · 노트 그림', 'Fluent Emoji (Microsoft) · note pictures'),
        'fluentui_emoji_LICENSE.txt',
      ),
      (
        tr('Nanum Pen Script · 다이어리 손글씨', 'Nanum Pen Script · diary handwriting'),
        'NanumPenScript_OFL.txt',
      ),
      for (final font in ['Montserrat', 'Allura'])
        (tr('$font · 로고 글씨', '$font · logo lettering', '$font · ロゴ文字'), '${font}_OFL.txt'),
      (
        tr(
          '예시 사진 (CC0 · Unsplash/Wikimedia Commons)',
          'Sample photos (CC0 · Unsplash/Wikimedia Commons)',
        ),
        'sample_photos_CREDITS.txt',
      ),
    ]) {
      yield LicenseEntryWithLineBreaks([
        title,
      ], await rootBundle.loadString('assets/licenses/$file'));
    }
  });
  // 글래스 셰이더를 미리 데워 첫 화면에서 깜빡이지 않게 합니다.
  // 저장된 기록 읽기와는 서로 기다릴 필요가 없어 함께 진행하고, 화면을 만들기 전에 끝납니다.
  // 앱은 프리미엄 품질을 쓰지 않으므로(표준·최소뿐) 그 셰이더 3개(약 3.2MB)는 읽지 않습니다(never).
  // 가벼운 셰이더는 never여도 미리 읽습니다. 프리미엄 품질을 추가하면 auto로 되돌리세요.
  // 미리 데우기가 실패해도(일부 기기의 셰이더 오류) 앱은 열려야 합니다. 셰이더는 그릴 때 다시 읽습니다.
  final glassReady = LiquidGlassWidgets.initialize(warmUpMode: GlassWarmUpMode.never)
      .catchError((Object _) {});
  final prefs = await preferences;
  final lost = LostRecord.find(prefs);
  // 기기 키 확인(Keystore·키체인 읽기)과 일기 저장소 열기는 서로 기다리지 않고 함께 합니다.
  // 둘 다 수십~수백 ms가 걸려, 차례로 하면 첫 화면이 그만큼 늦게 뜹니다. 기기 키로는 결제 상태 캐시만
  // 암호화하고(일기 저장소는 쓰지 않음), 화면을 만들기 전에 둘 다 끝납니다.
  Future<void> protectDeviceKey() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    const key = 'aromemo_device_key_v1';
    await SecureStorageCodec.protectDeviceKey(
      prefs,
      read: () => mobileDeviceKeyVault.read(key: key),
      write: (value) => mobileDeviceKeyVault.write(key: key, value: value),
    );
  }

  final deviceKey = protectDeviceKey();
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
  await deviceKey;
  await glassReady;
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
        usageSessionProvider.overrideWithValue(await usage),
        diaryStoreProvider.overrideWithValue(store),
        lostRecordProvider.overrideWithValue(lost),
      ],
      child: LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: const FragranceDiaryApp(),
      ),
    ),
  );
  // 되찾을 사진도 임시 파일이라, 다 읽은 뒤에 지웁니다.
  await lost?.photo;
  await clearTempCopies(backups: true);
}
