import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/log_sticker.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/features/history/diary_open.dart';
import 'package:fragrance_diary/features/stickers/stick_on_diary.dart';
import 'package:fragrance_diary/features/stickers/sticker_book_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

const rain = LogSticker(Sticker.underUmbrella, .8, .22);
SprayLog entry(String id, int day, {List<LogSticker> items = const []}) => SprayLog(
  id: id,
  perfumeId: 'creed_aventus',
  sprayedAt: DateTime(2026, 12, day, 19, 20),
  occasion: Occasion.goingOut,
  points: const {BodyPart.wristL: 2},
  tags: const ['카페'],
  memo: '목도리에 남은 향이 더 좋다',
  stickers: items,
);

final corner = find.byKey(const ValueKey('diary-sticker-corner'));
final target = find.byKey(const ValueKey('diary-sticker-target'));
Finder tray(Sticker s) => find.byKey(ValueKey('tray-${s.name}'));
Finder placed(int i) => find.byKey(ValueKey('placed-$i'));

Future<ProviderContainer> pumpDiary(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double scale = 1,
  AppLang lang = AppLang.ko,
  bool dark = false,
  bool reduce = false,
  bool open = true,
  List<LogSticker> items = const [],
  List<SprayLog>? logs,
  Sticker? first,
  bool emptyBook = false,
  bool fallback = false,
  Widget? home,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  L.current = lang;
  addTearDown(() => L.current = AppLang.ko);
  SharedPreferences.setMockInitialValues({
    StickerBookController.storageKey: jsonEncode({
      for (final s in [
        Sticker.underUmbrella,
        Sticker.clubEntry,
        Sticker.firstSnow,
        ...Sticker.values.take(12),
      ])
        s.name: s == Sticker.underUmbrella ? 20261231 : 20261217,
    }),
  });
  final prefs = await SharedPreferences.getInstance();
  final store = PrefsDiaryStore(prefs, isFallback: fallback);
  store.writeLogs(
    logs ??
        [
          entry('a', 31, items: items),
          entry('b', 18, items: [rain]),
        ],
  );
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      diaryStoreProvider.overrideWithValue(store),
      diaryClockProvider.overrideWithValue(() => DateTime(2026, 12, 31, 20)),
      proOverride(free),
      if (emptyBook) stickerBookProvider.overrideWithBuild((ref, notifier) => {}),
    ],
  );
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale), disableAnimations: reduce),
          child: RepaintBoundary(key: const ValueKey('capture'), child: child),
        ),
        home:
            home ??
            Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  final logs = ref.watch(logsProvider);
                  if (first != null || logs.isEmpty) {
                    return TextButton(
                      onPressed: () => openStickOnDiary(context, ref, first: first),
                      child: const Text('open'),
                    );
                  }
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: size.height * .85),
                      child: DiaryEntryCard(log: logs.first),
                    ),
                  );
                },
              ),
            ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (open) {
    await tester.tap(first == null ? corner : find.text('open'));
    await tester.pumpAndSettle();
  }
  return c;
}

void main() {
  setUpAll(loadKoreanFont);
  testWidgets('일기가 없으면 열지 않고, 받은 것이 없으면 접힌 귀를 숨긴다', (tester) async {
    final c = await pumpDiary(tester, logs: [], open: false);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(c.read(diaryOpenProvider), isNull);
    expect(target, findsNothing);
    await closeScreen(tester);
    await pumpDiary(tester, open: false, emptyBook: true);
    expect(corner, findsNothing);
  });

  testWidgets('최근 받은 것부터, 눌러 붙이기·다른 날 쪽지·떼기·되돌리기·세 장 제한·같은 일기로 복귀', (tester) async {
    final c = await pumpDiary(tester);
    List<LogSticker> items() => c.read(logsProvider).first.stickers;
    final button = tray(Sticker.underUmbrella);
    expect(tester.getCenter(button).dx, lessThan(90));
    expect(tray(Sticker.walletKeeper), findsNothing);
    expect(tappableSemantics(tester, '붙이기'), isNotEmpty);
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(button);
    expect(items().single.sticker, Sticker.underUmbrella);
    expect(shownText('12월 18일에도 붙였어요'), findsOneWidget);
    await tap(placed(0));
    expect(items(), isEmpty);
    await tap(find.byTooltip('되돌리기'));
    expect(items(), hasLength(1));
    await tap(find.byTooltip('되돌리기'));
    expect(items(), hasLength(1));
    await tap(button);
    await tap(button);
    await tap(button);
    expect(items().toSet(), hasLength(3));
    expect(shownText('세 개까지'), findsOneWidget);
    await tap(find.byTooltip('더 예전 일기'));
    expect(placed(1), findsNothing);
    await tap(find.byType(CloseButton));
    expect(c.read(diaryOpenProvider)?.logId, 'b');
    expect(corner, findsOneWidget);
    expect(tester.getSize(corner), const Size.square(44));
    await tap(placed(0));
    expect(find.byType(BottomSheet), findsOneWidget);
    await closeScreen(tester);
  });

  testWidgets('스티커북에서 골라 일기에 붙이면 표지와 쪽지에 그날이 나오고, 일기에서 떼면 사라진다', (tester) async {
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    final cover = find.byKey(const Key('cover_sticker_firstPage'));
    final c = await pumpDiary(
      tester,
      open: false,
      logs: [entry('a', 31), entry('b', 18)],
      home: const StickerBookScreen(),
    );
    expect(cover, findsNothing);
    await tap(find.byKey(const Key('sticker_firstPage')));
    expect(shownText('아직 붙인 일기가 없어요'), findsOneWidget);
    await tap(find.byKey(const Key('sticker_stick_on_diary')));
    expect(target, findsOneWidget);
    await tap(tray(Sticker.firstPage));
    expect(c.read(logsProvider).first.stickers.single.sticker, Sticker.firstPage);
    await tap(find.byType(CloseButton));
    expect(c.read(diaryOpenProvider)?.logId, 'a');

    expect(cover, findsOneWidget);
    await tap(cover);
    expect(shownText('이 스티커를 붙인 날'), findsOneWidget);
    expect(find.byKey(const Key('sticker_day_a')), findsOneWidget);
    await closeScreen(tester);

    await pumpDiary(tester, open: false, items: [const LogSticker(Sticker.firstPage, .5, .5)]);
    await tap(placed(0));
    expect(shownText('지금 이 일기'), findsOneWidget);
    await tap(find.byKey(const Key('sticker_remove_from_log')));
    expect(placed(0), findsNothing);
    await closeScreen(tester);
  });

  testWidgets('스티커가 한 장뿐이어도 떼기 단추와 일기 글이 따로 읽힌다', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDiary(tester, items: [rain]);
    expect(find.semantics.byLabel('${rain.sticker.label} 떼기'), findsOne);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('${rain.sticker.label} 스티커 보기'), findsOne);
    expect(find.semantics.byLabel('스티커 붙이기'), findsOne);
    handle.dispose();
    await closeScreen(tester);
  });

  testWidgets('스티커북에서 붙이러 가면 석 장이 다 찬 일기는 건너뛰고, 모두 찼으면 최근 일기를 연다', (tester) async {
    const full = [
      rain,
      LogSticker(Sticker.clubEntry, .2, .2),
      LogSticker(Sticker.firstSnow, .5, .8),
    ];
    Future<String?> openedWith(List<SprayLog> logs) async {
      final c = await pumpDiary(tester, first: Sticker.firstPage, logs: logs);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      final id = c.read(diaryOpenProvider)?.logId;
      await closeScreen(tester);
      return id;
    }

    expect(
      await openedWith([
        entry('a', 31, items: full),
        entry('b', 18, items: [rain]),
        entry('c', 9),
      ]),
      'b',
    );
    expect(await openedWith([entry('a', 31, items: full), entry('b', 18, items: full)]), 'a');
  });

  testWidgets('오른쪽 아래에 붙인 스티커는 접힌 귀에 가리지 않는다', (tester) async {
    for (final size in [const Size(390, 844), const Size(320, 568), const Size(259, 720)]) {
      for (final at in const [(1.0, 1.0), (.95, .9), (.83, .84)]) {
        await pumpDiary(
          tester,
          size: size,
          open: false,
          items: [LogSticker(Sticker.firstPage, at.$1, at.$2)],
        );
        final sticker = tester.getRect(placed(0));
        final fold = tester.getRect(corner);
        // 접힌 금까지의 거리가 스티커 반지름보다 가깝지 않아야 한다.
        final gap =
            (fold.left + fold.top + 47 - sticker.center.dx - sticker.center.dy) / math.sqrt2;
        expect(gap, greaterThanOrEqualTo(sticker.width / 2 - .5), reason: '$size $at');
        expect(sticker.left, greaterThanOrEqualTo(0), reason: '$size $at');
        await closeScreen(tester);
      }
    }
  });

  testWidgets('일기가 한 장도 없으면 쪽지에 붙이러 가기 단추가 없다', (tester) async {
    await pumpDiary(tester, open: false, logs: [], home: const StickerBookScreen());
    await tester.ensureVisible(find.byKey(const Key('sticker_firstPage')));
    await tester.tap(find.byKey(const Key('sticker_firstPage')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byKey(const Key('sticker_stick_on_diary')), findsNothing);
    await closeScreen(tester);
  });

  testWidgets('무료에서도 이미 받은 PRO를 먼저 보여 주고, 위로 끌어 붙이고 다시 옮기며 옆으로는 줄만 넘긴다', (tester) async {
    final c = await pumpDiary(tester, first: Sticker.clubEntry);
    List<LogSticker> items() => c.read(logsProvider).first.stickers;
    final button = tray(Sticker.clubEntry);
    expect(tester.getCenter(button).dx, lessThan(90));
    final rect = tester.getRect(target);
    final from = tester.getCenter(button);
    final g = await tester.startGesture(from);
    await g.moveBy(const Offset(0, -35));
    await tester.pump();
    await g.moveTo(rect.center);
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(items().single, const LogSticker(Sticker.clubEntry, .5, .5));
    await tester.drag(placed(0), Offset(rect.width * .25, -rect.height * .25));
    await tester.pumpAndSettle();
    expect(items().single, const LogSticker(Sticker.clubEntry, .75, .25));
    await tester.drag(tray(Sticker.underUmbrella), const Offset(-280, 0));
    await tester.pumpAndSettle();
    expect(items(), hasLength(1));
    expect(button.hitTestable(), findsNothing);
    await tester.tap(find.byTooltip('되돌리기'));
    await tester.pumpAndSettle();
    expect(items().single, const LogSticker(Sticker.clubEntry, .5, .5));
    await closeScreen(tester);
  });

  testWidgets('같은 날은 쪽지가 없고 저장 실패는 알린 뒤 되돌린다', (tester) async {
    await pumpDiary(
      tester,
      logs: [
        entry('a', 31),
        entry('b', 31, items: [rain]),
      ],
    );
    await tester.tap(tray(Sticker.underUmbrella));
    await tester.pumpAndSettle();
    expect(shownText('에도 붙였어요'), findsNothing);
    await closeScreen(tester);
    final c = await pumpDiary(tester, fallback: true);
    await tester.tap(tray(Sticker.underUmbrella));
    await tester.pump(const Duration(milliseconds: 350));
    expect(c.read(logsProvider).first.stickers, isEmpty);
    expect(shownText('저장하지 못했어요'), findsOneWidget);
    await closeScreen(tester);
  });

  for (final lang in AppLang.values) {
    testWidgets('259dp·글자 두 배·어두운 화면·접기와 가로·누르기로 옮기기 ${lang.name}', (tester) async {
      final c = await pumpDiary(
        tester,
        size: const Size(259, 560),
        scale: 2,
        lang: lang,
        reduce: true,
        dark: true,
        items: [rain],
      );
      await tester.tap(find.byIcon(Icons.open_with_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PopupMenuItem<int>));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(target));
      await tester.pumpAndSettle();
      expect(
        c.read(logsProvider).first.stickers.single,
        const LogSticker(Sticker.underUmbrella, .5, .5),
      );
      for (final size in [
        const Size(320, 568),
        const Size(714, 832),
        const Size(832, 714),
        const Size(340, 330),
        const Size(568, 259),
        const Size(259, 560),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getSize(placed(0)).width, greaterThanOrEqualTo(44));
        expect(placed(0).hitTestable(), findsOneWidget);
      }
      await closeScreen(tester);
    });
  }
}
