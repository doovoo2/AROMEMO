import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/record/ask_time_sheet.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/record/sample_pro_offer.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_notifications.dart';
import 'support/quiet_stickers.dart';
import 'support/screen_boot.dart';

/// 무료 사용자가 샘플을 세 번째 기록할 때부터, 뿌릴 때마다 PRO 화면이 열린다(27-01-01 사용자 결정).
void main() {
  final perfume = sampleCatalog.first;
  final other = sampleCatalog[1];
  const free = ProState(source: ProSource.store);

  SprayLog wear(int hoursAgo, {String? perfumeId}) => SprayLog(
    id: 'wear-$hoursAgo',
    perfumeId: perfumeId ?? perfume.id,
    sprayedAt: DateTime.now().subtract(Duration(hours: hoursAgo)),
    occasion: Occasion.goingOut,
    points: const {BodyPart.wristL: 1},
  );

  Future<ProviderContainer> boot(
    WidgetTester tester, {
    BottleKind kind = BottleKind.sample,
    ProState pro = free,
    AppLang lang = AppLang.ko,
    Size size = const Size(390, 844),
    double text = 1,
    List<SprayLog> logs = const [],
  }) async {
    final c = await bootScreen(
      tester,
      const AppShell(),
      collection: {perfume.id},
      pro: pro,
      lang: lang,
      size: size,
      text: text,
      overrides: [notificationBridgeProvider.overrideWithValue(FakeNotifications()), quietStickers],
    );
    c.read(bottleSettingsProvider.notifier).set(perfume.id, BottleSetting(kind: kind));
    for (final log in logs) {
      c.read(logsProvider.notifier).add(log);
    }
    await settle(tester);
    return c;
  }

  Future<void> record(WidgetTester tester) async {
    unawaited(showRecordSheet(tester.element(find.byType(AppShell)), initial: perfume));
    await settle(tester);
    await tester.ensureVisible(find.text('외출 전'));
    await tester.tap(find.text('외출 전'));
    await tester.ensureVisible(find.text('옷'));
    await settle(tester, 2);
    await tester.tap(find.text('옷'));
    await settle(tester, 2);
    await tester.tap(find.text('저장 · 1회'));
    await settle(tester, 4);
    expect(find.byType(RecordSheet), findsNothing);
  }

  /// 시간을 고르지 않고 닫습니다. 질문에 답하지 않고 넘기는 사용자입니다.
  Future<void> skipAsk(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(AskTimeSheet))).pop();
    await settle(tester, 4);
  }

  final sheet = find.byKey(const ValueKey('paywall-close'));

  testWidgets('답하지 않고 넘겨도 세 번째 기록부터 뿌릴 때마다 열리고, 닫으면 기록은 그대로 남는다', (tester) async {
    final c = await boot(tester);
    for (var i = 1; i <= 4; i++) {
      await record(tester);
      if (find.byType(AskTimeSheet).evaluate().isNotEmpty) {
        expect(sheet, findsNothing, reason: '$i: 언제 물을지부터 정한다');
        await skipAsk(tester);
      }
      expect(sheet, i < 3 ? findsNothing : findsOneWidget, reason: '$i');
      if (i >= 3) {
        expect(shownText(plain(PaywallFeature.sample.headline)), findsOneWidget);
        expect(shownText('결제하지 않아도 기록은 계속할 수 있어요'), findsOneWidget);
        expect(shownText('기록했어요'), findsNothing, reason: '$i: 닫은 뒤에 알린다');
        await tester.tap(sheet);
        await settle(tester, 4);
        expect(sheet, findsNothing);
      }
      expect(shownText('기록했어요'), findsOneWidget, reason: '$i');
      expect(c.read(logsProvider), hasLength(i));
      expect(c.read(logsProvider).where((l) => l.check != null), isEmpty);
      await tester.pump(const Duration(seconds: 5));
      await settle(tester, 2);
    }
    await closeScreen(tester);
  });

  testWidgets('질문을 닫아 버린 샘플도 뿌린 횟수로 센다', (tester) async {
    final c = await boot(tester, logs: [wear(5), wear(4)]);
    for (final log in c.read(logsProvider)) {
      c.read(wearCheckDismissedProvider.notifier).dismiss(log.id);
    }
    await record(tester);
    await skipAsk(tester);
    expect(sheet, findsOneWidget);
    await closeScreen(tester);
  });

  Future<bool> offered(WidgetTester tester, ProviderContainer c) async {
    unawaited(
      offerProAfterSample(tester.element(find.byType(AppShell)), c.read(logsProvider).first),
    );
    await settle(tester, 4);
    return sheet.evaluate().isNotEmpty;
  }

  final thrice = [wear(6), wear(5), wear(4)];

  for (final (name, kind, pro, logs, shown) in [
    ('무료 · 샘플 세 번', BottleKind.sample, free, thrice, true),
    ('스토어를 아직 확인하지 못한 무료', BottleKind.sample, const ProState(), thrice, true),
    (
      '무료 · 다른 향수까지 합쳐 세 번',
      BottleKind.sample,
      free,
      [wear(6, perfumeId: other.id), wear(5), wear(4)],
      false,
    ),
    ('무료 · 본품', BottleKind.full, free, thrice, false),
    (
      'PRO',
      BottleKind.sample,
      const ProState(active: true, source: ProSource.store),
      thrice,
      false,
    ),
    (
      '갱신을 확인하지 못한 PRO',
      BottleKind.sample,
      ProState(
        active: true,
        source: ProSource.cache,
        expiresAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
      thrice,
      false,
    ),
  ]) {
    testWidgets('$name: ${shown ? '연다' : '열지 않는다'}', (tester) async {
      final c = await boot(tester, kind: kind, pro: pro, logs: logs);
      expect(await offered(tester, c), shown);
      await closeScreen(tester);
    });
  }

  testWidgets('만 14세 미만에게는 먼저 권하지 않는다', (tester) async {
    final c = await boot(tester, logs: thrice);
    await c.read(under14Provider.notifier).setByStore(true);
    expect(await offered(tester, c), isFalse);
    await closeScreen(tester);
  });

  for (final lang in AppLang.values) {
    for (final (size, text) in const [
      (Size(320, 568), 1.0),
      (Size(360, 780), 1.6),
      (Size(673, 841), 1.0),
    ]) {
      testWidgets('${lang.name} $size ×$text: 닫기와 안내가 첫 화면에 보이고 넘치거나 섞이지 않는다', (tester) async {
        final c = await boot(tester, lang: lang, size: size, text: text, logs: thrice);
        expect(await offered(tester, c), isTrue);
        expect(tester.takeException(), isNull);
        expect(sheet.hitTestable(), findsOneWidget);
        final keep = find.byKey(const ValueKey('paywall-keep-free'));
        expect(tester.getBottomLeft(keep).dy, lessThan(size.height));
        if (lang != AppLang.ko) {
          final route = find.ancestor(of: sheet, matching: find.byType(SingleChildScrollView));
          for (final p in tester.renderObjectList<RenderParagraph>(
            find.descendant(
              of: route.evaluate().isEmpty ? find.byType(MaterialApp) : route.first,
              matching: find.byType(RichText),
            ),
          )) {
            expect(p.text.toPlainText(), isNot(matches(RegExp('[가-힣]'))));
          }
        }
        await closeScreen(tester);
      });
    }
  }
}
