import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/spray_guide.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';
import 'package:fragrance_diary/widgets/spray_guide_diagram.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 1×1 PNG.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

/// 네트워크 없이 계절 기본 날씨만 돌려줍니다.
class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 5, 1, 9));
}

Widget _guide({bool dual = true}) {
  final perfume = perfumeById(dual ? 'dior_miss_dior_parfum' : 'creed_aventus')!;
  return MaterialApp(
    home: Scaffold(
      body: SprayGuideDiagram(
        avatar: const Avatar(),
        guide: sprayGuideFor(perfume, DateTime(2026, 4, 1)),
        accent: Colors.purple,
      ),
    ),
  );
}

/// [finder] 위젯의 바로 위 부모 위젯.
Widget _parentOf(WidgetTester tester, Finder finder) {
  Widget? parent;
  tester.element(finder).visitAncestorElements((e) {
    parent = e.widget;
    return false;
  });
  return parent!;
}

/// [finder]에서 위로 올라가며 처음 만나는 [T] 위젯의 바로 위 부모 위젯.
Widget _parentOfNearest<T extends Widget>(WidgetTester tester, Finder finder) {
  Element? nearest;
  tester.element(finder).visitAncestorElements((e) {
    if (e.widget is! T) return true;
    nearest = e;
    return false;
  });
  Widget? parent;
  nearest!.visitAncestorElements((e) {
    parent = e.widget;
    return false;
  });
  return parent!;
}

/// 120Hz 화면에서 [time] 동안 새로 그린 횟수.
Future<int> _framesIn(WidgetTester tester, Duration time) async {
  var frames = 0;
  for (var us = 0; us < time.inMicroseconds; us += 8333) {
    await tester.binding.delayed(const Duration(microseconds: 8333));
    if (!tester.binding.hasScheduledFrame) continue;
    frames++;
    await tester.pump();
  }
  return frames;
}

void _reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
    disableAnimations: true,
  );
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  group('성능 점검(2026-12-05)', () {
    testWidgets('내 병 사진은 줄여 풀지 않고, 원본 한 장을 모든 크기가 함께 쓴다(정사각·가로 사진 흐림 방지)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      final perfume = sampleCatalog.first;
      c.read(perfumePhotosProvider.notifier).set(perfume.id, _png);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            home: Row(
              children: [
                PerfumeImage(perfume: perfume, size: 30),
                PerfumeImage(perfume: perfume, size: 220),
              ],
            ),
          ),
        ),
      );
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(2));
      for (final image in images) {
        // ResizeImage(cacheWidth)로 상자 너비만큼만 풀면 cover로 채울 때 세로가 모자라 흐려집니다.
        expect(image.image, isA<MemoryImage>());
      }
      // 같은 키라서 크기가 달라도 한 번만 디코딩해 함께 씁니다.
      expect(images.first.image, images.last.image);
    });

    testWidgets('분사 가이드: 펄스가 도는 동안 신체 그림은 다시 만들지 않고, 도식만 따로 다시 그린다', (tester) async {
      await tester.pumpWidget(_guide());
      await tester.pump(const Duration(milliseconds: 16));
      final before = tester.widgetList<AvatarView>(find.byType(AvatarView)).toList();
      expect(before, hasLength(2)); // 앞·뒤 동시 가이드

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      final after = tester.widgetList<AvatarView>(find.byType(AvatarView)).toList();
      expect(after, hasLength(2));
      for (var i = 0; i < before.length; i++) {
        expect(identical(before[i], after[i]), isTrue, reason: '펄스 프레임마다 아바타를 다시 만들면 안 됨');
      }
      // 펄스 층 1개 + 앞·뒤 그림 2개가 화면의 나머지와 따로 그려집니다.
      expect(
        find.descendant(of: find.byType(SprayGuideDiagram), matching: find.byType(RepaintBoundary)),
        findsAtLeastNWidgets(3),
      );
    });

    testWidgets('분사 가이드: 펄스는 초당 30번만 움직이다 멈추고, 동작 줄이기에서는 움직이지 않는다', (tester) async {
      await tester.pumpWidget(_guide(dual: false));
      final moving = await _framesIn(tester, const Duration(seconds: 1));
      expect(moving, inInclusiveRange(20, 32)); // 120Hz로 세어도 30번 안팎
      await _framesIn(tester, const Duration(seconds: 14));
      expect(await _framesIn(tester, const Duration(seconds: 2)), 0); // 세 번 숨 쉬고 쉼

      await tester.pumpWidget(const SizedBox());
      _reduceMotion(tester);
      await tester.pumpWidget(_guide(dual: false));
      await tester.pump();
      expect(await _framesIn(tester, const Duration(seconds: 1)), 0);
      expect(find.byType(AvatarView), findsOneWidget);
    });

    testWidgets('오늘 화면: 숨쉬는 아바타는 따로 그리고, 초당 30번만 움직이다 멈춘다', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Widget app() => ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          weatherProvider.overrideWith(_StaticWeather.new),
        ],
        child: const MaterialApp(home: Scaffold(body: HomeScreen())),
      );

      await tester.pumpWidget(app());
      await tester.pump(const Duration(seconds: 2));
      expect(await _framesIn(tester, const Duration(seconds: 1)), inInclusiveRange(20, 32));
      final avatar = find.byWidgetPredicate((w) => w is AvatarView && w.ground);
      expect(avatar, findsOneWidget);
      // 아바타 그림 자체와, 숨쉬기로 움직이는 층이 각각 따로 그려집니다(화면 전체를 다시 그리지 않음).
      expect(_parentOf(tester, avatar), isA<RepaintBoundary>());
      expect(_parentOfNearest<AnimatedBuilder>(tester, avatar), isA<RepaintBoundary>());

      await _framesIn(tester, const Duration(seconds: 18));
      expect(await _framesIn(tester, const Duration(seconds: 2)), 0);
    });

    testWidgets('아바타 편집: 동작 줄이기에서는 숨쉬기 틱을 멈춘다', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      _reduceMotion(tester);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const MaterialApp(home: AvatarEditorScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
      final avatar = find.byWidgetPredicate((w) => w is AvatarView && w.ground);
      expect(avatar, findsOneWidget);
      expect(_parentOfNearest<AnimatedSwitcher>(tester, avatar), isA<RepaintBoundary>());
      expect(_parentOfNearest<AnimatedBuilder>(tester, avatar), isA<RepaintBoundary>());
    });
  });
}
