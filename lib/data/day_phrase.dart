import '../core/i18n.dart';
import 'models.dart';
import 'notes.dart';
import 'record_tags.dart';

/// 그날의 한 줄: 그날 가장 많이 뿌린 향수의 대표 노트 + 기분 태그 → '파인애플처럼 상큼한 하루'.
class DayPhrase {
  const DayPhrase({required this.text, required this.note, required this.kind});

  final String text;

  /// 고른 노트 이름(그림은 [info]).
  final String note;
  final NoteKind kind;

  NoteInfo get info => noteInfo(note);
}

/// 노트 계열마다 '…하게'(꾸밈)와 '…한'(끝맺음) 짝 두 가지.
const _kindWords = <NoteKind, List<(String, String)>>{
  NoteKind.citrus: [('상큼하게', '상큼한'), ('청량하게', '청량한')],
  NoteKind.fruity: [('상큼하게', '상큼한'), ('달콤하게', '달콤한')],
  NoteKind.floral: [('화사하게', '화사한'), ('우아하게', '우아한')],
  NoteKind.green: [('싱그럽게', '싱그러운'), ('풋풋하게', '풋풋한')],
  NoteKind.herbal: [('산뜻하게', '산뜻한'), ('개운하게', '개운한')],
  NoteKind.spicy: [('톡 쏘게', '톡 쏘는'), ('짜릿하게', '짜릿한')],
  NoteKind.woody: [('차분하게', '차분한'), ('든든하게', '든든한')],
  NoteKind.smoky: [('깊게', '깊은'), ('그윽하게', '그윽한')],
  NoteKind.amber: [('따스하게', '따스한'), ('포근하게', '포근한')],
  NoteKind.sweet: [('달콤하게', '달콤한'), ('사르르', '사르르 녹는')],
  NoteKind.musk: [('포근하게', '포근한'), ('보송하게', '보송한')],
  NoteKind.aquatic: [('시원하게', '시원한'), ('맑게', '맑은')],
  NoteKind.leather: [('멋스럽게', '멋스러운'), ('단단하게', '단단한')],
  NoteKind.other: [('은은하게', '은은한'), ('잔잔하게', '잔잔한')],
};

/// 기분 태그 → 문장 틀. {n}=노트, {adv}=꾸밈말, {adj}=끝맺음.
const _moodTemplates = <String, String>{
  '설레임': '{n}처럼 {adv} 설레는 하루',
  '행복함': '{n}처럼 {adv} 행복한 하루',
  '차분함': '{n}처럼 {adv} 차분한 하루',
  '상쾌함': '{n}처럼 {adv} 상쾌한 하루',
  '자신감': '{n}처럼 {adv} 당당한 하루',
  '힐링': '{n}처럼 {adv} 쉬어 간 하루',
  '우울함': '{n} 향이 {adv} 토닥여 준 하루',
  '외로움': '{n} 향이 {adv} 곁에 있어 준 하루',
  '피곤함': '{n}처럼 나른하지만 {adj} 하루',
};

/// 영어 화면용: 노트 계열마다 형용사 두 가지.
const _kindWordsEn = <NoteKind, List<String>>{
  NoteKind.citrus: ['zesty', 'sparkling'],
  NoteKind.fruity: ['juicy', 'sweet'],
  NoteKind.floral: ['radiant', 'graceful'],
  NoteKind.green: ['fresh', 'dewy'],
  NoteKind.herbal: ['crisp', 'clean'],
  NoteKind.spicy: ['tingly', 'bold'],
  NoteKind.woody: ['calm', 'steady'],
  NoteKind.smoky: ['deep', 'mellow'],
  NoteKind.amber: ['warm', 'cozy'],
  NoteKind.sweet: ['sweet', 'velvety'],
  NoteKind.musk: ['cozy', 'soft'],
  NoteKind.aquatic: ['cool', 'clear'],
  NoteKind.leather: ['stylish', 'solid'],
  NoteKind.other: ['subtle', 'gentle'],
};

/// 영어 화면용 기분 태그 → 문장 틀. {n}=노트, {adj}=형용사.
const _moodTemplatesEn = <String, String>{
  '설레임': 'A fluttery day, {adj} like {n}',
  '행복함': 'A happy day, {adj} like {n}',
  '차분함': 'A calm day, {adj} like {n}',
  '상쾌함': 'A refreshing day, {adj} like {n}',
  '자신감': 'A confident day, {adj} like {n}',
  '힐링': 'A restful day, {adj} like {n}',
  '우울함': 'A day when {n} gently comforted me',
  '외로움': 'A day when {n} kept me company',
  '피곤함': 'A tired but {adj} day, like {n}',
};

/// 일본어 화면용: 노트 계열마다 꾸밈말 두 가지('…な/…い' 꼴).
const _kindWordsJa = <NoteKind, List<String>>{
  NoteKind.citrus: ['爽やかな', 'みずみずしい'],
  NoteKind.fruity: ['ジューシーな', '甘い'],
  NoteKind.floral: ['華やかな', '上品な'],
  NoteKind.green: ['みずみずしい', '若々しい'],
  NoteKind.herbal: ['すっきりした', '清々しい'],
  NoteKind.spicy: ['ぴりっとした', '刺激的な'],
  NoteKind.woody: ['落ち着いた', '穏やかな'],
  NoteKind.smoky: ['深みのある', '奥ゆかしい'],
  NoteKind.amber: ['あたたかい', 'ぬくもりのある'],
  NoteKind.sweet: ['甘い', 'とろける'],
  NoteKind.musk: ['やわらかな', 'ふんわりした'],
  NoteKind.aquatic: ['涼やかな', '澄んだ'],
  NoteKind.leather: ['粋な', '凛とした'],
  NoteKind.other: ['ほのかな', '穏やかな'],
};

/// 일본어 화면용 기분 태그 → 문장 틀. {n}=노트, {adj}=꾸밈말.
const _moodTemplatesJa = <String, String>{
  '설레임': '{adj}{n}にときめく日',
  '행복함': '{adj}{n}で幸せな日',
  '차분함': '{adj}{n}と静かに過ごす日',
  '상쾌함': '{adj}{n}で爽快な日',
  '자신감': '{adj}{n}で自信がわく日',
  '힐링': '{adj}{n}でひと休みする日',
  '우울함': '{n}がそっと寄り添う日',
  '외로움': '{n}がそばにいる日',
  '피곤함': '疲れていても{adj}{n}の日',
};

/// [day] 하루의 한 줄. [logs]에서 그날 기록만 골라 만들어, 기록 탭과 공유 카드가 늘 같은 문장을 보입니다.
DayPhrase? dayPhraseOn(
  DateTime day,
  Iterable<SprayLog> logs,
  Perfume? Function(String id) perfumeOf,
) {
  bool sameDay(DateTime t) => t.year == day.year && t.month == day.month && t.day == day.day;
  return dayPhraseFor(
    [
      for (final l in logs)
        if (sameDay(l.sprayedAt)) l,
    ]..sort((a, b) => a.sprayedAt.compareTo(b.sprayedAt)),
    perfumeOf,
  );
}

/// 하루치 기록 [logs]로 한 줄을 만듭니다. 향수를 찾을 수 없거나 기록이 없으면 null.
DayPhrase? dayPhraseFor(List<SprayLog> logs, Perfume? Function(String id) perfumeOf) {
  if (logs.isEmpty) return null;
  // 그날 가장 많이 뿌린 기록(같으면 나중 기록).
  final main = logs.reduce((a, b) {
    if (a.total != b.total) return a.total > b.total ? a : b;
    return a.sprayedAt.isAfter(b.sprayedAt) ? a : b;
  });
  final perfume = perfumeOf(main.perfumeId);
  final notes = [...?perfume?.signature, ...?perfume?.top, ...?perfume?.middle, ...?perfume?.base];
  if (notes.isEmpty) return null;

  final day = main.sprayedAt;
  final seed = day.year * 372 + day.month * 31 + day.day;
  // 대표 노트 앞의 두 개 중 날짜마다 번갈아(하나뿐이면 그것).
  final signature = perfume?.signature ?? const <String>[];
  final pool = signature.isEmpty ? notes : signature;
  final note = pool[seed % (pool.length < 2 ? pool.length : 2)];
  final kind = noteInfo(note).kind;
  final (adv, adj) = _kindWords[kind]![(seed ~/ 2) % 2];

  // 기분: 대표 기록의 기분 태그 → 그날 다른 기록의 기분 태그 순.
  final mood = [main, ...logs.where((l) => l != main)]
      .expand((l) => l.tags)
      .map(normalizeRecordTag)
      .where((tag) => categoryOfRecordTag(tag) == RecordTagCategory.mood)
      .firstOrNull;

  if (L.current != AppLang.ko) {
    final (words, templates, plain) = L.isJa
        ? (_kindWordsJa, _moodTemplatesJa, '{adj}{n}の一日')
        : (_kindWordsEn, _moodTemplatesEn, 'A {adj} day, like {n}');
    final template = templates[mood] ?? plain;
    // 'A calm day, calm like…'처럼 같은 말이 겹치면 다른 꾸밈말을 씁니다.
    final pair = words[kind]!;
    final pick = (seed ~/ 2) % 2;
    final word = template.contains(pair[pick]) ? pair[1 - pick] : pair[pick];
    final text = template.replaceAll('{n}', trData(note)).replaceAll('{adj}', word);
    return DayPhrase(text: text, note: note, kind: kind);
  }

  final template = _moodTemplates[mood];
  final String text;
  if (template == null) {
    text = '$note처럼 $adj 하루';
  } else {
    // '차분하게 차분한'처럼 같은 말이 겹치면 꾸밈말을 뺍니다.
    final moodWord = template.split(' ').reversed.skip(1).first;
    final sameRoot = adv.length >= 2 && moodWord.startsWith(adv.substring(0, 2));
    text = template
        .replaceAll('{n}', note)
        .replaceAll(sameRoot ? '{adv} ' : '{adv}', sameRoot ? '' : adv)
        .replaceAll('{adj}', adj);
  }
  return DayPhrase(text: text, note: note, kind: kind);
}
