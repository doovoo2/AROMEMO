import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/crash_reporting.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/usage/usage.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/settings/usage_setting.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/screen_boot.dart';

class _Crash extends CrashReporting {
  @override
  bool enabled = false;
  @override
  bool get available => true;
  final changes = <bool>[];

  @override
  Future<bool> setEnabled(bool value) async {
    changes.add(value);
    enabled = value;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late ProviderContainer container;
  late UsageConsentController usage;
  late _Crash crash;
  late DateTime now;
  late Duration elapsed;
  late List<Map<String, Object>> sent;
  late String? saved;
  late bool offline;
  late bool writeFails;
  late Completer<void>? connecting;
  late bool lostResponse;
  late int calls;

  void open({bool production = true, int major = 1}) {
    elapsed = Duration.zero;
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        usageSessionProvider.overrideWithValue(
          production
              ? UsageSession(
                  platform: UsagePlatform.android,
                  major: major,
                  saved: saved,
                  now: () => now,
                  elapsed: () => elapsed,
                  save: (value) async {
                    if (writeFails) throw const FileSystemException();
                    saved = value;
                  },
                  send: (data, reserve) async {
                    calls++;
                    if (offline) throw const SocketException('offline');
                    if (connecting != null) await connecting!.future;
                    if (!await reserve()) return;
                    sent.add(data);
                    if (lostResponse) throw TimeoutException('response lost');
                  },
                )
              : null,
        ),
        usageCrashProvider.overrideWithValue(crash),
      ],
    );
    usage = container.read(usageProvider.notifier);
  }

  void advance(Duration by) {
    now = now.add(by);
    elapsed += by;
  }

  bool ask() => container.read(usageConsentAskProvider);
  List<Object?> names() => sent.map((row) => row['milestone']).toList();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_lang_v1': 'ja'});
    prefs = await SharedPreferences.getInstance();
    crash = _Crash();
    now = DateTime(2027, 1, 1, 12);
    saved = null;
    sent = [];
    calls = 0;
    offline = writeFails = lostResponse = false;
    connecting = null;
    open();
  });
  tearDown(() => container.dispose());

  test('동의 전에는 기기에서만 대기하고, 동의 뒤 요청에는 허용된 다섯 값만 있다', () async {
    expect(ask(), isFalse);
    usage.mark(UsageMilestone.consented);
    usage.mark(UsageMilestone.backupMade);
    usage.mark(UsageMilestone.backupMade);
    advance(const Duration(seconds: 60));
    usage.logSaved();
    expect(ask(), isTrue);
    await usage.settled();
    expect(sent, isEmpty);
    await usage.answer(usage: true, crash: false);
    expect(ask(), isFalse);
    await usage.settled();
    expect(
      sent,
      unorderedEquals([
        for (final name in ['consented', 'backupMade', 'firstLogDay0', 'firstLogFast'])
          {
            'milestone': name,
            'week': '2026-W53',
            'platform': 'android',
            'language': 'ja',
            'version': 1,
          },
      ]),
    );
    expect(crash.changes, isEmpty);
    container.dispose();
    open();
    usage.logSaved();
    usage.mark(UsageMilestone.backupMade);
    await usage.settled();
    expect(sent, hasLength(4));
    expect(ask(), isFalse);
  });

  test('기록이 없으면 다시 연 때 묻고 창을 두 번 닫으면 끈다', () async {
    usage.mark(UsageMilestone.verdictOpened);
    await usage.settled();
    container.dispose();
    open();
    expect(ask(), isTrue);
    await usage.dismiss();
    usage.logSaved();
    expect(ask(), isFalse);
    await usage.settled();
    container.dispose();
    open();
    expect(ask(), isTrue);
    await usage.dismiss();
    usage.reopen();
    expect(ask(), isFalse);
    expect(container.read(usageProvider).consent, UsageConsent.disabled);
    expect(sent, isEmpty);
  });

  test('거절하면 대기를 지우고 다시 켜도 과거 단계를 복원하지 않는다', () async {
    usage.mark(UsageMilestone.paywallSeen);
    usage.logSaved();
    await usage.answer(usage: false, crash: true);
    expect(crash.changes, [true]);
    expect((jsonDecode(saved!) as Map)['pending'], isEmpty);
    usage.mark(UsageMilestone.backupMade);
    await usage.settled();
    container.dispose();
    open();
    expect(ask(), isFalse);
    expect(sent, isEmpty);
    await usage.setEnabled(true);
    await usage.settled();
    expect(names(), ['consented']);
    expect(crash.changes, [true]);
  });

  test('오류 보고 기존 동의는 통계 동의와 별개로 유지한다', () async {
    crash.enabled = true;
    await usage.answer(usage: false, crash: false);
    expect(crash.enabled, isTrue);
    expect(crash.changes, isEmpty);
    expect(sent, isEmpty);
  });

  test('오프라인이면 다음 실행에서 재시도하며 응답 유실 뒤 중복 집계하지 않는다', () async {
    offline = true;
    await usage.answer(usage: true, crash: false);
    usage.mark(UsageMilestone.sampleRechecked);
    await usage.settled();
    expect(sent, isEmpty);
    container.dispose();
    offline = false;
    lostResponse = true;
    open();
    await usage.settled();
    expect(names(), unorderedEquals(['sampleRechecked', 'consented']));
    container.dispose();
    open();
    usage.reopen();
    await usage.settled();
    expect(sent, hasLength(2));
  });

  test('연결 도중 끄면 대기열·후속 전송을 중단한다', () async {
    connecting = Completer<void>();
    await usage.answer(usage: true, crash: false);
    usage.mark(UsageMilestone.verdictOpened);
    await usage.setEnabled(false);
    connecting!.complete();
    usage.mark(UsageMilestone.backupMade);
    await usage.settled();
    container.dispose();
    open();
    await usage.settled();
    expect(sent, isEmpty);
    expect((jsonDecode(saved!) as Map)['pending'], isEmpty);
  });

  test('만 14세 미만 답변은 전송 직전에도 우선하며 이전 동의와 대기도 취소한다', () async {
    connecting = Completer<void>();
    await usage.answer(usage: true, crash: true);
    await container.read(under14Provider.notifier).set(true);
    connecting!.complete();
    await usage.settled();
    expect(crash.enabled, isFalse);
    container.dispose();
    open();
    usage.logSaved();
    usage.mark(UsageMilestone.paywallSeen);
    await usage.answer(usage: true, crash: true);
    await usage.settled();
    expect(ask(), isFalse);
    expect(crash.enabled, isFalse);
    expect(sent, isEmpty);
    await container.read(under14Provider.notifier).set(false);
    await usage.settled();
    expect(sent, isEmpty);
  });

  test('모바일 테스트 릴리스는 동의·설정을 유지하되 네트워크와 보낸 단계는 0건이다', () async {
    await usage.settled();
    container.dispose();
    saved = null;
    open(major: 0);
    usage.logSaved();
    expect(ask(), isTrue);
    expect(await usage.answer(usage: true, crash: false), UsageAnswer.saved);
    usage.mark(UsageMilestone.backupMade);
    await usage.settled();
    container.dispose();
    open(major: 0);
    usage.reopen();
    await usage.settled();
    expect(ask(), isFalse);
    expect(container.read(usageProvider).enabled, isTrue);
    expect((jsonDecode(saved!) as Map)['sent'], isEmpty);
    expect(calls, 0);
  });

  test('사용 불가 빌드와 손상된 저장값에서는 전송하지 않는다', () async {
    await usage.settled();
    container.dispose();
    saved = null;
    open(production: false);
    usage.logSaved();
    await usage.answer(usage: true, crash: true);
    await usage.settled();
    expect(ask(), isFalse);
    expect(saved, isNull);
    container.dispose();
    saved = '{"consent":"enabled","pending":["consented"],"opened":"invalid"}';
    open();
    await usage.settled();
    expect(sent, isEmpty);
    expect(
      usageBuildEnabled(
        release: true,
        web: false,
        major: 1,
        test: false,
        platform: TargetPlatform.iOS,
      ),
      isTrue,
    );
    for (final (release, web, major, test, platform) in [
      (true, true, 1, false, TargetPlatform.android),
      (false, false, 1, false, TargetPlatform.android),
      (true, false, 1, true, TargetPlatform.android),
      (true, false, 0, false, TargetPlatform.android),
      (true, false, 1, false, TargetPlatform.windows),
    ]) {
      expect(
        usageBuildEnabled(release: release, web: web, major: major, test: test, platform: platform),
        isFalse,
      );
    }
  });

  test('기기 저장이 실패하면 동의를 적용하지 않고 전송하지 않는다', () async {
    writeFails = true;
    expect(await usage.answer(usage: true, crash: false), UsageAnswer.failed);
    usage.mark(UsageMilestone.paywallSeen);
    await usage.settled();
    expect(sent, isEmpty);
    expect(container.read(usageProvider).enabled, isFalse);
    expect(calls, 0);
  });

  test('첫 실행 전에 만 14세 미만으로 표시된 기기는 화면과 요청이 모두 없다', () async {
    await usage.settled();
    container.dispose();
    await prefs.setBool(Under14Controller.storageKey, true);
    crash.enabled = true;
    open();
    usage.logSaved();
    usage.mark(UsageMilestone.backupMade);
    expect(await usage.setEnabled(true), isFalse);
    expect(await usage.answer(usage: true, crash: true), UsageAnswer.failed);
    await usage.settled();
    expect(container.read(usageProvider).available, isFalse);
    expect(ask(), isFalse);
    expect(calls, 0);
    expect(crash.enabled, isFalse);
  });

  test('동의 전 대기 중인 단계는 재시작 뒤 동의해도 한 번씩만 보낸다', () async {
    usage.mark(UsageMilestone.paywallSeen);
    usage.logSaved();
    await usage.settled();
    expect(calls, 0);
    container.dispose();
    open();
    expect(ask(), isTrue);
    await usage.answer(usage: true, crash: false);
    usage.mark(UsageMilestone.paywallSeen);
    await usage.settled();
    expect(names(), unorderedEquals(['consented', 'firstLogDay0', 'firstLogFast', 'paywallSeen']));
    expect(calls, 4);
  });

  test('동의 뒤 오프라인에서 끄면 다음 실행에서 밀린 단계는 보내지 않는다', () async {
    await usage.answer(usage: true, crash: false);
    await usage.settled();
    offline = true;
    usage.mark(UsageMilestone.backupMade);
    await usage.settled();
    await usage.setEnabled(false);
    final attempts = calls;
    container.dispose();
    offline = false;
    open();
    usage.mark(UsageMilestone.verdictOpened);
    await usage.settled();
    expect(calls, attempts);
    await usage.setEnabled(true);
    await usage.settled();
    expect(names(), ['consented']);
  });

  test('정식 Android 빌드에만 사용 숫자 전송을 명시적으로 허용한다', () {
    final script = File('tool/build_release.ps1').readAsLinesSync();
    final flag = script.singleWhere((line) => line.contains('AROMEMO_USAGE_MAJOR'));
    expect(flag, contains(r'if ($Store)'));
    expect(usageUiEnabled(release: true, web: false, platform: TargetPlatform.android), isTrue);
    expect(usageUiEnabled(release: false, web: false, platform: TargetPlatform.android), isFalse);
    expect(usageUiEnabled(release: true, web: true, platform: TargetPlatform.iOS), isFalse);
  });

  test('사용 숫자 요청은 callable 규격의 다섯 값만 보내며 토큰을 자동으로 붙이지 않는다', () {
    final io = File('lib/core/usage/usage_io.dart').readAsStringSync();
    expect(io, contains("jsonEncode({'data': data})"));
    expect(io, contains('..userAgent = null'));
    expect(io, contains('request.followRedirects = false'));
    expect(io, isNot(contains('package:cloud_functions/')));
    expect(io, isNot(contains('package:firebase_auth/')));
    expect(io, isNot(contains('print(')));
    expect(io, isNot(contains('recordError(')));
    expect(RegExp(r'headers\.set\(').allMatches(io), hasLength(1));
    expect(io, contains("headers.set(HttpHeaders.contentTypeHeader, 'application/json')"));
  });

  test('첫 기록은 기기에 저장을 마친 뒤에만 집계한다', () async {
    final saved = Completer<bool>();
    final pending = usage.afterLogWrite(saved.future);
    expect(ask(), isFalse);
    saved.complete(true);
    await pending;
    expect(ask(), isTrue);
  });

  test('저장에 실패한 기록에서는 묻지 않고, 실제로 저장된 기록에서 묻는다', () async {
    await usage.afterLogWrite(Future.value(false));
    expect(ask(), isFalse);
    final log = SprayLog(
      id: 'first',
      perfumeId: 'pdm_delina',
      sprayedAt: now,
      occasion: Occasion.beforeWork,
      points: const {BodyPart.wristL: 1},
    );
    await usage.afterLogWrite(container.read(logsProvider.notifier).addAndWait(log));
    expect(ask(), isTrue);
  });

  test('폰이 잠든 시간은 첫날·30일 기록·구매에 포함하되 60초 안으로 세지 않는다', () async {
    advance(const Duration(seconds: 8));
    now = now.add(const Duration(hours: 1));
    usage.logSaved();
    now = now.add(const Duration(days: 31));
    usage.logSaved();
    usage.mark(UsageMilestone.purchased35);
    await usage.answer(usage: true, crash: false);
    await usage.settled();
    expect(names(), unorderedEquals(['consented', 'firstLogDay0', 'active30', 'purchased35']));
  });

  test('벽시계로 61초, 경과 시계로 59초면 빠른 기록이 아니다', () async {
    advance(const Duration(seconds: 59));
    now = now.add(const Duration(seconds: 2));
    usage.logSaved();
    await usage.answer(usage: true, crash: false);
    await usage.settled();
    expect(names(), unorderedEquals(['consented', 'firstLogDay0']));
  });

  test('사진을 고르러 잠깐 나갔다 오면 첫 기록 도중에는 묻지 않는다', () {
    usage.pause();
    advance(const Duration(seconds: 15));
    usage.reopen();
    expect(ask(), isFalse);
  });

  test('동의 창을 닫고 잠깐 공유 창에 다녀오면 다시 묻지 않는다', () async {
    usage.logSaved();
    await usage.dismiss();
    usage.pause();
    advance(const Duration(seconds: 5));
    usage.reopen();
    expect(ask(), isFalse);
  });

  test('벽시계가 뒤로 가거나 30분 미만 비우면 보류하고 30분이면 다시 묻는다', () async {
    usage.logSaved();
    await usage.dismiss();
    for (final seconds in [-1, 1799, 1800]) {
      usage.pause();
      now = now.add(Duration(seconds: seconds));
      usage.reopen();
      expect(ask(), seconds == 1800);
    }
  });

  test('짧게 비웠어도 밀린 것은 다시 보낸다', () async {
    offline = true;
    await usage.answer(usage: true, crash: false);
    await usage.settled();
    usage.pause();
    advance(const Duration(seconds: 1));
    offline = false;
    usage.reopen();
    await usage.settled();
    expect(names(), ['consented']);
  });

  test('시계가 뒤로 가면 첫 기록의 시각을 추측하지 않는다', () async {
    now = now.subtract(const Duration(seconds: 1));
    usage.logSaved();
    advance(const Duration(seconds: 5));
    usage.logSaved();
    await usage.answer(usage: true, crash: false);
    await usage.settled();
    expect(names(), ['consented']);
    advance(const Duration(days: 32));
    now = now.subtract(const Duration(hours: 1));
    usage.logSaved();
    await usage.settled();
    expect(names(), ['consented']);
  });

  test('첫 기록 60초 초과와 첫날, 30~36일 기록, 35일 구매를 구분한다', () async {
    advance(const Duration(seconds: 61));
    usage.logSaved();
    await usage.answer(usage: true, crash: false);
    advance(const Duration(days: 29));
    usage.logSaved();
    await usage.settled();
    expect(names(), unorderedEquals(['consented', 'firstLogDay0']));
    advance(const Duration(days: 1));
    usage.logSaved();
    usage.mark(UsageMilestone.purchased35);
    await usage.settled();
    expect(names(), unorderedEquals(['consented', 'firstLogDay0', 'active30', 'purchased35']));
  });

  test('다시 열었더라도 처음 켠 뒤 60초 안에 저장하면 첫 기록 시간을 센다', () async {
    advance(const Duration(seconds: 20));
    await usage.settled();
    container.dispose();
    open();
    advance(const Duration(seconds: 30));
    usage.logSaved();
    await usage.answer(usage: true, crash: false);
    await usage.settled();
    expect(names(), unorderedEquals(['consented', 'firstLogDay0', 'firstLogFast']));
  });

  test('다음 날에는 첫날로 세지 않고 37일 이후 기록과 구매는 제외한다', () async {
    advance(const Duration(days: 37));
    usage.logSaved();
    usage.mark(UsageMilestone.purchased35);
    await usage.answer(usage: true, crash: false);
    await usage.settled();
    expect(names(), ['consented']);
  });

  testWidgets('첫 검색이 성공하면 그 뒤 결과 없음은 세지 않는다', (tester) async {
    container.dispose();
    open();
    usage.searchChanged(empty: true);
    await tester.pump(const Duration(milliseconds: 100));
    usage.searchChanged(empty: false);
    await tester.pump(const Duration(seconds: 1));
    usage.searchChanged(empty: true);
    await tester.pump(const Duration(seconds: 1));
    await usage.answer(usage: true, crash: false);
    await usage.settled();
    expect(names(), ['consented']);
  });

  testWidgets('빈 검색어를 제외하고 첫 검색 실패는 한 번만 센다', (tester) async {
    container.dispose();
    open();
    usage.searchChanged(empty: null);
    await tester.pump(const Duration(seconds: 1));
    usage.searchChanged(empty: true);
    await tester.pump(const Duration(seconds: 1));
    await usage.answer(usage: true, crash: false);
    await usage.settled();
    expect(names(), unorderedEquals(['consented', 'firstSearchEmpty']));
  });

  for (final screen in <Widget>[const AddPerfumeScreen(), const CatalogScreen()]) {
    testWidgets('${screen.runtimeType}에서 검색어는 저장·전송하지 않고 첫 검색 실패만 센다', (tester) async {
      final scope = await bootScreen(
        tester,
        screen,
        overrides: [usageSessionProvider.overrideWithValue(container.read(usageSessionProvider))],
      );
      const query = 'no-such-perfume-private-123456';
      await tester.enterText(find.byType(TextField).first, query);
      await settle(tester);
      final tracker = scope.read(usageProvider.notifier);
      await tracker.answer(usage: true, crash: false);
      await tracker.settled();
      expect(names(), unorderedEquals(['consented', 'firstSearchEmpty']));
      expect(saved, isNot(contains(query)));
      expect(jsonEncode(sent), isNot(contains(query)));
      await closeScreen(tester);
    });
  }

  test('짧은 동의 안내와 상세 안내에서 보내는 곳, 선택권, 설정과 보관 기간을 알린다', () {
    addTearDown(() => L.current = AppLang.ko);
    for (final (lang, action, choice, retention) in [
      (AppLang.ko, '설정', '거절', '13개월'),
      (AppLang.en, 'Settings', 'decline', '13 months'),
      (AppLang.ja, '設定', '断', '13か月'),
    ]) {
      L.current = lang;
      expect(usageSummary(), allOf(contains('Google'), contains(action), contains(choice)));
      expect(usageDetails(), allOf(contains('Google'), contains(action), contains(retention)));
    }
  });

  testWidgets('설정에서 동의 내용을 확인한 뒤 켜고 끌 수 있다', (tester) async {
    container.dispose();
    open();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: UsageSetting())),
      ),
    );
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.textContaining('13개월'), findsOneWidget);
    expect(sent, isEmpty);
    await tester.tap(find.text('켜기'));
    await tester.pumpAndSettle();
    expect(names(), ['consented']);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(container.read(usageProvider).enabled, isFalse);
    await container.read(under14Provider.notifier).set(true);
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsNothing);
  });
}
