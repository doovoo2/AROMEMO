import 'package:flutter/foundation.dart';

enum UsagePlatform { android, ios }

bool usageUiEnabled({required bool release, required bool web, required TargetPlatform platform}) =>
    release && !web && (platform == TargetPlatform.android || platform == TargetPlatform.iOS);

/// 스토어에서만 전송한다. 나머지 모바일 release는 별도 파일에 선택만 저장한다.
bool usageBuildEnabled({
  required bool release,
  required bool web,
  required bool test,
  required int major,
  required TargetPlatform platform,
}) => usageUiEnabled(release: release, web: web, platform: platform) && !test && major > 0;

/// 네트워크 연결을 마친 뒤 [reserve]가 true일 때에만 본문을 보낸다.
typedef UsageSend = Future<void> Function(
  Map<String, Object> data,
  Future<bool> Function() reserve,
);

class UsageSession {
  UsageSession({
    required this.platform,
    required this.major,
    required this.saved,
    required this.save,
    required this.send,
    required this.now,
    required this.elapsed,
    DateTime? started,
  }) : started = started ?? now();

  final UsagePlatform platform;
  final int major;
  final String? saved;
  final Future<void> Function(String) save;
  final UsageSend send;
  final DateTime started;
  final DateTime Function() now;
  final Duration Function() elapsed;
}

/// 현지 날짜끼리 비교할 때는 일광 절약 시간에 따른 23·25시간짜리 날도 하루로 센다.
DateTime calendarDay(DateTime local) => DateTime.utc(local.year, local.month, local.day);

String isoWeek(DateTime day) {
  final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
  final week = 1 + thursday.difference(DateTime.utc(thursday.year)).inDays ~/ 7;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}
