import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/day_phrase.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
import 'package:fragrance_diary/widgets/handwritten_text.dart';
import 'package:fragrance_diary/widgets/scent_share_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/screen_boot.dart';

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
    // 실제 손글씨 글꼴로 재야 합니다(글꼴이 없으면 글자마다 폭이 넓은 네모로 재어짐).
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final font = File('assets/fonts/NanumPenScript-Regular.ttf').readAsBytesSync();
      await (FontLoader('NanumPen')..addFont(Future.value(ByteData.sublistView(font)))).load();
    });
    const max = SprayLog.memoMaxLength;
    // (메모, 두 줄로 들어가야 하는지). 손글씨 글꼴에 없는 전각 글자·이모지는 폭이 넓어 작은 글씨 세 줄이 됩니다.
    final memos = {
      '띄어 쓴 글': ('퇴근길 카페에서 라떼 향이랑 섞여서 하루 종일 포근했던 날, 내일도 뿌려', true),
      '붙여 쓴 글': ('가나다라마바사아자차' * 4, true),
      '영어': ('Smelled like rain and coffee all evening', true),
      '일본어': ('香水の香りがふんわり' * 4, false),
      '하트 이모지': ('❤️' * max, false),
      '가족 이모지': ('👩‍👩‍👦' * max, false),
    };
    // 폭 320 폰의 일기장 카드, 360 폰의 일기장 카드, 9:16 공유 카드.
    for (final (where, width, size) in const [
      ('일기장 320', 204.0, 19.0),
      ('일기장 360', 244.0, 19.0),
      ('공유 카드', 234.0, 18.0),
    ]) {
      for (final MapEntry(key: name, value: (memo, twoLines)) in memos.entries) {
        test('$where · $name: 40자를 모두 폭 안에, 두 줄 높이 안에 그린다', () {
          expect(memo.characters.length, inInclusiveRange(max - 3, max));
          final layout = debugHandwrittenLayout(memo, fontSize: size, width: width, maxLines: 2);
          final letters = memo.replaceAll(' ', '').characters.length;
          expect(layout.spans, hasLength(letters), reason: '빠지거나 쪼개진 글자가 없다');
          for (final (left, right) in layout.spans) {
            expect(left, greaterThanOrEqualTo(0));
            expect(right, lessThanOrEqualTo(width + 1));
          }
          // 테스트에는 이모지 글꼴이 없어 묶음 이모지 하나가 네모 여러 개로 재어집니다.
          if (name == '가족 이모지') return;
          // 줄 높이 1.28배 두 줄 + 아래 여유 0.3배. 메모가 길어져도 사진·장면 자리를 뺏지 않습니다.
          expect(layout.height, lessThanOrEqualTo((2 * 1.28 + 0.3) * size + 2));
          if (!twoLines) return;
          final lines = [
            for (final scale in const [1.0, 0.9, 0.8, 0.7])
              for (final n in const [1, 2, 3])
                if (((n * 1.28 + 0.3) * size * scale - layout.height).abs() < 0.01) n,
          ];
          expect(lines.single, lessThanOrEqualTo(2));
        });
      }
    }
  });

  testWidgets('메모 입력칸은 두 줄로 시작해 넓은 글자도 다 보이게 늘어나고 40자에서 멈춘다', (tester) async {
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
    final empty = tester.getSize(field).height;
    await tester.enterText(field, '가');
    await tester.pumpAndSettle();
    expect(tester.getSize(field).height, empty, reason: '적기 시작해도 화면이 밀리지 않는다');

    await tester.enterText(field, '${'❤️' * (SprayLog.memoMaxLength + 5)}\n');
    await tester.pumpAndSettle();
    final text = tester.widget<TextField>(field).controller!.text;
    expect(text.characters.length, SprayLog.memoMaxLength);
    expect(text, isNot(contains('\n')));
    expect(tester.getSize(field).height, greaterThan(empty));
    expect(tester.takeException(), isNull);
  });

  Future<void> openShareCard(
    WidgetTester tester,
    SprayLog log, {
    List<SprayLog> diary = const [],
    bool dark = false,
  }) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    // 폰의 글자 크기를 키워도 내보내는 그림은 같아야 합니다.
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues({
      LogsController.storageKey: jsonEncode([for (final l in diary) l.toJson()]),
      diarySamplesSeededKey: true,
      diaryTwoMonthSeededKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: (dark ? AppTheme.dark : AppTheme.light)(AppPreset.values.first),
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

  Finder onPoster(String type, String text) => find.descendant(
    of: find.byWidgetPredicate((w) => w.runtimeType.toString() == type),
    matching: shownText(text),
  );

  /// 카드의 한 줄. 글꼴 폭에 따라 두 줄로 나뉘기도 해서, 줄바꿈을 걷어 내고 [phrase]와 견줍니다.
  String shownPhrase(WidgetTester tester, String phrase) => tester
      .widgetList<RichText>(
        find.descendant(
          of: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_PosterPhrase'),
          matching: find.byType(RichText),
        ),
      )
      .map((w) => plain(w.text.toPlainText()).replaceAll('\n', phrase.contains(' ') ? ' ' : ''))
      .single;

  // 12-24 사용자 요청: 공유한 그림만 봐도 어느 앱인지 알 수 있고, 기록 탭의 한 줄이 그대로 보여야 합니다.
  for (final lang in AppLang.values) {
    testWidgets('기록 카드에 AROMEMO와 기록 탭의 그날 한 줄이 들어간다 (${lang.name})', (tester) async {
      L.current = lang;
      addTearDown(() => L.current = AppLang.ko);
      final log = _log(photoAsset: _photo);
      final phrase = dayPhraseFor([log], perfumeById)!.text;
      await openShareCard(tester, log, diary: [log]);
      const card = '_LogPoster9x16';
      expect(onPoster(card, 'AROMEMO'), findsOneWidget);
      expect(onPoster(card, 'My Fragrance Diary'), findsOneWidget);
      // 두 줄로 나뉘어도 빠지는 글자 없이 보입니다.
      expect(shownPhrase(tester, phrase), phrase);
      // 장소는 해시태그 줄에 한 번만.
      expect(onPoster(card, '#${trData('카페')}'), findsOneWidget);
    });
  }

  testWidgets('같은 날 기록이 여러 장이면 공유 카드도 기록 탭처럼 그날의 한 줄을 보인다', (tester) async {
    final small = _log();
    final main = SprayLog(
      id: 'main',
      perfumeId: 'byredo_blanche',
      sprayedAt: DateTime(2026, 12, 12, 20),
      occasion: Occasion.beforeDate,
      points: const {BodyPart.neckL: 3},
      tags: const ['행복함'],
    );
    final other = SprayLog(
      id: 'other',
      perfumeId: 'pdm_delina',
      sprayedAt: DateTime(2026, 12, 11, 20),
      occasion: Occasion.beforeDate,
      points: const {BodyPart.neckL: 5},
    );
    final phrase = dayPhraseFor([small, main], perfumeById)!.text;
    expect(phrase, isNot(dayPhraseFor([small], perfumeById)!.text));
    expect(dayPhraseOn(small.sprayedAt, [other, main, small], perfumeById)!.text, phrase);
    await openShareCard(tester, small, diary: [other, main, small]);
    expect(shownPhrase(tester, phrase), phrase);
  });

  testWidgets('장소를 고르지 않은 기록: 장면을 그린 카드에만 장소를 적고, 사진 카드에는 적지 않는다', (tester) async {
    SprayLog log({String? photo}) => SprayLog(
      id: 'noplace',
      perfumeId: 'creed_aventus',
      sprayedAt: DateTime(2026, 12, 12, 9),
      occasion: Occasion.goingOut,
      points: const {BodyPart.neckL: 1},
      tags: const ['행복함', '생일'],
      photoAsset: photo,
    );
    await openShareCard(tester, log(photo: _photo));
    expect(onPoster('_LogPoster9x16', '#드레스룸'), findsNothing);
    expect(onPoster('_LogPoster9x16', '#행복함'), findsOneWidget);
    expect(onPoster('_LogPoster9x16', '#생일'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await openShareCard(tester, log());
    expect(onPoster('_LogPoster9x16', '#드레스룸'), findsOneWidget);
  });

  testWidgets('카탈로그에 없는 향수의 기록은 한 줄 없이 날짜와 AROMEMO만 보인다', (tester) async {
    final log = SprayLog(
      id: 'gone',
      perfumeId: 'gone_perfume',
      sprayedAt: DateTime(2026, 12, 12, 20),
      occasion: Occasion.bedtime,
      points: const {BodyPart.neckL: 1},
    );
    await openShareCard(tester, log, dark: true);
    expect(onPoster('_LogPoster9x16', '12월 12일'), findsOneWidget);
    expect(onPoster('_LogPoster9x16', 'AROMEMO'), findsOneWidget);
  });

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
      expect(onPoster('_StatsPoster9x16', 'AROMEMO'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('9:16 카드는 사진이 없으면 다이어리와 같은 장면을 넓게 담는다', (tester) async {
    await openShareCard(tester, _log());
    final scene = tester.renderObject<RenderBox>(find.byType(DiarySceneView)).size;
    expect(scene.width / scene.height, greaterThan(0.8));
  });
}
