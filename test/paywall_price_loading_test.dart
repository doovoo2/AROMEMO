import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/core/billing/billing_service.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/screen_boot.dart';

/// 가격 응답을 늦추거나 실패시킬 수 있는 가짜 스토어.
class _SlowStore extends FakeBilling {
  Completer<void>? gate = Completer<void>();
  Object? offeringsError;
  int calls = 0;

  @override
  Future<Map<ProPlan, BillingOffer>> offerings() async {
    calls++;
    await gate?.future;
    if (offeringsError != null) throw offeringsError!;
    return products;
  }
}

/// PRO 안내: 가격을 받는 중·실패·판매 안 함을 구분하고, 고른 요금제를 화면 낭독기도 안다(12-22 점검 6·7·15번).
void main() {
  const unavailable = '현재 구매할 수 없어요';
  const loading = '가격을 불러오는 중…';
  final retry = find.byKey(const ValueKey('billing-retry'));
  final buy = find.byKey(const ValueKey('billing-purchase'));

  Future<void> open(WidgetTester tester, FakeBilling store, {AppLang lang = AppLang.ko}) async {
    await bootScreen(
      tester,
      opener(showPaywallSheet),
      billing: store,
      lang: lang,
      size: const Size(412, 1400),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  VoidCallback? pressed(WidgetTester tester, Finder button) =>
      tester.widget<ButtonStyleButton>(button).onPressed;

  testWidgets('가격을 받는 동안은 불러오는 중이라고 하고, 받으면 가격을 보여 준다', (tester) async {
    final store = _SlowStore();
    await open(tester, store);
    expect(shownText(unavailable), findsNothing);
    expect(shownText(loading), findsNWidgets(3));
    expect(retry, findsNothing);
    expect(pressed(tester, buy), isNull);
    store.gate!.complete();
    await settle(tester, 3);
    expect(shownText(loading), findsNothing);
    expect(shownText('EUR 36,00'), findsWidgets);
    expect(pressed(tester, buy), isNotNull);
    await closeScreen(tester);
  });

  testWidgets('열자마자 한순간도 구매할 수 없다고 하지 않는다', (tester) async {
    final store = _SlowStore();
    await bootScreen(tester, opener(showPaywallSheet), billing: store);
    await tester.tap(find.text('open'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(shownText(unavailable), findsNothing);
    }
    store.gate!.complete();
    await settle(tester);
    await closeScreen(tester);
  });

  testWidgets('스토어에 없는 요금제만 구매할 수 없다고 한다', (tester) async {
    final store = FakeBilling()..products.remove(ProPlan.lifetime);
    await open(tester, store);
    expect(shownText(unavailable), findsOneWidget);
    expect(shownText(loading), findsNothing);
    expect(retry, findsNothing);
    await closeScreen(tester);
  });

  for (final (lang, label) in const [
    (AppLang.ko, '다시 시도'),
    (AppLang.en, 'Try again'),
    (AppLang.ja, 'もう一度試す'),
  ]) {
    testWidgets('가격을 못 받으면 다시 시도할 수 있고, 받는 중에는 잠긴다 (${lang.name})', (tester) async {
      final store = _SlowStore()
        ..gate = null
        ..offeringsError = PlatformException(code: '10');
      await open(tester, store, lang: lang);
      expect(find.widgetWithText(TextButton, label), findsOneWidget);
      expect(pressed(tester, retry), isNotNull);
      final before = store.calls;

      // 통신이 돌아온 뒤 누르면 한 번만 다시 받습니다.
      store.offeringsError = null;
      final gate = store.gate = Completer<void>();
      await tester.ensureVisible(retry);
      await tester.pump();
      await tester.tap(retry);
      await tester.pump(const Duration(milliseconds: 50));
      expect(pressed(tester, retry), isNull);
      await tester.tap(retry, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 50));
      expect(store.calls, before + 1);
      gate.complete();
      await settle(tester, 3);
      expect(store.calls, before + 1);
      expect(retry, findsNothing);
      expect(shownText('EUR 36,00'), findsWidgets);
      expect(pressed(tester, buy), isNotNull);
      await closeScreen(tester);
    });
  }

  testWidgets('다시 시도도 실패하면 단추가 다시 살아난다', (tester) async {
    final store = _SlowStore()
      ..gate = null
      ..offeringsError = PlatformException(code: '10');
    await open(tester, store);
    await tester.tap(retry);
    await settle(tester, 3);
    expect(shownText('네트워크 연결을 확인하고'), findsOneWidget);
    expect(pressed(tester, retry), isNotNull);
    expect(store.purchases + store.restores, 0);
    await closeScreen(tester);
  });

  testWidgets('화면 낭독기가 요금제 카드의 단추·선택 상태를 안다', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, FakeBilling());
    SemanticsData card(ProPlan plan) => tappableSemantics(
      tester,
      plan.label,
    ).firstWhere((d) => !plain(d.label).contains('EUR 36,00 구독') && plain(d.label).contains('EUR'));
    void expectSelected(ProPlan selected) {
      for (final plan in ProPlan.values) {
        final flags = card(plan).flagsCollection;
        expect(flags.isButton, isTrue, reason: plan.name);
        expect(
          flags.isSelected,
          plan == selected ? Tristate.isTrue : Tristate.isFalse,
          reason: plan.name,
        );
      }
    }

    expectSelected(ProPlan.annual);
    await tester.tap(shownText(ProPlan.monthly.label).first);
    await settle(tester, 2);
    expectSelected(ProPlan.monthly);
    semantics.dispose();
    await closeScreen(tester);
  });
}
