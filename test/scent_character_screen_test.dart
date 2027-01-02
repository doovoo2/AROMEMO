import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/character_report_text.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/taste_card.dart';
import 'package:fragrance_diary/features/character/report/reveal.dart';
import 'package:fragrance_diary/features/character/scent_character_screen.dart';
import 'package:fragrance_diary/features/character/taste_survey_screen.dart';
import 'package:fragrance_diary/features/history/diary_open.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/home/character_arrival_card.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/state/taste_card_providers.dart';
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

SprayLog _richLog(
  DateTime at, {
  String id = warmId,
  Occasion occasion = Occasion.bedtime,
  List<String> tags = const [],
  double? temp,
  String? weather,
  Avatar? avatar,
  String? memo,
}) => SprayLog(
  id: 'log-${at.microsecondsSinceEpoch}-$id',
  perfumeId: id,
  sprayedAt: at,
  occasion: occasion,
  points: const {BodyPart.wristL: 1},
  tags: tags,
  weatherTempC: temp,
  weatherKind: weather ?? (temp == null ? null : 'partlyCloudy'),
  avatar: avatar,
  memo: memo,
);

const _fullCard = TasteCard(
  wish: ['행복함', '상쾌함'],
  when: [Occasion.beforeWork, Occasion.beforeDate, Occasion.bedtime],
  looks: [LookCategory.daily, LookCategory.office, LookCategory.date],
  notes: ['바닐라', '베르가못', '머스크'],
  brands: ['Maison Francis Kurkdjian', 'Tom Ford'],
);

/// 이달의 향기 캐릭터 새 화면과 취향 카드: 무료·PRO 분리, 펼치기·달력·지도·병·동작 줄이기·세 언어·크기.
void main() {
  setUpAll(loadKoreanFont);

  const pro = ProState(active: true, productId: 'aromemo_pro_lifetime', source: ProSource.store);
  const free = ProState(source: ProSource.store);

  // 12월: 카페·집에서 바닐라(차분함·외로움·설레임), 아바타·메모 포함 → 이불 속 단골손님(blanket).
  final december = [
    for (final (i, l) in everyDay(from: DateTime(2026, 12, 1), count: 30).indexed)
      _richLog(
        DateTime(
          l.sprayedAt.year,
          l.sprayedAt.month,
          l.sprayedAt.day,
          i % 3 == 0
              ? 9
              : i % 3 == 1
              ? 15
              : 22,
        ),
        occasion: Occasion.bedtime,
        tags: [
          if (i.isEven) '차분함' else '외로움',
          if (i % 3 != 0) '카페' else '집',
          if (i % 2 == 0) '혼자 시간',
        ],
        temp: 2,
        avatar: Avatar(lookId: i.isEven ? 'w_vest_slacks' : 'w_cable_skirt'),
        memo: i < 3 ? '겨울 햇살이 포근한 날 $i' : null,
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
    bool dark = false,
    bool disableAnimations = false,
  }) async {
    Widget wrapped = home;
    if (dark) {
      wrapped = Theme(data: AppTheme.dark(AppPreset.woody), child: wrapped);
    }
    if (disableAnimations) {
      wrapped = MediaQuery(
        data: MediaQueryData(
          size: size,
          disableAnimations: true,
          textScaler: TextScaler.linear(text),
        ),
        child: wrapped,
      );
    }
    return bootScreen(
      tester,
      wrapped,
      lang: lang,
      size: size,
      text: text,
      pro: state,
      billing: billing,
      overrides: given(logs, at),
    );
  }

  testWidgets('무료는 머리·앞 두 문장·지도(발자국 없이)·잠긴 칸까지 보이고 PRO 내용은 어디에도 없다', (tester) async {
    await open(tester, december);
    const me = ScentCharacter.blanket;
    expect(shownText(me.name), findsWidgets);
    expect(find.byKey(const Key('character_share')), findsOneWidget);
    expect(find.byKey(const Key('character_story')), findsOneWidget);
    expect(find.byKey(const Key('character_map')), findsOneWidget);
    expect(find.byKey(const Key('character_locked')), findsOneWidget);
    expect(find.byKey(const Key('character_unlock')), findsOneWidget);

    // PRO 전용 칸과 내용은 위젯 트리에도 화면 낭독기에도 없어야 한다.
    for (final key in const [
      Key('character_personality'),
      Key('character_calendar'),
      Key('character_lines'),
      Key('character_top'),
      Key('character_chemistry'),
      Key('character_bottle'),
      Key('character_change'),
      Key('map_trail_toggle'),
    ]) {
      expect(find.byKey(key), findsNothing, reason: '$key');
    }
    for (final hidden in [
      me.match.name,
      me.opposite.name,
      me.traits.first,
      me.matchLine,
      me.oppositeLine,
      '라떼',
      '추운 날',
      '겨울 햇살이 포근한 날',
    ]) {
      expect(shownText(hidden), findsNothing, reason: hidden);
      expect(find.bySemanticsLabel(RegExp(hidden)), findsNothing, reason: hidden);
    }
    for (final row in ReportText.locked) {
      expect(shownText(row), findsOneWidget);
    }
    await closeScreen(tester);
  });

  testWidgets('PRO는 성격·이야기·지도·장면·달력·취향·한 줄·Top 5·궁합·병·모아 보기까지 모두 보인다', (tester) async {
    const me = ScentCharacter.playlist;
    final jan = [
      for (final (i, l) in logsFor(me, from: DateTime(2027, 1, 5)).indexed)
        _richLog(
          DateTime(
            l.sprayedAt.year,
            l.sprayedAt.month,
            l.sprayedAt.day,
            i % 3 == 0
                ? 8
                : i % 3 == 1
                ? 14
                : 22,
          ),
          id: l.perfumeId,
          occasion: l.occasion,
          tags: [if (i.isEven) '설레임' else '행복함', if (i % 2 == 0) '카페' else '레스토랑', '데이트'],
          avatar: const Avatar(lookId: 'w_vest_slacks'),
          memo: i < 2 ? '오늘 향이 참 좋았다 $i' : null,
        ),
    ];
    await open(tester, [...december, ...jan], state: pro, size: const Size(390, 5200));

    expect(shownText('1월의 향기 캐릭터'), findsWidgets);
    expect(find.byKey(const Key('character_personality')), findsOneWidget);
    expect(find.byKey(const Key('character_story')), findsOneWidget);
    expect(find.byKey(const Key('character_map')), findsOneWidget);
    expect(find.byKey(const Key('character_calendar')), findsOneWidget);
    expect(find.byKey(const Key('character_lines')), findsOneWidget);
    expect(find.byKey(const Key('character_bottle')), findsOneWidget);
    expect(find.byKey(const Key('character_letter')), findsOneWidget);
    expect(find.byKey(const Key('character_next_wish')), findsOneWidget);
    expect(find.byKey(const Key('character_more')), findsOneWidget);
    // 궁합과 Top 5는 '조금 더 보고 싶다면' 안에 접혀 있다가 누르면 펼쳐진다.
    expect(find.byKey(const Key('character_chemistry')), findsNothing);
    expect(find.byKey(const Key('character_top')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('character_more_toggle')));
    await tester.tap(find.byKey(const Key('character_more_toggle')));
    await settle(tester);
    expect(find.byKey(const Key('character_top')), findsOneWidget);
    expect(find.byKey(const Key('character_chemistry')), findsOneWidget);
    expect(find.byKey(const Key('character_change')), findsOneWidget);
    expect(find.byKey(const Key('map_trail_toggle')), findsOneWidget);
    expect(find.byKey(const Key('character_locked')), findsNothing);
    for (final trait in me.traits) {
      expect(shownText(trait), findsOneWidget);
    }

    // 지난 캐릭터 모아 보기 → 첫 캐릭터 열기
    await tester.ensureVisible(find.byKey(const Key('character_collection')));
    await tester.tap(find.byKey(const Key('character_collection')));
    await settle(tester);
    expect(shownText('8가지 중 2가지를 만났어요'), findsOneWidget);
    await tester.tap(shownText('첫 향기 캐릭터'));
    await settle(tester);
    expect(find.bySemanticsLabel(RegExp('달콤한 바닐라 라떼를 마시는 잔잔한 타입이에요')), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('이야기의 밑줄 친 말을 누르면 맞는 날이 펼쳐지고, 날을 누르면 기록 열기가 호출된다', (tester) async {
    final container = await open(tester, december, state: pro, size: const Size(390, 2400));
    expect(find.byKey(const Key('story_days_0')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('story_line_0')));
    await tapPhrase(tester, const Key('story_line_0'));
    await settle(tester);
    expect(find.byKey(const Key('story_days_0')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('story_days_0')), matching: shownText('12월 1일')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: find.byKey(const Key('story_days_0')), matching: shownText('12월 1일')),
    );
    await settle(tester, 2);
    expect(container.read(diaryOpenProvider)?.logId, december.first.id);
    // 다시 누르면 접힌다.
    await tapPhrase(tester, const Key('story_line_0'));
    await settle(tester);
    expect(find.byKey(const Key('story_days_0')), findsNothing);
    await closeScreen(tester);
  });

  testWidgets('적은 태그·메모·아바타가 없는 최소 15개 기록에서는 빈 칸이 통째로 숨는다', (tester) async {
    final bare = [
      for (var i = 1; i <= 15; i++)
        _richLog(DateTime(2026, 12, i, 12), id: freshId, occasion: Occasion.custom),
    ];
    await open(tester, bare, state: pro, size: const Size(390, 4200));
    expect(find.byKey(const Key('character_lines')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('character_more_toggle')));
    await tester.tap(find.byKey(const Key('character_more_toggle')));
    await settle(tester);
    expect(find.byKey(const Key('character_top')), findsOneWidget);
    // 향 탭만 있으므로 탭 막대 대신 바로 향 순위가 보인다.
    expect(find.byKey(const Key('top_tab_mood')), findsNothing);
    expect(shownText(ReportText.bottleNoMood), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('달력 기분 거르기와 날짜 선택, 지도 캐릭터 누르기, 병의 언덕·불빛·펌프가 동작한다', (tester) async {
    await open(tester, december, state: pro, size: const Size(390, 5600));

    // 지도: 다른 캐릭터 누르기
    await tester.ensureVisible(find.byKey(const Key('map_zone_nightExplorer')));
    await tester.tap(find.byKey(const Key('map_zone_nightExplorer')));
    await settle(tester);
    expect(
      find.descendant(
        of: find.byKey(const Key('map_picked_info')),
        matching: shownText(ScentCharacter.nightExplorer.name),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(const Key('map_picked_info')), matching: shownText('나와 다른 점')),
      findsOneWidget,
    );

    // 달력: 기분 거르기 & 날짜 선택
    await tester.ensureVisible(find.byKey(const Key('cal_mood_차분함')));
    await tester.tap(find.byKey(const Key('cal_mood_차분함')));
    await settle(tester);
    final dimmedDay = find.byKey(const Key('cal_day_2026_12_2'));
    final opacity = tester.widget<AnimatedOpacity>(
      find.descendant(of: dimmedDay, matching: find.byType(AnimatedOpacity)),
    );
    expect(opacity.opacity, closeTo(0.22, 0.01));
    // 다른 마음으로 거르면 아래 칸도 그 마음의 마지막 날로 바뀐다.
    await tester.tap(find.byKey(const Key('cal_mood_외로움')));
    await settle(tester);
    expect(shownText('12월 30일 · 외로움'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cal_day_2026_12_1')));
    await settle(tester);
    expect(shownText('12월 1일 · 차분함'), findsOneWidget);

    // 병: 언덕 · 불빛 · 펌프
    await tester.ensureVisible(find.byKey(const Key('globe_hill_차분함')));
    await tester.tap(find.byKey(const Key('globe_hill_차분함')));
    await settle(tester);
    expect(shownText('차분한 나, 15번'), findsOneWidget);

    await tester.tap(find.byKey(const Key('globe_orb_0')));
    await settle(tester);
    expect(shownText('12월 1일의 나'), findsOneWidget);

    await tester.tap(find.byKey(const Key('globe_pump')));
    await settle(tester, 10);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('칸은 화면에 들어오면 떠올라 또렷해지고, 그 전에도 화면 낭독기는 읽을 수 있다', (tester) async {
    await open(tester, december, state: pro, size: const Size(390, 844));
    double opacityOf(Key key) => tester
        .widget<Opacity>(find.ancestor(of: find.byKey(key), matching: find.byType(Opacity)).first)
        .opacity;
    // 아직 내리지 않은 아래 칸은 숨어 있지만, 낭독기에는 있다.
    expect(opacityOf(const Key('character_bottle')), 0);
    expect(find.bySemanticsLabel(RegExp(plain(ReportText.linesTitle))), findsOneWidget);
    for (final key in const [
      Key('character_story'),
      Key('character_calendar'),
      Key('character_map'),
      Key('character_lines'),
      Key('character_bottle'),
      Key('character_letter'),
      Key('character_next_wish'),
    ]) {
      await tester.ensureVisible(find.byKey(key));
      await tester.pump(const Duration(milliseconds: 20));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(opacityOf(key), 1, reason: '$key');
    }
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('위 칸이 짧아져 스크롤 없이 올라온 칸도 열린다', (tester) async {
    final tall = ValueNotifier(true);
    addTearDown(tall.dispose);
    await bootScreen(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              ValueListenableBuilder(
                valueListenable: tall,
                builder: (_, tall, _) => SizedBox(height: tall ? 2000 : 100),
              ),
              const RevealOnShow(child: SizedBox(key: Key('late_section'), height: 200)),
            ],
          ),
        ),
      ),
      size: const Size(390, 844),
    );
    double opacity() => tester
        .widget<Opacity>(
          find
              .ancestor(of: find.byKey(const Key('late_section')), matching: find.byType(Opacity))
              .first,
        )
        .opacity;
    expect(opacity(), 0);
    tall.value = false;
    await settle(tester);
    expect(opacity(), 1);
    await closeScreen(tester);
  });

  testWidgets('취향 카드: 고른 칩은 그 자리에 있고, 다 고르면 나머지가 닫히고, 단계마다 맨 위에서 시작한다', (tester) async {
    await open(tester, december, home: const TasteSurveyScreen(), size: const Size(390, 844));
    await tester.tap(find.byKey(const Key('taste_wish_행복함')));
    await tester.tap(find.byKey(const Key('taste_wish_상쾌함')));
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('taste_wish_힐링'))); // 세 번째는 고를 수 없다.
    await settle(tester, 2);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('taste_next')));
      await settle(tester, 2);
    }
    final chips = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('taste_note_') &&
          w.key != const Key('taste_note_search'),
    );
    final fourth = tester.widget(chips.at(3)).key!;
    final before = tester.getTopLeft(find.byKey(fourth));
    await tester.tap(find.byKey(fourth));
    await settle(tester, 2);
    expect(tester.getTopLeft(find.byKey(fourth)), before);

    final list = find.byType(SingleChildScrollView).first;
    await tester.drag(list, const Offset(0, -400));
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('taste_next')));
    await settle(tester, 2);
    expect(shownText(TasteText.brandsQ).hitTestable(), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('동작 줄이기에서도 바로 최종 모습으로 그려진다', (tester) async {
    await open(tester, december, state: pro, size: const Size(390, 5400), disableAnimations: true);
    expect(find.byKey(const Key('character_story')), findsOneWidget);
    expect(find.byKey(const Key('character_map')), findsOneWidget);
    expect(find.byKey(const Key('character_bottle')), findsOneWidget);
    // 펼치고 접어도(길이 0인 움직임) 오류가 없다.
    await tester.ensureVisible(find.byKey(const Key('character_more_toggle')));
    await tester.tap(find.byKey(const Key('character_more_toggle')));
    await settle(tester, 2);
    for (final key in const [
      Key('story_line_0'),
      Key('map_zone_lemon'),
      Key('top_row_0'),
      Key('globe_hill_차분함'),
      Key('globe_pump'),
      Key('story_line_0'),
    ]) {
      await tester.ensureVisible(find.byKey(key));
      key == const Key('story_line_0')
          ? await tapPhrase(tester, key)
          : await tester.tap(find.byKey(key));
      await settle(tester, 2);
      expect(tester.takeException(), isNull, reason: '$key');
    }
    await closeScreen(tester);
  });

  testWidgets('취향 카드 저장·건너뛰기·설정에서 지우기, 기다리는 화면 권유 닫기가 동작한다', (tester) async {
    // 1) 기다리는 화면의 권유 닫기
    final waitContainer = await open(
      tester,
      everyDay(from: DateTime(2027, 1, 26), count: 8),
      size: const Size(390, 1400),
    );
    expect(find.byKey(const Key('waiting_taste_card')), findsOneWidget);
    await tester.tap(find.byKey(const Key('waiting_taste_later')));
    await settle(tester);
    expect(find.byKey(const Key('waiting_taste_card')), findsNothing);
    expect(waitContainer.read(tasteCardHiddenProvider), isTrue);
    await closeScreen(tester);

    // 2) 취향 카드 5단계 저장(일부 고르고 일부 건너뛰기)
    final container = await open(
      tester,
      december,
      home: opener((context) => Navigator.of(context).push(TasteSurveyScreen.route())),
      size: const Size(390, 844),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.byKey(const Key('taste_privacy')), findsOneWidget);
    await tester.tap(find.byKey(const Key('taste_wish_자신감')));
    await tester.tap(find.byKey(const Key('taste_wish_차분함')));
    await tester.tap(find.byKey(const Key('taste_next')));
    await settle(tester, 3);
    // 2단계: 건너뛰기
    await tester.tap(find.byKey(const Key('taste_skip')));
    await settle(tester, 3);
    // 3단계: 옷차림
    await tester.tap(find.byKey(const Key('taste_look_daily')));
    await tester.tap(find.byKey(const Key('taste_next')));
    await settle(tester, 3);
    // 4단계: 노트 검색 후 선택
    await tester.enterText(find.byKey(const Key('taste_note_search')), '바닐라');
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('taste_note_바닐라')));
    await tester.tap(find.byKey(const Key('taste_next')));
    await settle(tester, 3);
    // 5단계: 브랜드 검색 후 저장
    await tester.enterText(find.byKey(const Key('taste_brand_search')), 'Tom Ford');
    await settle(tester, 2);
    await tester.tap(find.byKey(const Key('taste_brand_Tom Ford')));
    await tester.tap(find.byKey(const Key('taste_save')));
    await settle(tester);
    final saved = container.read(tasteCardProvider);
    expect(saved.wish, ['자신감', '차분함']);
    expect(saved.looks, [LookCategory.daily]);
    expect(saved.notes, ['바닐라']);
    expect(saved.brands, ['Tom Ford']);
    await closeScreen(tester);

    // 3) 설정에서 취향 카드 답 모두 지우기
    final settingsContainer = await bootScreen(
      tester,
      opener((context) => showSettingsSheet(context)),
      size: const Size(390, 844),
      overrides: given(december),
    );
    await settingsContainer.read(tasteCardProvider.notifier).save(const TasteCard(wish: ['차분함']));
    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.ensureVisible(find.byKey(const Key('settings_taste_card')));
    await tester.tap(find.byKey(const Key('settings_taste_card')));
    await settle(tester);
    await tester.tap(shownText(TasteText.clear));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, '지우기'));
    await settle(tester);
    expect(settingsContainer.read(tasteCardProvider).isEmpty, isTrue);
    await closeScreen(tester);
  });

  testWidgets('두 달 합친 90개 기록과 긴 영어 옷·향수 이름에서도 넘치지 않는다', (tester) async {
    final longLook = AvatarLook.all.reduce((a, b) => a.label.length >= b.label.length ? a : b);
    final ninety = [
      // 12월 30개(첫 캐릭터) + 1월 10개 + 2월 80개(두 달 합침, 하루 여러 개)
      ...december,
      for (var i = 0; i < 10; i++)
        _richLog(
          DateTime(2027, 1, 2 + i * 2, 10 + i % 10),
          id: 'penhaligons_blenheim_bouquet',
          occasion: Occasion.beforeWork,
          tags: ['자신감', '회사·학교', '출근·업무'],
          avatar: Avatar(lookId: longLook.id),
          memo: 'Long memo line for January day $i',
        ),
      for (var i = 0; i < 80; i++)
        _richLog(
          DateTime(2027, 2, 1 + i % 28, 8 + (i ~/ 28) * 6),
          id: i.isEven ? 'penhaligons_blenheim_bouquet' : 'mm_by_the_fireplace',
          occasion: Occasion.goingOut,
          tags: [if (i.isEven) '설레임' else '행복함', if (i % 3 == 0) '카페' else '전시회', '데이트'],
          avatar: Avatar(lookId: longLook.id),
          memo: i < 4 ? 'Merged February note $i' : null,
        ),
    ];
    await open(
      tester,
      ninety,
      state: pro,
      lang: AppLang.en,
      dark: true,
      at: DateTime(2027, 3, 2),
      size: const Size(360, 800),
      text: 1.3,
    );
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -4500));
    await settle(tester, 4);
    expect(tester.takeException(), isNull);
    await closeScreen(tester);
  });

  testWidgets('무료에서 잠긴 칸을 누르면 캐릭터 혜택을 앞세운 PRO 안내가 열린다', (tester) async {
    await open(tester, december, billing: FakeBilling());
    await tester.ensureVisible(find.byKey(const Key('character_unlock')));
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
    expect(shownText(ScentCharacter.blanket.name), findsWidgets);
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

  // 3개 언어 × 밝은·어두운 모드 × 너비 320/360/384(플립 커버)/390/600/840/가로 태블릿 × 글자 1.0/1.3/2.0배
  for (final lang in AppLang.values) {
    for (final (size, text, dark) in const [
      (Size(320, 568), 1.0, false),
      (Size(320, 568), 2.0, true),
      (Size(360, 780), 1.3, false),
      (Size(384, 512), 1.0, false),
      (Size(390, 844), 1.3, true),
      (Size(600, 960), 1.0, false),
      (Size(840, 1180), 2.0, true),
      (Size(1024, 768), 1.0, false),
    ]) {
      final logs = [...december, ...logsFor(ScentCharacter.playlist, from: DateTime(2027, 1, 5))];
      final name =
          '${lang.name} ${dark ? 'dark' : 'light'} ${size.width.toInt()}x${size.height.toInt()} 글자 $text';
      testWidgets('$name: 결과·모아 보기·기다리는 화면이 넘치지 않는다', (tester) async {
        for (final (home, givenLogs, state) in [
          (const ScentCharacterScreen() as Widget, logs, pro),
          (const ScentCharacterScreen(), logs, free),
          (const CharacterCollectionScreen(), logs, pro),
          (const ScentCharacterScreen(), logs.take(9).toList(), free),
        ]) {
          final container = await open(
            tester,
            givenLogs,
            state: state,
            lang: lang,
            dark: dark,
            size: size,
            text: text,
            home: home,
            at: givenLogs.length == 9 ? DateTime(2026, 12, 12) : null,
          );
          expect(tester.takeException(), isNull);
          if (state == pro) {
            // 취향 카드를 채우면 '되고 싶은 나'의 줄이 모두 나온다.
            await container.read(tasteCardProvider.notifier).save(_fullCard);
            await settle(tester, 3);
            expect(tester.takeException(), isNull);
          }
          await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -4500));
          await settle(tester, 3);
          expect(tester.takeException(), isNull);
          await closeScreen(tester);
        }
      });

      testWidgets('$name: 취향 카드 다섯 단계와 공유 창이 넘치지 않는다', (tester) async {
        await open(
          tester,
          logs,
          lang: lang,
          dark: dark,
          size: size,
          text: text,
          home: const TasteSurveyScreen(),
        );
        for (var step = 0; step < 5; step++) {
          expect(tester.takeException(), isNull, reason: '${step + 1}단계');
          final question = [
            TasteText.wishQ,
            TasteText.whenQ,
            TasteText.looksQ,
            TasteText.notesQ,
            TasteText.brandsQ,
          ][step];
          expectPhraseBreaks(
            tester,
            find.byWidgetPredicate(
              (w) => w is RichText && plain(w.text.toPlainText()) == plain(question),
            ),
            question,
          );
          final search = find.byKey(const Key('taste_note_search'));
          if (search.evaluate().isNotEmpty) {
            final hint = find.descendant(of: search, matching: find.byType(RichText));
            for (final p in tester.renderObjectList<RenderParagraph>(hint)) {
              expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
              expect(p.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.size.width + 1));
            }
          }
          if (step == 4) break;
          await tester.tap(find.byKey(const Key('taste_next')));
          await settle(tester, 2);
        }
        await closeScreen(tester);

        await open(
          tester,
          logs,
          state: pro,
          lang: lang,
          dark: dark,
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
        await tester.tap(find.text('open'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
    }
  }
}
