const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

String weekdayShort(DateTime d) => _weekdays[d.weekday - 1];

/// 예: 12월 1일 화요일
String formatDateLong(DateTime d) => '${d.month}월 ${d.day}일 ${weekdayShort(d)}요일';

/// 예: 오전 7:40
String formatTime(DateTime d) {
  final ampm = d.hour < 12 ? '오전' : '오후';
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$ampm $h12:${d.minute.toString().padLeft(2, '0')}';
}

/// 기록 화면의 날짜 머리글: 오늘 / 어제 / 11월 28일 (금)
String formatDayHeader(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(day.year, day.month, day.day);
  final diff = today.difference(target).inDays;
  if (diff == 0) return '오늘';
  if (diff == 1) return '어제';
  return '${day.month}월 ${day.day}일 (${weekdayShort(day)})';
}

/// 0~1 사이로 자릅니다.
double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// 한글 문장을 낱말 사이에서만 줄바꿈하도록 글자 사이에 단어 결합자(U+2060)를 넣습니다.
/// ('…차분한 하' / '루'처럼 한 글자만 넘어가는 일을 막습니다.)
String keepWords(String text) => text.split(' ').map((w) => w.split('').join('\u2060')).join(' ');
