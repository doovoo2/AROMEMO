import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/features/history/diary_book.dart';
import 'package:fragrance_diary/features/home/wear_check_card.dart';
import 'package:fragrance_diary/features/settings/settings_rows.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/brand_wordmark.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart' show bootScreen, closeScreen, plain;

/// 갤럭시 점검 전에 고친 작은 문제들입니다.
void main() {
  tearDown(() => L.current = AppLang.ko);

  group('페이지가 넘어가는 중에 누른 날짜', () {
    Future<(ValueNotifier<int>, List<int>)> pumpBook(WidgetTester tester) async {
      final index = ValueNotifier(2);
      addTearDown(index.dispose);
      final changed = <int>[];
      await tester.binding.setSurfaceSize(const Size(400, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(AppPreset.floral),
          home: Scaffold(
            body: ValueListenableBuilder<int>(
              valueListenable: index,
              builder: (context, i, _) => DiaryBook(
                itemCount: 6,
                index: i,
                // 실제 기록 탭처럼 책이 알린 장을 그대로 다시 내려 줍니다.
                onIndexChanged: (p) {
                  changed.add(p);
                  index.value = p;
                },
                itemBuilder: (context, p) => Center(child: Text('page $p')),
              ),
            ),
          ),
        ),
      );
      return (index, changed);
    }

    testWidgets('손으로 넘기는 중에 다른 날짜를 누르면 그 장까지 간다', (tester) async {
      final (index, changed) = await pumpBook(tester);
      await tester.fling(find.byType(DiaryBook), const Offset(-200, 0), 1200);
      await tester.pump(const Duration(milliseconds: 40));
      expect(changed, isEmpty, reason: '아직 넘어가는 중이어야 합니다');

      index.value = 5;
      await tester.pumpAndSettle();
      expect(find.text('page 5'), findsOneWidget);
      expect(find.text('page 3'), findsNothing);
      expect(changed.last, 5);
      expect(index.value, 5);
    });

    testWidgets('넘기다 만 장이 돌아오는 중에 눌러도 그 장까지 간다', (tester) async {
      final (index, changed) = await pumpBook(tester);
      final finger = await tester.startGesture(tester.getCenter(find.byType(DiaryBook)));
      for (var i = 0; i < 4; i++) {
        await finger.moveBy(const Offset(-15, 0), timeStamp: Duration(milliseconds: 200 * (i + 1)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      await finger.up(timeStamp: const Duration(milliseconds: 1600));
      await tester.pump(const Duration(milliseconds: 40));
      expect(changed, isEmpty);

      index.value = 0;
      await tester.pumpAndSettle();
      expect(find.text('page 0'), findsOneWidget);
      expect(find.text('page 2'), findsNothing);
      expect(changed, [0]);
    });

    testWidgets('넘기는 중에 누른 날짜가 넘어갈 장과 같으면 한 번만 알린다', (tester) async {
      final (index, changed) = await pumpBook(tester);
      await tester.fling(find.byType(DiaryBook), const Offset(-200, 0), 1200);
      await tester.pump(const Duration(milliseconds: 40));
      index.value = 3;
      await tester.pumpAndSettle();
      expect(find.text('page 3'), findsOneWidget);
      expect(changed, [3]);

      // 그 뒤의 넘김도 그대로 움직입니다.
      await tester.fling(find.byType(DiaryBook), const Offset(-200, 0), 1200);
      await tester.pumpAndSettle();
      expect(find.text('page 4'), findsOneWidget);
      expect(changed, [3, 4]);
    });
  });

  testWidgets('글씨를 크게 해도 AROMEMO가 줄임표로 잘리지 않는다', (tester) async {
    for (final (width, scale) in const [(150.0, 2.0), (200.0, 2.0), (150.0, 3.0), (300.0, 1.0)]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(AppPreset.floral),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: const Row(
                    children: [
                      Flexible(child: BrandName(fontSize: 17, letterSpacing: 3.6)),
                      Text('PRO'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: '$width × $scale');
      final name = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.byType(BrandName), matching: find.byType(RichText)),
      );
      expect(name.text.toPlainText(), 'AROMEMO');
      expect(name.didExceedMaxLines, isFalse, reason: '$width × $scale');
      final box = tester.getRect(find.byType(BrandName));
      expect(box.width, lessThanOrEqualTo(width), reason: '$width × $scale');
    }
  });

  testWidgets('일본어 백업 줄은 좁은 화면에서 낱말 가운데서 끊기지 않는다', (tester) async {
    L.current = AppLang.ja;
    for (final width in const [180.0, 200.0, 220.0, 250.0]) {
      for (final title in const ['バックアップファイルを作る', 'バックアップファイルを開く']) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(AppPreset.floral),
            home: Scaffold(
              body: SizedBox(
                width: width,
                child: SettingsRow(icon: Icons.save_alt_rounded, title: title, onTap: () {}),
              ),
            ),
          ),
        );
        final paragraph = tester.renderObject<RenderParagraph>(
          find.byWidgetPredicate((w) => w is RichText && plain(w.text.toPlainText()) == title),
        );
        final full = paragraph.text.toPlainText();
        final painter = TextPainter(
          text: paragraph.text,
          textDirection: paragraph.textDirection,
          textScaler: paragraph.textScaler,
        )..layout(maxWidth: paragraph.size.width);
        final at = full.indexOf('フ', full.indexOf('プ') + 1);
        final end = full.indexOf('ル', at);
        expect(
          painter.getLineBoundary(TextPosition(offset: at)),
          painter.getLineBoundary(TextPosition(offset: end)),
          reason: '$title · $width',
        );
        painter.dispose();
        // 화면 낭독기에는 붙임 글자 없이 읽힙니다.
        expect(find.bySemanticsLabel(RegExp(title)), findsWidgets);
      }
    }
  });

  testWidgets('다시 묻는 카드의 닫기 단추는 바깥 틀의 파란색을 물려받지 않는다', (tester) async {
    const blue = Color(0xFF007AFF);
    final now = DateTime(2026, 12, 26, 12);
    final c = await bootScreen(
      tester,
      const IconTheme(
        data: IconThemeData(color: blue),
        child: Scaffold(body: WearCheckCard()),
      ),
      collection: const {'lelabo_santal33'},
      overrides: [diaryClockProvider.overrideWithValue(() => now)],
    );
    c
        .read(bottleSettingsProvider.notifier)
        .set('lelabo_santal33', const BottleSetting(kind: BottleKind.sample));
    c
        .read(logsProvider.notifier)
        .add(
          SprayLog(
            id: 'check',
            perfumeId: 'lelabo_santal33',
            sprayedAt: now.subtract(const Duration(hours: 3)),
            occasion: Occasion.beforeWork,
            points: const {BodyPart.wristL: 1},
          ),
        );
    await tester.pump(const Duration(seconds: 1));
    final close = tester.widget<RichText>(
      find.descendant(
        of: find.byKey(const Key('wear_check_close')),
        matching: find.byType(RichText),
      ),
    );
    expect(close.text.style?.color, isNot(blue));
    await closeScreen(tester);
  });

  test('광고 없이 출시하므로 어떤 SDK가 더해도 광고용 권한 네 개는 앱에 들어가지 않는다', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('xmlns:tools="http://schemas.android.com/tools"'));
    for (final permission in const [
      'com.google.android.gms.permission.AD_ID',
      'android.permission.ACCESS_ADSERVICES_AD_ID',
      'android.permission.ACCESS_ADSERVICES_ATTRIBUTION',
      'android.permission.ACCESS_ADSERVICES_TOPICS',
    ]) {
      expect(
        manifest,
        matches(
          RegExp(
            '<uses-permission\\s+android:name="${RegExp.escape(permission)}"\\s+tools:node="remove"\\s*/>',
          ),
        ),
        reason: permission,
      );
    }
  });

  test('영어 날씨 문장은 줄이 바뀌어도 기온만 다음 줄에 남지 않는다', () {
    L.current = AppLang.en;
    addTearDown(() => L.current = AppLang.ko);
    const ids = {'mfk_br540_edp', 'pdm_delina', 'jm_wood_sage'};
    final owned = [
      for (final p in sampleCatalog)
        if (ids.contains(p.id)) p,
    ];
    for (final temp in const [4.0, 16.0, 31.0]) {
      final reasons = recommendTop3ByWeather(
        owned,
        WeatherSnapshot(
          locationName: 'Seoul',
          tempC: temp,
          humidity: 44,
          windKmh: 9,
          kind: WeatherKind.clear,
          isLiveLocation: false,
          fetchedAt: DateTime(2026, 12, 26, 9),
        ),
      ).map((p) => p.reason).where((r) => r.contains('°')).toList();
      expect(reasons, isNotEmpty, reason: '$temp');
      expect(reasons, everyElement(contains('\u00A0${temp.round()}°')));
    }
  });

  test('무료 한도는 본품 5병과 샘플 3개다', () {
    expect(freeLimitFor(BottleKind.full), 5);
    expect(freeLimitFor(BottleKind.sample), 3);
  });
}
