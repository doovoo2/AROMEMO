import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/character_letters.dart';
import 'package:fragrance_diary/data/character_letters_text.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/scent_character.dart';
import 'package:fragrance_diary/data/taste_card.dart';
import 'package:fragrance_diary/features/character/report/day_strip.dart';
import 'package:fragrance_diary/features/character/report/letters/day_scene_card.dart';
import 'package:fragrance_diary/features/character/report/letters/letter_envelope_section.dart';
import 'package:fragrance_diary/features/character/report/letters/looks_scene_card.dart';
import 'package:fragrance_diary/features/character/report/letters/night_scene_card.dart';
import 'package:fragrance_diary/features/character/report/letters/tired_scene_card.dart';
import 'package:fragrance_diary/features/character/report/letters/two_scene_card.dart';
import 'package:fragrance_diary/features/character/report/letters/wish_scene_card.dart';
import 'package:fragrance_diary/features/character/scent_character_screen.dart';
import 'package:fragrance_diary/features/character/taste_survey_screen.dart';
import 'package:fragrance_diary/features/history/diary_open.dart';
import 'package:fragrance_diary/state/next_wish_provider.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/state/taste_card_providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/character_logs.dart';
import 'support/foldable.dart';
import 'support/letter_samples.dart';
import 'support/screen_boot.dart';

class _Logs extends LogsController {
  _Logs(this.logs);

  final List<SprayLog> logs;

  @override
  List<SprayLog> build() => logs.reversed.toList();
}

void main() {
  setUpAll(loadKoreanFont);

  const pro = ProState(active: true, productId: 'aromemo_pro_lifetime', source: ProSource.store);
  const free = ProState(source: ProSource.store);
  final now = DateTime(2027, 2, 3, 12);

  final december = [
    for (final (i, l) in logsFor(ScentCharacter.scarf, from: DateTime(2026, 12, 1)).indexed)
      SprayLog(
        id: 'dec-$i',
        perfumeId: l.perfumeId,
        sprayedAt: DateTime(2026, 12, 1 + i % 28, 9 + (i % 3) * 6),
        occasion: l.occasion,
        points: const {BodyPart.wristL: 1},
        tags: [if (i.isEven) '자신감' else '차분함', '카페'],
        avatar: const Avatar(lookId: 'w_vest_slacks'),
        memo: i < 2 ? '따뜻한 겨울 $i' : null,
      ),
  ];

  final january = [
    for (final (i, l) in logsFor(ScentCharacter.coat, from: DateTime(2027, 1, 1)).indexed)
      SprayLog(
        id: 'jan-$i',
        perfumeId: l.perfumeId,
        sprayedAt: DateTime(2027, 1, 1 + i % 28, 10 + (i % 3) * 5),
        occasion: l.occasion,
        points: const {BodyPart.wristL: 1},
        tags: [if (i.isEven) '설레임' else '행복함', '레스토랑'],
        avatar: const Avatar(lookId: 'w_cable_skirt'),
        memo: i == 0 ? '새해 첫 기록' : null,
      ),
  ];

  SampleLetters buildFull(report, card, lastWish) {
    final full = fullLetters(report.result.character);
    return SampleLetters(
      report,
      card,
      scenes: full.scenes,
      cardMonths: full.cardMonths,
      blankDays: full.blankDays,
      nextWishes: full.nextWishes,
      reply: lastWish == null ? full.reply : LastWishReply(lastWish, [dayLog(2)]),
    );
  }

  Future<ProviderContainer> openFull(
    WidgetTester tester, {
    ProState state = pro,
    AppLang lang = AppLang.ko,
    Size size = const Size(390, 900),
    double text = 1,
    bool dark = false,
    bool disableAnimations = false,
    List<SprayLog>? logs,
    int? number,
    TasteCard? card,
    LettersFactory? lettersOf,
  }) async {
    Widget home = ScentCharacterScreen(number: number, lettersOf: lettersOf ?? buildFull);
    if (dark) {
      home = Theme(data: AppTheme.dark(AppPreset.woody), child: home);
    }
    if (disableAnimations) {
      home = MediaQuery(
        data: MediaQueryData(
          size: size,
          disableAnimations: true,
          textScaler: TextScaler.linear(text),
        ),
        child: home,
      );
    }
    final container = await bootScreen(
      tester,
      home,
      lang: lang,
      size: size,
      text: text,
      pro: state,
      overrides: [
        logsProvider.overrideWith(() => _Logs(logs ?? december)),
        diaryClockProvider.overrideWithValue(() => now),
      ],
    );
    if (card != null && !card.isEmpty) {
      await container.read(tasteCardProvider.notifier).save(card);
      await settle(tester, 3);
    }
    return container;
  }

  Future<ProviderContainer> openScene(
    WidgetTester tester,
    Widget scene, {
    Size size = const Size(390, 900),
    bool disableAnimations = false,
  }) async {
    Widget body = Scaffold(
      body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: scene),
    );
    if (disableAnimations) {
      body = MediaQuery(
        data: MediaQueryData(size: size, disableAnimations: true),
        child: body,
      );
    }
    return bootScreen(tester, body, size: size);
  }

  group('장면마다 만지기 → 이야기 → 밑줄 친 말 → 일기 쪽지 → 일기 열기', () {
    testWidgets('1. 되고 싶은 나: 창을 닦으면 이야기가 열리고 밑줄 말을 누르면 맞는 날 쪽지가 열린다', (tester) async {
      final scene = sampleWish(['자신감', '차분함'], other: ('차분함', [dayLog(7, hour: 23)]));
      final container = await openScene(
        tester,
        WishSceneCard(scene: scene, fallbackAvatar: const Avatar(), cardMonths: 1),
      );
      expect(shownText(LetterText.fogWait), findsOneWidget);

      // 창 전체를 여러 줄 가로로 닦아 36%를 넘깁니다.
      final box = tester.getRect(find.byKey(const Key('scene_wish_window')));
      for (final frac in [0.18, 0.36, 0.54, 0.72, 0.86]) {
        await tester.dragFrom(
          Offset(box.left + 16, box.top + box.height * frac),
          Offset(box.width - 32, 0),
        );
        await tester.pump(const Duration(milliseconds: 60));
      }
      await settle(tester, 6);

      expect(find.byKey(const Key('scene_wish_body')), findsOneWidget);
      await tapPhrase(tester, const Key('scene_wish_body'), 0);
      await settle(tester, 4);
      expect(find.byKey(const Key('scene_wish_papers_0')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('scene_wish_papers_0')),
          matching: shownText('12월 2일'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('scene_wish_papers_0')),
          matching: shownText('12월 23일'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(Key('diary_paper_${scene.logs.first.id}')));
      await settle(tester, 2);
      expect(container.read(diaryOpenProvider)?.logId, scene.logs.first.id);

      // 두 번째 밑줄을 누르면 첫 번째 쪽지가 접히고 두 번째가 열린다.
      await tapPhrase(tester, const Key('scene_wish_body'), 1);
      await settle(tester, 4);
      expect(find.byKey(const Key('scene_wish_papers_0')), findsNothing);
      expect(find.byKey(const Key('scene_wish_papers_1')), findsOneWidget);
      expect(shownText('12월 7일'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('2. 하루의 하늘: 해를 밤까지 끌면 밤 이야기로 바뀌고 밑줄 말에서 일기를 연다', (tester) async {
      final scene = sampleDay();
      final container = await openScene(
        tester,
        DaySceneCard(scene: scene, fallbackAvatar: const Avatar(), cardMonths: 1),
      );
      expect(find.bySemanticsLabel(RegExp('아침의 나는 향부터 둘렀어요')), findsOneWidget);

      final sky = tester.getRect(find.byKey(const Key('scene_day_sky')));
      await tester.dragFrom(Offset(sky.left + 36, sky.center.dy), Offset(sky.width - 72, 0));
      await settle(tester, 5);

      expect(find.bySemanticsLabel(RegExp('밤의 나는 나에게 다정했어요')), findsOneWidget);
      await tapPhrase(tester, const Key('scene_day_body'), 0);
      await settle(tester, 4);
      expect(find.byKey(const Key('scene_day_papers_0')), findsOneWidget);
      final expectedId = scene.parts.last.logs.first.id;
      await tester.tap(find.byKey(Key('diary_paper_$expectedId')));
      await settle(tester, 2);
      expect(container.read(diaryOpenProvider)?.logId, expectedId);
      await closeScreen(tester);
    });

    testWidgets('2. 하루의 하늘: 시간에 맞는 해·달이 뜨고, 밤으로 가면 해가 지붕 뒤로 지고 달이 떠오른다', (tester) async {
      double shownOf(String name) {
        final art = find.byKey(ValueKey('assets/character/sky_$name.webp'), skipOffstage: false);
        return art.evaluate().isEmpty ? 0 : tester.widget<Image>(art).opacity!.value;
      }

      final scene = sampleDay();
      expect(scene.parts.first.time, DayTime.morning);
      expect(scene.parts.last.time, DayTime.night);
      await openScene(
        tester,
        DaySceneCard(scene: scene, fallbackAvatar: const Avatar(), cardMonths: 1),
      );
      for (final name in ['sun', 'dusk', 'moon']) {
        expect(File('assets/character/sky_$name.webp').existsSync(), isTrue);
      }
      expect(shownOf('sun'), 1);
      expect(shownOf('moon'), 0);

      final sky = tester.getRect(find.byKey(const Key('scene_day_sky')));
      Offset at(double f) => Offset(sky.left + 34 + (sky.width - 68) * f, sky.center.dy);
      final step = 1 / (scene.parts.length - 1);
      final finger = await tester.startGesture(at(0));
      await finger.moveTo(at(0.5));
      // 지붕이 가장 낮은 자리의 높이
      final roofs = sky.top + sky.height * 84 / 104;
      Rect orb() => tester.getRect(find.byKey(const ValueKey('assets/character/sky_moon.webp')));
      await finger.moveTo(at(1 - step));
      await tester.pump();
      expect(shownOf('dusk'), 1);
      final high = orb();
      expect(high.bottom, lessThan(roofs));
      await finger.moveTo(at(1 - step * 0.7));
      await tester.pump();
      expect([shownOf('dusk'), shownOf('moon')], [1, 0], reason: '해와 달이 겹쳐 보이지 않는다');
      expect(orb().top, greaterThan(high.top + 15), reason: '해가 진다');
      await finger.moveTo(at(1 - step / 2));
      await tester.pump();
      expect(orb().top, greaterThanOrEqualTo(roofs), reason: '바뀌는 순간은 지붕 뒤에 숨는다');
      await finger.moveTo(at(1 - step * 0.3));
      await tester.pump();
      expect([shownOf('dusk'), shownOf('moon')], [0, 1]);
      expect(orb().top, inExclusiveRange(high.top + 15, roofs), reason: '달이 떠오른다');
      await finger.moveTo(at(1));
      await tester.pump();
      expect(shownOf('moon'), 1);
      expect(shownOf('sun'), 0);
      expect(orb().bottom, lessThan(roofs + 1));
      await finger.up();
      await settle(tester, 4);
      expect(shownOf('moon'), 1);
      await closeScreen(tester);
    });

    testWidgets('2. 하루의 하늘: 손가락을 댄 채 화면이 닫혀도 오류가 없다', (tester) async {
      await openScene(
        tester,
        DaySceneCard(scene: sampleDay(), fallbackAvatar: const Avatar(), cardMonths: 1),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('scene_day_sky'))),
      );
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpWidget(const SizedBox());
      await finger.up();
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });

    testWidgets('3. 사진 줄: 사진을 누르면 뒤집히고 밑줄 말에서 일기 쪽지를 연다', (tester) async {
      final scene = sampleLooks().first();
      final container = await openScene(
        tester,
        LooksSceneCard(scene: scene, fallbackAvatar: const Avatar(), cardMonths: 1),
      );
      await tester.tap(find.byKey(const Key('looks_photo_0')));
      await settle(tester, 5);
      final (backTitle, backDates) = LetterText.photoBack(scene.photos.first);
      expect(
        find.descendant(of: find.byKey(const Key('looks_photo_0')), matching: shownText(backTitle)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const Key('looks_photo_0')), matching: shownText(backDates)),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byKey(const Key('scene_looks_body')));
      await tapPhrase(tester, const Key('scene_looks_body'), 0);
      await settle(tester, 4);
      final firstId = scene.photos[2].logs.first.id; // said == true 사진이 첫 밑줄
      await tester.ensureVisible(find.byKey(Key('diary_paper_$firstId')));
      await tester.tap(find.byKey(Key('diary_paper_$firstId')));
      await settle(tester, 2);
      expect(container.read(diaryOpenProvider)?.logId, firstId);
      await closeScreen(tester);
    });

    testWidgets('4. 두 모습: 손잡이를 밀고 밑줄 말에서 사람들 곁·혼자인 날 쪽지를 연다', (tester) async {
      final scene = sampleTwo(TwoBasis.group, savedForMe: true, said: [trFamily('시트러스')]);
      final container = await openScene(
        tester,
        TwoSceneCard(scene: scene, fallbackAvatar: const Avatar(), cardMonths: 1),
      );
      final rect = tester.getRect(find.byKey(const Key('scene_two_slider')));
      await tester.dragFrom(rect.center, const Offset(110, 0));
      await settle(tester, 4);

      await tapPhrase(tester, const Key('scene_two_body'), 0);
      await settle(tester, 4);
      expect(shownText('12월 3일'), findsOneWidget);
      await tester.tap(find.byKey(Key('diary_paper_${scene.people.logs.first.id}')));
      await settle(tester, 2);
      expect(container.read(diaryOpenProvider)?.logId, scene.people.logs.first.id);
      await closeScreen(tester);
    });

    testWidgets('5. 창밖의 눈은 벽에 비치는 그날 정말 눈이 왔을 때만 내린다', (tester) async {
      Finder snow() => find.byWidgetPredicate(
        (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_WindowSnowPainter',
      );
      for (final (weather, found) in const [('snow', findsOneWidget), ('clear', findsNothing)]) {
        final night = sampleNight();
        await openScene(
          tester,
          NightSceneCard(
            scene: NightScene(
              perfume: night.perfume,
              logs: night.logs,
              stage: night.stage,
              atNight: true,
              line: dayLog(6, hour: 23, memo: '모닥불', weather: weather),
            ),
            fallbackAvatar: const Avatar(),
          ),
        );
        expect(snow(), found, reason: weather);
        await closeScreen(tester);
      }
    });

    testWidgets('5. 스탠드: 불을 켜면 벽 글귀와 이야기가 나타나고 밑줄 말로 일기를 연다', (tester) async {
      final scene = sampleNight();
      final container = await openScene(
        tester,
        NightSceneCard(scene: scene, fallbackAvatar: const Avatar(), cardMonths: 1),
      );
      expect(shownText(LetterText.lampWait), findsOneWidget);

      await tester.tap(find.byKey(const Key('scene_night_lamp')));
      await settle(tester, 6);
      expect(shownText('모닥불'), findsOneWidget);
      expect(find.byKey(const Key('scene_night_body')), findsOneWidget);

      await tapPhrase(tester, const Key('scene_night_body'), 0);
      await settle(tester, 4);
      await tester.tap(find.byKey(Key('diary_paper_${scene.logs.first.id}')));
      await settle(tester, 2);
      expect(container.read(diaryOpenProvider)?.logId, scene.logs.first.id);
      await closeScreen(tester);
    });

    testWidgets('6. 지친 날: 짧게 누르면 식고, 1.5초 꾹 누르면 따뜻해지며 이야기가 열린다', (tester) async {
      final scene = sampleTired();
      final container = await openScene(
        tester,
        TiredSceneCard(scene: scene, fallbackAvatar: const Avatar()),
      );
      expect(shownText(LetterText.warmWait), findsOneWidget);

      // 짧게 눌렀다 떼면 아직 열리지 않는다.
      final center = tester.getCenter(find.byKey(const Key('scene_tired_hold')));
      final shortG = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 700));
      await shortG.up();
      await settle(tester, 6);
      expect(shownText(LetterText.warmWait), findsOneWidget);

      // 길게 꾹 누르기(롱프레스 시작 500ms + 채우기 1500ms)
      final holdG = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 1600));
      await holdG.up();
      await settle(tester, 5);

      expect(find.byKey(const Key('scene_tired_body')), findsOneWidget);
      await tapPhrase(tester, const Key('scene_tired_body'), 1);
      await settle(tester, 4);
      expect(shownText('12월 18일'), findsOneWidget);
      await tester.tap(find.byKey(Key('diary_paper_${scene.after!.id}')));
      await settle(tester, 2);
      expect(container.read(diaryOpenProvider)?.logId, scene.after!.id);
      await closeScreen(tester);
    });

    testWidgets('7. 편지: 봉투를 누르면 편지지가 펼쳐지고 다시 누르면 접힌다', (tester) async {
      final letters = fullLetters();
      await openScene(tester, LetterEnvelopeSection(letters: letters));
      expect(find.byKey(const Key('letter_sheet')), findsNothing);

      await tester.tap(find.byKey(const Key('letter_envelope')));
      await settle(tester, 8);
      expect(find.byKey(const Key('letter_sheet')), findsOneWidget);
      expect(shownText(letters.report.result.character.name), findsOneWidget);

      await tester.tap(find.byKey(const Key('letter_envelope')));
      await settle(tester, 6);
      expect(find.byKey(const Key('letter_sheet')), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('일기 쪽지가 12장보다 많으면 12장 먼저 보여 주고 끝 단추로 나머지를 넘긴다', (tester) async {
      final many = [for (var d = 1; d <= 16; d++) dayLog(d)];
      await openScene(tester, ReportDayStrip(logs: many));
      expect(find.byKey(Key('diary_paper_${many[11].id}')), findsOneWidget);
      expect(find.byKey(Key('diary_paper_${many[12].id}')), findsNothing);
      expect(find.byKey(const Key('day_strip_more')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('day_strip_more')));
      await tester.tap(find.byKey(const Key('day_strip_more')));
      await settle(tester, 3);
      expect(find.byKey(Key('diary_paper_${many[15].id}')), findsOneWidget);
      expect(find.byKey(const Key('day_strip_more')), findsNothing);
      await closeScreen(tester);
    });
  });

  group('무료·PRO 분리, 다음 달 쪽지, 예외 상태', () {
    testWidgets('무료 화면은 첫 장면 하나만 끝까지 보여 주고 PRO 내용은 위젯·낭독기 어디에도 없다', (tester) async {
      await openFull(
        tester,
        state: free,
        size: const Size(390, 3200),
        card: const TasteCard(wish: ['자신감', '차분함']),
      );

      // 첫 장면(WishScene)은 무료에서도 끝까지 동작한다.
      expect(find.byKey(const Key('scene_wish')), findsOneWidget);
      expect(find.byKey(const Key('letters_locked_postcards')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(LetterText.lockedTitle(4))), findsOneWidget);
      expect(find.byKey(const Key('character_locked')), findsOneWidget);

      // PRO 장면과 위젯은 트리에 전혀 없어야 한다.
      for (final key in const [
        Key('scene_day'),
        Key('scene_looks'),
        Key('scene_two'),
        Key('scene_night'),
        Key('scene_tired'),
        Key('character_letter'),
        Key('character_next_wish'),
        Key('character_more'),
        Key('letter_last_reply'),
        Key('character_calendar'),
        Key('character_lines'),
        Key('character_bottle'),
      ]) {
        expect(find.byKey(key), findsNothing, reason: '$key');
      }

      // 실제 PRO 데이터 문자열이 위젯 트리에도 낭독기에도 없다.
      for (final secret in [
        '모닥불',
        'By the Fireplace',
        '바이 더 파이어플레이스',
        '그날도 참 애썼어요',
        '걸어 다니는 목도리 드림',
        '따뜻한 겨울 0',
      ]) {
        expect(shownText(secret), findsNothing, reason: secret);
        expect(find.bySemanticsLabel(RegExp(secret)), findsNothing, reason: secret);
      }
      await closeScreen(tester);
    });

    testWidgets('무료에서 잠긴 엽서를 누르면 PRO 안내가 열린다', (tester) async {
      await openFull(
        tester,
        state: free,
        size: const Size(390, 3200),
        card: const TasteCard(wish: ['자신감', '차분함']),
      );
      final cards = find.byKey(const Key('letters_locked_postcards'));
      expect(
        tester.getSemantics(cards),
        isSemantics(isButton: true, hasTapAction: true),
        reason: '화면 낭독기에도 누를 수 있다고 알린다',
      );
      await tester.ensureVisible(cards);
      await tester.tapAt(tester.getTopLeft(cards) + Offset(tester.getSize(cards).width / 2, 90));
      await settle(tester, 4);
      expect(find.byKey(const Key('paywall_benefit_character')), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('다음 달 쪽지를 고르면 선반의 병에 들어가고 다시 열어도 그대로 있으며, 지난 캐릭터에서는 바꿀 수 없다', (tester) async {
      final both = [...december, ...january];
      final container = await openFull(
        tester,
        state: pro,
        logs: both,
        size: const Size(390, 5600),
        card: const TasteCard(wish: ['자신감']),
      );

      await tester.ensureVisible(find.byKey(const Key('next_wish_힐링')));
      await tester.tap(find.byKey(const Key('next_wish_힐링')));
      await settle(tester, 5);
      expect(container.read(nextWishProvider)[2], '힐링');
      expect(find.bySemanticsLabel(RegExp('푹 쉬는 나')), findsWidgets);

      // 화면을 새로 열어도 고른 쪽지가 병에 그대로 들어 있다.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.woody),
            home: ScentCharacterScreen(lettersOf: buildFull),
          ),
        ),
      );
      await settle(tester, 5);
      expect(shownText('푹 쉬는 나'), findsWidgets);

      // 지난 캐릭터(1번)에서는 고르기 단추가 나오지 않는다.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.woody),
            home: ScentCharacterScreen(number: 1, lettersOf: buildFull),
          ),
        ),
      );
      await settle(tester, 5);
      expect(find.byKey(const Key('next_wish_힐링')), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('취향 카드가 없으면 카드 만들기 권유가 나오고, 장면이 하나뿐이거나 없어도 정상 동작한다', (tester) async {
      // 카드 없음
      await openFull(
        tester,
        state: free,
        size: const Size(390, 2600),
        lettersOf: (r, c, _) => SampleLetters(r, c, scenes: [sampleDay()]),
      );
      expect(find.byKey(const Key('letters_invite_card')), findsOneWidget);
      expect(find.byKey(const Key('scene_day')), findsOneWidget);
      // 장면이 하나뿐이므로 잠긴 엽서 묶음은 나오지 않는다.
      expect(find.byKey(const Key('letters_locked_postcards')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('letters_make_card')));
      await tester.tap(find.byKey(const Key('letters_make_card')));
      await settle(tester, 4);
      expect(find.byType(TasteSurveyScreen), findsOneWidget);
      await closeScreen(tester);

      // 장면 없음(PRO, 카드 있음)
      await openFull(
        tester,
        state: pro,
        size: const Size(390, 2400),
        card: const TasteCard(wish: ['자신감']),
        lettersOf: (r, c, _) => SampleLetters(r, c, scenes: const []),
      );
      expect(find.byKey(const Key('letters_edit_card')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });
  });

  group('동작 줄이기 · 화면 낭독기 · 세로 스크롤', () {
    testWidgets('동작 줄이기에서는 처음부터 닦인 창·켜진 불·따뜻한 날·펼친 편지로 보인다', (tester) async {
      await openFull(
        tester,
        state: pro,
        size: const Size(390, 7200),
        disableAnimations: true,
        card: const TasteCard(wish: ['자신감', '차분함']),
      );
      expect(find.byKey(const Key('scene_wish_body')), findsOneWidget);
      expect(find.byKey(const Key('scene_night_body')), findsOneWidget);
      expect(find.byKey(const Key('scene_tired_body')), findsOneWidget);
      expect(find.byKey(const Key('letter_sheet')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });

    testWidgets('화면 낭독기 동작만으로 창·스탠드·온기를 완료하고 하늘·두 모습을 넘길 수 있다', (tester) async {
      final semantics = tester.ensureSemantics();

      // 창·스탠드·온기: SemanticsAction.tap으로 완료
      await openScene(
        tester,
        Column(
          children: [
            WishSceneCard(scene: sampleWish(['자신감']), fallbackAvatar: const Avatar()),
            const SizedBox(height: 20),
            NightSceneCard(scene: sampleNight(), fallbackAvatar: const Avatar()),
            const SizedBox(height: 20),
            TiredSceneCard(scene: sampleTired(), fallbackAvatar: const Avatar()),
          ],
        ),
        size: const Size(390, 2600),
      );
      for (final (key, bodyKey) in const [
        (Key('scene_wish_window'), Key('scene_wish_body')),
        (Key('scene_night_lamp'), Key('scene_night_body')),
        (Key('scene_tired_hold'), Key('scene_tired_body')),
      ]) {
        final node = tester.getSemantics(find.byKey(key));
        tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
          node.id,
          SemanticsAction.tap,
        );
        await settle(tester, 5);
        expect(find.byKey(bodyKey), findsOneWidget, reason: '$key');
      }
      await closeScreen(tester);

      // 하루의 하늘·두 모습: increase / decrease
      await openScene(
        tester,
        Column(
          children: [
            DaySceneCard(scene: sampleDay(), fallbackAvatar: const Avatar()),
            const SizedBox(height: 20),
            TwoSceneCard(scene: sampleTwo(TwoBasis.group), fallbackAvatar: const Avatar()),
          ],
        ),
        size: const Size(390, 2000),
      );
      final dayNode = tester.getSemantics(find.byKey(const Key('scene_day_slider')));
      expect(dayNode.value, '아침');
      tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
        dayNode.id,
        SemanticsAction.increase,
      );
      await settle(tester, 4);
      expect(tester.getSemantics(find.byKey(const Key('scene_day_slider'))).value, '낮');

      await settle(tester, 16); // 처음 보일 때의 시늉 움직임이 끝날 때까지 기다립니다.
      final twoNode = tester.getSemantics(find.byKey(const Key('scene_two_slider')));
      expect(twoNode.value, '${LetterText.twoPeople}, ${LetterText.twoMe}');
      expect(twoNode.increasedValue, LetterText.twoPeople);
      tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
        twoNode.id,
        SemanticsAction.increase,
      );
      await settle(tester, 4);
      expect(
        tester.getSemantics(find.byKey(const Key('scene_two_slider'))).value,
        LetterText.twoPeople,
      );
      semantics.dispose();
      await closeScreen(tester);
    });

    testWidgets('창·하늘·두 모습·지친 날 위에서 세로로 끌어도 페이지 스크롤이 막히지 않는다', (tester) async {
      await openFull(
        tester,
        state: pro,
        size: const Size(390, 844),
        card: const TasteCard(wish: ['자신감', '차분함']),
      );
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
      for (final key in const [
        Key('scene_wish_window'),
        Key('scene_day_sky'),
        Key('scene_two_slider'),
        Key('scene_tired_hold'),
      ]) {
        await tester.ensureVisible(find.byKey(key));
        await settle(tester, 2);
        final before = scroll.position.pixels;
        await tester.drag(find.byKey(key), const Offset(0, -180));
        await settle(tester, 2);
        expect(scroll.position.pixels, greaterThan(before + 40), reason: '$key');
      }
      await closeScreen(tester);
    });
  });

  group('크기·폴더블·글자 크기·세 언어·밝은/어두운 모드', () {
    for (final (lang, size, text, dark) in const [
      (AppLang.ko, Size(320, 568), 1.0, false),
      (AppLang.ko, Size(320, 568), 2.0, true),
      (AppLang.en, Size(360, 780), 1.3, false),
      (AppLang.en, Size(390, 844), 2.0, true),
      (AppLang.ja, Size(320, 568), 1.3, false),
      (AppLang.ja, Size(430, 932), 2.0, true),
      (AppLang.ko, Size(840, 1180), 1.3, false),
    ]) {
      testWidgets(
        '${lang.name} ${dark ? 'dark' : 'light'} ${size.width.toInt()}x${size.height.toInt()} x$text 넘침 없음',
        (tester) async {
          await openFull(
            tester,
            state: pro,
            lang: lang,
            size: size,
            text: text,
            dark: dark,
            disableAnimations: true,
            card: const TasteCard(wish: ['자신감', '차분함']),
          );
          expect(tester.takeException(), isNull);
          final scroll = find.byType(SingleChildScrollView).first;
          for (var i = 0; i < 6; i++) {
            await tester.drag(scroll, const Offset(0, -900));
            await settle(tester, 2);
            expect(tester.takeException(), isNull);
          }
          // 영어·일본어 화면의 새 편지 마당에 한글이 섞이지 않는다(사용자가 직접 적은 샘플 메모 제외).
          if (lang != AppLang.ko) {
            final hangul = RegExp(r'[가-힣]');
            final yard = find.byKey(const Key('character_letters_yard'));
            final texts = find.descendant(of: yard, matching: find.byType(RichText));
            for (final w in tester.widgetList<RichText>(texts)) {
              final s = plain(w.text.toPlainText());
              if (s == '모닥불') continue;
              expect(hangul.hasMatch(s), isFalse, reason: '${lang.name}: $s');
            }
          }
          await closeScreen(tester);
        },
      );
    }

    for (final (label, screen) in [
      ('폴드 펼침', fold8Inner),
      ('플립 커버', flip8Cover),
      ('Duo 바깥', duoOuter),
      ('Duo 안쪽', duoInnerWide),
    ]) {
      testWidgets('폴더블 $label에서도 편지 마당이 넘치지 않는다', (tester) async {
        await openFull(
          tester,
          state: pro,
          size: screen.size,
          disableAnimations: true,
          card: const TasteCard(wish: ['자신감', '차분함']),
        );
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -2400));
        await settle(tester, 3);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      });
    }
  });
}
