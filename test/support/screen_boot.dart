import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_auth_backend.dart';
import 'fake_billing.dart';

/// 화면 하나를 앱과 같은 테마·저장소로 띄웁니다(로그인·결제는 가짜, 실제 호출 없음).
Future<ProviderContainer> bootScreen(
  WidgetTester tester,
  Widget home, {
  AppLang lang = AppLang.ko,
  Set<String> collection = const {},
  FakeAuthBackend? auth,
  FakeBilling? billing,
  ProState? pro,
  Size size = const Size(390, 844),
  double text = 1,
  List<Override> overrides = const [],
}) async {
  L.current = lang;
  addTearDown(() => L.current = AppLang.ko);
  SharedPreferences.setMockInitialValues({
    AppLangController.storageKey: lang.name,
    PrefsDiaryStore.collectionKey: collection.toList(),
    // 결제는 첫 화면(로그인·건너뛰기)을 지난 뒤에만 연결되고, PRO 안내도 그 뒤에만 열립니다.
    if (billing != null) AuthController.onboardingKey: true,
  });
  final prefs = await SharedPreferences.getInstance();
  final backend = auth ?? FakeAuthBackend();
  addTearDown(backend.close);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      ...authTestOverrides(backend),
      if (billing != null) billingServiceProvider.overrideWithValue(billing),
      if (billing != null) billingIdSourceProvider.overrideWithValue((_) async => null),
      if (pro != null) proOverride(pro),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(AppPreset.floral),
        builder: (_, child) => Material(type: MaterialType.transparency, child: child),
        home: home,
      ),
    ),
  );
  await settle(tester, 5);
  return container;
}

/// 누르면 [onOpen]을 부르는 'open' 단추만 있는 화면(다른 화면·시트를 그 위에 띄울 때).
Widget opener(void Function(BuildContext context) onOpen) => Scaffold(
  body: Builder(
    builder: (context) => Center(
      child: TextButton(onPressed: () => onOpen(context), child: const Text('open')),
    ),
  ),
);

/// 끝나지 않는 애니메이션이 있어도 되도록 정해진 만큼만 시간을 보냅니다.
Future<void> settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// 향수 탭의 순서 고르기 창을 열어 [sort]를 고릅니다.
Future<void> pickCatalogSort(WidgetTester tester, CatalogSort sort) async {
  await tester.tap(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SortButton'));
  await settle(tester, 4);
  final row = find.descendant(of: find.byType(BottomSheet), matching: find.text(sort.label));
  await tester.ensureVisible(row);
  await tester.tap(row);
  await settle(tester, 4);
}

/// 떠 있는 안내(토스트)와 타이머를 모두 끝냅니다.
Future<void> closeScreen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

/// 줄바꿈용 보이지 않는 글자를 뺀 문구.
String plain(String text) =>
    text.replaceAll(RegExp('[\u2060\u200B]'), '').replaceAll('\u00A0', ' ');

/// 화면에 실제로 그려진 문구 중 [part]가 들어 있는 것.
Finder shownText(String part) =>
    find.byWidgetPredicate((w) => w is RichText && plain(w.text.toPlainText()).contains(part));

/// [text]가 말 덩어리나 띄어 쓴 자리에서만 줄을 바꾸는지 보고, 바뀐 횟수를 돌려준다.
int expectPhraseBreaks(WidgetTester tester, Finder text, String where) {
  var wrapped = 0;
  final p = tester.renderObject<RenderParagraph>(text);
  final full = p.text.toPlainText();
  final painter = TextPainter(
    text: p.text,
    textDirection: p.textDirection,
    textScaler: p.textScaler,
  )..layout(maxWidth: p.constraints.maxWidth);
  for (var end = painter.getLineBoundary(const TextPosition(offset: 0)).end; end < full.length;) {
    wrapped++;
    final cut = '${plain(full.substring(0, end))} | ${plain(full.substring(end))}';
    expect(
      full[end] == '\n' || const {'\u200B', '\n', ' '}.contains(full[end - 1]),
      isTrue,
      reason: '$where $cut',
    );
    final next = painter
        .getLineBoundary(TextPosition(offset: full[end] == '\n' ? end + 1 : end))
        .end;
    if (next <= end) break;
    end = next;
  }
  painter.dispose();
  return wrapped;
}

/// 화면 낭독기에 읽히는 항목 중 이름에 [label]이 들어 있고 누를 수 있는 것.
List<SemanticsData> tappableSemantics(WidgetTester tester, String label) {
  final found = <SemanticsData>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.hasAction(SemanticsAction.tap) && plain(data.label).contains(label)) found.add(data);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  return found;
}

/// [paragraph] 안에서 밑줄 친 말(누를 수 있는 글)의 [index]번째를 누릅니다.
Future<void> tapPhrase(WidgetTester tester, Key paragraph, [int index = 0]) async {
  final box = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.byKey(paragraph), matching: find.byType(RichText)).first,
  );
  final ranges = <TextSelection>[];
  var at = 0;
  box.text.visitChildren((span) {
    final length = span is TextSpan ? span.text?.length ?? 0 : 1;
    if (span is TextSpan && span.recognizer != null) {
      ranges.add(TextSelection(baseOffset: at, extentOffset: at + length));
    }
    at += length;
    return true;
  });
  final line = box.getBoxesForSelection(ranges[index]).first.toRect();
  await tester.tapAt(box.localToGlobal(line.center));
}

/// 겹침·잘림은 실제 글꼴 폭·높이로 봐야 하므로 컴퓨터에 있는 한글 글꼴을 불러옵니다. `setUpAll`에서 부릅니다.
/// 하나도 없으면 폭이 넓은 테스트 글꼴로 그려져, 앱이 멀쩡해도 넘침 테스트가 실패합니다.
Future<void> loadKoreanFont({List<String> also = const []}) async {
  const candidates = [
    'C:/Windows/Fonts/malgun.ttf', // Windows: 맑은 고딕
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf', // macOS
  ];
  final file = candidates.map(File.new).where((f) => f.existsSync()).firstOrNull;
  if (file == null) return;
  final bytes = file.readAsBytesSync();
  for (final family in ['Pretendard', 'NanumPen', 'Roboto', 'Montserrat', 'Allura', ...also]) {
    final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}
