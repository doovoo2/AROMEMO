import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

SprayLog _log({String id = 'w', String? kind, double? temp, DateTime? at}) => SprayLog(
  id: id,
  perfumeId: 'creed_aventus',
  sprayedAt: at ?? DateTime(2026, 12, 12, 14, 20),
  occasion: Occasion.goingOut,
  points: const {BodyPart.neckL: 1},
  tags: const ['레스토랑'],
  weatherKind: kind,
  weatherTempC: temp,
);

bool _hasWeatherEmoji(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .any((t) => WeatherKind.values.any((k) => (t.data ?? '').contains(k.emoji)));

void main() {
  tearDown(() => L.current = AppLang.ko);

  Future<void> pumpCard(WidgetTester tester, SprayLog log, {double scale = 1}) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.values.first),
          home: Scaffold(
            body: SizedBox(height: 600, child: DiaryEntryCard(log: log)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  }

  testWidgets('다이어리 카드는 저장된 날씨와 기온을 장소 옆에 보여 준다', (tester) async {
    await pumpCard(tester, _log(kind: 'clear', temp: 12.4));
    expect(find.text('☀️ 12°'), findsOneWidget);
  });

  testWidgets('저장된 날씨가 없거나 읽을 수 없으면 비워 둔다', (tester) async {
    await pumpCard(tester, _log());
    expect(_hasWeatherEmoji(tester), isFalse);
    await pumpCard(tester, _log(kind: 'unknown_kind', temp: 5));
    expect(_hasWeatherEmoji(tester), isFalse);
  });

  for (final lang in AppLang.values) {
    testWidgets('좁은 화면·큰 글자에서도 넘치지 않는다(${lang.name})', (tester) async {
      L.current = lang;
      await pumpCard(tester, _log(kind: 'snow', temp: -12), scale: 1.3);
      expect(find.text('❄️ -12°'), findsOneWidget);
    });
  }

  testWidgets('1주일 통계는 저장된 날씨만 보여 주고 지어내지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final now = DateTime.now();
    final logs = container.read(logsProvider.notifier);
    logs.add(_log(id: 'none', at: DateTime(now.year, now.month, now.day)));
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(AppPreset.values.first),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showScentStatsSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(tr('최근 1주일 날씨 · 해시태그', '')), findsOneWidget);
    expect(_hasWeatherEmoji(tester), isFalse);

    logs.add(_log(id: 'rain', kind: 'rain', temp: 6, at: DateTime(now.year, now.month, now.day)));
    await tester.pumpAndSettle();
    expect(find.text('🌧️ 6°C 비'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
