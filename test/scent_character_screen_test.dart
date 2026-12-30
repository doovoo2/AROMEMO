import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/features/character/scent_character_screen.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/home/character_arrival_card.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/scent_share_sheet.dart';
import 'package:material_ui/material_ui.dart';

import 'support/character_logs.dart';
import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

class _Logs extends LogsController {
  _Logs(this.logs);

  final List<SprayLog> logs;

  @override
  List<SprayLog> build() => logs.reversed.toList();

  void put(List<SprayLog> logs) => state = logs.reversed.toList();
}

/// 이달의 향기 캐릭터 화면: 무료·PRO에서 보이는 것, 공유 때 빼는 것, 도착 카드, 세 언어와 작은 화면.
void main() {
  setUpAll(loadKoreanFont);

  const pro = ProState(active: true, productId: 'aromemo_pro_lifetime', source: ProSource.store);
  const free = ProState(source: ProSource.store);

  // 12월: 카페에서 바닐라(차분함·외로움) → 다음 달: 산뜻한 향으로 약속.
  final december = [
    for (final (i, l) in everyDay(from: DateTime(2026, 12, 1), count: 30).indexed)
      log(
        l.sprayedAt,
        occasion: Occasion.bedtime,
        tags: [if (i.isEven) '차분함' else '외로움', if (i % 3 != 0) '카페'],
        temp: 2,
      ),
  ];
  final now = DateTime(2027, 2, 3, 12);

  List<Override> given(List<SprayLog> logs, [DateTime? at]) => [
    logsProvider.overrideWith(() => _Logs(logs)),
    diaryClockProvider.overrideWithValue(() => at ?? now),
  ];

  Future<ProviderContainer> open(
    WidgetTester tester,
    List<SprayLog> logs, {
    ProState state = free,
    AppLang lang = AppLang.ko,
    Size size = const Size(390, 3200),
    double text = 1,
    DateTime? at,
    Widget home = const ScentCharacterScreen(),
    FakeBilling? billing,
  }) => bootScreen(
    tester,
    home,
    lang: lang,
    size: size,
    text: text,
    pro: state,
    billing: billing,
    overrides: given(logs, at),
  );

  testWidgets('무료는 캐릭터·이유 한 줄·공유까지 보이고, 성격과 궁합의 내용은 화면 어디에도 없다', (tester) async {
    await open(tester, december);
    const me = ScentCharacter.blanket;
    expect(shownText(me.name), findsOneWidget);
    expect(shownText('가장 자주 고른 향은'), findsOneWidget);
    expect(find.byKey(const Key('character_share')), findsOneWidget);
    expect(find.byKey(const Key('character_locked')), findsOneWidget);
    for (final hidden in [
      me.match.name,
      me.opposite.name,
      me.traits.first,
      '라떼',
      '추운 날엔',
      '가장 자주 만난 노트는',
    ]) {
      expect(shownText(hidden), findsNothing, reason: hidden);
      expect(find.bySemanticsLabel(RegExp(hidden)), findsNothing, reason: hidden);
    }
    // 소개 글은 앞부분까지만 읽힌다.
    // 말줄임표는 앞말에 붙여, 다음 줄에 점만 남지 않는다.
    expect(find.bySemanticsLabel(RegExp(r'카페에 자주 간 당신은\.\.\.')), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('PRO는 성격 소개·궁합·모든 이유·지난번과 비교까지 보인다', (tester) async {
    const me = ScentCharacter.playlist;
    await open(tester, [...december, ...logsFor(me, from: DateTime(2027, 1, 5))], state: pro);
    expect(shownText('1월의 향기 캐릭터'), findsOneWidget);
    expect(shownText(me.name), findsNWidgets(2)); // 카드와 비교 칸
    expect(shownText(me.match.name), findsOneWidget);
    expect(shownText(me.opposite.name), findsNWidgets(2)); // 궁합과 비교 칸(지난번이 이불 속 단골손님)
    for (final trait in me.traits) {
      expect(shownText(trait), findsOneWidget);
    }
    expect(find.byKey(const Key('character_change')), findsOneWidget);
    expect(find.byKey(const Key('character_locked')), findsNothing);

    await tester.tap(find.byKey(const Key('character_collection')));
    await settle(tester);
    expect(shownText('8가지 중 2가지를 만났어요'), findsOneWidget);
    await tester.tap(shownText('첫 향기 캐릭터'));
    await settle(tester);
    expect(find.bySemanticsLabel(RegExp('달콤한 바닐라 라떼를 마시는 잔잔한 타입이에요')), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('무료에서 잠긴 칸을 누르면 캐릭터 혜택을 앞세운 PRO 안내가 열린다', (tester) async {
    await open(tester, december, billing: FakeBilling());
    await tester.tap(find.byKey(const Key('character_unlock')));
    await settle(tester);
    expect(shownText(plain(PaywallFeature.character.headline)), findsOneWidget);
    expect(find.byKey(const Key('paywall_benefit_character')), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('공유할 때 가라앉은 기분과 장소를 따로 뺄 수 있고, 고른 값이 남는다', (tester) async {
    final container = await open(tester, december, size: const Size(390, 844));
    await tester.ensureVisible(find.byKey(const Key('character_share')));
    await tester.tap(find.byKey(const Key('character_share')));
    await settle(tester);
    Finder poster(String text) => find.descendant(
      of: find.byKey(const Key('character_share_poster')),
      matching: shownText(text),
    );
    expect(poster('#차분함'), findsOneWidget);
    expect(poster('#외로움'), findsOneWidget);
    expect(poster('#카페'), findsOneWidget);
    // 잘 맞는 캐릭터·상극은 PRO의 카드에만 들어간다.
    expect(poster(ScentCharacter.blanket.match.name), findsNothing);

    await tester.tap(find.byKey(const Key('character_share_low_mood')));
    await settle(tester, 3);
    expect(poster('#외로움'), findsNothing);
    expect(poster('#카페'), findsOneWidget);
    await tester.tap(find.byKey(const Key('character_share_place')));
    await settle(tester, 3);
    expect(poster('#차분함'), findsOneWidget);
    expect(poster('#카페'), findsNothing);

    final prefs = container.read(sharedPreferencesProvider);
    expect(prefs.getBool('character_share_low_mood_v1'), isFalse);
    expect(prefs.getBool('character_share_place_v1'), isFalse);
    await closeScreen(tester);
  });

  testWidgets('카드에 적히지 않은 가라앉은 기분은 빼는 스위치도 보이지 않는다', (tester) async {
    // 많이 적은 순서: 설레임 · 행복함 · 차분함 · 외로움. 카드에는 앞의 셋만 적힙니다.
    const moods = ['설레임', '행복함', '차분함', '외로움'];
    await open(tester, [
      for (final (i, l) in everyDay(from: DateTime(2026, 12, 1), count: 30).indexed)
        log(l.sprayedAt, occasion: Occasion.bedtime, tags: moods.take(1 + i % 4).toList()),
    ]);
    await tester.tap(find.byKey(const Key('character_share')));
    await settle(tester);
    final poster = find.byKey(const Key('character_share_poster'));
    expect(find.descendant(of: poster, matching: shownText('#차분함')), findsOneWidget);
    expect(find.descendant(of: poster, matching: shownText('#외로움')), findsNothing);
    expect(find.byKey(const Key('character_share_low_mood')), findsNothing);
    await closeScreen(tester);
  });

  testWidgets('적은 기분·장소가 없으면 빼는 스위치도 나오지 않는다', (tester) async {
    await open(tester, everyDay(from: DateTime(2026, 12, 1), count: 30));
    await tester.tap(find.byKey(const Key('character_share')));
    await settle(tester);
    expect(find.byKey(const Key('character_share_poster')), findsOneWidget);
    expect(find.byKey(const Key('character_share_low_mood')), findsNothing);
    expect(find.byKey(const Key('character_share_place')), findsNothing);
    await closeScreen(tester);
  });

  testWidgets('첫 달에는 그림자와 모인 기록 수, 만날 날을 보여 준다', (tester) async {
    await open(
      tester,
      everyDay(from: DateTime(2027, 1, 26), count: 8),
      size: const Size(390, 1200),
    );
    expect(shownText('향기 캐릭터를 만나는 중'), findsOneWidget);
    expect(shownText('기록 8 / 15개'), findsOneWidget);
    expect(shownText('2월 25일부터 만날 수 있어요'), findsOneWidget);
    expect(shownText('기록 8개가 모두 포근한 향이었어요'), findsOneWidget);
    expect(find.byKey(const Key('character_share')), findsNothing);
    for (final c in ScentCharacter.values) {
      expect(shownText(c.name), findsNothing);
    }
    await closeScreen(tester);
  });

  testWidgets('새 캐릭터가 도착하면 홈 카드가 한 번 나오고, 열거나 닫으면 다시 나오지 않는다', (tester) async {
    final container = await open(
      tester,
      december,
      home: const Scaffold(body: SingleChildScrollView(child: CharacterArrivalCard())),
      size: const Size(390, 844),
    );
    expect(shownText('첫 향기 캐릭터가 도착했어요'), findsOneWidget);
    // 카드에서는 누구인지 미리 말하지 않는다.
    expect(shownText(ScentCharacter.blanket.name), findsNothing);
    await tester.tap(find.byKey(const Key('character_arrival_open')));
    await settle(tester);
    expect(shownText(ScentCharacter.blanket.name), findsOneWidget);
    expect(container.read(arrivedCharacterProvider), isNull);
    expect(container.read(sharedPreferencesProvider).getInt('scent_character_seen_v1'), 20261231);
    await closeScreen(tester);
  });

  testWidgets('옛 기록을 불러오거나 지워도 이미 본 캐릭터는 다시 도착하지 않고, 새 캐릭터는 도착한다', (tester) async {
    final older = everyDay(from: DateTime(2026, 10, 5), count: 50);
    final february = everyDay(from: DateTime(2027, 2, 1), count: 28);
    var at = now;
    final container = await bootScreen(
      tester,
      const ScentCharacterScreen(),
      pro: free,
      overrides: [
        logsProvider.overrideWith(() => _Logs(december)),
        diaryClockProvider.overrideWithValue(() => at),
      ],
    );
    void put(List<SprayLog> logs) => (container.read(logsProvider.notifier) as _Logs).put(logs);
    expect(container.read(arrivedCharacterProvider), isNull); // 지금 화면에서 열어 봤다.

    await closeScreen(tester);

    // 백업에서 더 옛날 기록을 불러와 캐릭터 수가 늘어도, 마지막 캐릭터는 이미 본 것이다.
    put([...older, ...december]);
    expect(container.read(characterTimelineProvider).results.length, greaterThan(1));
    expect(container.read(arrivedCharacterProvider), isNull);

    // 옛 기록을 지워 캐릭터 수가 줄어도, 다음 달의 새 캐릭터는 알린다.
    at = DateTime(2027, 3, 2);
    put([...december, ...february]);
    expect(container.read(arrivedCharacterProvider)?.end, DateTime(2027, 3));
  });

  testWidgets('1주일 통계 맨 위에 그 주의 한 줄이 나온다', (tester) async {
    final today = DateTime.now();
    await bootScreen(
      tester,
      opener((context) => showScentStatsSheet(context)),
      pro: free,
      overrides: [
        logsProvider.overrideWith(
          () => _Logs([
            for (var d = 3; d >= 0; d--)
              log(DateTime(today.year, today.month, today.day - d), temp: -7),
          ]),
        ),
      ],
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.byKey(const Key('weekly_scent_line')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('영하 7도에도 바닐라 향이 있었어요|바닐라 향이 4일이나 나왔어요|평일은')),
      findsOneWidget,
    );
    await closeScreen(tester);
  });

  // 작은 폰·플립 커버·폴더블·태블릿과 큰 글씨에서 세 언어 모두 넘치지 않는지.
  for (final lang in AppLang.values) {
    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(384, 512), 1.0),
      (Size(390, 844), 1.5),
      (Size(820, 1180), 1.0),
    ]) {
      testWidgets(
        '${lang.name} ${size.width.toInt()}x${size.height.toInt()} 글자 $text: 결과·모아 보기·공유·기다리는 화면이 넘치지 않는다',
        (tester) async {
          final logs = [
            ...december,
            ...logsFor(ScentCharacter.playlist, from: DateTime(2027, 1, 5)),
          ];
          final container = await open(
            tester,
            logs,
            state: pro,
            lang: lang,
            size: size,
            text: text,
            home: opener((context) {
              final result = ProviderScope.containerOf(context)
                  .read(characterTimelineProvider)
                  .results
                  .first;
              showCharacterShareCardSheet(context, result: result);
            }),
          );
          expect(container.read(characterTimelineProvider).results, hasLength(2));
          await tester.tap(find.text('open'));
          await settle(tester);
          expect(tester.takeException(), isNull);
          await closeScreen(tester);

          for (final (home, given, state) in [
            (const ScentCharacterScreen() as Widget, logs, pro),
            (const ScentCharacterScreen(), logs, free),
            (const CharacterCollectionScreen(), logs, pro),
            (const ScentCharacterScreen(), logs.take(9).toList(), free),
          ]) {
            await open(
              tester,
              given,
              state: state,
              lang: lang,
              size: size,
              text: text,
              home: home,
              at: given.length == 9 ? DateTime(2026, 12, 12) : null,
            );
            expect(tester.takeException(), isNull);
            await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -4000));
            await settle(tester, 3);
            expect(tester.takeException(), isNull);
            await closeScreen(tester);
          }
        },
      );
    }
  }
}
