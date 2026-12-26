import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/crash_reporting.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/features/settings/crash_reporting_setting.dart';
import 'package:material_ui/material_ui.dart';

class _Sdk extends Fake implements FirebaseCrashlytics {
  @override
  bool isCrashlyticsCollectionEnabled = false;
  int deletions = 0;
  final events = <(String, String, bool)>[];
  bool fail = false;
  Completer<void>? gate;

  @override
  Future<void> deleteUnsentReports() async => deletions++;

  @override
  Future<void> setCrashlyticsCollectionEnabled(bool enabled) async {
    await gate?.future;
    if (fail) throw StateError('SDK');
    isCrashlyticsCollectionEnabled = enabled;
  }

  @override
  Future<void> recordError(
    dynamic exception,
    StackTrace? stack, {
    dynamic reason,
    Iterable<Object> information = const [],
    bool? printDetails,
    bool fatal = false,
  }) async {
    if (fail) throw StateError('SDK');
    events.add(('$exception|$reason|${information.join()}|$printDetails', '$stack', fatal));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Sdk sdk;
  late CrashReporting reporting;

  setUp(() {
    sdk = _Sdk();
    reporting = CrashReporting();
    final flutter = FlutterError.onError;
    final dispatcher = PlatformDispatcher.instance;
    final previous = dispatcher.onError;
    addTearDown(() {
      FlutterError.onError = flutter;
      dispatcher.onError = previous;
      reporting.dispose();
    });
  });

  test('Android and iOS disable automatic reporting before Dart starts', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(
      manifest,
      matches(RegExp(r'firebase_crashlytics_collection_enabled"\s+android:value="false"')),
    );
    expect(plist, matches(RegExp(r'FirebaseCrashlyticsCollectionEnabled</key>\s*<false/>')));
    final build = File('tool/build_release.ps1').readAsStringSync();
    expect(
      build,
      contains(
        'build apk @common --target-platform android-arm64 --dart-define=AROMEMO_TEST_REPORT=true',
      ),
    );
    expect(build, contains('build appbundle @common'));
    expect('AROMEMO_TEST_REPORT'.allMatches(build).length, 1);
  });

  test('off by default, clears pending reports, and honors a changed choice', () async {
    await reporting.initialize(connect: () async => sdk);
    expect(reporting.available, isTrue);
    expect(reporting.enabled, isFalse);
    expect(sdk.deletions, 1);
    await reporting.report(StateError('private'), null, fatal: false);
    expect(await reporting.sendTestReport(), isFalse);
    expect(sdk.events, isEmpty);
    expect(await reporting.setEnabled(true), isTrue);
    expect(await reporting.sendTestReport(), isTrue);
    expect(sdk.events.single.$1, 'AromemoTestReport|null||false');
    expect(sdk.events.single.$3, isFalse);
    sdk.gate = Completer<void>();
    final stop = reporting.setEnabled(false);
    expect(await reporting.setEnabled(true), isFalse);
    expect(await reporting.sendTestReport(), isFalse);
    sdk.gate!.complete();
    await stop;
    expect(sdk.isCrashlyticsCollectionEnabled, isFalse);
    expect(await reporting.sendTestReport(), isFalse);
    expect(sdk.events, hasLength(1));
  });

  test('14세 미만 기기는 기존 동의를 시작할 때 끄고 오류 보고를 허용하지 않는다', () async {
    sdk.isCrashlyticsCollectionEnabled = true;
    reporting.setUnder14(true);
    await reporting.initialize(connect: () async => sdk);
    expect(sdk.isCrashlyticsCollectionEnabled, isFalse);
    expect(await reporting.setEnabled(true), isFalse);
    await reporting.report(StateError('private'), null, fatal: false);
    expect(sdk.events, isEmpty);
    reporting.setUnder14(false);
    expect(reporting.enabled, isFalse);
  });

  test('오류 보고를 켜는 도중 14세 미만이라고 답해도 켜지지 않는다', () async {
    await reporting.initialize(connect: () async => sdk);
    sdk.gate = Completer<void>();
    final change = reporting.setEnabled(true);
    reporting.setUnder14(true);
    sdk.gate!.complete();
    expect(await change, isFalse);
    expect(sdk.isCrashlyticsCollectionEnabled, isFalse);
    expect(await reporting.sendTestReport(), isFalse);
  });

  test('14세 미만으로 바뀐 뒤 SDK가 끄기에 실패해도 앱은 보고를 보내지 않는다', () async {
    sdk.isCrashlyticsCollectionEnabled = true;
    await reporting.initialize(connect: () async => sdk);
    sdk.fail = true;
    reporting.setUnder14(true);
    await Future<void>.delayed(Duration.zero);
    sdk.fail = false;
    await reporting.report(StateError('private'), null, fatal: false);
    expect(sdk.events, isEmpty);
    expect(await reporting.sendTestReport(), isFalse);
  });

  test('framework and async handlers preserve earlier handlers and omit private data', () async {
    var flutterCalls = 0;
    var asyncCalls = 0;
    FlutterError.onError = (_) => flutterCalls++;
    PlatformDispatcher.instance.onError = (_, _) {
      asyncCalls++;
      return true;
    };
    sdk.isCrashlyticsCollectionEnabled = true;
    await reporting.initialize(connect: () async => sdk);
    expect(sdk.deletions, 0);
    const frame = '#0      save (package:fragrance_diary/main.dart:10:4)';
    final stack = StackTrace.fromString(
      '$frame\n#1      load (file:///private/photo.jpg:1:1)\n'
      'https://example.com/?latitude=37&key=secret\n'
      "build_id: 'abc123'\n    #00 abs 12ab virt 0012 _kDartIsolateSnapshotInstructions+0x12",
    );
    final error = FormatException('private memo, password', 'secret');
    FlutterError.onError!(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        context: ErrorDescription('private'),
        informationCollector: () => [ErrorDescription('secret')],
      ),
    );
    expect(PlatformDispatcher.instance.onError!(error, stack), isTrue);
    expect((flutterCalls, asyncCalls), (1, 1));
    expect(sdk.events.map((event) => event.$3), [false, true]);
    for (final event in sdk.events) {
      expect(event.$1, 'FormatException|null||false');
      expect(event.$2, contains(frame));
      expect(event.$2, contains("build_id: 'abc123'"));
      expect(event.$2, contains('virt 0012'));
      expect(event.$2, isNot(matches(RegExp('private|photo|latitude|secret'))));
    }
  });

  test('unavailable SDK and failed writes never break local app operation', () async {
    await reporting.initialize(connect: () async => throw StateError('offline'));
    expect(reporting.available, isFalse);
    expect(await reporting.setEnabled(true), isFalse);
    await reporting.initialize(connect: () async => sdk);
    sdk.fail = true;
    expect(await reporting.setEnabled(true), isFalse);
    expect(reporting.enabled, isFalse);
    expect(reporting.changing, isFalse);
    sdk.fail = false;
    await reporting.setEnabled(true);
    sdk.fail = true;
    expect(await reporting.sendTestReport(), isFalse);
    expect(await reporting.setEnabled(false), isFalse);
    expect(reporting.enabled, isTrue);
  });

  testWidgets('Android adapts only the new Dart AOT label without moving the PC', (_) async {
    const prefix = '    #00 abs 0000006faf71b993 virt 00000000005e4993 ';
    const current = '${prefix}_kDartSnapshotText+0x364993';
    const legacy = '${prefix}_kDartIsolateSnapshotInstructions+0x364993';
    const build = "build_id: '564bef2df9d912f3d7d487285d0281de'";
    const unchanged = '#01 abs 1100 virt 0020 _otherSymbol+0x10';
    final stack = StackTrace.fromString(
      '$build\n$current\n$unchanged\n$current?private=1\n/private/photo.jpg',
    );
    final result = CrashReporting.safeStack(stack);
    expect(result.toString(), '$build\n$legacy\n$unchanged');
    expect(CrashReporting.safeStack(result).toString(), result.toString());
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('other platforms preserve the Dart VM frame', (_) async {
    const frame = '    #00 abs 12ab virt 0012 _kDartSnapshotText+0x12';
    expect(CrashReporting.safeStack(StackTrace.fromString(frame)).toString(), frame);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('settings gate test reports by build and consent in three languages', (tester) async {
    final initial = L.current;
    addTearDown(() => L.current = initial);
    await reporting.initialize(connect: () async => sdk);
    for (final lang in AppLang.values) {
      L.current = lang;
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            child: SizedBox(width: 300, child: CrashReportingSetting(reporting: reporting)),
          ),
        ),
      );
      // 보내는 내용은 언제든 볼 수 있고, 켤 때는 먼저 보여 준 뒤 동의해야 켜집니다.
      final details = find.textContaining('Firebase Crashlytics');
      expect(details, findsNothing);
      await tester.tap(find.byType(TextButton));
      await tester.pumpAndSettle();
      expect(details, findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      await tester.tap(
        find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)),
      );
      await tester.pumpAndSettle();
      expect(sdk.isCrashlyticsCollectionEnabled, isFalse);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(details, findsOneWidget);
      expect(sdk.isCrashlyticsCollectionEnabled, isFalse, reason: '묻는 동안은 꺼져 있다');
      await tester.tap(find.text(tr('취소', 'Cancel', 'キャンセル')));
      await tester.pumpAndSettle();
      expect(sdk.isCrashlyticsCollectionEnabled, isFalse, reason: '취소하면 그대로');
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(sdk.isCrashlyticsCollectionEnabled, isTrue);
      if (CrashReporting.testReportEnabled) {
        expect(find.byType(TextButton), findsNWidgets(2));
        await tester.tap(find.byType(TextButton).last);
        await tester.pumpAndSettle();
        expect(sdk.events.last.$1, 'AromemoTestReport|null||false');
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      } else {
        expect(find.byType(TextButton), findsOneWidget);
      }
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(sdk.isCrashlyticsCollectionEnabled, isFalse, reason: '끌 때는 묻지 않는다');
      expect(find.byType(TextButton), findsOneWidget);
    }
  });
}
