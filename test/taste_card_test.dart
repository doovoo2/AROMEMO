import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/character_report.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/taste_card.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/state/taste_card_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/character_logs.dart';

const _card = TasteCard(
  wish: ['차분함', '행복함'],
  when: [Occasion.beforeDate, Occasion.afterWorkout],
  looks: [LookCategory.daily, LookCategory.maleStreet],
  notes: ['바닐라', '레몬'],
  brands: ['Tom Ford', 'Acqua di Parma'],
);
const _key = TasteCardController.storageKey;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer open(SharedPreferences prefs) {
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        diaryClockProvider.overrideWithValue(() => DateTime(2027, 2)),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('빈 카드와 다섯 갈래 답을 저장하고 일부만 바꾼다', () {
    expect(const TasteCard().isEmpty, isTrue);
    expect(TasteCard.fromJson({}).isEmpty, isTrue);
    expect(TasteCard.fromJson(_card.toJson()).toJson(), _card.toJson());
    final copy = _card.copyWith(wish: [], looks: []);
    expect(copy.isEmpty, isFalse);
    expect(copy.wish, isEmpty);
    expect(copy.looks, isEmpty);
    expect(copy.notes, _card.notes);
    expect(copy.copyWith(when: [], notes: [], brands: []).isEmpty, isTrue);
    expect(_card.wish, ['차분함', '행복함']);
  });

  test('모르는 값과 중복, 기타를 먼저 빼고 먼저 고른 답부터 한도까지 읽는다', () {
    final notes = tasteNotes.take(6).toList();
    final brands = tasteBrands.take(6).toList();
    final card = TasteCard.fromJson({
      'wish': [null, '외로움', '자신감', '자신감', 3, '행복함', '상쾌함'],
      'when': ['custom', 'before_work', 'before_work', '?', 'after_shower', 'bedtime', 'going_out'],
      'looks': ['?', 'daily', 'daily', 'maleCasual', 'date', 'office'],
      'notes': ['?', notes.first, ...notes],
      'brands': [false, '?', brands.first, ...brands],
      'future': ['new'],
    });
    expect(card.wish, ['자신감', '행복함']);
    expect(card.when, [Occasion.beforeWork, Occasion.afterShower, Occasion.bedtime]);
    expect(card.looks, [LookCategory.daily, LookCategory.maleCasual, LookCategory.date]);
    expect(card.notes, notes.take(5));
    expect(card.brands, brands.take(5));
    expect(
      TasteCard.fromJson({
        'wish': 'wrong',
        'brands': [{}],
      }).isEmpty,
      isTrue,
    );
  });

  test('저장·다시 열기·비우기와 권유 닫기를 따로 기억한다', () async {
    final prefs = await SharedPreferences.getInstance();
    final c = open(prefs);
    expect(c.read(tasteCardHiddenProvider), isFalse);
    expect(c.read(tasteCardProvider).isEmpty, isTrue);
    expect(await c.read(tasteCardHiddenProvider.notifier).hide(), isTrue);
    expect(await c.read(tasteCardProvider.notifier).save(_card), isTrue);
    final next = open(prefs);
    expect(next.read(tasteCardProvider).toJson(), _card.toJson());
    expect(next.read(tasteCardHiddenProvider), isTrue);
    expect(await next.read(tasteCardProvider.notifier).clear(), isTrue);
    expect(next.read(tasteCardProvider).isEmpty, isTrue);
    expect(prefs.containsKey(_key), isFalse);
    expect(open(prefs).read(tasteCardHiddenProvider), isTrue);
    await prefs.setString(_key, 'broken');
    expect(open(prefs).read(tasteCardProvider).isEmpty, isTrue);
  });

  test('기기 사이에 답만 옮기고, 복원 직후 화면에서 읽는 값도 바뀐다', () async {
    final prefs = await SharedPreferences.getInstance();
    final source = open(prefs);
    await source.read(tasteCardProvider.notifier).save(_card);
    await source.read(tasteCardHiddenProvider.notifier).hide();
    final raw = DiaryBackupData.fromPrefs(prefs).toJsonString(includePhotos: false);
    expect(jsonDecode(raw)['version'], 1);
    final backup = DiaryBackupData.parse(raw);
    expect(backup.extras.keys, [_key]);
    expect(backup.toJsonString(includePhotos: false), raw);
    SharedPreferences.setMockInitialValues({});
    final target = open(await SharedPreferences.getInstance());
    await target.read(tasteCardProvider.notifier).save(const TasteCard(wish: ['힐링']));
    await restoreDiary(target, backup);
    expect(target.read(tasteCardProvider).toJson(), _card.toJson());
    expect(target.read(tasteCardHiddenProvider), isFalse);
    // 파싱 뒤 값이 손상되어도 복원 단계에서 한 번 더 확인합니다.
    backup.extras[_key] = 'broken';
    expect(backup.settings.containsKey(_key), isFalse);
  });

  test('예전 백업과 손상·초과한 값은 기기의 답을 지우지 않고, 새 값은 검증해서 복원한다', () async {
    final prefs = await SharedPreferences.getInstance();
    final old = jsonDecode(DiaryBackupData.fromPrefs(prefs).toJsonString()) as Map;
    expect(old.containsKey('extras'), isFalse);
    final c = open(prefs);
    await c.read(tasteCardProvider.notifier).save(_card);
    await restoreDiary(c, DiaryBackupData.parse(jsonEncode(old)));
    expect(c.read(tasteCardProvider).toJson(), _card.toJson());
    for (final invalid in [
      3,
      [],
      '{',
      '[]',
      '{}',
      '{"wish":"힐링"}',
      '{"wish":["?"]}',
      jsonEncode({
        'wish': ['힐링'],
        'extra': 'x' * 8001,
      }),
    ]) {
      old['extras'] = {_key: invalid};
      final backup = DiaryBackupData.parse(jsonEncode(old));
      expect(backup.extras, isEmpty);
      await restoreDiary(c, backup);
      expect(c.read(tasteCardProvider).toJson(), _card.toJson());
    }
    old['extras'] = {_key: '{"wish":["?","힐링","힐링"],"future":true}'};
    await restoreDiary(c, DiaryBackupData.parse(jsonEncode(old)));
    expect(jsonDecode(prefs.getString(_key)!), const TasteCard(wish: ['힐링']).toJson());
  });

  test('취향을 저장하고 바꿔도 캐릭터와 세 수치, 근거가 같다', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = PrefsDiaryStore(prefs);
    store.writeLogs(logsFor(ScentCharacter.playlist, from: DateTime(2026, 12)));
    await store.flush();
    final c = open(prefs);
    final before = c.read(characterTimelineProvider).latest!;
    expect(before.character, ScentCharacter.playlist);
    for (final answer in [
      _card,
      const TasteCard(wish: ['힐링'], when: [Occasion.bedtime]),
    ]) {
      final current = c.read(characterTimelineProvider);
      await c.read(tasteCardProvider.notifier).save(answer);
      expect(c.read(characterTimelineProvider), same(current));
      final report = CharacterReport(before);
      expect(report.wishes(answer).map((e) => e.$1), answer.wish);
      c.invalidate(characterTimelineProvider);
      final after = c.read(characterTimelineProvider).latest!;
      expect(after.character, before.character);
      expect(after.measures, before.measures);
      expect(after.proReasons.map((r) => r.text), before.proReasons.map((r) => r.text));
    }
  });
}
