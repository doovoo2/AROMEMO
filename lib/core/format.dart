import 'package:material_ui/material_ui.dart';

import 'i18n.dart';

enum PriceCurrency { krw, usd, jpy, eur, gbp }

/// 1,000처럼 세 자리마다 쉼표.
String groupDigits(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// 산 값과 한 번 쓰는 값을 같은 통화 단위로 표시합니다.
/// 한국어 화면의 원화는 숫자 뒤에 '원'을 붙이고, 영어·일본어 화면에서는 통화 기호를 앞에 붙입니다.
String formatPrice(double amount, PriceCurrency currency) {
  if (currency == PriceCurrency.krw && L.current == AppLang.ko) {
    return '${groupDigits(int.parse(amount.toStringAsFixed(0)))}원';
  }
  final (symbol, digits) = switch (currency) {
    PriceCurrency.krw => ('₩', 0),
    PriceCurrency.jpy => ('¥', 0),
    PriceCurrency.usd => (r'$', 2),
    PriceCurrency.eur => ('€', 2),
    PriceCurrency.gbp => ('£', 2),
  };
  final parts = amount.toStringAsFixed(digits).split('.');
  parts.first = groupDigits(int.parse(parts.first));
  return symbol + parts.join('.');
}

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

/// December (영어 제목용)
String monthLongEn(int month) => const [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
][month - 1];

/// 12월 5일 / Dec 5 / 12月5日
String formatMonthDay(DateTime d) {
  if (L.isJa) return '${d.month}月${d.day}日';
  return L.isEn ? '${monthShortEn(d.month)} ${d.day}' : '${d.month}월 ${d.day}일';
}

/// 예: 2026년 12월 1일 / Dec 1, 2026 / 2026年12月1日
String formatDateYear(DateTime d) {
  if (L.isJa) return '${d.year}年${formatMonthDay(d)}';
  return L.isEn ? '${formatMonthDay(d)}, ${d.year}' : '${d.year}년 ${formatMonthDay(d)}';
}

/// 예: 12월 1일 화요일 / Tuesday, Dec 1 / 12月1日 火曜日
String formatDateLong(DateTime d) {
  if (L.isJa) return '${d.month}月${d.day}日 ${weekdayShort(d)}曜日';
  return L.isEn
      ? '${_weekdaysLongEn[d.weekday - 1]}, ${formatMonthDay(d)}'
      : '${d.month}월 ${d.day}일 ${weekdayShort(d)}요일';
}

/// [formatDateLong]과 같되, [now]와 다른 해면 연도를 붙입니다. 예: 2025년 12월 1일 (월)
String formatDateFull(DateTime d, DateTime now) =>
    d.year == now.year ? formatDateLong(d) : '${formatDateYear(d)} (${weekdayShort(d)})';

/// 예: 오전 7:40 / 7:40 AM / 午前 7:40
String formatTime(DateTime d, [AppLang? lang]) {
  final l = lang ?? L.current;
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  if (l == AppLang.en) return '$h12:$mm ${d.hour < 12 ? 'AM' : 'PM'}';
  if (l == AppLang.ja) return '${d.hour < 12 ? '午前' : '午後'} $h12:$mm';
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

final _phraseStart = RegExp('[ァ-ヶ一-龠々0-9A-Za-z「（“]');

/// 조사나 활용 끝처럼 말이 한 번 끊기는 글자. 접두사 お(お呼ばれ)나 낱말 가운데의 み(組み合わせ)는 넣지 않습니다.
final _phraseEnd = RegExp('[をにでとのはがもやてへたなういじるくれ、。・」）”]');

/// 일본어 짧은 문구를 말 덩어리 사이에서만 줄바꿈합니다. 조사 다음에 한자·가타카나·숫자가 오는 곳을
/// 덩어리의 시작으로 봅니다(毎日ちがう|香水). 띄어쓰기가 없는 이름·조건 문구를 좁은 칸에 넣을 때 씁니다.
/// から는 ら로 끝나는 낱말이 많아 두 글자를 함께 봅니다(reportaproblem.apple.comから|申請, 2027-01-01 iPhone SE).
/// 조사가 없는 긴 낱말은 문구에 U+200B를 직접 넣어 나눌 곳을 알려 줍니다(ボーイッシュ|コーデで記録).
/// 마지막 덩어리가 두 글자 이하면 앞 덩어리에 붙여, 다음 줄에 두 글자만 남지 않게 합니다
/// (コーデを|全種類着て記録). 덩어리가 둘뿐이면 붙일 곳이 없으므로 그대로 나눕니다.
/// 그 자리에는 U+200B를 넣어, 뒤에 [safeWrap]이 끝의 네 글자를 묶어도 줄을 바꿀 수 있습니다.
String keepJapanesePhrases(String text) => text.split('\n').map(_japanesePhrases).join('\n');

String _japanesePhrases(String line) {
  final phrases = <String>[];
  var phrase = '';
  for (final char in line.characters) {
    final marked = char == '\u200B';
    if (phrase.isNotEmpty &&
        (marked ||
            _phraseStart.hasMatch(char) &&
                (phrase.endsWith('から') || _phraseEnd.hasMatch(phrase.characters.last)))) {
      phrases.add(phrase);
      phrase = '';
    }
    if (!marked) phrase += char;
  }
  if (phrases.length > 1 && phrase.characters.length <= 2) phrase = phrases.removeLast() + phrase;
  return [...phrases, phrase].map((p) => p.characters.join('\u2060')).join('\u200B');
}

/// 일본어 긴 문장: 쉼표와 마침표 뒤에서도 줄을 바꿀 수 있게 U+200B를 넣습니다. [keepJapanesePhrases]와 함께 씁니다.
/// 히라가나로 이어지는 말(いつのまにか、よくそばに…)이 한 덩어리로 길게 묶이지 않습니다.
String markJapaneseCommas(String text) =>
    isJapaneseText(text) ? text.replaceAll(_japaneseComma, '\u200B') : text;
final _japaneseComma = RegExp('(?<=[、。])(?=[^、。」）”\u200B])');

final _hangul = RegExp('[가-힣]');
final _kana = RegExp('[ぁ-んァ-ヶ]');
final _kanji = RegExp('[一-龠々]');

/// 가운데서 줄을 바꾸지 않을 일본어 낱말: 짧은 가타카나 낱말, 숫자·한자 묶음과 바로 뒤 한 글자(機能, 3回中2回,
/// 超え), 긴 말 속의 ファイル.
/// 더 긴 묶음은 좁은 칸에서 넘칠 수 있어 그대로 둡니다.
final _japaneseWords = RegExp(
  '(?<![ァ-ヶー])[ァ-ヶー]{2,8}(?![ァ-ヶー])|ファイル|'
  '(?<![0-9一-龠々])[0-9一-龠々]{1,6}(?![0-9一-龠々])[ぁ-ん]?',
);

/// 가나나 한자가 있는 일본어 글인지(한글이 있으면 아님).
bool isJapaneseText(String text) =>
    _kana.hasMatch(text) || (_kanji.hasMatch(text) && !_hangul.hasMatch(text));

/// "Wrists ×2"처럼 횟수 앞의 빈칸.
final _countGap = RegExp(r' (?=×\d)');

final _safeWraps = <String, String>{};

/// 줄이 바뀔 때 한두 글자만 다음 줄에 남지 않도록 [text]에 보이지 않는 글자를 넣습니다.
///
/// - 한국어: 낱말 중간에서 줄을 바꾸지 않고(가운뎃점 뒤는 허용), 짧은 끝말은 앞 낱말과 함께 내립니다.
///   향수 이름의 '오 드 퍼퓸'은 '오 / 드 퍼퓸'으로 갈리지 않게 묶습니다(2027-01-01).
/// - 일본어: 띄어쓰기가 없어 문단의 마지막 네 글자를 묶고, 짧은 낱말([_japaneseWords])을 가운데서 나누지 않습니다.
/// - 영어: "Left neck ×1"의 "×1"만 다음 줄로 내려가지 않게 앞말과 묶습니다.
///
/// 화면에 그릴 때만 씁니다(저장·공유·비교하는 문자열에는 쓰지 않음).
String safeWrap(String text) {
  final hangul = _hangul.hasMatch(text);
  if (!hangul && !isJapaneseText(text)) return text.replaceAll(_countGap, '\u00A0');
  final cached = _safeWraps[text];
  if (cached != null) return cached;
  if (_safeWraps.length >= 500) _safeWraps.clear();
  return _safeWraps[text] = text.split('\n').map(hangul ? _wrapKorean : _wrapJapanese).join('\n');
}

String _wrapKorean(String line) {
  final words = line.split(' ');
  final joined = [
    for (final word in words) word.characters.join('\u2060').replaceAll('·\u2060', '·\u200B'),
  ];
  final last = words.last.characters.length;
  final before = words.length > 2 ? words[words.length - 2].characters.length : 0;
  // '향.', '5'나 '편했나 봐요.'의 '봐요.' 같은 짧은 끝말. 앞 낱말까지 길면 좁은 칸에서 넘칠 수 있어 묶지 않습니다.
  final short = last > 0 && last <= 2 || words.last == '봐요.';
  if (short && before > 0 && before <= 8) {
    final tail = joined.removeLast();
    joined.last = '${joined.last}\u00A0$tail';
  }
  return joined.join(' ').replaceAllMapped(_eauDe, (m) => m[0]!.replaceAll(' ', '\u00A0'));
}

/// 이름 속의 '오 드'(eau de). 뒤가 퍼퓸·뚜왈렛·빠르펭이면 거기까지 묶고, '오 드 매그놀리아'처럼 길거나
/// 끝말이 이미 붙은 '퍼퓸 루즈'는 좁은 칸에서 넘칠 수 있어 묶지 않습니다.
final _eauDe = RegExp(r'(?<![^ \u00A0])오 [드데](?: (?=[퍼뚜빠][^ \u00A0]*(?: |$))|(?=[ \u00A0]))');

String _wrapJapanese(String line) {
  final chars = line.characters.toList();
  final tail = chars.length - 4;
  if (tail <= 0) return line;
  final joined = <int>{for (var i = tail; i < chars.length - 1; i++) i};
  for (final word in _japaneseWords.allMatches(line)) {
    final start = line.substring(0, word.start).characters.length;
    final length = word[0]!.characters.length;
    joined.addAll([for (var i = start; i < start + length - 1; i++) i]);
  }
  final out = StringBuffer();
  for (final (i, char) in chars.indexed) {
    out.write(i >= tail && char == ' ' ? '\u00A0' : char);
    if (joined.contains(i)) out.write('\u2060');
  }
  return out.toString();
}

/// 앞뒤 빈칸을 빼고 자른 뒤, 잘린 자리에 남은 빈칸도 뺍니다.
/// 이렇게 저장한 글은 다시 읽어도 같아서, 원문과 비교하는 파일 백업이 막히지 않습니다.
String trimGraphemes(String text, int maxCharacters) =>
    truncateGraphemes(text.trim(), maxCharacters).trimRight();
