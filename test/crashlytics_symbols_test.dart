import 'package:flutter_test/flutter_test.dart';

import '../tool/crashlytics_symbols.dart';

const header = 'MODULE Linux arm64 12340 app.android-arm64.symbols\nINFO CODE_ID ABCD\n';
const records =
    'FUNC 5e4974 4c 0 CrashReporting.sendTestReport\n'
    '5e4974 20 75 772\n'
    '5e4994 18 76 772\n'
    'PUBLIC 5e4974 0 CrashReporting.sendTestReport\n';

void main() {
  test('scrubs host paths, preserving file IDs, build ID and address records', () {
    final input =
        header +
        r'''FILE 0 C:\Users\Tester\AppData\Local\Pub\Cache\hosted\pub.dev\async-2.13.1\lib\src\stream.dart
FILE 1 /home/Tester/dev/flutter/packages/flutter/lib/src/widgets/framework.dart
FILE 2 file:///C:/Users/Tester/My%20Diary/.dart_tool/flutter_build/dart_plugin_registrant.dart
FILE 3 third_party/dart/sdk/lib/async/timer.dart
FILE 4 /Users/Tester/unknown/source.dart
FILE 5 C:%5CUsers%5CTester%5Clib%5Chome.dart
FILE 6 \\host\share\Tester\lib\..\Tester\secret.dart
FILE 772 D:/My%20Diary/lib/core/crash_reporting.dart
''' +
        records;
    final clean = sanitizeBreakpad(input);
    expect(clean, startsWith(header));
    expect(clean, endsWith(records));
    expect(clean, isNot(matches(RegExp(r'Tester|Diary|Users|host|[A-Z]:|\\|%|\.\.'))));
    expect(clean, contains('FILE 0 packages/async-2.13.1/lib/src/stream.dart'));
    expect(clean, contains('FILE 1 packages/flutter/lib/src/widgets/framework.dart'));
    expect(clean, contains('FILE 2 dart_plugin_registrant.dart'));
    expect(clean, contains('FILE 3 third_party/dart/sdk/lib/async/timer.dart'));
    expect(clean, contains('FILE 4 source.dart'));
    expect(clean, contains('FILE 5 lib/home.dart'));
    expect(clean, contains('FILE 772 lib/core/crash_reporting.dart'));
    expect(sanitizeBreakpad(clean), clean);
  });

  test('unexpected path outside a FILE record or invalid file list stops upload', () {
    for (final bad in [
      'FUNC 12 10 0 C:/Users/Tester/unknown.dart',
      r'PUBLIC 10 0 D:\Secret\file',
      'INFO /home/Tester/source',
      'FILE wrong',
      'INFO file%3A%2F%2F%2Fetc',
    ]) {
      expect(() => sanitizeBreakpad('${header}FILE 1 lib/a.dart\n$bad'), throwsFormatException);
    }
    expect(() => sanitizeBreakpad(header), throwsFormatException);
  });

  test('offline lookup uses virt and exclusive bounds, not abs or text offset', () {
    const symbols = '${header}FILE 772 lib/core/crash_reporting.dart\n$records';
    const trace =
        "build_id: 'abcd'\n"
        '#00 abs 0000006faf71b993 virt 00000000005e4993 _kDartSnapshotText+0x364993\n'
        '#01 abs 0000006faf71b994 virt 00000000005e4994 _kDartIsolateSnapshotInstructions+0x364994\n'
        '#02 abs 5e4993 virt 10000 _kDartSnapshotText+0x5e4993';
    expect(decodeStack(symbols, trace), [
      '#00 CrashReporting.sendTestReport (lib/core/crash_reporting.dart:75)',
      '#01 CrashReporting.sendTestReport (lib/core/crash_reporting.dart:76)',
      '#02 unresolved virt 10000',
    ]);
    expect(() => decodeStack(symbols, trace.replaceFirst('abcd', 'ffff')), throwsFormatException);
    expect(() => decodeStack(symbols, 'no frames'), throwsFormatException);
  });
}
