import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar_news.dart';
import 'package:fragrance_diary/widgets/signature_watercolor_avatar.dart';

/// 새 옷을 낼 때 적는 `assets/news/avatar_news.json`의 형식을 지킵니다.
void main() {
  test('새 옷 소식 파일은 형식이 맞고, 앱에 있는 옷과 머리 모양만 가리킨다', () {
    final source = File(AvatarNews.asset).readAsStringSync();
    final raw = (jsonDecode(source) as Map<String, Object?>)['releases']! as List<Object?>;
    final news = AvatarNews.parse(source);
    expect(news.releases, hasLength(raw.length), reason: '형식이 틀려 건너뛴 소식이 있습니다');
    expect([for (final r in news.releases) r.id], [for (var i = 1; i <= raw.length; i++) i]);

    final looks = {for (final p in WcStylePreset.all) p.id};
    final hairs = {
      for (final male in [false, true])
        for (final h in WcHairstyle.forGender(male: male)) h.id,
    };
    final korean = RegExp('[가-힣]');
    for (final r in news.releases) {
      expect(looks.containsAll(r.looks), isTrue, reason: '없는 옷: ${r.looks.difference(looks)}');
      expect(hairs.containsAll(r.hairs), isTrue, reason: '없는 머리: ${r.hairs.difference(hairs)}');
      expect({...r.looks, ...r.hairs}, isNotEmpty);
      for (final MapEntry(key: lang, value: text) in [...r.title.entries, ...r.body.entries]) {
        expect(text, isNot(contains('광고')), reason: '앱이 붙이므로 적지 않습니다');
        if (lang.name != 'ko') expect(text, isNot(contains(korean)));
      }
    }
  });
}
