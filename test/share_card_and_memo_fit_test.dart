import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
import 'package:fragrance_diary/widgets/handwritten_text.dart';
import 'package:fragrance_diary/widgets/scent_share_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _photo = 'assets/diary/cafe_latte.jpg';

SprayLog _log({String? photoAsset}) => SprayLog(
  id: 'share',
  perfumeId: 'creed_aventus',
  sprayedAt: DateTime(2026, 12, 12, 14, 20),
  occasion: Occasion.goingOut,
  points: const {BodyPart.neckL: 1},
  tags: const ['카페'],
  memo: '❤️' * SprayLog.memoMaxLength,
  photoAsset: photoAsset,
);

void main() {
  group('손글씨 메모', () {
    const width = 200.0;
    final memos = {
      '붙여 쓴 글': '오늘은정말기분이좋아서향수를두번뿌렸다네',
      '하트 이모지': '❤️' * 20,
      '가족 이모지': '👩‍👩‍👦' * 20,
      '띄어 쓴 글': '라떼 향이랑 잘 어울린 오후 산책길',
    };
    for (final e in memos.entries) {
      test('${e.key}: 20자를 모두 화면 폭 안에 그린다', () {
        for (final maxLines in const [2, 3]) {
          final layout = debugHandwrittenLayout(
            e.value,
            fontSize: 19,
            width: width,
            maxLines: maxLines,
          );
          final letters = e.value.replaceAll(' ', '').characters.length;
          expect(layout.spans, hasLength(letters), reason: '빠지거나 쪼개진 글자가 없다');
          for (final (left, right) in layout.spans) {
            expect(left, greaterThanOrEqualTo(0));
            expect(right, lessThanOrEqualTo(width + 1));
          }
        }
      });
    }
  });

  testWidgets('메모 입력칸은 긴 메모가 다 보이게 늘어나고 20자에서 멈춘다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(360, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          home: Scaffold(body: RecordSheet(initial: perfumeById('byredo_blanche'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.byWidgetPredicate(
      (w) => w is TextField && w.maxLength == SprayLog.memoMaxLength,
    );
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.enterText(field, '가');
    await tester.pumpAndSettle();
    final oneLine = tester.getSize(field).height;

    await tester.enterText(field, '${'가나다라마' * 5}\n');
    await tester.pumpAndSettle();
    final text = tester.widget<TextField>(field).controller!.text;
    expect(text.characters.length, SprayLog.memoMaxLength);
    expect(text, isNot(contains('\n')));
    expect(tester.getSize(field).height, greaterThan(oneLine));
    expect(tester.takeException(), isNull);
  });

  Future<void> openShareCard(WidgetTester tester, SprayLog log) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    // 폰의 글자 크기를 키워도 내보내는 그림은 같아야 합니다.
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.values.first),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showLogShareCardSheet(context, log: log),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    final poster = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_LogPoster9x16');
    expect(tester.getSize(poster), isNot(Size.zero));
    expect(tester.renderObject<RenderBox>(poster).size, const Size(270, 480));
    expect(tester.takeException(), isNull);
  }

  testWidgets('9:16 카드는 첨부 사진을 원본 비율 그대로 담는다', (tester) async {
    await openShareCard(tester, _log(photoAsset: _photo));
    final photo = find.byWidgetPredicate(
      (w) => w is Image && w.fit == BoxFit.contain && w.image is AssetImage,
    );
    final raw = tester.widget<RawImage>(
      find.descendant(of: photo.first, matching: find.byType(RawImage)),
    );
    final box = tester.renderObject<RenderBox>(photo.first).size;
    expect(raw.image, isNotNull);
    expect(box.width / box.height, closeTo(raw.image!.width / raw.image!.height, 0.02));
    expect(find.byType(DiarySceneView), findsNothing);
  });

  // iOS 시뮬레이터 점검(12-22): iPhone SE(375×667)에서 결산 카드 TOP 3 영역이 13~23px 넘쳤습니다.
  for (final lang in AppLang.values) {
    testWidgets('작은 폰(375×667)에서도 결산 카드가 넘치지 않는다 (${lang.name})', (tester) async {
      L.current = lang;
      addTearDown(() => L.current = AppLang.ko);
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime(2026, 12, 22, 21);
      final perfumes = sampleCatalog.take(3).toList();
      final logs = [
        for (var i = 0; i < 6; i++)
          SprayLog(
            id: 'l$i',
            perfumeId: perfumes[i % 3].id,
            sprayedAt: now.subtract(Duration(days: i)),
            occasion: Occasion.goingOut,
            points: const {BodyPart.neckL: 2},
          ),
      ];
      final report = computeScentStats(
        logs: logs,
        catalogById: {for (final p in sampleCatalog) p.id: p},
        ownedIds: {for (final p in perfumes) p.id},
        range: StatsRange.lastWeek,
        now: now,
      );
      expect(report.topPerfumes, hasLength(3));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.values.first),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showStatsShareCardSheet(context, report: report),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      final poster = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_StatsPoster9x16');
      expect(tester.renderObject<RenderBox>(poster).size, const Size(306, 544));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('9:16 카드는 사진이 없으면 다이어리와 같은 장면을 넓게 담는다', (tester) async {
    await openShareCard(tester, _log());
    final scene = tester.renderObject<RenderBox>(find.byType(DiarySceneView)).size;
    expect(scene.width / scene.height, greaterThan(0.8));
  });
}
