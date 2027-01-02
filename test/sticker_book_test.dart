import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/character/scent_character_screen.dart';
import 'package:fragrance_diary/features/history/diary_open.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/features/stickers/sticker_book_screen.dart';
import 'package:fragrance_diary/features/stickers/sticker_earned_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/cut_sticker.dart';
import 'package:fragrance_diary/widgets/my_photo.dart';
import 'package:fragrance_diary/widgets/scent_share_sheet.dart';
import 'package:fragrance_diary/widgets/title_plate.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart'
    show ImagePickerOptions, ImagePickerPlatform, ImageSource, XFile;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/character_logs.dart';
import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

/// 스티커북 화면·저장·백업·알림과, 아바타 대신 쓰는 내 사진.
class _Logs extends LogsController {
  _Logs(this.logs);

  final List<SprayLog> logs;

  @override
  List<SprayLog> build() => logs.reversed.toList();

  void put(List<SprayLog> logs) => state = logs.reversed.toList();
}

class _Pro extends Notifier<ProState> {
  @override
  ProState build() => free;

  void start() => state = paid;
}

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 27, 11));
}

class _Picker extends ImagePickerPlatform {
  _Picker(this.bytes);

  Uint8List? bytes;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => bytes == null ? null : XFile.fromData(bytes!);
}

/// 1×1 PNG.
const _photo =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

void main() {
  setUpAll(loadKoreanFont);

  final now = DateTime(2026, 12, 27, 12);
  // 카페에서 30일: 첫 장·일곱 페이지·보름·카페 등.
  final month = [
    for (final l in everyDay(from: DateTime(2026, 11, 20), count: 30, tags: const ['카페', '차분함'])) l,
  ];

  Future<ProviderContainer> open(
    WidgetTester tester,
    Widget home, {
    List<SprayLog>? logs,
    ProState state = free,
    AppLang lang = AppLang.ko,
    Size size = const Size(390, 1700),
    double text = 1,
    FakeBilling? billing,
    DateTime? at,
    List<Override> extraOverrides = const [],
  }) => bootScreen(
    tester,
    home,
    lang: lang,
    size: size,
    text: text,
    pro: state,
    billing: billing,
    overrides: [
      logsProvider.overrideWith(() => _Logs(logs ?? month)),
      diaryClockProvider.overrideWithValue(() => at ?? now),
      weatherProvider.overrideWith(_StaticWeather.new),
      ...extraOverrides,
    ],
  );

  Finder plate(StickerTitle title, {TitlePlateLock? lock}) => find.byWidgetPredicate(
    (w) => w is TitlePlate && w.title == title && (lock == null || w.lock == lock),
  );

  testWidgets('받은 스티커는 기록을 지우거나 PRO가 끝나도 남고, 받은 날은 바뀌지 않는다', (tester) async {
    final container = await open(tester, const SizedBox());
    final got = container.read(stickerBookProvider);
    expect(got.keys, containsAll([Sticker.firstPage, Sticker.sevenPages, Sticker.windowSeat]));
    expect(got.values.toSet(), {20261227});
    (container.read(logsProvider.notifier) as _Logs).put(const []);
    expect(container.read(stickerBookProvider), got);
    expect(container.read(stickerProgressProvider)[Sticker.firstPage]!.have, 0);

    final prefs = container.read(sharedPreferencesProvider);
    ProviderContainer again({required ProState pro, required DateTime at}) {
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          proOverride(pro),
          diaryClockProvider.overrideWithValue(() => at),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    final later = again(pro: paid, at: DateTime(2027, 3, 1, 9)).read(stickerBookProvider);
    expect(later, {...got, Sticker.clubEntry: 20270301});
    expect(again(pro: free, at: DateTime(2028)).read(stickerBookProvider), later);
    await closeScreen(tester);
  });

  testWidgets('옛 목표로 받은 스티커와 타이틀은 기준이 올라도 남는다', (tester) async {
    final container = await open(tester, const SizedBox(), logs: month.take(1).toList());
    final prefs = container.read(sharedPreferencesProvider);
    await prefs.setString(
      StickerBookController.storageKey,
      '{"firstPage":20261120,"photoProof":20261120,"dreamCode":20261120}',
    );
    await prefs.setString(StickerTitleController.storageKey, 'diaryRookie');
    container.invalidate(stickerBookProvider);
    container.invalidate(chosenStickerTitleProvider);
    expect(container.read(stickerProgressProvider)[Sticker.dreamCode], (have: 1, goal: 7));
    expect(container.read(stickerBookProvider)[Sticker.dreamCode], 20261120);
    expect(container.read(stickerBookProvider)[Sticker.photoProof], 20261120);
    expect(container.read(stickerTitleProvider), StickerTitle.diaryRookie);
    await closeScreen(tester);
  });

  testWidgets('옛 기준으로 받은 타이틀은 묶음·타이틀 화면에서도 받은 것으로 보인다', (tester) async {
    final container = await open(tester, const StickerTitleScreen(), logs: const []);
    await container
        .read(sharedPreferencesProvider)
        .setString(
          StickerBookController.storageKey,
          '{"firstPage":20261120,"photoProof":20261120,"dreamCode":20261120}',
        );
    container.invalidate(stickerBookProvider);
    await settle(tester);
    expect(find.byKey(const Key('title_diaryRookie')), findsOneWidget);
    expect(plate(StickerTitle.diaryRookie, lock: TitlePlateLock.unlocked), findsWidgets);
    expect(plate(StickerTitle.diaryKeeper, lock: TitlePlateLock.next), findsOneWidget);
    await tester.tap(find.byKey(const Key('title_diaryKeeper')));
    await settle(tester);
    expect(shownText('${StickerTitle.diaryKeeper.need - 3}장 더 모으면 받아요'), findsOneWidget);
    expect(find.textContaining('25개 중 1개'), findsOneWidget);
    Navigator.of(tester.element(find.byType(StickerTitleScreen)))
        .push(StickerBookScreen.route(initialGroup: StickerGroup.diary));
    await settle(tester);
    expect(find.bySemanticsLabel(RegExp('받은 타이틀')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('sheet_title_diaryRookie')),
        matching: plate(StickerTitle.diaryRookie, lock: TitlePlateLock.unlocked),
      ),
      findsOneWidget,
    );
    await closeScreen(tester);
  });

  testWidgets('저장된 값이 깨져도 기록에서 다시 센다', (tester) async {
    final container = await open(tester, const SizedBox());
    final got = container.read(stickerBookProvider).keys.toSet();
    final prefs = container.read(sharedPreferencesProvider);
    for (final broken in ['{', '[]', '7', '{"firstPage":"x","unknown":1}']) {
      await prefs.setString(StickerBookController.storageKey, broken);
      container.invalidate(stickerBookProvider);
      expect(container.read(stickerBookProvider).keys.toSet(), got, reason: broken);
    }
    await prefs.setString(StickerTitleController.storageKey, 'nope');
    container.invalidate(chosenStickerTitleProvider);
    expect(container.read(stickerTitleProvider), isNull);
    await closeScreen(tester);
  });

  testWidgets('홈에서 스티커북을 열고, 묶음을 보고 나오면 새 표시가 사라진다', (tester) async {
    final container = await open(tester, const HomeScreen(), size: const Size(390, 900));
    final count = container.read(stickerBookProvider).length;
    expect(shownText('스티커 $count장'), findsOneWidget);
    expect(find.byType(FreshDot), findsOneWidget);
    await tester.tap(find.byKey(const Key('home_stickers')));
    await settle(tester);
    expect(find.byType(StickerBookScreen), findsOneWidget);
    // 첫 탭(일기장)은 보자마자 읽음 처리되고, 아직 보지 않은 다른 묶음의 새 표시는 남는다.
    expect(
      container.read(freshStickersProvider).any((s) => s.group == StickerGroup.diary),
      isFalse,
    );
    expect(container.read(freshStickersProvider), isNotEmpty);
    await tester.tap(find.byKey(const Key('sticker_group_places')));
    await settle(tester);
    expect(
      container.read(freshStickersProvider).any((s) => s.group == StickerGroup.places),
      isFalse,
    );
    await tester.goBack();
    expect(container.read(freshStickersProvider), isEmpty);
    expect(find.byType(FreshDot), findsNothing);
    await closeScreen(tester);
  });

  testWidgets('첫 화면: 표지 스티커·책갈피 8개·숨은 스티커 이름은 어디에도 없다', (tester) async {
    await open(
      tester,
      const StickerBookScreen(),
      extraOverrides: [
        stickerDaysProvider.overrideWithValue({
          Sticker.firstPage: [month.first],
          Sticker.sevenPages: [month[1]],
          Sticker.windowSeat: [month[2]],
        }),
      ],
    );
    expect(find.byKey(const Key('cover_sticker_firstPage')), findsOneWidget);
    expect(find.byKey(const Key('cover_sticker_windowSeat')), findsOneWidget);
    for (final g in StickerGroup.values) {
      expect(find.byKey(Key('sticker_group_${g.name}')), findsOneWidget);
    }
    await tester.ensureVisible(find.byKey(const Key('sticker_group_hidden')));
    await tester.tap(find.byKey(const Key('sticker_group_hidden')));
    await settle(tester);
    final handle = tester.ensureSemantics();
    for (final s in StickerGroup.hidden.stickers.where((s) => s != Sticker.firstSnow)) {
      expect(shownText(s.how()), findsNothing, reason: s.name);
      expect(find.bySemanticsLabel(RegExp(RegExp.escape(s.label))), findsNothing, reason: s.name);
    }
    await tester.tap(find.byKey(const Key('sticker_yearOfScent')));
    await settle(tester);
    expect(shownText('아직 비밀이에요'), findsOneWidget);
    expect(shownText(Sticker.yearOfScent.label), findsNothing);
    handle.dispose();
    await closeScreen(tester);
  });

  testWidgets('스티커를 누르면 받은 날·손글씨·붙인 날 쪽지·떼기와, 아직이면 얼마나 왔는지 보인다', (tester) async {
    final day1 = SprayLog(
      id: month.last.id,
      perfumeId: month.last.perfumeId,
      sprayedAt: month.last.sprayedAt,
      occasion: month.last.occasion,
      points: month.last.points,
      memo: '목도리에 남은 향이 더 좋다',
    );
    final day2 = SprayLog(
      id: month[month.length - 3].id,
      perfumeId: month[month.length - 3].perfumeId,
      sprayedAt: month[month.length - 3].sprayedAt,
      occasion: month[month.length - 3].occasion,
      points: month[month.length - 3].points,
      memo: '창가 자리에서 한참 있었다',
    );
    await open(
      tester,
      const StickerBookScreen(initialGroup: StickerGroup.diary),
      extraOverrides: [
        stickerDaysProvider.overrideWithValue({
          Sticker.sevenPages: [day1, day2],
        }),
      ],
    );
    await tester.tap(find.byKey(const Key('sticker_sevenPages')));
    await settle(tester);
    expect(shownText('2026년 12월 27일에 받았어요'), findsOneWidget);
    expect(find.bySemanticsLabel(Sticker.sevenPages.line.replaceAll('\n', ' ')), findsOneWidget);
    expect(shownText('이 스티커를 붙인 날'), findsOneWidget);
    expect(find.byKey(Key('sticker_day_${day1.id}')), findsOneWidget);
    expect(find.byKey(const Key('sticker_stick_on_diary')), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    await tester.tap(find.byKey(const Key('sticker_hundredth')));
    await settle(tester);
    expect(shownText('30 / 100'), findsOneWidget);
    // 글이 짧아도 창은 화면 폭을 다 쓴다(12-27 갤럭시에서 좁게 떴다).
    final screen = tester.getSize(find.byType(StickerBookScreen)).width;
    final sheet = find.descendant(of: find.byType(BottomSheet), matching: find.byType(Material));
    expect(tester.getSize(sheet.first).width, screen);
    await closeScreen(tester);
  });

  testWidgets('한 줄을 적은 날이 없으면 붙인 날 카드를 낮춰 아래가 비지 않게 한다', (tester) async {
    for (final text in [1.0, 2.0]) {
      final heights = <double>[];
      for (final memo in [null, '목도리에 남은 향이 더 좋다. 내일도 이 향으로 나가야지']) {
        final log = SprayLog(
          id: month.last.id,
          perfumeId: month.last.perfumeId,
          sprayedAt: month.last.sprayedAt,
          occasion: month.last.occasion,
          points: month.last.points,
          memo: memo,
        );
        await open(
          tester,
          opener((context) => showStickerSheet(context, Sticker.sevenPages)),
          text: text,
          extraOverrides: [
            stickerDaysProvider.overrideWithValue({
              Sticker.sevenPages: [log],
            }),
          ],
        );
        await tester.tap(find.text('open'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        final card = find.byKey(Key('sticker_day_${log.id}'));
        final last = find.descendant(of: card, matching: find.byType(RichText)).last;
        final gap = tester.getRect(card).bottom - tester.getRect(last).bottom;
        expect(gap, inInclusiveRange(4, 8 + (memo == null ? 14 : 24) * text));
        heights.add(tester.getSize(card).height);
        await closeScreen(tester);
      }
      expect(heights.first, lessThan(heights.last - 20));
    }
  });

  testWidgets('쪽지에서 붙인 날을 누르면 그 일기로 가고, onRemove가 있으면 떼기 단추가 나온다', (tester) async {
    final day1 = SprayLog(
      id: month.last.id,
      perfumeId: month.last.perfumeId,
      sprayedAt: month.last.sprayedAt,
      occasion: month.last.occasion,
      points: month.last.points,
      memo: '비가 와서 더 좋았던 날',
      photoBase64: _photo,
    );
    final day2 = SprayLog(
      id: month[month.length - 2].id,
      perfumeId: month[month.length - 2].perfumeId,
      sprayedAt: month[month.length - 2].sprayedAt,
      occasion: month[month.length - 2].occasion,
      points: month[month.length - 2].points,
      memo: '혼자 있고 싶었던 날',
    );
    var removed = false;
    final container = await open(
      tester,
      opener(
        (context) => showStickerSheet(
          context,
          Sticker.sevenPages,
          currentLogId: day1.id,
          onRemove: () => removed = true,
        ),
      ),
      size: const Size(390, 844),
      extraOverrides: [
        stickerDaysProvider.overrideWithValue({
          Sticker.sevenPages: [day1, day2],
        }),
      ],
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(shownText('지금 이 일기'), findsOneWidget);
    expect(find.byKey(const Key('sticker_remove_from_log')), findsOneWidget);
    expect(find.byKey(const Key('sticker_stick_on_diary')), findsNothing);
    await tester.tap(find.byKey(Key('sticker_day_${day2.id}')));
    await settle(tester);
    expect(container.read(diaryOpenProvider)?.logId, day2.id);

    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('sticker_remove_from_log')));
    await settle(tester);
    expect(removed, isTrue);
    await closeScreen(tester);
  });

  testWidgets('타이틀을 고르면 거울에 대 보고 적용·숨기기가 되고, 기록·캐릭터에도 반영된다', (tester) async {
    final richLogs = [
      ...month,
      ...everyDay(from: DateTime(2026, 10, 1), count: 10, tags: const ['집', '회사', '공원']),
    ];
    final container = await open(tester, const StickerTitleScreen(), logs: richLogs);
    final titles = StickerTitle.earnedBy(container.read(stickerBookProvider));
    expect(titles.length, greaterThan(1));
    final pick = titles.firstWhere((t) => t != container.read(stickerTitleProvider));
    await tester.tap(find.byKey(Key('title_${pick.name}')));
    await settle(tester);
    // 눌러서 거울에 대 본 뒤 '이 타이틀 쓰기'를 누르면 적용된다.
    expect(find.byKey(const Key('title_apply')), findsOneWidget);
    await tester.tap(find.byKey(const Key('title_apply')));
    await settle(tester);
    expect(container.read(stickerTitleProvider), pick);
    expect(plate(pick), findsNWidgets(2)); // 거울 무대와 고르는 칸
    // 다음 타이틀 뒤는 '???'로 가려진다.
    expect(shownText(StickerTitle.legend.label), findsNothing);
    expect(plate(StickerTitle.legend, lock: TitlePlateLock.far), findsOneWidget);
    await tester.tap(find.byKey(const Key('title_none')));
    await settle(tester);
    expect(container.read(stickerTitleProvider), isNull);
    expect(find.byKey(const Key('title_none')), findsNothing);
    await closeScreen(tester);

    // 기록 탭 머리줄과 향기 캐릭터 결과 화면: 타이틀이 있으면 보이고, 숨기면 사라진다.
    for (final screen in [const HistoryScreen(), const ScentCharacterScreen()]) {
      final key = screen is HistoryScreen
          ? const Key('history_title_plate')
          : const Key('character_title_plate');
      final c = await open(tester, screen, logs: richLogs, size: const Size(390, 900));
      expect(c.read(stickerTitleProvider), isNotNull);
      expect(find.byKey(key), findsOneWidget);
      await c.read(chosenStickerTitleProvider.notifier).choose(null);
      await settle(tester);
      expect(find.byKey(key), findsNothing);
      await closeScreen(tester);
    }
  });

  testWidgets('공유 카드의 타이틀은 스위치로 뺄 수 있다', (tester) async {
    final container = await open(
      tester,
      opener((context) => showLogShareCardSheet(context, log: month.last)),
      size: const Size(390, 844),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    final title = container.read(stickerTitleProvider)!;
    expect(plate(title), findsOneWidget);
    await tester.tap(find.byKey(const Key('share_title')));
    await settle(tester);
    expect(plate(title), findsNothing);
    expect(container.read(shareTitleProvider), isFalse);
    await closeScreen(tester);
  });

  testWidgets('무료의 PRO 클럽: 시작하면 붙는 스티커를 보여 주고 PRO 안내를 연다', (tester) async {
    await open(
      tester,
      const StickerBookScreen(initialGroup: StickerGroup.club),
      billing: FakeBilling(),
    );
    expect(shownText('바로 2장'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sticker_start_pro')));
    await settle(tester);
    expect(shownText(plain(PaywallFeature.stickers.headline)), findsOneWidget);
    expect(find.byKey(const Key('paywall_benefit_stickers')), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('PRO가 3개월 통계를 보면 스티커가 붙고, 무료가 잠긴 칸을 누르면 붙지 않는다', (tester) async {
    for (final (state, got) in [(free, false), (paid, true)]) {
      final container = await open(
        tester,
        opener((context) => showScentStatsSheet(context)),
        state: state,
        size: const Size(390, 844),
      );
      container.listen(stickerBookProvider, (_, _) {});
      await tester.tap(find.text('open'));
      await settle(tester);
      await tester.tap(shownText('3개월').first);
      await settle(tester);
      expect(container.read(stickerBookProvider).containsKey(Sticker.seasonReview), got);
      await closeScreen(tester);
    }
  });

  testWidgets('짧은 폰에서는 넣고 뺄 것이 스크롤 없이 모두 보인다', (tester) async {
    for (final lang in AppLang.values) {
      final container = await open(
        tester,
        const ScentCharacterScreen(),
        logs: everyDay(from: DateTime(2026, 11, 1), count: 30, tags: const ['카페', '외로움']),
        lang: lang,
        size: const Size(375, 667),
      );
      container.read(perfumePhotosProvider.notifier).set(kMyPhotoId, _photo);
      await settle(tester);
      await tester.ensureVisible(find.byKey(const Key('character_share')));
      await tester.tap(find.byKey(const Key('character_share')));
      await settle(tester);
      for (final key in ['character_share_photo', 'share_title', 'character_share_low_mood']) {
        expect(find.byKey(Key(key)).hitTestable(), findsOneWidget, reason: '${lang.name} $key');
      }
      final place = find.byKey(const Key('character_share_place'));
      await tester.tap(place);
      await settle(tester);
      expect(container.read(sharePlaceProvider), isFalse);
      final poster = tester.getRect(find.byKey(const Key('character_share_poster')));
      expect(poster.height, greaterThan(250));
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    }
  });

  testWidgets('잠긴 3개월 칸에서 바로 PRO를 시작해도 계절 결산 스티커가 붙는다', (tester) async {
    final pro = NotifierProvider<_Pro, ProState>(_Pro.new);
    final container = await bootScreen(
      tester,
      opener((context) => showScentStatsSheet(context)),
      lang: AppLang.ko,
      size: const Size(390, 844),
      overrides: [
        logsProvider.overrideWith(() => _Logs(month)),
        diaryClockProvider.overrideWithValue(() => now),
        weatherProvider.overrideWith(_StaticWeather.new),
        proProvider.overrideWith((ref) => ref.watch(pro)),
      ],
    );
    container.listen(stickerBookProvider, (_, _) {});
    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.tap(shownText('3개월').first);
    await settle(tester);
    expect(container.read(stickerBookProvider), isNot(contains(Sticker.seasonReview)));
    container.read(pro.notifier).start();
    await settle(tester);
    expect(container.read(stickerBookProvider), contains(Sticker.seasonReview));
    await closeScreen(tester);
  });

  group('새 스티커 알림', () {
    Future<(ProviderContainer, _Logs)> shell(
      WidgetTester tester,
      List<SprayLog> logs, {
      Map<String, Object> saved = const {},
      DateTime? at,
    }) async {
      SharedPreferences.setMockInitialValues({
        ...saved,
        AppLangController.storageKey: 'ko',
        AuthController.onboardingKey: true,
        PrefsDiaryStore.collectionKey: [warmId],
      });
      final prefs = await SharedPreferences.getInstance();
      final auth = FakeAuthBackend();
      addTearDown(auth.close);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(411, 891);
      addTearDown(tester.view.reset);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          weatherProvider.overrideWith(_StaticWeather.new),
          logsProvider.overrideWith(() => _Logs(logs)),
          diaryClockProvider.overrideWithValue(() => at ?? now),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.floral),
            home: const Material(child: AppShell()),
          ),
        ),
      );
      await settle(tester);
      return (container, container.read(logsProvider.notifier) as _Logs);
    }

    testWidgets('앱을 켤 때 지난 기록으로 붙은 것은 조용히, 그 뒤 스티커만 붙으면 한 줄로 알린다', (tester) async {
      final start = everyDay(from: DateTime(2026, 12, 1), count: 4, tags: const ['공원']);
      final (container, logs) = await shell(tester, start);
      expect(container.read(stickerBookProvider), isNotEmpty);
      expect(shownText('새 스티커'), findsNothing);
      logs.put([
        ...start,
        SprayLog(
          id: 'park',
          perfumeId: warmId,
          sprayedAt: DateTime(2026, 12, 27, 10),
          occasion: Occasion.goingOut,
          points: const {BodyPart.wristL: 1},
          tags: const ['공원'],
        ),
      ]);
      await settle(tester, 3);
      expect(shownText('새 스티커 ‘${Sticker.walkingScent.label}’'), findsOneWidget);
      expect(find.byType(CutSticker), findsOneWidget);
      expect(find.byKey(const Key('sticker_use_title')), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('첫 기록 뒤에는 새 스티커를 작은 알림으로 알린다', (tester) async {
      final (_, logs) = await shell(tester, const []);
      logs.put(month.take(1).toList());
      await settle(tester, 3);
      expect(shownText('새 스티커'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      expect(shownText('새 스티커'), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('앱을 꺼 둔 사이 채워진 스티커는 다시 켤 때 한 줄로 알린다', (tester) async {
      await shell(
        tester,
        month.take(3).toList(),
        saved: {StickerBookController.storageKey: '{"dreamCode":20261120}'},
      );
      await settle(tester, 3);
      expect(shownText('새 스티커'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('백업에 들어 있던 스티커는 복원한 뒤 다시 알리지 않고, 자동 타이틀도 그대로다', (tester) async {
      final (container, _) = await shell(tester, const []);
      final earned = {
        for (final s in StickerGroup.diary.stickers.take(4)) s.name: 20261201,
        for (final s in StickerGroup.places.stickers.take(2)) s.name: 20261202,
      };
      final prefs = container.read(sharedPreferencesProvider);
      await prefs.setString(StickerBookController.storageKey, jsonEncode(earned));
      invalidateBackupProviders(container);
      await settle(tester, 3);
      expect(container.read(stickerBookProvider).length, greaterThanOrEqualTo(6));
      expect(find.byKey(const Key('sticker_use_title')), findsNothing);
      expect(shownText('새 스티커'), findsNothing);
      expect(container.read(chosenStickerTitleProvider), isNull);
      expect(container.read(stickerTitleProvider), StickerTitle.diaryRookie);
      await closeScreen(tester);
    });

    for (final use in [true, false]) {
      testWidgets('새 타이틀이면 종이에 싸여 뜨고, ${use ? '벗겨 쓰기' : '안 벗기고 나중에'}를 따른다', (tester) async {
        final start = month.take(14).toList(); // 첫 장·취침 전·일곱 페이지
        final (container, logs) = await shell(tester, start, at: DateTime(2027, 1, 5, 12));
        final before = container.read(stickerTitleProvider);
        logs.put(month.take(26).toList()); // 12월의 보름째
        await settle(tester);
        expect(find.byKey(const Key('title_peel_strip')), findsOneWidget);
        expect(find.byKey(const Key('sticker_use_title')), findsNothing);
        expect(find.byKey(const Key('sticker_title_later')), findsOneWidget);
        expect(shownText(Sticker.halfMonth.label), findsOneWidget);
        expect(container.read(stickerTitleProvider), before, reason: '고르기 전에는 그대로');
        if (use) {
          await tester.drag(find.byKey(const Key('title_peel_strip')), const Offset(280, 0));
          await settle(tester);
          expect(find.byKey(const Key('sticker_use_title')), findsOneWidget);
          await tester.tap(find.byKey(const Key('sticker_use_title')));
        } else {
          await tester.tap(find.byKey(const Key('sticker_title_later')));
        }
        await settle(tester);
        expect(find.byKey(const Key('sticker_title_later')), findsNothing);
        expect(container.read(stickerTitleProvider), use ? StickerTitle.diaryRookie : before);
        await closeScreen(tester);
      });
    }

    testWidgets('동작 줄이기나 화면 낭독기에서는 새 타이틀 창이 처음부터 열린 채 나온다', (tester) async {
      final news = StickerNews.of(const {}, {
        for (final s in StickerGroup.weather.stickers.take(3)) s: 20261227,
      })!;
      for (final mode in ['reduce', 'reader']) {
        tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
          disableAnimations: mode == 'reduce',
          accessibleNavigation: mode == 'reader',
        );
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        await open(
          tester,
          opener((context) => showStickerEarnedSheet(context, news)),
          size: const Size(390, 844),
        );
        await tester.tap(find.text('open'));
        await settle(tester);
        expect(find.byKey(const Key('title_peel_strip')), findsNothing, reason: mode);
        expect(find.byKey(const Key('sticker_use_title')), findsOneWidget, reason: mode);
        await tester.tap(find.byKey(const Key('sticker_title_later')));
        await settle(tester);
        await closeScreen(tester);
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      }
    });
  });

  group('내 사진', () {
    test('보여 줄 부분은 사진 밖으로 나가지 않는다', () {
      for (final aspect in [0.4, 0.75, 1.0, 1.2, 1.78, 3.0]) {
        final first = MyPhotoFrame.initial(aspect);
        for (final f in [
          first,
          MyPhotoFrame(centerX: -3, centerY: 9, width: first.width, imageAspect: aspect).fitted(),
          MyPhotoFrame(centerX: 1, centerY: 0, width: 0.0001, imageAspect: aspect).fitted(),
        ]) {
          expect(f.centerX - f.width / 2, greaterThan(-1e-9));
          expect(f.centerX + f.width / 2, lessThan(1 + 1e-9));
          expect(f.centerY - f.height / 2, greaterThan(-1e-9));
          expect(f.centerY + f.height / 2, lessThan(1 + 1e-9));
          expect(f.width, greaterThan(0));
          final back = MyPhotoFrame.decode(f.encode())!;
          expect(back.centerX, closeTo(f.centerX, 1e-3));
          expect(back.width, closeTo(f.width, 1e-3));
        }
      }
      for (final bad in [null, '', '1,2,3', 'a,b,c,d', '0.5,0.5,0.5,NaN', '0.5,0.5,0.5,99']) {
        expect(MyPhotoFrame.decode(bad), isNull, reason: '$bad');
      }
    });

    testWidgets('캐릭터·공유 카드·스티커북에 사진이 나오고, 아바타로 되돌리거나 지울 수 있다', (tester) async {
      final container = await open(
        tester,
        const ScentCharacterScreen(),
        logs: everyDay(from: DateTime(2026, 11, 1), count: 30, tags: const ['카페']),
        size: const Size(390, 2400),
      );
      expect(find.byType(MyPhotoImage), findsNothing);
      container.read(perfumePhotosProvider.notifier).set(kMyPhotoId, _photo);
      container.read(myPhotoFrameProvider.notifier).set(MyPhotoFrame.initial(1));
      await settle(tester);
      expect(find.byType(MyPhotoImage), findsOneWidget);

      await tester.tap(find.byKey(const Key('character_share')));
      await settle(tester);
      expect(find.byType(MyPhotoImage), findsNWidgets(2));
      await tester.tap(find.byKey(const Key('character_share_photo')));
      await settle(tester);
      // 공유 카드에서만 빠지고, 뒤의 캐릭터 화면에는 그대로 있습니다.
      expect(find.byType(MyPhotoImage), findsOneWidget);
      expect(container.read(showMyPhotoProvider), isTrue);
      await tester.tap(find.byKey(const Key('character_share_photo')));
      await settle(tester);
      await tester.tap(find.byTooltip('닫기'));
      await settle(tester);

      Future<void> choose(String id) async {
        await tester.tap(find.byKey(const Key('character_face')));
        await settle(tester);
        await tester.tap(find.byKey(Key('my_photo_$id')));
        await settle(tester);
      }

      await choose('avatar');
      expect(find.byType(MyPhotoImage), findsNothing);
      await choose('photo');
      expect(find.byType(MyPhotoImage), findsOneWidget);

      await choose('adjust');
      await tester.drag(find.byKey(const Key('my_photo_zoom')), const Offset(200, 0));
      await tester.pump();
      await tester.drag(find.byKey(const Key('my_photo_area')), const Offset(-60, 0));
      await tester.pump();
      await tester.tap(find.byKey(const Key('my_photo_done')));
      await settle(tester);
      final frame = container.read(myPhotoFrameProvider)!;
      expect(frame.width, lessThan(0.6));
      expect(frame.centerX, greaterThan(0.5));

      await choose('remove');
      expect(container.read(perfumePhotosProvider), contains(kMyPhotoId), reason: '한 번 더 묻습니다');
      await tester.tap(find.byKey(const Key('my_photo_remove_ok')));
      await settle(tester);
      expect(find.byType(MyPhotoImage), findsNothing);
      expect(container.read(perfumePhotosProvider), isNot(contains(kMyPhotoId)));
      expect(container.read(myPhotoFrameProvider), isNull);
      final prefs = container.read(sharedPreferencesProvider);
      expect(prefs.containsKey(MyPhotoFrameController.storageKey), isFalse);
      await closeScreen(tester);
    });

    testWidgets('사진첩에서 고르면 위치를 맞춘 뒤 저장하고, 그만두면 저장하지 않는다', (tester) async {
      final previous = ImagePickerPlatform.instance;
      final picker = _Picker(base64Decode(_photo));
      ImagePickerPlatform.instance = picker;
      addTearDown(() => ImagePickerPlatform.instance = previous);
      final container = await open(tester, const StickerBookScreen());

      Future<void> pick() async {
        await tester.tap(find.byKey(const Key('my_face')));
        await settle(tester);
        await tester.tap(find.byKey(const Key('my_photo_gallery')));
        // 사진을 읽는 일은 실제 시간이 걸립니다.
        for (var i = 0; i < 40 && find.byType(MyPhotoFrameScreen).evaluate().isEmpty; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
          await tester.pump(const Duration(milliseconds: 100));
        }
        await settle(tester);
        expect(find.byType(MyPhotoFrameScreen), findsOneWidget);
      }

      await tester.tap(find.byKey(const Key('my_face')));
      await settle(tester);
      for (final id in ['remove', 'adjust', 'avatar', 'photo']) {
        expect(find.byKey(Key('my_photo_$id')), findsNothing, reason: '사진이 없을 때 $id');
      }
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);

      await pick();
      await tester.goBack();
      expect(container.read(perfumePhotosProvider), isNot(contains(kMyPhotoId)));
      expect(container.read(myPhotoProvider), isNull);

      await pick();
      await tester.tap(find.byKey(const Key('my_photo_done')));
      await settle(tester);
      expect(container.read(myPhotoProvider)!.bytes, base64Decode(_photo));
      expect(container.read(myPhotoProvider)!.frame!.imageAspect, 1);
      expect(find.byType(MyPhotoImage), findsOneWidget);

      // 고르다 취소하면 쓰던 사진이 그대로 남습니다.
      picker.bytes = null;
      await tester.tap(find.byKey(const Key('my_face')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('my_photo_gallery')));
      await settle(tester);
      expect(container.read(myPhotoProvider), isNotNull);
      await closeScreen(tester);
    });
  });

  test('백업: 스티커·타이틀·내 사진과 위치가 새 기기로 옮겨지고, 예전 백업도 복원된다', () async {
    SharedPreferences.setMockInitialValues({
      StickerBookController.storageKey: '{"firstPage":20260601}',
      SeenStickersController.storageKey: 'firstPage',
      StickerTitleController.storageKey: 'diaryRookie',
      MyPhotoFrameController.storageKey: '0.5,0.4,0.8,0.75',
      PrefsDiaryStore.perfumePhotosKey: jsonEncode({kMyPhotoId: _photo}),
      PrefsDiaryStore.collectionKey: <String>[],
    });
    var prefs = await SharedPreferences.getInstance();
    final json = DiaryBackupData.fromPrefs(prefs).toJsonString();

    SharedPreferences.setMockInitialValues({StickerTitleController.storageKey: 'lover'});
    prefs = await SharedPreferences.getInstance();
    await DiaryBackupData.parse(json).restoreToPrefs(prefs);
    ProviderContainer read() {
      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs), proOverride(free)],
      );
      addTearDown(c.dispose);
      return c;
    }

    final c = read();
    expect(c.read(stickerBookProvider), {Sticker.firstPage: 20260601});
    expect(c.read(seenStickersProvider), {Sticker.firstPage});
    expect(c.read(chosenStickerTitleProvider), 'diaryRookie');
    expect(c.read(myPhotoProvider)!.bytes, base64Decode(_photo));
    expect(c.read(myPhotoProvider)!.frame!.centerY, closeTo(0.4, 1e-6));

    // 스티커북이 없던 예전 백업: 이전 기기의 스티커가 섞이지 않게 비우고 기록에서 다시 셉니다.
    final old = (jsonDecode(json) as Map<String, dynamic>)..remove('extras');
    await DiaryBackupData.parse(jsonEncode(old)).restoreToPrefs(prefs);
    expect(read().read(stickerBookProvider), isEmpty);
    expect(prefs.getString(StickerTitleController.storageKey), isNull);
    // '타이틀 안 쓰기'와 '아바타로 보기'도 옮겨집니다.
    SharedPreferences.setMockInitialValues({
      StickerTitleController.storageKey: '',
      kShowMyPhotoKey: false,
      PrefsDiaryStore.perfumePhotosKey: jsonEncode({kMyPhotoId: _photo}),
      PrefsDiaryStore.collectionKey: <String>[],
    });
    final hidden = DiaryBackupData.fromPrefs(await SharedPreferences.getInstance()).toJsonString();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    await DiaryBackupData.parse(hidden).restoreToPrefs(prefs);
    expect(read().read(chosenStickerTitleProvider), '');
    expect(read().read(myPhotoProvider), isNull);
    // 이상한 값은 버립니다.
    old['extras'] = {StickerBookController.storageKey: 7, 'auth_session_v1': 'x'};
    expect(DiaryBackupData.parse(jsonEncode(old)).extras, isEmpty);
  });

  testWidgets('이름표 25개는 세 언어·글자 2배·259dp·밝은/어두운 화면에서 넘치지 않고 그림이 모두 다르다', (tester) async {
    expect({for (final t in StickerTitle.values) TitlePlate.assetOf(t)}, hasLength(25));
    for (final lang in AppLang.values) {
      L.current = lang;
      for (final dark in [false, true]) {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(259, 900);
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.dark(AppPreset.woody) : AppTheme.light(AppPreset.woody),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final t in StickerTitle.values) ...[
                      TitlePlate(t),
                      TitlePlate(t, compact: true),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '${lang.name} dark=$dark');
        if (lang != AppLang.ko) {
          for (final e in find.byType(RichText).evaluate()) {
            expect(
              plain((e.widget as RichText).text.toPlainText()),
              isNot(matches(RegExp('[가-힣]'))),
              reason: '${lang.name} dark=$dark',
            );
          }
        }
      }
    }
    L.current = AppLang.ko;
  });

  final screens = <String, Widget>{
    'main': const StickerBookScreen(),
    'titles': const StickerTitleScreen(),
    for (final g in StickerGroup.values) g.name: StickerBookScreen(initialGroup: g),
  };
  for (final lang in AppLang.values) {
    for (final (size, text) in const [
      (Size(259, 640), 1.0),
      (Size(320, 568), 1.0),
      (Size(360, 780), 2.0),
      (Size(673, 841), 1.0),
    ]) {
      testWidgets('넘침·한글 섞임 없음: ${lang.name} ${size.width.toInt()} 글자 $text배', (tester) async {
        for (final state in [free, paid]) {
          for (final MapEntry(key: name, value: home) in screens.entries) {
            await open(tester, home, lang: lang, size: size, text: text, state: state);
            expect(tester.takeException(), isNull, reason: name);
            if (lang != AppLang.ko) {
              for (final e in find.byType(RichText).evaluate()) {
                final shown = plain((e.widget as RichText).text.toPlainText());
                if (shown == '나') continue; // 기본 별명은 trData가 바꿉니다.
                expect(shown, isNot(matches(RegExp('[가-힣]'))), reason: name);
              }
            }
          }
        }
        final news = StickerNews.of(const {}, {
          for (final s in StickerGroup.club.stickers) s: 20261227,
        })!;
        await open(
          tester,
          opener((context) => showStickerEarnedSheet(context, news)),
          lang: lang,
          size: size,
          text: text,
        );
        await tester.tap(find.text('open'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('title_peel_strip')));
        await settle(tester);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const Key('sticker_title_later')));
        await tester.tap(find.byKey(const Key('sticker_title_later')));
        await settle(tester);
        expect(find.byKey(const Key('sticker_title_later')), findsNothing);
        await closeScreen(tester);
      });
    }
  }

  test('남성 아바타를 알아본다', () {
    expect(isMaleAvatar(const Avatar()), isFalse);
    expect(
      isMaleAvatar(
        Avatar(lookId: AvatarLook.forCategory(LookCategory.forGender(male: true).first).first.id),
      ),
      isTrue,
    );
  });
}

extension on WidgetTester {
  Future<void> goBack() async {
    await tap(find.byIcon(Icons.arrow_back_ios_new_rounded).last);
    await settle(this);
  }
}
