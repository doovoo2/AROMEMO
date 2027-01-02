import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

/// UI/UX 점검(12-23)에서 고친 것: 처음 켠 사람의 첫 기록, 통계의 '회', 일기 종이 줄, 흐린 글자, 담지 않은 향수.
class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

const _owned = 'creed_aventus';
final _weather = weatherProvider.overrideWith(_StaticWeather.new);
final _other = sampleCatalog.firstWhere((p) => p.id != _owned);

SprayLog _log(
  String id,
  String perfumeId,
  int sprays, {
  DateTime? at,
  List<String> tags = const [],
}) => SprayLog(
  id: id,
  perfumeId: perfumeId,
  sprayedAt: at ?? DateTime.now(),
  occasion: Occasion.beforeWork,
  points: {BodyPart.chest: sprays},
  memo: '담요 속 책 한 권',
  tags: tags,
);

double _luminance(Color c) => c.computeLuminance();

double _contrast(Color a, Color b) {
  final (x, y) = (_luminance(a), _luminance(b));
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  setUpAll(loadKoreanFont);

  group('처음 켠 사람', () {
    testWidgets('홈의 큰 버튼이 향수 담기로 시작하고, 고르면 그 향수로 바로 기록한다', (tester) async {
      final c = await bootScreen(tester, const HomeScreen(), pro: free, overrides: [_weather]);
      expect(find.text('지금 향수 뿌리기'), findsNothing);
      await tester.tap(find.text('내 향수 담기'));
      await settle(tester);
      expect(find.byType(AddPerfumeScreen), findsOneWidget);
      expect(shownText('바로 기록해요'), findsOneWidget);
      expect(find.byType(RecordSheet), findsNothing);

      await tester.tap(find.text('선택').first);
      await settle(tester);
      await tester.tap(find.text('본품'));
      await settle(tester);
      final sheet = tester.widget<RecordSheet>(find.byType(RecordSheet));
      expect(c.read(collectionProvider), {sheet.initial!.id});
      expect(find.byType(AlertDialog), findsNothing);
      await closeScreen(tester);
    });

    testWidgets('고르지 않고 돌아오면 고를 것이 없는 기록 시트를 열지 않는다', (tester) async {
      final c = await bootScreen(tester, const HomeScreen(), pro: free, overrides: [_weather]);
      await tester.tap(find.text('내 향수 담기'));
      await settle(tester);
      await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
      await settle(tester);
      expect(find.byType(RecordSheet), findsNothing);
      expect(c.read(collectionProvider), isEmpty);

      c.read(collectionProvider.notifier).add(_owned);
      await settle(tester);
      expect(find.text('내 향수 담기'), findsNothing);
      await tester.tap(find.text('지금 향수 뿌리기'));
      await settle(tester);
      expect(find.byType(AddPerfumeScreen), findsNothing);
      expect(find.byType(RecordSheet), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('빈 기록 탭에서 바로 첫 기록을 시작할 수 있다', (tester) async {
      final c = await bootScreen(tester, const HistoryScreen(), pro: free);
      await tester.tap(find.text('내 향수 담기'));
      await settle(tester);
      expect(find.byType(AddPerfumeScreen), findsOneWidget);
      await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
      await settle(tester);

      c.read(collectionProvider.notifier).add(_owned);
      await settle(tester);
      await tester.tap(find.text('첫 기록 남기기'));
      await settle(tester);
      expect(find.byType(RecordSheet), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('빈 화면 안내가 작은 폰·큰 글씨·3개 언어에서 넘치지 않는다', (tester) async {
      for (final lang in AppLang.values) {
        for (final (size, text) in const [
          (Size(320, 568), 1.0),
          (Size(360, 640), 1.3),
          (Size(412, 891), 2.0),
        ]) {
          for (final collection in [
            const <String>{},
            const {_owned},
          ]) {
            final where = '$lang $size $text ${collection.length}';
            for (final screen in [
              const HistoryScreen(),
              const HomeScreen(),
              const AddPerfumeScreen(pickMode: true),
            ]) {
              await bootScreen(
                tester,
                screen,
                lang: lang,
                collection: collection,
                pro: free,
                size: size,
                text: text,
                overrides: [_weather],
              );
              expect(tester.takeException(), isNull, reason: '$where $screen');
              await closeScreen(tester);
            }
          }
        }
      }
    });
  });

  test('가장 많이 뿌린 향수는 기록 수가 아니라 뿌린 횟수로 세고, 다른 숫자와 맞는다', () {
    final now = DateTime(2026, 12, 23, 20);
    final report = computeScentStats(
      logs: [
        _log('a', _owned, 6, at: now.subtract(const Duration(days: 1))),
        _log('b', _other.id, 1, at: now.subtract(const Duration(days: 2))),
        _log('c', _other.id, 1, at: now.subtract(const Duration(days: 3))),
      ],
      catalogById: {for (final p in sampleCatalog) p.id: p},
      ownedIds: const {_owned},
      range: StatsRange.lastWeek,
      now: now,
    );
    expect(report.topPerfumes.map((s) => s.perfume.id), [_owned, _other.id]);
    expect(report.topPerfumes.map((s) => s.sprayCount), [6, 2]);
    expect(report.topPerfumes.map((s) => s.wearCount), [1, 2]);
    expect(report.topPerfumes.first.share, closeTo(0.75, 0.001));
    expect(
      report.topPerfumes.fold<int>(0, (sum, s) => sum + s.sprayCount),
      report.totalSprays,
      reason: '위쪽 총 분사와 같아야 합니다',
    );
  });

  testWidgets('일기 종이의 줄이 글자를 지나가지 않는다', (tester) async {
    for (final height in [640.0, 520.0]) {
      await bootScreen(
        tester,
        Center(
          child: SizedBox(
            width: 340,
            height: height,
            child: DiaryEntryCard(log: _log('l', _owned, 2, tags: const ['차분함', '혼자 시간'])),
          ),
        ),
        collection: const {_owned},
      );
      Finder type(String name) => find.byWidgetPredicate((w) => w.runtimeType.toString() == name);
      final gaps = [
        for (final e in type('_RuledGap').evaluate()) tester.getRect(find.byWidget(e.widget)),
      ];
      final scene = tester.getRect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter.runtimeType.toString() == '_RuledPaper',
        ),
      );
      expect(gaps, hasLength(3));
      var checked = 0;
      for (final e
          in find
              .descendant(of: find.byType(DiaryEntryCard), matching: find.byType(RichText))
              .evaluate()) {
        final text = tester.getRect(find.byWidget(e.widget));
        // 장면 위의 도장은 그림 위에 찍히므로 줄과 상관없습니다.
        if (scene.contains(text.center)) continue;
        checked++;
        expect(text.overlaps(scene), isFalse, reason: '$height ${e.widget}');
        for (final gap in gaps) {
          // 줄은 빈칸 한가운데 1px입니다.
          final line = Rect.fromCenter(center: gap.center, width: gap.width, height: 1);
          expect(text.overlaps(line), isFalse, reason: '$height ${e.widget}');
        }
      }
      expect(checked, greaterThanOrEqualTo(6));
      await closeScreen(tester);
    }
  });

  group('작은 글자의 대비', () {
    test('일기 종이의 연한 글자는 모든 색 테마에서 4.5 이상', () {
      for (final preset in AppPreset.values) {
        for (final brightness in Brightness.values) {
          final p = preset.palette(brightness);
          for (final paper in [p.paper, Color.lerp(p.paper, p.paperLine, 0.18)!]) {
            expect(
              _contrast(p.inkSoft, paper),
              greaterThanOrEqualTo(4.5),
              reason: '$preset $brightness',
            );
          }
        }
      }
    });

    test('날씨 추천 1·2·3위 글자와 배지 글자는 모든 색 테마에서 4.5 이상', () {
      for (final preset in AppPreset.values) {
        for (final brightness in Brightness.values) {
          final p = preset.palette(brightness);
          final dark = brightness == Brightness.dark;
          final card = Color.alphaBlend(p.surface, p.bgBottom);
          for (var rank = 1; rank <= 3; rank++) {
            final ink = p.rankInk(rank, brightness);
            final tint = rank == 1
                ? p.accent.withValues(alpha: 0.08)
                : (dark ? Colors.white : Colors.black).withValues(alpha: 0.035);
            final where = '$preset $brightness $rank';
            expect(
              _contrast(ink, Color.alphaBlend(tint, card)),
              greaterThanOrEqualTo(4.5),
              reason: where,
            );
            expect(
              _contrast(ink, dark ? p.paper : Colors.white),
              greaterThanOrEqualTo(4.5),
              reason: '배지 $where',
            );
          }
        }
      }
    });
  });

  group('향수 상세', () {
    testWidgets('담지 않은 향수는 남은 양을 숨기고, 큰 버튼으로 담으면 뿌리기로 바뀐다', (tester) async {
      final c = await bootScreen(
        tester,
        PerfumeDetailScreen(perfume: _other),
        pro: free,
        collection: const {_owned},
        size: const Size(390, 5000),
      );
      expect(find.text('남은 양 예상'), findsNothing);
      expect(find.text('이 향수 뿌리기'), findsNothing);
      await tester.tap(find.text('컬렉션에 담기'));
      await settle(tester);
      await tester.tap(find.text('본품'));
      await settle(tester);
      expect(c.read(collectionProvider), {_owned, _other.id});
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(RecordSheet), findsNothing);
      expect(find.text('남은 양 예상'), findsOneWidget);
      expect(find.text('이 향수 뿌리기'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('PRO도 먼저 담기이고, 내 병(남은 양 예상)은 컬렉션에 담은 뒤에 보인다', (tester) async {
      final c = await bootScreen(
        tester,
        PerfumeDetailScreen(perfume: _other),
        pro: paid,
        size: const Size(390, 5000),
      );
      expect(find.text('컬렉션에 담기'), findsOneWidget);
      expect(find.text('남은 양 예상'), findsNothing);
      c.read(logsProvider.notifier).add(_log('l', _other.id, 2));
      await settle(tester);
      // 12-26 결정: 내 병(남은 양 예상 포함)은 컬렉션에 담은 향수에만 보입니다.
      expect(find.text('남은 양 예상'), findsNothing);
      c.read(collectionProvider.notifier).add(_other.id);
      await settle(tester);
      expect(find.text('남은 양 예상'), findsOneWidget);
      await closeScreen(tester);
    });

    testWidgets('무료 한도가 모두 찼으면 바로 PRO를 안내한다', (tester) async {
      final eight = [for (final p in sampleCatalog.where((p) => p.id != _other.id).take(8)) p.id];
      final five = eight.take(5).toSet();
      final three = eight.skip(5).toSet();
      final c = await bootScreen(
        tester,
        PerfumeDetailScreen(perfume: _other),
        pro: free,
        collection: {...five, ...three},
      );
      for (final id in three) {
        c
            .read(bottleSettingsProvider.notifier)
            .set(id, const BottleSetting(kind: BottleKind.sample));
      }
      await tester.tap(find.text('컬렉션에 담기'));
      await settle(tester);
      expect(find.byKey(const ValueKey('paywall-close')), findsOneWidget);
      expect(c.read(collectionProvider), {...five, ...three});
      await closeScreen(tester);
    });
  });
}
