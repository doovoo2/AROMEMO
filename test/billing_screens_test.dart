import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/legal_links.dart';
import 'package:fragrance_diary/core/open_link.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

const _buy = ValueKey('billing-purchase');
const _restore = ValueKey('billing-restore');

Future<ProviderContainer> _open(
  WidgetTester tester,
  FakeBilling service, {
  AppLang lang = AppLang.ko,
  ProState? settings,
  List<Uri>? links,
}) async {
  L.current = lang;
  SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
  final prefs = await SharedPreferences.getInstance();
  final auth = FakeAuthBackend(
    current: settings == null
        ? null
        : AuthAccount(
            uid: Random.secure().nextInt(1 << 30).toString(),
            provider: SocialProvider.google,
          ),
  );
  addTearDown(auth.close);
  addTearDown(service.updates.close);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      ...authTestOverrides(auth),
      billingServiceProvider.overrideWithValue(service),
      billingIdSourceProvider.overrideWithValue((_) async => null),
      if (settings != null) proOverride(settings),
      legalUrlLauncherProvider.overrideWithValue((uri) async {
        links?.add(uri);
        return true;
      }),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      key: UniqueKey(),
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(AppPreset.values.first),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                if (settings == null) {
                  showPaywallSheet(context);
                } else {
                  showSettingsSheet(context);
                }
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  expect(tester.takeException(), isNull);
  return container;
}

Future<void> _tap(WidgetTester tester, Finder item) async {
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pump();
}

ProState _subscription({String? url, bool renew = true}) => ProState(
  active: true,
  productId: ProPlan.annual.productId,
  expiresAt: DateTime(2099, 12, 25),
  willRenew: renew,
  managementUrl: url,
  source: ProSource.store,
);

void main() {
  tearDown(() {
    L.current = AppLang.ko;
    openExternalOverride = null;
  });

  testWidgets('준비 전에는 구매와 복원이 모두 비활성이고 안내를 보여 준다', (tester) async {
    final service = FakeBilling()..enabled = false;
    await _open(tester, service);
    expect(find.text('결제를 준비하고 있어요'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(_buy)).onPressed, isNull);
    expect(tester.widget<TextButton>(find.byKey(_restore)).onPressed, isNull);
    expect(find.textContaining('무료 체험'), findsNothing);
    expect(service.configured, isEmpty);
  });

  testWidgets('없는 상품과 체험 문구는 선택할 수 없고 약관과 방침을 현재 언어로 연다', (tester) async {
    final links = <Uri>[];
    final service = FakeBilling()..products.remove(ProPlan.annual);
    await _open(tester, service, lang: AppLang.ja, links: links);
    expect(find.textContaining('無料体験'), findsNothing);
    expect(find.text('現在購入できません'), findsOneWidget);
    expect(find.textContaining('EUR 4,00'), findsNWidgets(2));
    await _tap(tester, find.text('利用規約'));
    await _tap(tester, find.text('プライバシーポリシー'));
    expect(links, [LegalLinks.terms(AppLang.ja), LegalLinks.privacy(AppLang.ja)]);
  });

  testWidgets('결제 중 입력을 막고 시트를 닫아도 결제 결과를 반영한다', (tester) async {
    final service = FakeBilling()..purchaseGate = Completer<void>();
    final container = await _open(tester, service);
    expect(find.textContaining('무료 체험'), findsNothing);
    await _tap(tester, find.byKey(_buy));
    expect(tester.widget<FilledButton>(find.byKey(_buy)).onPressed, isNull);
    expect(tester.widget<TextButton>(find.byKey(_restore)).onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    Navigator.of(tester.element(find.byKey(_buy))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(_buy), findsNothing);
    service.purchaseGate!.complete();
    await tester.pump();
    expect(container.read(isProProvider), isTrue);
    expect(service.purchases, 1);
  });

  testWidgets('결제 오류 원문은 숨기고 보류 안내만 보여 준다', (tester) async {
    final service = FakeBilling()
      ..error = PlatformException(
        code: rc.PurchasesErrorCode.paymentPendingError.index.toString(),
        message: 'private-data',
      );
    await _open(tester, service);
    await _tap(tester, find.byKey(_buy));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('private-data'), findsNothing);
    expect(find.text('결제가 끝나면 PRO가 켜져요.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  test('HTTPS 관리 주소와 Play 대체 주소를 구분한다', () {
    const valid = 'https://play.google.com/store/account/subscriptions?sku=sample';
    expect(subscriptionUri(_subscription(url: valid)).toString(), valid);
    for (final url in [null, '', 'http://example.com', 'javascript:alert(1)']) {
      expect(
        subscriptionUri(_subscription(url: url)).toString(),
        'https://play.google.com/store/account/subscriptions?package=com.aromemo.app',
      );
    }
  });

  for (final url in [null, 'https://play.google.com/store/account/subscriptions?sku=sample']) {
    testWidgets('설정과 탈퇴 창에서 같은 ${url == null ? 'Play 대체' : '스토어 제공'} 주소를 연다', (tester) async {
      final opened = <Uri>[];
      openExternalOverride = (uri) async {
        opened.add(uri);
        return true;
      };
      final expected = Uri.parse(
        url ?? 'https://play.google.com/store/account/subscriptions?package=com.aromemo.app',
      );
      await _open(tester, FakeBilling(), settings: _subscription(url: url));
      await _tap(tester, find.text('구독 관리'));
      expect(opened, [expected]);
      await _tap(tester, find.text('계정 삭제'));
      await tester.pumpAndSettle();
      await _tap(
        tester,
        find.descendant(of: find.byType(AlertDialog), matching: find.text('구독 관리')),
      );
      expect(opened, [expected, expected]);
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  }

  for (final (label, value) in [
    ('평생', paid),
    ('무료', free),
    ('해지 예약', _subscription(renew: false)),
  ]) {
    testWidgets('$label 상태의 설정과 탈퇴 확인 창에 관리 버튼과 만료일을 구분해 표시한다', (tester) async {
      await _open(tester, FakeBilling(), settings: value);
      expect(find.text('구독 관리'), value.isSubscription ? findsOneWidget : findsNothing);
      if (value.isSubscription) expect(find.textContaining('만료일'), findsOneWidget);
      await _tap(tester, find.text('계정 삭제'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AlertDialog), matching: find.text('구독 관리')),
        value.isSubscription ? findsOneWidget : findsNothing,
      );
    });
  }

  const sizes = [
    Size(360, 740),
    Size(372, 900),
    Size(714, 832),
    Size(757, 840),
    Size(832, 714),
    Size(412, 1000),
    Size(340, 330),
  ];
  for (final size in sizes) {
    for (final lang in AppLang.values) {
      testWidgets('$size ${lang.name} 페이월·구독 관리·탈퇴 창에 넘침이 없다', (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final service = FakeBilling();
        service.products[ProPlan.annual] = fakeOffer(ProPlan.annual, trial: true);
        await _open(tester, service, lang: lang);
        expect(find.text('EUR 36,00'), findsOneWidget);
        expect(find.textContaining('EUR 3,00'), findsOneWidget);
        expect(
          find.textContaining(tr('7일 무료 체험', '7-day free trial', '7日間無料体験')),
          findsNWidgets(2),
        );
        if (lang != AppLang.ko) {
          expect(
            find.byWidgetPredicate((w) => w is Text && RegExp('[가-힣]').hasMatch(w.data ?? '')),
            findsNothing,
          );
        }
        await tester.ensureVisible(find.byKey(_buy));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _open(tester, FakeBilling(), lang: lang, settings: _subscription());
        final manage = tr('구독 관리', 'Manage subscription', '定期購入を管理');
        expect(find.text(manage), findsOneWidget);
        expect(find.textContaining('2099'), findsOneWidget);
        await _tap(tester, find.text(tr('계정 삭제', 'Delete account', 'アカウントを削除')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.descendant(of: find.byType(AlertDialog), matching: find.text(manage)),
          findsOneWidget,
        );
      });
    }
  }
}
