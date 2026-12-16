import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/note_tile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpDetail(WidgetTester tester, String id) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  await tester.binding.setSurfaceSize(const Size(360, 2600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(home: PerfumeDetailScreen(perfume: perfumeById(id)!)),
    ),
  );
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

bool _selected(WidgetTester tester, String label) =>
    (tester.widget(
          find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_GuideSpotChip'),
          ),
        ) as dynamic).selected
        as bool;

void main() {
  tearDown(() => L.current = AppLang.ko);

  testWidgets('분사 가이드: 부위를 누른 뒤 다른 곳이나 같은 부위를 누르면 처음 상태로', (tester) async {
    await _pumpDetail(tester, 'lelabo_santal33');
    await tester.tap(find.text('목 옆'));
    await tester.pump(const Duration(seconds: 2));
    expect(_selected(tester, '목 옆'), isTrue);

    // 칩 바깥(노트 피라미드 제목)을 탭 → 선택 해제.
    await tester.tap(find.text('노트 피라미드'));
    await tester.pump(const Duration(seconds: 2));
    expect(_selected(tester, '목 옆'), isFalse);

    // 같은 칩을 두 번 → 켜졌다가 꺼짐.
    await tester.tap(find.text('목 옆'));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('목 옆'));
    await tester.pump(const Duration(seconds: 2));
    expect(_selected(tester, '목 옆'), isFalse);

    // 스크롤(끌기)은 선택을 풀지 않음.
    await tester.tap(find.text('목 옆'));
    await tester.pump(const Duration(seconds: 2));
    await tester.drag(find.text('노트 피라미드'), const Offset(0, -80));
    await tester.pump(const Duration(seconds: 2));
    expect(_selected(tester, '목 옆'), isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('노트 이름은 단어 중간에서 줄이 바뀌지 않는다(한·영)', (tester) async {
    for (final lang in AppLang.values) {
      L.current = lang;
      await _pumpDetail(tester, 'diptyque_fleur_de_peau');
      for (final tile in tester.widgetList<NoteTile>(find.byType(NoteTile))) {
        final label = trData(tile.note);
        final text = tester.widget<Text>(
          find.descendant(of: find.byWidget(tile), matching: find.bySubtype<Text>()),
        );
        // 줄바꿈은 원래 띄어쓰기 자리에만 들어간다.
        expect(text.data!.replaceAll('\n', ' '), label);
        expect(text.softWrap, isFalse);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }
  });
}
