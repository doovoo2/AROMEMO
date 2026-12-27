import '../core/format.dart';
import '../core/i18n.dart';
import '../core/notifications.dart';
import 'bottle_supply.dart';
import 'models.dart';
import 'sample_verdict.dart';

/// 앞으로 며칠치를 예약할지. 앱을 열 때마다 다시 채우므로, 이만큼 열지 않으면 저절로 멈춥니다.
const reminderDays = 14;

/// 기록 알림의 기본 시각(오후 9시).
const defaultReminderMinute = 21 * 60;

/// 날마다 바꿔 쓰는 문구. 잠금 화면에 보이므로 향수 이름이나 일기 내용은 넣지 않고, 재촉하지 않습니다.
const reminderTexts = <({Map<AppLang, String> title, Map<AppLang, String> body})>[
  (
    title: {
      AppLang.ko: '오늘의 향기를 남겨 볼까요?',
      AppLang.en: 'Save today’s scent?',
      AppLang.ja: '今日の香りを残しませんか？',
    },
    body: {
      AppLang.ko: '뿌린 자리와 한 줄이면 충분해요.',
      AppLang.en: 'Where you sprayed and one line is enough.',
      AppLang.ja: 'つけた場所とひとことだけで大丈夫です。',
    },
  ),
  (
    title: {
      AppLang.ko: '오늘은 어떤 향과 함께했나요?',
      AppLang.en: 'Which scent came along today?',
      AppLang.ja: '今日はどんな香りと過ごしましたか？',
    },
    body: {
      AppLang.ko: '기억이 선명할 때 한 장 적어 두세요.',
      AppLang.en: 'Write a page while it’s still fresh.',
      AppLang.ja: '記憶が新しいうちに1ページ残しましょう。',
    },
  ),
  (
    title: {
      AppLang.ko: '오늘 하루, 어떤 향이 남았나요?',
      AppLang.en: 'What scent stayed with you today?',
      AppLang.ja: '今日はどんな香りが残りましたか？',
    },
    body: {
      AppLang.ko: '사진 한 장만 붙여도 일기가 돼요.',
      AppLang.en: 'Even one photo makes a diary page.',
      AppLang.ja: '写真を1枚貼るだけでも日記になります。',
    },
  ),
  (
    title: {
      AppLang.ko: '향기 일기 한 장 어때요?',
      AppLang.en: 'Time for a scent diary page?',
      AppLang.ja: '香りの日記を1ページいかがですか？',
    },
    body: {
      AppLang.ko: '기분과 장소까지 남기면 더 오래 기억나요.',
      AppLang.en: 'Add your mood and place to remember it longer.',
      AppLang.ja: '気分と場所も残すと、もっと思い出せます。',
    },
  ),
  (
    title: {
      AppLang.ko: '오늘의 향, 또 뿌리고 싶었나요?',
      AppLang.en: 'Would you wear today’s scent again?',
      AppLang.ja: '今日の香り、またつけたいですか？',
    },
    body: {
      AppLang.ko: '느낌이 남아 있을 때 적어 보세요.',
      AppLang.en: 'Jot it down while you still feel it.',
      AppLang.ja: '感想が残っているうちに書いてみましょう。',
    },
  ),
  (
    title: {
      AppLang.ko: '잠깐, 오늘의 향기 시간이에요',
      AppLang.en: 'A small pause for today’s scent',
      AppLang.ja: 'ちょっとひと息、香りの時間です',
    },
    body: {
      AppLang.ko: '1분이면 오늘이 일기장에 남아요.',
      AppLang.en: 'One minute, and today is in your diary.',
      AppLang.ja: '1分で今日が日記に残ります。',
    },
  ),
  (
    title: {
      AppLang.ko: '오늘 날씨엔 어떤 향이었나요?',
      AppLang.en: 'What did you wear in today’s weather?',
      AppLang.ja: '今日の天気にはどんな香りでしたか？',
    },
    body: {
      AppLang.ko: '날씨와 함께 남겨 두면 다음에 고르기 쉬워요.',
      AppLang.en: 'Log it with the weather to choose easily next time.',
      AppLang.ja: '天気と一緒に残すと、次に選びやすくなります。',
    },
  ),
];

/// 앞으로 [reminderDays]일 동안의 기록 알림. 오늘 이미 기록했거나 시각이 지났으면 오늘은 뺍니다.
List<PlannedNotification> planReminders({
  required DateTime now,
  required int minuteOfDay,
  required bool loggedToday,
  required AppLang lang,
}) {
  // 서머타임이 있는 곳에서도 하루가 겹치거나 빠지지 않게 날짜는 UTC로 셉니다.
  final today = DateTime.utc(now.year, now.month, now.day);
  final passed = now.hour * 60 + now.minute >= minuteOfDay;
  return [
    for (var i = loggedToday || passed ? 1 : 0; i < reminderDays; i++)
      if (today.add(Duration(days: i)) case final day)
        if (reminderTexts[day.difference(DateTime.utc(2026)).inDays % reminderTexts.length]
            case final text)
          PlannedNotification(
            key: 'reminder-${wallClock(day, 0).substring(0, 10).replaceAll('-', '')}',
            kind: NotificationKind.reminder,
            at: wallClock(day, minuteOfDay),
            title: text.title[lang]!,
            body: text.body[lang]!,
          ),
  ];
}

/// 샘플마다 사용자가 정한 때에 한 번 묻는 "살까 말까" 알림. 때를 정하지 않은 기록은 홈에서만 묻고 알리지 않습니다.
/// 시각이 붙어 있어도 합치지 않습니다. 잠금 화면에 보이므로 향수 이름 대신 뿌린 시각으로 구별합니다.
List<PlannedNotification> planReasks({
  required DateTime now,
  required List<SprayLog> logs,
  required Map<String, BottleSetting> bottles,
  required AppLang lang,
  Set<String> dismissed = const {},
}) {
  PlannedNotification notice(SprayLog log) {
    final (sprayed, at) = (log.sprayedAt.toLocal(), log.askAt.toLocal());
    final time = formatTime(sprayed, lang);
    final today = sprayed.day == at.day;
    return PlannedNotification(
      key: '${NotificationKind.reask.name}-${log.id}',
      kind: NotificationKind.reask,
      at: wallClock(at, at.hour * 60 + at.minute),
      title: switch (lang) {
        AppLang.ko => '아까 그 향, 지금 어때요?',
        AppLang.en => 'How is that scent now?',
        AppLang.ja => 'さっきの香り、今はどう？',
      },
      body: switch (lang) {
        AppLang.ko => '${today ? '' : '어제 '}$time에 뿌린 샘플이에요. 아직 향이 나는지, 또 뿌리고 싶은지 알려 주세요.',
        AppLang.en =>
          'You sprayed it ${today ? '' : 'yesterday '}at $time. '
              'Is it still there? Would you wear it again?',
        AppLang.ja => '${today ? '' : '昨日の'}$timeにつけたサンプルです。まだ香っているか、またつけたいか教えてください。',
      },
    );
  }

  return [
    for (final log in openWearChecks(logs, bottles, now, dismissed: dismissed))
      if (log.askAfterMinutes != null && log.askAt.isAfter(now)) notice(log),
  ];
}
