import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/custom_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/start/start_screen.dart';
import 'package:fragrance_diary/features/verdict/sample_verdict_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/log_tile.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';
import 'package:fragrance_diary/widgets/scent_share_sheet.dart' show DnaDonutPainter;
import 'package:material_ui/material_ui.dart';

import 'support/character_logs.dart' show everyDay;
import 'support/foldable.dart' show bootApp, fold8Cover;
import 'support/record_harness.dart';
import 'support/screen_boot.dart' show loadKoreanFont, opener;

/// 12-30 코드 리뷰의 작은 문제 30건 가운데 화면에서 보이는 것들이 다시 생기지 않게 지킵니다.
class _ReadyWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherController.latest = WeatherSnapshot(
    locationName: '서울',
    tempC: 12,
    humidity: 40,
    windKmh: 5,
    kind: WeatherKind.clear,
    isLiveLocation: true,
    fetchedAt: DateTime.now(),
  );

  @override
  Future<void> ensureFresh() async {}
}

class _StaticLogs extends LogsController {
  _StaticLogs(this.logs);

  final List<SprayLog> logs;

  @override
  List<SprayLog> build() => logs;
}

Finder _typed(String name) => find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

SprayLog _log(String id, DateTime at, {String perfume = ownedPerfume, WearCheck? check}) =>
    SprayLog(
      id: id,
      perfumeId: perfume,
      sprayedAt: at,
      occasion: Occasion.beforeWork,
      points: const {BodyPart.wristL: 1},
      weatherTempC: 19,
      check: check,
    );

void main() {
  setUpAll(loadKoreanFont);

  group('좁게 나눈 화면과 큰 글자', () {
    testWidgets('향수 추가 결과 줄이 넘치지 않는다', (tester) async {
      for (final (size, scale) in const [
        (Size(259, 800), 1.0),
        (Size(259, 800), 2.0),
        (Size(320, 568), 2.0),
      ]) {
        for (final lang in AppLang.values) {
          await bootScreen(
            tester,
            const AddPerfumeScreen(pickMode: true),
            size: size,
            text: scale,
            lang: lang,
          );
          await settle(tester, 3);
          expect(tester.takeException(), isNull, reason: '${lang.name} $size@$scale');
          await closeScreen(tester);
        }
      }
    });

    testWidgets('살까 말까의 지난 답 줄은 자리가 모자라면 두 줄로 적는다', (tester) async {
      const id = 'diptyque_philosykos';
      final perfume = perfumeById(id)!;
      for (final (width, scale) in const [(259.0, 2.0), (390.0, 1.0)]) {
        for (final lang in AppLang.values) {
          final c = await bootScreen(
            tester,
            SampleVerdictScreen(perfume: perfume),
            size: Size(width, 800),
            text: scale,
            lang: lang,
            collection: {id},
          );
          c
              .read(bottleSettingsProvider.notifier)
              .set(id, const BottleSetting(kind: BottleKind.sample, ml: 2));
          for (var i = 0; i < 3; i++) {
            final at = DateTime.now().subtract(Duration(days: 5 - i, hours: 4));
            c
                .read(logsProvider.notifier)
                .add(
                  _log(
                    'verdict-$i',
                    at,
                    perfume: id,
                    check: WearCheck(
                      stay: ScentStay.soft,
                      again: WearAgain.no,
                      answeredAt: at.add(const Duration(hours: 3)),
                    ),
                  ),
                );
          }
          await settle(tester, 4);
          expect(tester.takeException(), isNull, reason: '${lang.name} $width@$scale');
          final row = _typed('_WearHistoryRow').first;
          expect(
            find.descendant(of: row, matching: find.byType(Column)),
            width < 300 ? findsOneWidget : findsNothing,
            reason: '보통 화면은 한 줄 그대로',
          );
          await closeScreen(tester);
        }
      }
    });

    testWidgets('홈 날씨 추천 카드의 순위 배지가 넘치지 않고, 보통 폰에서는 줄지 않는다', (tester) async {
      for (final (width, scale) in const [(259.0, 2.0), (320.0, 1.0), (390.0, 1.0)]) {
        for (final lang in AppLang.values) {
          await bootScreen(
            tester,
            const HomeScreen(),
            size: Size(width, 800),
            text: scale,
            lang: lang,
            weather: _ReadyWeather.new,
            collection: const {ownedPerfume, 'diptyque_philosykos', 'lelabo_santal33'},
          );
          await settle(tester, 4);
          expect(tester.takeException(), isNull, reason: '${lang.name} $width@$scale');
          if (scale == 1) {
            final fitted = find
                .descendant(of: _typed('_WeatherPickTile').first, matching: find.byType(FittedBox))
                .first;
            final badge = find.descendant(of: fitted, matching: find.byType(Container)).first;
            expect(
              tester.getSize(fitted).width,
              moreOrLessEquals(tester.getSize(badge).width),
              reason: '${lang.name} $width',
            );
          }
          await closeScreen(tester);
        }
      }
    });

    testWidgets('첫 화면의 본품·샘플 글자가 좁은 화면에서 잘리지 않는다', (tester) async {
      for (final lang in AppLang.values) {
        await bootScreen(tester, const StartScreen(), size: const Size(259, 800), lang: lang);
        await tester.tap(_typed('_StarterTile').first);
        await settle(tester, 3);
        final bar = _typed('_KindSegmentBar').first;
        final labels = find.descendant(of: bar, matching: find.byType(RichText));
        expect(labels, findsNWidgets(2));
        for (var i = 0; i < 2; i++) {
          final text = tester.renderObject<RenderParagraph>(labels.at(i));
          expect(
            text.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(text.size.width + 0.5),
            reason: lang.name,
          );
        }
        await closeScreen(tester);
      }
    });

    testWidgets('첫 화면에서 검색 키보드가 열리면 작은 폰은 아래 단추 줄을 숨기고, 내리면 다시 보인다', (tester) async {
      for (final (size, scale, hidden) in const [
        (Size(320, 568), 2.0, true),
        (Size(320, 568), 1.0, true),
        (Size(412, 915), 1.0, false),
      ]) {
        await bootScreen(tester, const StartScreen(), size: size, text: scale);
        final submit = find.byKey(const Key('start_submit_button'));
        expect(submit, findsOneWidget);
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        await settle(tester, 4);
        expect(submit, hidden ? findsNothing : findsOneWidget, reason: '$size@$scale');
        if (hidden) {
          expect(tester.getSize(find.byType(CustomScrollView).first).height, 308);
        }
        tester.view.viewInsets = FakeViewPadding.zero;
        await settle(tester, 4);
        expect(submit, findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      }
    });

    testWidgets('첫 화면은 단추 줄을 숨겨도 더 고를 수 없다는 안내는 보여 준다', (tester) async {
      await bootScreen(tester, const StartScreen(), size: const Size(320, 568));
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await settle(tester, 4);
      final notice = find.byKey(const Key('start_limit_notice'));
      final tiles = _typed('_StarterTile');
      for (var i = 0; i < 6; i++) {
        await tester.ensureVisible(tiles.at(i));
        await settle(tester, 1);
        // 줄 아래쪽의 '본품·샘플'이 아니라 병 그림을 누릅니다.
        await tester.tapAt(tester.getTopLeft(tiles.at(i)) + const Offset(30, 30));
        await settle(tester, 1);
      }
      expect(notice, findsOneWidget);
      expect(find.byKey(const Key('start_submit_button')), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('향조 DNA는 좁으면 도넛 아래에 이름을 적고, 통계 숫자는 큰 글자를 따른다', (tester) async {
      final now = DateTime(2026, 12, 15, 14);
      final logs = everyDay(from: DateTime(2026, 11, 20), count: 20, temp: 12);
      final heights = <double, double>{};
      for (final (width, scale) in const [(259.0, 1.0), (259.0, 2.0), (390.0, 1.0), (390.0, 1.3)]) {
        for (final lang in AppLang.values) {
          await bootScreen(
            tester,
            opener((context) => showScentStatsSheet(context)),
            size: Size(width, 800),
            text: scale,
            lang: lang,
            pro: const ProState(active: true, source: ProSource.store),
            overrides: [
              diaryClockProvider.overrideWithValue(() => now),
              logsProvider.overrideWith(() => _StaticLogs(logs)),
            ],
          );
          await tester.tap(find.text('open'));
          await settle(tester, 5);
          expect(tester.takeException(), isNull, reason: '${lang.name} $width@$scale');
          // 제목이 단추에 눌려 한 글자씩 서지 않고, 도넛 가운데 글자가 고리에 걸치지 않습니다.
          // 두 배 글자에서는 세 줄까지 봅니다(Mac의 테스트 글꼴이 Windows보다 넓음).
          final title = find.byWidgetPredicate(
            (w) =>
                w is RichText &&
                const {
                  '향기 통계 · 결산',
                  'Scent Stats & Recap',
                  '香りレポート',
                }.contains(plain(w.text.toPlainText())),
          );
          expect(
            tester.getSize(title).height,
            lessThan(30 * scale * (scale == 2 ? 3 : 1) * 1.25),
            reason: '${lang.name} $width@$scale',
          );
          final donut = find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is DnaDonutPainter,
          );
          final center = find.descendant(of: donut, matching: find.byType(FittedBox));
          expect(tester.getSize(center).width, lessThanOrEqualTo(60));
          if (width == 390) {
            final value = find
                .descendant(
                  of: _typed('_StatKpiTile').first,
                  matching: find.byWidgetPredicate(
                    (w) => w is RichText && (w.text as TextSpan).children != null,
                  ),
                )
                .last;
            heights[scale] = tester.getSize(value).height;
          }
          await closeScreen(tester);
        }
      }
      expect(heights[1.3]!, greaterThan(heights[1.0]! * 1.2));
    });

    testWidgets("아바타의 '원본 색'은 누르기 쉬운 크기의 단추다", (tester) async {
      final semantics = tester.ensureSemantics();
      for (final lang in AppLang.values) {
        await bootScreen(
          tester,
          const AvatarEditorScreen(),
          size: const Size(320, 700),
          text: 1.3,
          lang: lang,
        );
        await tester.tap(find.byIcon(Icons.face_retouching_natural_rounded).last);
        await settle(tester, 4);
        final button = _typed('_OriginalColorButton');
        await tester.ensureVisible(button.first);
        await settle(tester, 2);
        final size = tester.getSize(button.first);
        expect(size.height, greaterThanOrEqualTo(44));
        expect(size.width, greaterThanOrEqualTo(44));
        final data = tester
            .getSemantics(find.descendant(of: button.first, matching: find.byType(RichText)))
            .getSemanticsData();
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
      }
      semantics.dispose();
    });
  });

  group('키보드와 화면 낭독기', () {
    testWidgets('낮은 화면에 물리 키보드를 붙여도 기록 저장 단추가 남고, 화면 키보드가 열릴 때만 숨는다', (tester) async {
      await bootScreen(
        tester,
        recordOpener(),
        size: const Size(340, 330),
        collection: {ownedPerfume},
      );
      await openRecordSheet(tester);
      expect(_typed('_SaveButton'), findsOneWidget);

      tester.view
        ..viewPadding = const FakeViewPadding(bottom: 56)
        ..viewInsets = const FakeViewPadding(bottom: 56)
        ..padding = FakeViewPadding.zero;
      await settle(tester, 4);
      expect(_typed('_SaveButton'), findsOneWidget);

      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await settle(tester, 4);
      expect(_typed('_SaveButton'), findsNothing);
      await closeScreen(tester);
    });

    testWidgets("보이지 않는 '맨 위로' 단추에는 Tab이 멈추지 않는다", (tester) async {
      await bootApp(tester, fold8Cover, seeded: false);
      await tester.tap(find.byIcon(Icons.local_florist_outlined).last);
      await settle(tester);
      await tester.tap(find.text('내 컬렉션').last);
      await settle(tester);
      final toTop = find.byKey(const ValueKey('catalog_to_top'));
      expect(toTop, findsOneWidget);
      for (var i = 0; i < 30; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await settle(tester, 1);
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused == null) continue;
        expect(
          find.ancestor(of: find.byElementPredicate((e) => e == focused), matching: toTop),
          findsNothing,
        );
      }
      await closeScreen(tester);
    });

    testWidgets('병 모양·부위 칩·일기 사진·홈 아바타가 이름 있는 단추로 읽힌다', (tester) async {
      final semantics = tester.ensureSemantics();
      await bootScreen(tester, const CustomPerfumeScreen());
      await tester.scrollUntilVisible(
        shown('출시 연도'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester, 2);
      final shapes = [
        for (final name in ['기본 병', '길쭉한 병', '둥근 병', '네모난 병'])
          semanticsNamed(tester, name).single.getSemanticsData(),
      ];
      expect([for (final d in shapes) d.flagsCollection.isButton], everyElement(isTrue));
      expect(
        [for (final d in shapes) d.flagsCollection.isSelected],
        [Tristate.isTrue, Tristate.isFalse, Tristate.isFalse, Tristate.isFalse],
      );
      expect([for (final d in shapes) d.hasAction(SemanticsAction.tap)], everyElement(isTrue));
      await closeScreen(tester);

      await bootScreen(tester, PerfumeDetailScreen(perfume: perfumeById(ownedPerfume)!));
      await tester.ensureVisible(_typed('_GuideSpotChip').first);
      await settle(tester, 2);
      final chip = tester.getSemantics(_typed('_GuideSpotChip').first).getSemanticsData();
      expect(chip.flagsCollection.isButton, isTrue);
      expect(chip.flagsCollection.isSelected, Tristate.isFalse);
      await closeScreen(tester);

      final c = await bootScreen(tester, const HomeScreen(), collection: {ownedPerfume});
      c
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'photo-log',
              perfumeId: ownedPerfume,
              sprayedAt: DateTime.now(),
              occasion: Occasion.goingOut,
              points: const {BodyPart.wristL: 1},
              photoAsset: 'assets/app_icon.webp',
            ),
          );
      await settle(tester, 4);
      final customize = semanticsNamed(tester, RegExp('꾸미기')).first.getSemanticsData();
      expect(customize.flagsCollection.isButton, isTrue);
      expect(customize.hasAction(SemanticsAction.tap), isTrue);
      for (var i = 0; i < 4 && find.byType(LogTile).evaluate().isEmpty; i++) {
        await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -350));
        await settle(tester, 2);
      }
      final photo = semanticsNamed(tester, '사진 크게 보기').single.getSemanticsData();
      expect(photo.flagsCollection.isButton, isTrue);
      expect(photo.hasAction(SemanticsAction.tap), isTrue);
      await closeScreen(tester);
      semantics.dispose();
    });

    testWidgets('직접 등록한 향수의 병 그림은 빈 이름 없이 읽힌다', (tester) async {
      final semantics = tester.ensureSemantics();
      final custom = Perfume.fromJson({
        ...perfumeById(ownedPerfume)!.toJson(),
        'id': 'custom-1',
        'brand': '',
        'brand_ko': '',
        'name': '',
        'name_ko': '할머니 향수',
      });
      expect(custom.nameLocal, '할머니 향수');
      for (final lang in AppLang.values) {
        await bootScreen(
          tester,
          Center(child: PerfumeImage(perfume: custom, size: 80, sample: true)),
          lang: lang,
        );
        final label = [
          for (final node in semanticsNodes(tester))
            if (node.getSemanticsData().label.contains('할머니 향수')) node.getSemanticsData().label,
        ].single;
        expect(plain(label), tr('할머니 향수 샘플', '할머니 향수 sample', '할머니 향수 のサンプル'));
        await closeScreen(tester);
      }
      semantics.dispose();
    });
  });

  group('잇따라 눌러도 한 번만', () {
    testWidgets('직접 등록은 하나만 등록하고 그 화면만 닫는다', (tester) async {
      final c = await bootScreen(
        tester,
        opener((context) => Navigator.of(context).push(CustomPerfumeScreen.route())),
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, 'Dup Oud');
      await settle(tester, 2);
      tester.widget<FilledButton>(find.byType(FilledButton).last)
        ..onPressed!()
        ..onPressed!();
      await settle(tester, 6);
      expect(c.read(customPerfumesProvider), hasLength(1));
      expect(find.byType(CustomPerfumeScreen), findsNothing);
      expect(find.text('open'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('기록하다 향수를 고르면 기록 창으로 돌아온다', (tester) async {
      await bootScreen(tester, recordOpener(), collection: {ownedPerfume});
      await openRecordSheet(tester);
      await tester.tap(find.byKey(const Key('spray_preset_wrists')));
      await settle(tester, 3);
      await tester.tap(find.text('추가'));
      await settle(tester);
      tester.widget<FilledButton>(find.byType(FilledButton).first)
        ..onPressed!()
        ..onPressed!();
      await settle(tester, 6);
      expect(find.text('어떻게 담을까요?', skipOffstage: false), findsOneWidget);
      await tester.tap(find.text('본품'));
      await settle(tester, 6);
      expect(find.byType(AddPerfumeScreen), findsNothing);
      expect(find.byType(RecordSheet), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('고치기에서 부위를 확인하면 고치기 창으로 돌아온다', (tester) async {
      for (final change in [true, false]) {
        final log = _log('spots', DateTime.now().subtract(const Duration(hours: 2)));
        final c = await bootScreen(
          tester,
          opener((context) => showEditLogSheet(context, log)),
          collection: {ownedPerfume},
        );
        c.read(logsProvider.notifier).add(log);
        await tester.tap(find.text('open'));
        await settle(tester);
        await tester.tap(find.text('향수와 뿌린 곳'));
        await settle(tester);
        expect(find.byType(RecordSheet), findsNWidgets(2));
        if (change) {
          await tester.tap(find.byKey(const Key('spray_preset_neck')));
          await settle(tester, 3);
        }
        tester.widget<FilledButton>(
            find.ancestor(of: find.text('확인'), matching: find.byType(FilledButton)),
          )
          ..onPressed!()
          ..onPressed!();
        await settle(tester, 6);
        expect(find.byType(RecordSheet), findsOneWidget, reason: '바꿈: $change');
        await closeScreen(tester);
      }
    });
  });

  testWidgets('레이어링 향수를 찾지 못하면 없다고 알려 준다', (tester) async {
    for (final (lang, message) in const [
      (AppLang.ko, '찾는 향수가 없어요'),
      (AppLang.en, 'No perfumes found'),
      (AppLang.ja, '見つかりませんでした'),
    ]) {
      await bootScreen(
        tester,
        recordOpener(),
        lang: lang,
        pro: const ProState(active: true, source: ProSource.store),
        collection: const {ownedPerfume, 'diptyque_philosykos'},
      );
      await openRecordSheet(tester);
      await tester.tap(shown(tr('레이어링', 'Layering', 'レイヤリング')).first);
      await settle(tester, 5);
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: shown(message)), findsNothing);
      await tester.enterText(
        find.descendant(of: sheet, matching: find.byType(TextField)),
        'zzzzzz_no_match',
      );
      await settle(tester, 4);
      expect(find.descendant(of: sheet, matching: shown(message)), findsOneWidget);
      await closeScreen(tester);
    }
  });

  testWidgets('아바타를 꾸미다 나가려 하면 쓰기가 아니라 꾸미기를 이어 가겠냐고 묻는다', (tester) async {
    for (final (lang, keep) in const [
      (AppLang.ko, '계속 꾸미기'),
      (AppLang.en, 'Keep editing'),
      (AppLang.ja, '編集を続ける'),
    ]) {
      await bootScreen(
        tester,
        opener(
          (context) =>
              Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => const AvatarEditorScreen())),
        ),
        lang: lang,
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.casino_outlined).first);
      await settle(tester, 3);
      await tester.binding.handlePopRoute();
      await settle(tester, 4);
      expect(shown(keep), findsOneWidget, reason: lang.name);
      await closeScreen(tester);
    }
  });
}
