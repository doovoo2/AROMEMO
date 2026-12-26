import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/add_perfume_screen.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/settings/diary_file_buttons.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/screen_boot.dart';

class _LiveColdWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot(
    locationName: '서울',
    tempC: 4,
    humidity: 44,
    windKmh: 9,
    kind: WeatherKind.clear,
    isLiveLocation: false,
    isPlaceholder: false,
    fetchedAt: DateTime(2026, 12, 23, 9),
  );
}

void main() {
  setUpAll(loadKoreanFont);
  tearDown(() => L.current = AppLang.ko);

  group('향수 상세 아래 칸(이 향수 뿌리기)이 내용을 가리지 않는다', () {
    final delina = sampleCatalog.firstWhere((p) => p.id == 'pdm_delina');

    testWidgets('끝까지 내려도 아래 칸이 어떤 글자나 마지막 면책 문구도 가리지 않는다', (tester) async {
      await bootScreen(
        tester,
        PerfumeDetailScreen(perfume: delina),
        size: const Size(390, 844),
        collection: {delina.id},
      );

      final barFinder = find.byKey(const Key('perfume_detail_bottom_bar'));
      expect(barFinder, findsOneWidget);
      // 흐림 효과를 새로 넣지 않았는지 확인합니다.
      expect(find.descendant(of: barFinder, matching: find.byType(BackdropFilter)), findsNothing);

      final barRect = tester.getRect(barFinder);
      final scrollFinder = find.byType(CustomScrollView).first;
      final scrollRect = tester.getRect(scrollFinder);
      expect(
        scrollRect.bottom,
        lessThanOrEqualTo(barRect.top + 0.5),
        reason: '스크롤 영역이 아래 행동 칸 위로 끝나야 합니다',
      );

      // 끝까지 내린 뒤에도 마지막 면책 문구가 아래 칸 위에 완전히 보입니다.
      final scrollable = tester.state<ScrollableState>(find.byType(Scrollable).first);
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await settle(tester, 3);

      final paragraphs = find.descendant(of: scrollFinder, matching: find.byType(RichText));
      for (final e in paragraphs.evaluate()) {
        final box = e.renderObject! as RenderBox;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        // 화면에 보이는 스크롤 내용 중 아래 칸과 겹치는 글자가 없어야 합니다.
        if (rect.bottom > 0 && rect.top < barRect.bottom) {
          expect(
            rect.bottom,
            lessThanOrEqualTo(barRect.top + 0.5),
            reason: '글자가 아래 칸에 가려졌습니다: ${(box as RenderParagraph).text.toPlainText()}',
          );
        }
      }
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });

    testWidgets('밝음·어두움, 4가지 앱 색, 아이폰 아래 여백, 큰 글자, 폴더블에서 넘침·겹침이 없다', (tester) async {
      const cases = <(Brightness, AppPreset, Size, double, double)>[
        (Brightness.light, AppPreset.floral, Size(390, 844), 34, 1.0),
        (Brightness.dark, AppPreset.floral, Size(390, 844), 34, 1.0),
        (Brightness.light, AppPreset.citrus, Size(360, 780), 0, 1.0),
        (Brightness.dark, AppPreset.woody, Size(360, 780), 34, 1.0),
        (Brightness.light, AppPreset.musk, Size(390, 844), 34, 1.6),
        (Brightness.dark, AppPreset.musk, Size(714, 832), 20, 1.0),
        (Brightness.light, AppPreset.woody, Size(832, 714), 20, 1.0),
      ];

      for (final (brightness, preset, size, bottomPad, scale) in cases) {
        SharedPreferences.setMockInitialValues({
          AppLangController.storageKey: AppLang.ko.name,
          PrefsDiaryStore.collectionKey: [delina.id],
        });
        final prefs = await SharedPreferences.getInstance();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.view.padding = FakeViewPadding(top: 44, bottom: bottomPad);
        tester.view.viewPadding = FakeViewPadding(top: 44, bottom: bottomPad);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: MaterialApp(
              theme: brightness == Brightness.dark ? AppTheme.dark(preset) : AppTheme.light(preset),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: PerfumeDetailScreen(perfume: delina),
            ),
          ),
        );
        await settle(tester, 3);

        final barRect = tester.getRect(find.byKey(const Key('perfume_detail_bottom_bar')));
        final scrollRect = tester.getRect(find.byType(CustomScrollView).first);
        expect(scrollRect.bottom, lessThanOrEqualTo(barRect.top + 0.5));
        expect(barRect.bottom, closeTo(size.height, 0.5));
        expect(tester.takeException(), isNull, reason: '$brightness $preset $size x$scale');

        await closeScreen(tester);
      }
    });
  });

  group('영어·일본어 잘림 회귀 방지 (360×780, 390×844)', () {
    for (final lang in const [AppLang.en, AppLang.ja]) {
      for (final size in const [Size(360, 780), Size(390, 844)]) {
        testWidgets(
          '홈 날씨 칩·설명·Top 3 부위·태그가 잘리지 않는다 (${lang.name} ${size.width.toInt()}×${size.height.toInt()})',
          (tester) async {
            // 1) 자리표시자 날씨("Checking weather…" / "天気を確認中…")
            await bootScreen(
              tester,
              const Scaffold(body: HomeScreen()),
              lang: lang,
              size: size,
              collection: const {'mfk_br540_edp', 'pdm_delina', 'diptyque_fleur_de_peau'},
            );
            final checking = shownText(tr('날씨 확인 중…', 'Checking weather…', '天気を確認中…'));
            expect(checking, findsOneWidget);
            expect(tester.renderObject<RenderParagraph>(checking).didExceedMaxLines, isFalse);

            final reason = shownText(
              tr(
                '쌀쌀한 4°에 따뜻한 우디·앰버가 오래 남아요',
                'Warm woods and amber linger in the chilly 4°',
                '肌寒い4°に、あたたかいウッディ・アンバーが長く残ります',
              ),
            );
            expect(reason, findsOneWidget);
            expect(tester.renderObject<RenderParagraph>(reason).didExceedMaxLines, isFalse);

            // Top 3 부위와 태그가 잘리지 않고 글자 크기가 8pt 이상입니다.
            final spotFinder = find.byWidgetPredicate(
              (w) => w is RichText && plain(w.text.toPlainText()).startsWith('💧 '),
            );
            expect(spotFinder, findsNWidgets(3));
            for (final e in spotFinder.evaluate()) {
              final p = e.renderObject! as RenderParagraph;
              expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
              expect(p.text.style?.fontSize ?? 12, greaterThanOrEqualTo(8.0));
            }
            final tagFinder = shownText(tr('포근한 잔향', 'Cozy dry-down', 'やわらかな残り香'));
            expect(tagFinder, findsWidgets);
            for (final e in tagFinder.evaluate()) {
              final p = e.renderObject! as RenderParagraph;
              expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
            }
            await closeScreen(tester);

            // 2) 실제 날씨("4° Clear · Seoul (default)" + 습도 포함 설명)
            await bootScreen(
              tester,
              const Scaffold(body: HomeScreen()),
              lang: lang,
              size: size,
              collection: const {'mfk_br540_edp', 'pdm_delina', 'diptyque_fleur_de_peau'},
              overrides: [weatherProvider.overrideWith(_LiveColdWeather.new)],
            );
            final liveChip = shownText(
              tr('4° 맑음 · 서울(기본)', '4° Clear · Seoul (default)', '4° 晴れ · ソウル（既定）'),
            );
            expect(liveChip, findsOneWidget);
            expect(tester.renderObject<RenderParagraph>(liveChip).didExceedMaxLines, isFalse);

            final liveReason = shownText(
              tr(
                '습도 44% · 쌀쌀한 4°에 따뜻한 우디·앰버가 오래 남아요',
                'Humidity 44% · Warm woods and amber linger in the chilly 4°',
                '湿度44% · 肌寒い4°に、あたたかいウッディ・アンバーが長く残ります',
              ),
            );
            expect(liveReason, findsOneWidget);
            expect(tester.renderObject<RenderParagraph>(liveReason).didExceedMaxLines, isFalse);
            await closeScreen(tester);
          },
        );

        testWidgets(
          '향수 추가 검색 안내와 향수 상세 남은 양 제목이 잘리지 않는다 (${lang.name} ${size.width.toInt()}×${size.height.toInt()})',
          (tester) async {
            await bootScreen(tester, const AddPerfumeScreen(), lang: lang, size: size);
            final hint = shownText(
              tr('브랜드, 향수 이름, 노트로 검색', 'Search brands, perfumes, notes', 'ブランド・香水名・ノートで検索'),
            );
            expect(hint, findsOneWidget);
            expect(tester.renderObject<RenderParagraph>(hint).didExceedMaxLines, isFalse);
            await closeScreen(tester);

            final delina = sampleCatalog.firstWhere((p) => p.id == 'pdm_delina');
            await bootScreen(
              tester,
              PerfumeDetailScreen(perfume: delina),
              lang: lang,
              size: size,
              collection: {delina.id},
            );
            final supplyTitle = shownText(tr('남은 양 예상', 'Estimated amount left', '残量の目安'));
            await tester.scrollUntilVisible(
              supplyTitle,
              240,
              scrollable: find.byType(Scrollable).first,
            );
            await settle(tester, 2);
            expect(tester.renderObject<RenderParagraph>(supplyTitle).didExceedMaxLines, isFalse);
            await closeScreen(tester);
          },
        );
      }
    }

    testWidgets('영어 360×780 기록 카드의 부위 요약이 잘리지 않는다', (tester) async {
      final log = SprayLog(
        id: 't1',
        perfumeId: 'pdm_delina',
        sprayedAt: DateTime(2026, 12, 26, 8, 10),
        occasion: Occasion.beforeWork,
        points: const {BodyPart.neckL: 1, BodyPart.wristL: 1, BodyPart.wristR: 1},
        tags: const ['설레임'],
        memo: 'Morning coffee',
      );
      await bootScreen(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(height: 520, child: DiaryEntryCard(log: log)),
          ),
        ),
        lang: AppLang.en,
        size: const Size(360, 780),
      );
      final parts = shownText('Left neck 1 · Left wrist 1 · Right wrist 1');
      expect(parts, findsOneWidget);
      expect(tester.renderObject<RenderParagraph>(parts).didExceedMaxLines, isFalse);
      await closeScreen(tester);
    });
  });

  testWidgets('iPhone SE(320×568) 일본어 백업 창 제목이 낱말 가운데서 끊기지 않는다', (tester) async {
    final store = await tester.runAsync(() async {
      final tmp = Directory.systemTemp.createTempSync('aromemo_se_ja');
      final db = await DriftDiaryStore.open(
        db: DiaryDatabase(NativeDatabase.memory()),
        photoDir: tmp,
      );
      addTearDown(() async {
        await db.close();
        tmp.deleteSync(recursive: true);
      });
      return db;
    });

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    L.current = AppLang.ja;
    try {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [diaryStoreProvider.overrideWithValue(store!)],
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.floral),
            home: Scaffold(body: diaryFileButtons((_) async {})!),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final rowTitle in const ['バックアップファイルを作る', 'バックアップファイルを開く']) {
        await tester.tap(find.text(rowTitle));
        await tester.pumpAndSettle();

        final dialogTitle = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byWidgetPredicate(
            (w) => w is RichText && plain(w.text.toPlainText()) == rowTitle,
          ),
        );
        expect(dialogTitle, findsOneWidget, reason: rowTitle);
        final paragraph = tester.renderObject<RenderParagraph>(dialogTitle);
        final full = paragraph.text.toPlainText();
        final painter = TextPainter(
          text: paragraph.text,
          textDirection: paragraph.textDirection,
          textScaler: paragraph.textScaler,
        )..layout(maxWidth: paragraph.size.width);
        final lines = <String>[];
        var at = 0;
        while (at < full.length) {
          final range = painter.getLineBoundary(TextPosition(offset: at));
          final end = range.end <= at ? at + 1 : range.end;
          lines.add(plain(full.substring(at, end)).trim());
          at = end;
        }
        painter.dispose();
        // 'ファイル'이나 'バックアップ'이 두 줄로 갈라지지 않아야 합니다.
        for (final line in lines) {
          expect(line.endsWith('ファ'), isFalse, reason: '$rowTitle -> $lines');
          expect(line.endsWith('ファイ'), isFalse, reason: '$rowTitle -> $lines');
          expect(line.startsWith('イル'), isFalse, reason: '$rowTitle -> $lines');
        }
        expect(lines.any((l) => l.contains('ファイル')), isTrue, reason: '$rowTitle -> $lines');
        expect(lines.any((l) => l.contains('バックアップ')), isTrue, reason: '$rowTitle -> $lines');

        await tester.tap(find.text('キャンセル'));
        await tester.pumpAndSettle();
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
