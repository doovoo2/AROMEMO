import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_auth_backend.dart';

/// 접는 휴대폰의 화면 하나: 크기와 시스템이 쓰는 가장자리(논리 픽셀).
class FoldScreen {
  const FoldScreen(this.size, this.padding);

  final Size size;
  final EdgeInsets padding;

  /// 시계·탭 바가 들어가는 오른쪽 칸을 뺀, 내용이 쓸 수 있는 자리.
  Rect get content => padding.deflateRect(Offset.zero & size);
}

/// iPhone Duo는 12-27에 Mac 시뮬레이터(iOS 27.3)에서 잰 값입니다. 오른쪽 84는 시계와 탭 바가 들어가는 칸입니다.
const duoOuter = FoldScreen(Size(466, 678), EdgeInsets.only(right: 84, bottom: 34));
const duoInnerWide = FoldScreen(Size(951, 669), EdgeInsets.only(right: 84, bottom: 34));
const duoInnerTall = FoldScreen(Size(669, 951), EdgeInsets.only(top: 82, bottom: 34));

/// 갤럭시는 화면 화소 수로 짐작한 값입니다.
const fold8Inner = FoldScreen(Size(933, 704), EdgeInsets.only(top: 40, bottom: 24));
const fold8Cover = FoldScreen(Size(416, 657), EdgeInsets.only(top: 40, bottom: 24));
const fold8UltraInner = FoldScreen(Size(752, 835), EdgeInsets.only(top: 40, bottom: 24));
const flip8Main = FoldScreen(Size(411, 960), EdgeInsets.only(top: 40, bottom: 24));
const flip8Cover = FoldScreen(Size(446, 493), EdgeInsets.only(top: 30, bottom: 20));

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

/// 화면을 [screen]으로 바꿉니다. 앱을 띄운 뒤 부르면 접거나 펼 때와 같습니다.
/// [fold]는 반으로 접었을 때의 접힌 선(논리 픽셀)입니다.
void useFoldScreen(WidgetTester tester, FoldScreen screen, {Rect? fold}) {
  FakeViewPadding fake(EdgeInsets p) =>
      FakeViewPadding(left: p.left, top: p.top, right: p.right, bottom: p.bottom);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = screen.size
    ..padding = fake(screen.padding)
    ..viewPadding = fake(screen.padding)
    ..displayFeatures = [
      if (fold != null)
        ui.DisplayFeature(
          bounds: fold,
          type: ui.DisplayFeatureType.fold,
          state: ui.DisplayFeatureState.postureHalfOpened,
        ),
    ];
}

/// 앱 전체를 [screen]에 띄웁니다. [seeded]면 예시 기록이 있는 일기로 시작합니다.
Future<ProviderContainer> bootApp(
  WidgetTester tester,
  FoldScreen screen, {
  AppLang lang = AppLang.ko,
  bool start = false,
  bool seeded = true,
  DateTime? now,
  Map<String, Object> saved = const {},
  List<Override> overrides = const [],
}) async {
  L.current = lang;
  addTearDown(() => L.current = AppLang.ko);
  SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name, ...saved});
  final prefs = await SharedPreferences.getInstance();
  if (seeded && !start) await seedDiarySamplesOnce(prefs, now: now ?? DateTime.now());
  useFoldScreen(tester, screen);
  addTearDown(tester.view.reset);
  final backend = FakeAuthBackend();
  addTearDown(backend.close);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      weatherProvider.overrideWith(_StaticWeather.new),
      ...authTestOverrides(backend),
      if (now != null) diaryClockProvider.overrideWithValue(() => now),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: FragranceDiaryApp(showStartOverride: start),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  return container;
}

/// 스크롤 창 밖으로 잘려 나간 부분을 뺀, 화면에 실제로 보이는 자리.
Rect visibleRect(RenderBox box) {
  var rect = Offset.zero & box.size;
  RenderObject child = box;
  for (RenderObject? parent = box.parent; parent != null; parent = parent.parent) {
    final clip = parent.describeApproximatePaintClip(child);
    final transform = Matrix4.identity();
    parent.applyPaintTransform(child, transform);
    rect = MatrixUtils.transformRect(transform, rect);
    if (clip != null) rect = rect.intersect(clip);
    if (rect.width <= 0 || rect.height <= 0) return Rect.zero;
    child = parent;
  }
  return rect;
}

/// 지금 보이는 글자·그림 단추 가운데 [area] 밖으로 나간 것. [skip] 안에 있는 것은 뺍니다.
List<String> outside(WidgetTester tester, Rect area, {List<Finder> skip = const []}) {
  final skipped = {
    for (final finder in skip)
      for (final e in finder.evaluate()) e.renderObject,
  };
  bool inSkipped(RenderObject box) {
    for (RenderObject? o = box; o != null; o = o.parent) {
      if (skipped.contains(o)) return true;
    }
    return false;
  }

  final found = <String>[];
  for (final element in find.byType(RichText).hitTestable(at: Alignment.centerLeft).evaluate()) {
    final box = element.renderObject! as RenderBox;
    if (inSkipped(box)) continue;
    final rect = visibleRect(box);
    if (rect.isEmpty) continue;
    if (rect.left < area.left - 0.5 || rect.right > area.right + 0.5) {
      final text = (element.widget as RichText).text.toPlainText();
      found.add('"$text" ${rect.left.round()}~${rect.right.round()}');
    }
  }
  return found;
}
