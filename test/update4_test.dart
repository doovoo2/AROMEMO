import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/day_phrase.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/notes.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/history/diary_book.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(ProviderContainer, SharedPreferences)> _setup() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return (c, prefs);
}

var _seq = 0;

SprayLog _log(String perfumeId, DateTime at, int sprays, {List<String> tags = const []}) =>
    SprayLog(
      id: 'l${_seq++}',
      perfumeId: perfumeId,
      sprayedAt: at,
      occasion: Occasion.values.first,
      points: {BodyPart.values.first: sprays},
      tags: tags,
    );

final _byId = {for (final p in sampleCatalog) p.id: p};
Perfume? _perfumeOf(String id) => _byId[id];

void main() {
  final now = DateTime(2026, 12, 3, 12);

  group('남은 양 예상', () {
    test('크리드 어벤투스 100ml 새 병은 1,000회, 100회 쓰면 900회 남는다', () {
      const setting = BottleSetting();
      expect(setting.totalSprays, 1000);
      final logs = [
        for (var i = 0; i < 20; i++) _log('creed_aventus', now.subtract(Duration(days: i)), 5),
        _log('other', now, 50),
      ];
      final s = bottleSupplyFor('creed_aventus', logs, setting, now);
      expect(s.used, 100);
      expect(s.logCount, 20);
      expect(s.remaining, 900);
      expect(s.remainingMl, closeTo(90, 0.001));
      expect(s.level, closeTo(0.9, 0.001));
    });

    test('최근 사용 속도로 다 쓰는 날을 센다', () {
      // 30일 동안 매일 2회 → 하루 2회, 남은 940회 → 470일 뒤.
      final logs = [
        for (var i = 0; i < 30; i++) _log('p', now.subtract(Duration(days: i, hours: 1)), 2),
      ];
      final s = bottleSupplyFor('p', logs, const BottleSetting(), now);
      expect(s.remaining, 940);
      expect(s.perDay, closeTo(2.07, 0.05));
      final days = s.runOutAt!.difference(DateTime(2026, 12, 3)).inDays;
      expect(days, inInclusiveRange(440, 470));
      expect(runOutAfterLabel(s.runOutAt!, now), '약 15개월 후');
      expect(runOutDateLabel(s.runOutAt!, now), startsWith('2028년 '));
    });

    test('기록이 하루뿐이면 7일로 나눠 속도가 튀지 않는다', () {
      final s = bottleSupplyFor('p', [_log('p', now, 7)], const BottleSetting(ml: 10), now);
      expect(s.total, 100);
      expect(s.perDay, closeTo(1, 0.001));
      expect(runOutAfterLabel(s.runOutAt!, now), '약 3개월 후');
    });

    test('60일 넘게 안 쓰면 속도를 셀 수 없고, 다 쓰면 소진 날짜가 없다', () {
      final old = bottleSupplyFor(
        'p',
        [_log('p', now.subtract(const Duration(days: 90)), 10)],
        const BottleSetting(),
        now,
      );
      expect(old.used, 10);
      expect(old.perDay, isNull);
      expect(old.runOutAt, isNull);

      final empty = bottleSupplyFor(
        'p',
        [_log('p', now, 60)],
        const BottleSetting(ml: 10, startLevel: 0.5),
        now,
      );
      expect(empty.total, 50);
      expect(empty.remaining, 0);
      expect(empty.empty, isTrue);
      expect(empty.runOutAt, isNull);
    });

    test('날짜·숫자 표현', () {
      expect(groupDigits(1000), '1,000');
      expect(groupDigits(1234567), '1,234,567');
      expect(groupDigits(999), '999');
      expect(runOutDateLabel(DateTime(2026, 12, 20), now), '12월 20일쯤');
      expect(runOutDateLabel(DateTime(2027, 1, 10), now), '2027년 1월 10일쯤');
      expect(runOutDateLabel(DateTime(2027, 8, 1), now), '2027년 8월쯤');
      expect(runOutAfterLabel(DateTime(2026, 12, 8), now), '약 5일 후');
      expect(runOutAfterLabel(DateTime(2031, 1, 1), now), '약 4년 후');
    });

    test('병 설정은 향수마다 저장되고, 기록이 바뀌면 남은 횟수가 다시 계산된다', () async {
      final (c, prefs) = await _setup();
      expect(c.read(bottleSupplyProvider('creed_aventus')).total, 1000);
      c
          .read(bottleSettingsProvider.notifier)
          .set('creed_aventus', const BottleSetting(ml: 50, startLevel: 0.75));
      expect(c.read(bottleSupplyProvider('creed_aventus')).total, 375);
      expect(c.read(bottleSupplyProvider('tf_oud_wood')).total, 1000);

      final again = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(again.dispose);
      expect(
        again.read(bottleSettingsProvider)['creed_aventus'],
        const BottleSetting(ml: 50, startLevel: 0.75),
      );
      expect(BottleSetting.fromJson(const {'ml': 'x'}), const BottleSetting());
    });
  });

  group('그날의 한 줄', () {
    // 2026-12-04는 대표 노트 첫 번째, 꾸밈말 첫 번째가 고르는 날입니다.
    final day = DateTime(2026, 12, 4, 9);

    test('크리드 어벤투스를 뿌린 날: 파인애플처럼 상큼한 하루', () {
      String text(List<String> tags) =>
          dayPhraseFor([_log('creed_aventus', day, 3, tags: tags)], _perfumeOf)!.text;
      expect(text(const []), '파인애플처럼 상큼한 하루');
      expect(text(const ['설레임', '카페']), '파인애플처럼 상큼하게 설레는 하루');
      expect(text(const ['#우울함']), '파인애플 향이 상큼하게 토닥여 준 하루');
      expect(text(const ['피곤함']), '파인애플처럼 나른하지만 상큼한 하루');
      expect(text(const ['자신감']), '파인애플처럼 상큼하게 당당한 하루');
    });

    test('그날 가장 많이 뿌린 향수의 노트를 쓰고, 기분은 다른 기록에서도 찾는다', () {
      final p = dayPhraseFor([
        _log('creed_aventus', day, 2, tags: const ['행복함']),
        _log('mm_lazy_sunday', day.add(const Duration(hours: 3)), 5),
      ], _perfumeOf)!;
      expect(_byId['mm_lazy_sunday']!.signature, contains(p.note));
      expect(p.text, endsWith('행복한 하루'));
      expect(p.info.assetPath, startsWith('assets/notes/'));
    });

    test('같은 말이 겹치면 꾸밈말을 빼고, 기록이나 향수가 없으면 한 줄도 없다', () {
      const woody = Perfume(
        id: 'woody',
        brand: 'b',
        brandKo: 'b',
        name: 'n',
        nameKo: 'n',
        concentration: Concentration.edp,
        year: 0,
        family: '우디',
        top: [],
        middle: [],
        base: [],
        description: '',
        color: Color(0xFF8A6A50),
        signature: ['샌달우드'],
      );
      final p = dayPhraseFor([
        _log('woody', day, 2, tags: const ['차분함']),
      ], (id) => id == 'woody' ? woody : null)!;
      expect(p.kind, NoteKind.woody);
      expect(p.text, '샌달우드처럼 차분한 하루');
      expect(dayPhraseFor(const [], _perfumeOf), isNull);
      expect(dayPhraseFor([_log('nope', day, 1)], _perfumeOf), isNull);
      // 낱말 사이에서만 줄이 바뀌도록.
      expect(keepWords('차분한 하루'), '차⁠분⁠한 하⁠루');
    });
  });

  group('넘기는 다이어리', () {
    Future<void> pumpHistory(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await seedDiarySamplesOnce(prefs, now: DateTime.now());
      await tester.binding.setSurfaceSize(const Size(400, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.floral),
            home: const Scaffold(body: HistoryScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
    }

    testWidgets('오른쪽으로 넘기면 지난 장, 왼쪽으로 넘기면 다시 최근 장', (tester) async {
      await pumpHistory(tester);
      expect(find.text('4 / 4'), findsOneWidget);
      // 그날의 한 줄은 장 머리 한 곳에만 나옵니다.
      expect(find.textContaining('하루'), findsOneWidget);

      await tester.drag(find.byType(DiaryBook), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.text('3 / 4'), findsOneWidget);
      expect(find.byType(DiaryEntryCard), findsOneWidget);

      // 조금만 밀면 제자리로 돌아옵니다.
      await tester.dragFrom(const Offset(200, 600), const Offset(-30, 0));
      await tester.pumpAndSettle();
      expect(find.text('3 / 4'), findsOneWidget);

      await tester.drag(find.byType(DiaryBook), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('4 / 4'), findsOneWidget);

      // 마지막 장에서는 더 넘어가지 않습니다.
      await tester.drag(find.byType(DiaryBook), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('4 / 4'), findsOneWidget);

      // 짧게 휙 튕겨도 넘어갑니다.
      await tester.fling(find.byType(DiaryBook), const Offset(90, 0), 1600);
      await tester.pumpAndSettle();
      expect(find.text('3 / 4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('더 보기에서 지우기를 골라 확인하면 그 장이 빠진다', (tester) async {
      await pumpHistory(tester);
      expect(find.text('이 기록 지우기'), findsNothing);
      await tester.tap(find.byTooltip('더 보기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('이 기록 지우기'));
      await tester.pumpAndSettle();
      expect(find.text('이 기록을 지울까요?'), findsOneWidget);
      await tester.tap(find.text('지우기'));
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
      // 지웠다는 알림이 사라질 때까지 기다립니다.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });
  });
}
