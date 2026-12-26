import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import 'firebase_startup.dart';

/// Only the native SDK persists this device's choice. A diary restore must
/// never enable reporting, and the manifest/plist default is off.
class CrashReporting extends ChangeNotifier {
  static final instance = CrashReporting();
  static const testReportEnabled = bool.fromEnvironment('AROMEMO_TEST_REPORT');

  static bool get supported => supportsNativeFirebase;

  FirebaseCrashlytics? _sdk;
  bool _enabled = false;
  bool _changing = false;
  bool _under14 = false;

  bool get enabled => _enabled;
  bool get changing => _changing;
  bool get available => _sdk != null;

  /// SDK의 설정 저장에 실패하더라도 이 실행에서는 즉시 보고를 차단한다.
  void setUnder14(bool value) {
    _under14 = value;
    if (value && enabled && !changing) unawaited(setEnabled(false));
  }

  Future<void> initialize({Future<FirebaseCrashlytics> Function()? connect}) async {
    if (!supported || available) return;
    try {
      final sdk = await (connect ?? _connect)();
      _enabled = sdk.isCrashlyticsCollectionEnabled;
      if (_under14 && _enabled) {
        await sdk.setCrashlyticsCollectionEnabled(false);
        _enabled = false;
      }
      if (!_enabled) await sdk.deleteUnsentReports();
      _sdk = sdk;
    } catch (_) {
      // A missing configuration or SDK failure must not block the local diary.
      return;
    }
    final previousFlutter = FlutterError.onError;
    FlutterError.onError = (details) {
      unawaited(report(details.exception, details.stack, fatal: false));
      previousFlutter?.call(details);
    };
    final dispatcher = PlatformDispatcher.instance;
    final previousAsync = dispatcher.onError;
    dispatcher.onError = (error, stack) {
      unawaited(report(error, stack, fatal: true));
      return previousAsync?.call(error, stack) ?? _enabled;
    };
    notifyListeners();
  }

  static Future<FirebaseCrashlytics> _connect() async {
    // Android reads the generated resources, Apple reads the bundled plist.
    await firebaseApp;
    return FirebaseCrashlytics.instance;
  }

  Future<bool> setEnabled(bool value) async {
    final sdk = _sdk;
    if (sdk == null || _changing || (value && _under14)) return false;
    if (_enabled == value) return true;
    _changing = true;
    notifyListeners();
    try {
      await sdk.setCrashlyticsCollectionEnabled(value);
      _enabled = value;
      if (value && _under14) {
        await sdk.setCrashlyticsCollectionEnabled(false);
        _enabled = false;
        return false;
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      _changing = false;
      notifyListeners();
    }
  }

  Future<bool> sendTestReport() => _record('AromemoTestReport', StackTrace.current, fatal: false);

  Future<void> report(Object error, StackTrace? stack, {required bool fatal}) async {
    if (!_enabled || _changing) return;
    await _record(error.runtimeType.toString(), stack, fatal: fatal);
  }

  Future<bool> _record(String type, StackTrace? stack, {required bool fatal}) async {
    final sdk = _sdk;
    if (sdk == null || _under14 || !_enabled || _changing) return false;
    try {
      // Exception text, FlutterErrorDetails and diagnostics can contain
      // user input, request URLs, SQL arguments or paths to private photos.
      await sdk.recordError(type, safeStack(stack), fatal: fatal, printDetails: false);
      return true;
    } catch (_) {
      // Never route reporter failures back into the global exception handlers.
      return false;
    }
  }

  // Keep VM frames and the build ID used to resolve obfuscated Flutter PCs.
  // Reject arbitrary text from custom StackTraces and absolute paths.
  static final _frame = RegExp(
    r'^#\d+\s+[\w.<>$ =\[\]+*/~-]+ \((?:package:|dart:)[\w./-]+:\d+(?::\d+)?\)$'
    r"|^build_id: '[a-fA-F0-9]+'$"
    r'|^\s*#\d+ abs [a-f0-9]+(?: virt [a-f0-9]+)?(?: [\w.$+<>-]+)?$',
  );

  // Dart 3.14 renamed the AOT text symbol. Older Android Crashlytics parsers
  // may leave these frames raw (flutterfire#18993). Only adapt the label sent
  // to Crashlytics. The VM's abs, virt, offset and build ID must not change.
  static final _androidText = RegExp(
    r'^(\s*#\d+ abs [a-f0-9]+ virt [a-f0-9]+ )_kDartSnapshotText(\+0x[a-f0-9]+)$',
  );

  static StackTrace safeStack(StackTrace? stack) {
    final frames = (stack ?? StackTrace.current).toString().split('\n');
    final allowed = frames.where(_frame.hasMatch).take(80);
    if (defaultTargetPlatform != TargetPlatform.android) {
      return StackTrace.fromString(allowed.join('\n'));
    }
    return StackTrace.fromString(
      allowed
          .map((line) {
            final match = _androidText.firstMatch(line);
            if (match == null) return line;
            return '${match[1]}_kDartIsolateSnapshotInstructions${match[2]}';
          })
          .join('\n'),
    );
  }
}
