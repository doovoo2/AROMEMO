import 'dart:convert';

import '../core/i18n.dart';
import '../core/notifications.dart';

/// 새 옷·머리 모양 한 번의 공개. [opens] 전에는 아바타 화면에 보이지 않습니다.
class AvatarRelease {
  const AvatarRelease({
    required this.id,
    required this.opens,
    required this.looks,
    required this.hairs,
    required this.title,
    required this.body,
  });

  final int id;

  /// 공개하는 날(그날 0시부터).
  final DateTime opens;
  final Set<String> looks;
  final Set<String> hairs;
  final Map<AppLang, String> title;
  final Map<AppLang, String> body;

  static AvatarRelease? tryParse(Object? raw) {
    if (raw
        case {
          'id': final int id,
          'opens': final String opens,
          'looks': final List<Object?> looks,
          'hairs': final List<Object?> hairs,
          'title': final Map<String, Object?> title,
          'body': final Map<String, Object?> body,
        }
        when id > 0) {
      final day = DateTime.tryParse(opens);
      Map<AppLang, String>? texts(Map<String, Object?> raw) {
        final texts = {
          for (final lang in AppLang.values)
            if (raw[lang.name] case final String text when text.trim().isNotEmpty) lang: text,
        };
        return texts.length == AppLang.values.length ? texts : null;
      }

      final titles = texts(title);
      final bodies = texts(body);
      if (day == null || titles == null || bodies == null) return null;
      return AvatarRelease(
        id: id,
        opens: DateTime(day.year, day.month, day.day),
        looks: {...looks.whereType<String>()},
        hairs: {...hairs.whereType<String>()},
        title: titles,
        body: bodies,
      );
    }
    return null;
  }
}

/// 앱에 들어 있는 새 옷 소식(`assets/news/avatar_news.json`).
class AvatarNews {
  const AvatarNews(this.releases);

  static const asset = 'assets/news/avatar_news.json';
  static const none = AvatarNews([]);

  /// 공개 뒤 이만큼은 "NEW"를 보입니다.
  static const freshDays = 30;

  /// 공개일 알림 시각(오전 11시).
  static const noticeMinute = 11 * 60;

  /// 틀린 항목은 건너뜁니다. 형식은 `test/avatar_news_test.dart`가 지킵니다.
  factory AvatarNews.parse(String source) {
    try {
      final raw = jsonDecode(source);
      if (raw case {'releases': final List<Object?> list}) {
        return AvatarNews(
          [for (final item in list) ?AvatarRelease.tryParse(item)]
            ..sort((a, b) => a.id.compareTo(b.id)),
        );
      }
    } on FormatException {
      // 읽을 수 없으면 새 소식이 없는 것과 같습니다.
    }
    return none;
  }

  final List<AvatarRelease> releases;

  /// 이 앱이 아는 가장 최근 소식. 앱 업데이트 뒤 이보다 큰 것만 새로 알립니다.
  int get known => releases.isEmpty ? 0 : releases.last.id;

  static bool _open(AvatarRelease r, DateTime now) => !now.isBefore(r.opens);

  static bool _fresh(AvatarRelease r, DateTime now) =>
      _open(r, now) && now.isBefore(DateTime(r.opens.year, r.opens.month, r.opens.day + freshDays));

  /// 아직 공개하지 않은 옷·머리 모양.
  Set<String> hiddenLooks(DateTime now) => {
    for (final r in releases)
      if (!_open(r, now)) ...r.looks,
  };

  Set<String> hiddenHairs(DateTime now) => {
    for (final r in releases)
      if (!_open(r, now)) ...r.hairs,
  };

  /// "NEW"를 붙일 옷·머리 모양.
  Set<String> freshLooks(DateTime now) => {
    for (final r in releases)
      if (_fresh(r, now)) ...r.looks,
  };

  Set<String> freshHairs(DateTime now) => {
    for (final r in releases)
      if (_fresh(r, now)) ...r.hairs,
  };

  /// 지금 "NEW"인 것 중 가장 최근 소식의 id. 없으면 0.
  int freshId(DateTime now) => releases.fold(0, (id, r) => _fresh(r, now) ? r.id : id);

  /// 앞으로 공개할 소식의 알림. 공개한 날부터는 앱 안의 표시로 충분해 알리지 않습니다
  /// (그날 앱을 연 사람에게 이미 나간 알림이 다시 가지 않게).
  List<PlannedNotification> plan(DateTime now, AppLang lang) => [
    for (final r in releases)
      if (now.isBefore(r.opens))
        PlannedNotification(
          key: 'news-${r.id}',
          kind: NotificationKind.news,
          at: wallClock(r.opens, noticeMinute),
          title: '${newsAdPrefix(lang)}${r.title[lang]}',
          body: '${newsAdPrefix(lang)}${r.body[lang]}${newsOffHint(lang)}',
        ),
  ];
}

/// 새 소식은 광고성 정보로 볼 수 있어, 한국어에는 제목과 본문에 "(광고)"를, 끝에 끄는 방법을 적습니다(정보통신망법 제50조).
String newsAdPrefix(AppLang lang) => lang == AppLang.ko ? '(광고) ' : '';

String newsOffHint(AppLang lang) => lang == AppLang.ko ? ' (끄기: 앱 설정 > 알림)' : '';
