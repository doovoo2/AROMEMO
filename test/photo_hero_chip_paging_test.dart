import 'dart:ui' show PointerDeviceKind, Size;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/catalog/catalog_screen.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/screen_boot.dart' show pickCatalogSort;

// 1×1 PNG(사용자가 첨부한 사진 대신).
const _pngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

Future<void> _pump(WidgetTester tester, Widget child, {Size size = const Size(390, 844)}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        theme: AppTheme.light(AppPreset.floral),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 800));
}

SprayLog _log({String? photoBase64}) => SprayLog(
  id: 'photo-hero',
  perfumeId: sampleCatalog.first.id,
  sprayedAt: DateTime(2026, 12, 5, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.wristL: 2},
  photoBase64: photoBase64,
);

final _pills = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SubFilterPill');

/// 브랜드 구분 칩(전체·니치·디자이너·중동·아시아) 줄의 아래쪽.
double _tierBottom(WidgetTester tester) =>
    tester.getRect(find.text(tr('중동·아시아', 'Middle East · Asia')).first).bottom;

/// 브랜드 구분 줄 아래(2차 필터 영역)에 보이는 칩의 이름과 위치.
List<(String, Rect)> _categoryPills(WidgetTester tester, double below) => [
  for (final e in _pills.evaluate())
    if (tester.getRect(find.byWidget(e.widget)) case final r when r.top > below)
      ((e.widget as dynamic).label as String, r),
];

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 5, 1, 9));
}

Finder _semantic(String label) =>
    find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label);

void main() {
  tearDown(() => L.current = AppLang.ko);

  group('기록 카드: 사진이 있으면 사진이 메인', () {
    testWidgets('사진이 없으면 아바타 장면을 그린다', (tester) async {
      await _pump(tester, SizedBox(height: 640, child: DiaryEntryCard(log: _log())));
      expect(find.byType(DiarySceneView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('사진이 있으면 아바타 대신 원본 해상도 사진을 잘리지 않게, 흐린 배경 위에 올린다', (tester) async {
      await _pump(
        tester,
        SizedBox(
          height: 640,
          child: DiaryEntryCard(log: _log(photoBase64: _pngBase64)),
        ),
      );
      expect(find.byType(DiarySceneView), findsNothing);
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      // 메인 사진: 줄여 읽지 않은 원본(MemoryImage)을 contain으로 담는다.
      final main = images.where((i) => i.image is MemoryImage).toList();
      expect(main, hasLength(1));
      expect(main.single.fit, BoxFit.contain);
      // 배경: 같은 사진을 아주 작게 읽어 cover로 늘린 흐림 배경.
      final backdrop = images
          .where((i) => i.image is ResizeImage && i.fit == BoxFit.cover)
          .toList();
      expect(backdrop, hasLength(1));
      expect((backdrop.single.image as ResizeImage).width, 24);
      expect(backdrop.single.fit, BoxFit.cover);
      expect(tester.takeException(), isNull);
    });
  });

  group('향수 페이지: 2차 필터 칩을 두 줄씩 페이지로', () {
    for (final (lang, width) in [(AppLang.ko, 390.0), (AppLang.en, 360.0)]) {
      testWidgets('${lang.name} $width: 가로로 넘치지 않고 두 줄씩 넘기며 모든 브랜드를 볼 수 있다', (tester) async {
        L.current = lang;
        await _pump(tester, const CatalogScreen(), size: Size(width, 1000));
        await pickCatalogSort(tester, CatalogSort.brand);
        final tierBottom = _tierBottom(tester);
        final brands = categoryFiltersFor(sampleCatalog, CatalogSort.brand).length;
        final next = _semantic(tr('다음 두 줄', 'Next rows'));
        expect(next, findsOneWidget);

        final seen = <String>{};
        var pages = 0;
        while (true) {
          final pills = _categoryPills(tester, tierBottom);
          final rowTops = {for (final (_, r) in pills) r.top.round()};
          expect(rowTops.length, lessThanOrEqualTo(2), reason: 'page $pages');
          for (final (label, r) in pills) {
            expect(r.right, lessThanOrEqualTo(width), reason: label);
            expect(seen.add(label), isTrue, reason: '$label 이 두 페이지에 겹침');
          }
          pages++;
          if (!tester.widget<Semantics>(next).properties.enabled!) break;
          await tester.tap(next);
          await _settle(tester);
        }
        expect(seen.length, brands + 1); // + '모든 브랜드'
        expect(pages, greaterThan(1));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('번호 버튼으로 바로 넘기고, 칩을 골라도 그 페이지에 머물며, 정렬을 바꾸면 첫 페이지로', (tester) async {
      await _pump(tester, const CatalogScreen(), size: const Size(390, 1000));
      await pickCatalogSort(tester, CatalogSort.brand);
      final tierBottom = _tierBottom(tester);
      final firstPage = {for (final (l, _) in _categoryPills(tester, tierBottom)) l};
      expect(firstPage, contains('모든 브랜드'));

      await tester.tap(_semantic('2쪽'));
      await _settle(tester);
      final second = _categoryPills(tester, tierBottom);
      expect({for (final (l, _) in second) l}.intersection(firstPage), isEmpty);
      expect(tester.widget<Semantics>(_semantic('2쪽')).properties.selected, isTrue);

      // 2쪽의 칩을 골라도 2쪽에 그대로 있다.
      final (picked, _) = second.first;
      await tester.tap(find.text(picked).last);
      await _settle(tester);
      expect(tester.widget<Semantics>(_semantic('2쪽')).properties.selected, isTrue);
      expect({for (final (l, _) in _categoryPills(tester, tierBottom)) l}, contains(picked));

      // 정렬을 바꾸면 첫 페이지로 돌아간다.
      await pickCatalogSort(tester, CatalogSort.family);
      await pickCatalogSort(tester, CatalogSort.brand);
      expect({for (final (l, _) in _categoryPills(tester, tierBottom)) l}, firstPage);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('웹·PC에서도 마우스로 끌어 스크롤할 수 있다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          weatherProvider.overrideWith(_StaticWeather.new),
        ],
        child: const FragranceDiaryApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.scrollBehavior!.dragDevices, contains(PointerDeviceKind.mouse));
    expect(app.scrollBehavior!.dragDevices, contains(PointerDeviceKind.touch));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// 페이지 넘김 애니메이션이 끝나고, 나가는 페이지가 트리에서 빠질 때까지.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump(); // 탭 처리 → 애니메이션 시작
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}
