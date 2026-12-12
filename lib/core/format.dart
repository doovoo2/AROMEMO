import 'package:material_ui/material_ui.dart';

import 'i18n.dart';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];
const _weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdaysJa = ['月', '火', '水', '木', '金', '土', '日'];
const _weekdaysLongEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _monthsEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// 월 / Mon / 月
String weekdayShort(DateTime d) {
  if (L.isJa) return _weekdaysJa[d.weekday - 1];
  return (L.isEn ? _weekdaysEn : _weekdays)[d.weekday - 1];
}

/// Dec (영어 화면용 달 이름)
String monthShortEn(int month) => _monthsEn[month - 1];

/// 12월 5일 / Dec 5 / 12月5日
String formatMonthDay(DateTime d) {
  if (L.isJa) return '${d.month}月${d.day}日';
  return L.isEn ? '${monthShortEn(d.month)} ${d.day}' : '${d.month}월 ${d.day}일';
}

/// 예: 12월 1일 화요일 / Tuesday, Dec 1 / 12月1日 火曜日
String formatDateLong(DateTime d) {
  if (L.isJa) return '${d.month}月${d.day}日 ${weekdayShort(d)}曜日';
  return L.isEn
      ? '${_weekdaysLongEn[d.weekday - 1]}, ${formatMonthDay(d)}'
      : '${d.month}월 ${d.day}일 ${weekdayShort(d)}요일';
}

/// 예: 오전 7:40 / 7:40 AM / 午前 7:40
String formatTime(DateTime d) {
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  if (L.isEn) return '$h12:$mm ${d.hour < 12 ? 'AM' : 'PM'}';
  if (L.isJa) return '${d.hour < 12 ? '午前' : '午後'} $h12:$mm';
  final ampm = d.hour < 12 ? '오전' : '오후';
  return '$ampm $h12:$mm';
}

/// 기록 화면의 날짜 머리글: 오늘 / 어제 / 11월 28일 (금) / 11月28日 (金)
String formatDayHeader(DateTime day, DateTime now) {
  final today = DateTime.utc(now.year, now.month, now.day);
  final target = DateTime.utc(day.year, day.month, day.day);
  final diff = today.difference(target).inDays;
  if (diff == 0) return tr('오늘', 'Today');
  if (diff == 1) return tr('어제', 'Yesterday');
  if (L.isJa) return '${day.month}月${day.day}日 (${weekdayShort(day)})';
  return L.isEn
      ? '${weekdayShort(day)}, ${formatMonthDay(day)}'
      : '${day.month}월 ${day.day}일 (${weekdayShort(day)})';
}

/// 0~1 사이로 자릅니다.
double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// 화면 글자 단위로 제한하고, 글자 하나가 비정상적으로 길어도 grapheme 중간에서는 자르지 않습니다.
String truncateGraphemes(String text, int maxCharacters) {
  if (maxCharacters <= 0) return '';
  final maxCodePoints = maxCharacters * 16;
  var characterCount = 0;
  var codePointCount = 0;
  final result = StringBuffer();
  for (final grapheme in text.characters) {
    if (characterCount >= maxCharacters) break;
    final graphemeCodePoints = grapheme.runes.length;
    if (codePointCount + graphemeCodePoints > maxCodePoints) break;
    result.write(grapheme);
    characterCount++;
    codePointCount += graphemeCodePoints;
  }
  return result.toString();
}

/// 한글 문장을 낱말 사이에서만 줄바꿈하도록 grapheme 사이에 단어 결합자(U+2060)를 넣습니다.
String keepWords(String text) =>
    text.split(' ').map((word) => word.characters.join('\u2060')).join(' ');
