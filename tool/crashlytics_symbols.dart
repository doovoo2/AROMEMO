import 'dart:io';

// Keep source locations relative to the package. Unknown origins (generated
// code, local dependencies, etc.) get only a basename, never a machine path.
String _sourceName(String raw, String id) {
  final path = Uri.decodeComponent(raw).replaceAll('\\', '/');
  final parts = path.split('/');
  final lib = parts.lastIndexOf('lib');
  final relative = lib < 0 ? [parts.last] : parts.sublist(lib);
  final hosted = parts.lastIndexOf('hosted');
  if (lib > 0 &&
      (parts[lib - 1] == 'flutter' ||
          (lib == 2 && parts.first == 'packages') ||
          (hosted >= 0 && lib == hosted + 3))) {
    relative.insertAll(0, ['packages', parts[lib - 1]]);
  } else if (path.startsWith('third_party/dart/sdk/lib/')) {
    relative.insertAll(0, ['third_party', 'dart', 'sdk']);
  }
  final segment = RegExp(r'^[A-Za-z0-9_+.-]+$');
  if (relative.any((part) => part == '.' || part == '..' || !segment.hasMatch(part))) {
    return 'source_$id.dart';
  }
  return relative.join('/');
}

// FILE numbers and all address records must survive the rewrite unchanged.
// Fail closed if another kind of record contains a path.
String sanitizeBreakpad(String input) {
  final file = RegExp(r'^FILE (\d+) (.+)$');
  final path = RegExp(r'[\\]|/[^\s]|%2f|%5c|file:', caseSensitive: false);
  final lines = input.replaceAll('\r\n', '\n').split('\n');
  if (!lines.first.startsWith('MODULE Linux ')) {
    throw const FormatException('Expected an Android Breakpad module');
  }
  var count = 0;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final match = file.firstMatch(line);
    if (match != null) {
      final id = match[1]!;
      lines[i] = 'FILE $id ${_sourceName(match[2]!, id)}';
      count++;
    } else if (line.startsWith('FILE') || path.hasMatch(line) || line.contains('\r')) {
      throw FormatException('Unexpected path or malformed record on line ${i + 1}');
    }
  }
  if (count == 0) throw const FormatException('Missing Breakpad FILE records');
  return lines.join('\n');
}

// Android Flutter reports contain virtual PCs. Snapshot-relative offsets and
// absolute process addresses do not index the Breakpad line table.
List<String> decodeStack(String symbols, String trace) {
  final frame = RegExp(r'#(\d+)\s+abs\s+[\da-fA-F]+\s+virt\s+([\da-fA-F]+)\b');
  final frames = frame.allMatches(trace).toList();
  if (frames.isEmpty) throw const FormatException('No Android Flutter virt frames');
  final id = RegExp(r"build_id: '([\da-fA-F]+)'").firstMatch(trace)?[1];
  if (id != null && !symbols.toUpperCase().contains('INFO CODE_ID ${id.toUpperCase()}\n')) {
    throw const FormatException('Build ID mismatch');
  }
  final addresses = frames.map((m) => int.parse(m[2]!, radix: 16)).toList();
  final pending = addresses.toSet();
  final sources = <String, String>{};
  final resolved = <int, String>{};
  String? function;
  final row = RegExp(r'^([\da-f]+) ([\da-f]+) (\d+) (\d+)$');
  for (final line in symbols.split('\n')) {
    if (line.startsWith('FILE ')) {
      final parts = line.split(' ');
      sources[parts[1]] = parts[2];
    } else if (line.startsWith('FUNC ')) {
      function = line.split(' ').skip(line.startsWith('FUNC m ') ? 5 : 4).join(' ');
    } else if (function != null) {
      final match = row.firstMatch(line);
      if (match == null) continue;
      final start = int.parse(match[1]!, radix: 16);
      final end = start + int.parse(match[2]!, radix: 16);
      final source = sources[match[4]];
      if (source == null) continue;
      pending.removeWhere((pc) {
        if (pc < start || pc >= end) return false;
        resolved[pc] = '$function ($source:${match[3]})';
        return true;
      });
      if (pending.isEmpty) break;
    }
  }
  return [
    for (var i = 0; i < frames.length; i++)
      '#${frames[i][1]} ${resolved[addresses[i]] ?? 'unresolved virt ${frames[i][2]}'}',
  ];
}

void main(List<String> args) {
  if (args.length == 2 && args.first == 'prepare') {
    final dir = Directory(args[1]);
    final files = dir.listSync();
    if (files.isEmpty) throw const FormatException('No symbols generated');
    for (final file in files) {
      if (file is! File || !file.path.endsWith('.sym')) {
        throw const FormatException('Unexpected symbol output');
      }
      final clean = sanitizeBreakpad(file.readAsStringSync());
      file.writeAsStringSync(clean, flush: true);
      if (file.readAsStringSync() != clean) throw StateError('Symbol write failed');
    }
  } else if (args.length == 3 && args.first == 'decode') {
    final symbols = sanitizeBreakpad(File(args[1]).readAsStringSync());
    final trace = File(args[2]).readAsStringSync();
    stdout.writeln(decodeStack(symbols, trace).join('\n'));
  } else {
    stderr.writeln('Usage: dart tool/crashlytics_symbols.dart decode <file.sym> <trace.txt>');
    exitCode = 64;
  }
}
