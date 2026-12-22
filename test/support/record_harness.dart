import 'dart:ui' as ui;

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_auth_backend.dart';
import 'fake_billing.dart';

/// 기록·홈·기록 탭 화면 테스트가 함께 쓰는 도우미.
const ownedPerfume = 'creed_aventus';

class StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

/// [home]을 앱 테마로 엽니다. 시트·대화상자의 글자도 앱처럼 Material 아래에서 그립니다.
Future<ProviderContainer> bootScreen(
  WidgetTester tester,
  Widget home, {
  AppLang lang = AppLang.ko,
  Set<String> collection = const {},
  ProState? pro,
  Size size = const Size(390, 844),
  double text = 1,
  WeatherController Function() weather = StaticWeather.new,
  List<Override> overrides = const [],
  List<ui.DisplayFeature> displayFeatures = const [],
}) async {
  L.current = lang;
  addTearDown(() => L.current = AppLang.ko);
  SharedPreferences.setMockInitialValues({
    AppLangController.storageKey: lang.name,
    PrefsDiaryStore.collectionKey: collection.toList(),
  });
  final prefs = await SharedPreferences.getInstance();
  final auth = FakeAuthBackend();
  addTearDown(auth.close);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      ...authTestOverrides(auth),
      if (pro != null) proOverride(pro),
      weatherProvider.overrideWith(weather),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  if (displayFeatures.isNotEmpty) tester.view.displayFeatures = displayFeatures;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(AppPreset.floral),
        builder: (_, child) => Material(type: MaterialType.transparency, child: child),
        home: home,
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
  return container;
}

/// 'open' 버튼으로 실제 기록 시트를 띄우는 화면.
Widget recordOpener({String? perfume = ownedPerfume}) => Builder(
  builder: (context) => Scaffold(
    body: Align(
      alignment: const Alignment(0, -0.7),
      child: TextButton(
        onPressed: () =>
            showRecordSheet(context, initial: perfume == null ? null : perfumeById(perfume)),
        child: const Text('open'),
      ),
    ),
  ),
);

Future<void> openRecordSheet(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await settle(tester);
  expect(find.byType(RecordSheet), findsOneWidget);
}

Future<void> settle(WidgetTester tester, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// 화면을 비우고 토스트 등 남은 타이머를 끝냅니다.
Future<void> closeScreen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

/// 줄바꿈 보정용으로 끼워 넣은 보이지 않는 글자를 뺀 문구.
String plain(String s) => s.replaceAll(RegExp('[\u2060\u200B]'), '').replaceAll('\u00A0', ' ');

Finder shown(String text) =>
    find.byWidgetPredicate((w) => w is RichText && plain(w.text.toPlainText()) == text);

Finder shownContaining(String text) =>
    find.byWidgetPredicate((w) => w is RichText && plain(w.text.toPlainText()).contains(text));

/// 지금 화면의 모든 화면 읽기 항목.
List<SemanticsNode> semanticsNodes(WidgetTester tester) {
  final out = <SemanticsNode>[];
  void visit(SemanticsNode n) {
    out.add(n);
    n.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  visit(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  return out;
}

/// 이름(또는 툴팁)이 [label]인 화면 읽기 항목.
Iterable<SemanticsNode> semanticsNamed(WidgetTester tester, Pattern label) =>
    semanticsNodes(tester).where((n) {
      final d = n.getSemanticsData();
      final name = plain(d.label.isEmpty ? d.tooltip : d.label);
      return label is String ? name == label : label.allMatches(name).isNotEmpty;
    });

void performSemantics(WidgetTester tester, SemanticsNode node, SemanticsAction action) =>
    tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(node.id, action);

/// 화면 없이 조합만 다루는 컨테이너.
Future<(ProviderContainer, SharedPreferences)> comboContainer() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return (c, prefs);
}
