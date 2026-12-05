import 'i18n.dart';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];
const _weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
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

/// 월 / Mon
String weekdayShort(DateTime d) => (L.isEn ? _weekdaysEn : _weekdays)[d.weekday - 1];

/// Dec (영어 화면용 달 이름)
String monthShortEn(int month) => _monthsEn[month - 1];

/// 12월 5일 / Dec 5
String formatMonthDay(DateTime d) =>
    L.isEn ? '${monthShortEn(d.month)} ${d.day}' : '${d.month}월 ${d.day}일';

/// 예: 12월 1일 화요일 / Tuesday, Dec 1
String formatDateLong(DateTime d) => L.isEn
    ? '${_weekdaysLongEn[d.weekday - 1]}, ${formatMonthDay(d)}'
    : '${d.month}월 ${d.day}일 ${weekdayShort(d)}요일';

/// 예: 오전 7:40 / 7:40 AM
String formatTime(DateTime d) {
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  if (L.isEn) return '$h12:$mm ${d.hour < 12 ? 'AM' : 'PM'}';
  final ampm = d.hour < 12 ? '오전' : '오후';
  return '$ampm $h12:$mm';
}

/// 기록 화면의 날짜 머리글: 오늘 / 어제 / 11월 28일 (금)
String formatDayHeader(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(day.year, day.month, day.day);
  final diff = today.difference(target).inDays;
  if (diff == 0) return tr('오늘', 'Today');
  if (diff == 1) return tr('어제', 'Yesterday');
  return L.isEn
      ? '${weekdayShort(day)}, ${formatMonthDay(day)}'
      : '${day.month}월 ${day.day}일 (${weekdayShort(day)})';
}

/// 0~1 사이로 자릅니다.
double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// 한글 문장을 낱말 사이에서만 줄바꿈하도록 글자 사이에 단어 결합자(U+2060)를 넣습니다.
/// ('…차분한 하' / '루'처럼 한 글자만 넘어가는 일을 막습니다.)
String keepWords(String text) => text.split(' ').map((w) => w.split('').join('⁠')).join(' ');
