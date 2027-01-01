import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/billing/subscription_links.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/legal_links.dart';
import 'package:fragrance_diary/core/open_link.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/features/history/scent_stats_sheet.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';
import 'support/settings_harness.dart';

const _buy = ValueKey('billing-purchase');
const _restore = ValueKey('billing-restore');
const _close = ValueKey('paywall-close');
const _managePaywall = ValueKey('paywall-manage-subscription');
const _withdrawalKey = ValueKey('paywall-legal-withdrawal');
const _planNoticeKey = ValueKey('paywall-legal-plan');
const _exceptionsKey = ValueKey('paywall-legal-exceptions');

Future<({ProviderContainer container, Future<bool>? paywallResult})> _open(
  WidgetTester tester,
  FakeBilling service, {
  AppLang lang = AppLang.ko,
  ProState? settings,
  ProState? paywallPro,
  List<Uri>? links,
  bool dark = false,
}) async {
  L.current = lang;
  SharedPreferences.setMockInitialValues({
    AppLangController.storageKey: lang.name,
    AuthController.onboardingKey: true,
  });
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
  if (paywallPro != null) service.current = paywallPro;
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
  Future<bool>? paywallResult;
  await tester.pumpWidget(
    UncontrolledProviderScope(
      key: UniqueKey(),
      container: container,
      child: MaterialApp(
        theme: dark
            ? AppTheme.dark(AppPreset.values.first)
            : AppTheme.light(AppPreset.values.first),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                if (settings == null) {
                  paywallResult = showPaywallSheet(context);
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
  return (container: container, paywallResult: paywallResult);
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

void _expectNoTrialText() {
  for (final phrase in const ['무료 체험', '7일 무료', 'free trial', 'Free trial', '無料体験']) {
    expect(find.textContaining(phrase), findsNothing, reason: '체험 문구 금지: $phrase');
  }
}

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
    _expectNoTrialText();
    expect(service.configured, isEmpty);
  });

  testWidgets('없는 상품과 체험 문구는 선택할 수 없고 약관과 방침을 현재 언어로 연다', (tester) async {
    final links = <Uri>[];
    final service = FakeBilling()..products.remove(ProPlan.annual);
    await _open(tester, service, lang: AppLang.ja, links: links);
    _expectNoTrialText();
    expect(find.text('現在購入できません'), findsOneWidget);
    // 월간 카드, 법정 표시(B-2), 구매 버튼 3곳에 스토어 가격 문자열이 표시된다.
    expect(find.textContaining('EUR 4,00'), findsNWidgets(3));
    await _tap(tester, find.text('利用規約'));
    await _tap(tester, find.text('プライバシーポリシー'));
    await _tap(tester, find.text('特定商取引法に基づく表記'));
    expect(links, [
      LegalLinks.terms(AppLang.ja),
      LegalLinks.privacy(AppLang.ja),
      LegalLinks.tokushoho,
    ]);
  });

  testWidgets('일본 판매자 표시 링크는 일본어 PRO 화면에만 있다', (tester) async {
    for (final lang in AppLang.values) {
      await _open(tester, FakeBilling(), lang: lang);
      expect(
        find.byKey(const ValueKey('paywall-tokushoho')),
        lang == AppLang.ja ? findsOneWidget : findsNothing,
        reason: lang.name,
      );
    }
  });

  testWidgets('결제 중 입력을 막고 시트를 닫아도 결제 결과를 반영한다', (tester) async {
    final service = FakeBilling()..purchaseGate = Completer<void>();
    final opened = await _open(tester, service);
    _expectNoTrialText();
    await _tap(tester, find.byKey(_buy));
    expect(tester.widget<FilledButton>(find.byKey(_buy)).onPressed, isNull);
    expect(tester.widget<TextButton>(find.byKey(_restore)).onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    Navigator.of(tester.element(find.byKey(_buy))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(_buy), findsNothing);
    service.purchaseGate!.complete();
    await tester.pump();
    expect(opened.container.read(isProProvider), isTrue);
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

  for (final lang in AppLang.values) {
    testWidgets('${lang.name}: 요금제별 법정 표시(B-1~B-3)·글자 크기·구매 버튼·닫기 버튼이 규격에 맞다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final opened = await _open(tester, FakeBilling(), lang: lang);
      _expectNoTrialText();

      // B-1·B-2·B-3 글자 크기 >= 12, 불투명도 >= 0.75
      final b1 = tester.widget<Text>(find.byKey(_withdrawalKey));
      final b2Initial = tester.widget<Text>(find.byKey(_planNoticeKey));
      final b3 = tester.widget<Text>(find.byKey(_exceptionsKey));
      expect(b1.style?.fontSize, greaterThanOrEqualTo(12));
      expect(b1.style?.fontWeight, FontWeight.w700);
      expect(b1.style?.color?.a, greaterThanOrEqualTo(0.75));
      expect(b2Initial.style?.fontSize, greaterThanOrEqualTo(12));
      expect(b2Initial.style?.color?.a, greaterThanOrEqualTo(0.75));
      expect(b3.style?.fontSize, greaterThanOrEqualTo(12));
      expect(b3.style?.color?.a, greaterThanOrEqualTo(0.75));

      // 기본 선택(연간): 연간 문구 + EUR 36,00 + 구독하기 버튼
      expect(b2Initial.data, contains('EUR 36,00'));
      expect(b2Initial.data, contains('Google Play'));
      expect(b2Initial.data, contains(tr('매년', 'annually', '毎年')));
      expect(
        find.descendant(
          of: find.byKey(_buy),
          matching: find.text(
            tr('연 EUR 36,00 구독하기', 'Subscribe · EUR 36,00/year', '年額 EUR 36,00 で登録'),
          ),
        ),
        findsOneWidget,
      );

      // 월간 선택 시 월간 문구 + EUR 4,00으로 바뀐다.
      await _tap(tester, find.text(ProPlan.monthly.label));
      await tester.pumpAndSettle();
      final b2Monthly = tester.widget<Text>(find.byKey(_planNoticeKey));
      expect(b2Monthly.data, contains('EUR 4,00'));
      expect(b2Monthly.data, contains('Google Play'));
      expect(b2Monthly.data, contains(tr('매월', 'monthly', '毎月')));
      expect(
        find.descendant(
          of: find.byKey(_buy),
          matching: find.text(
            tr('월 EUR 4,00 구독하기', 'Subscribe · EUR 4,00/month', '月額 EUR 4,00 で登録'),
          ),
        ),
        findsOneWidget,
      );

      // 평생 소장 선택 시 평생 문구 + EUR 85,00 + 구매하기 버튼으로 바뀐다.
      await _tap(tester, find.text(ProPlan.lifetime.label));
      await tester.pumpAndSettle();
      final b2Lifetime = tester.widget<Text>(find.byKey(_planNoticeKey));
      expect(b2Lifetime.data, contains('EUR 85,00'));
      expect(b2Lifetime.data, contains(tr('자동 갱신되지 않아요', 'No automatic renewal', '自動更新はありません')));
      expect(
        find.descendant(
          of: find.byKey(_buy),
          matching: find.text(
            tr('평생 소장 · EUR 85,00 구매하기', 'Buy · Lifetime · EUR 85,00', '買い切り · EUR 85,00 で購入'),
          ),
        ),
        findsOneWidget,
      );

      if (lang != AppLang.ko) {
        expect(
          find.byWidgetPredicate((w) => w is Text && RegExp('[가-힣]').hasMatch(w.data ?? '')),
          findsNothing,
        );
      }

      // 닫기 버튼: 터치 영역 >= 48, Semantics 라벨, 누르면 false로 닫힌다.
      final closeBtn = find.byKey(_close);
      await tester.ensureVisible(closeBtn);
      await tester.pumpAndSettle();
      final closeSize = tester.getSize(closeBtn);
      expect(closeSize.width, greaterThanOrEqualTo(48));
      expect(closeSize.height, greaterThanOrEqualTo(48));
      expect(
        find.descendant(of: closeBtn, matching: find.bySemanticsLabel(tr('닫기', 'Close', '閉じる'))),
        findsOneWidget,
      );
      await tester.tap(closeBtn);
      await tester.pumpAndSettle();
      expect(await opened.paywallResult, isFalse);
      expect(find.byKey(_buy), findsNothing);
    });
  }

  testWidgets('iOS에서는 결제 수단 이름을 App Store로 표시한다', (tester) async {
    await _open(tester, FakeBilling(), lang: AppLang.ko);
    final b2 = tester.widget<Text>(find.byKey(_planNoticeKey));
    expect(b2.data, contains('App Store'));
    expect(b2.data, isNot(contains('Google Play')));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final url in [null, 'https://play.google.com/store/account/subscriptions?sku=sample']) {
    testWidgets('구독 PRO 페이월에서는 구독 관리 버튼이 ${url == null ? 'Play 대체' : '스토어 제공'} 주소를 연다', (
      tester,
    ) async {
      final opened = <Uri>[];
      openExternalOverride = (uri) async {
        opened.add(uri);
        return true;
      };
      final expected = Uri.parse(
        url ?? 'https://play.google.com/store/account/subscriptions?package=com.aromemo.app',
      );
      await _open(tester, FakeBilling(), paywallPro: _subscription(url: url));
      expect(tester.widget<FilledButton>(find.byKey(_buy)).onPressed, isNull);
      expect(find.text('현재 이용 중인 플랜이에요'), findsOneWidget);
      expect(find.byKey(_managePaywall), findsOneWidget);
      await _tap(tester, find.byKey(_managePaywall));
      expect(opened, [expected]);
    });
  }

  testWidgets('평생 PRO 페이월에서는 구매 버튼 비활성이고 구독 관리 버튼이 없다', (tester) async {
    await _open(tester, FakeBilling(), paywallPro: paid);
    expect(tester.widget<FilledButton>(find.byKey(_buy)).onPressed, isNull);
    expect(find.text('현재 이용 중인 플랜이에요'), findsOneWidget);
    expect(find.byKey(_managePaywall), findsNothing);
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
      await openAccountSheet(tester);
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
      await openAccountSheet(tester);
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
      for (final dark in [false, true]) {
        testWidgets(
          '$size ${lang.name} ${dark ? 'dark' : 'light'}: 페이월·통계 잠금·설정·탈퇴 창에 넘침이 없고 법정 표시가 보인다',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);
            final service = FakeBilling();
            await _open(tester, service, lang: lang, dark: dark);
            expect(find.text('EUR 36,00'), findsOneWidget);
            expect(find.textContaining('EUR 3,00'), findsOneWidget);
            _expectNoTrialText();
            if (lang != AppLang.ko) {
              expect(
                find.byWidgetPredicate((w) => w is Text && RegExp('[가-힣]').hasMatch(w.data ?? '')),
                findsNothing,
              );
            }
            await tester.ensureVisible(find.byKey(_buy));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final b1Rect = tester.getRect(find.byKey(_withdrawalKey));
            final buyRect = tester.getRect(find.byKey(_buy));
            expect(find.byKey(_exceptionsKey), findsOneWidget);
            expect(
              b1Rect.top >= 0 &&
                  b1Rect.bottom <= size.height &&
                  b1Rect.bottom <= buyRect.top &&
                  buyRect.bottom <= size.height,
              isTrue,
              reason:
                  'B-1 and buy button must be visible on screen ($size ${lang.name}): b1=$b1Rect buy=$buyRect',
            );

            // 통계 잠금 화면(무료 상태에서 이번 달 탭 선택) 넘침 없음 + 체험 문구 없음
            L.current = lang;
            SharedPreferences.setMockInitialValues({AppLangController.storageKey: lang.name});
            final statsPrefs = await SharedPreferences.getInstance();
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  sharedPreferencesProvider.overrideWithValue(statsPrefs),
                  proOverride(free),
                ],
                child: MaterialApp(
                  theme: dark
                      ? AppTheme.dark(AppPreset.values.first)
                      : AppTheme.light(AppPreset.values.first),
                  home: Builder(
                    builder: (context) => Scaffold(
                      body: TextButton(
                        onPressed: () => showScentStatsSheet(context),
                        child: const Text('open_stats'),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.tap(find.text('open_stats'));
            await tester.pumpAndSettle();
            await tester.tap(find.textContaining(StatsRange.thisMonth.label));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            _expectNoTrialText();
            expect(
              find.text(
                tr(
                  '월간 · 연간 · 평생 소장 중에서 고를 수 있어요',
                  'Choose monthly, annual, or lifetime',
                  '月額・年額・買い切りから選べます',
                ),
              ),
              findsOneWidget,
            );
            if (lang != AppLang.ko) {
              expect(
                find.byWidgetPredicate((w) => w is Text && RegExp('[가-힣]').hasMatch(w.data ?? '')),
                findsNothing,
              );
            }

            if (!dark) {
              await _open(tester, FakeBilling(), lang: lang, settings: _subscription());
              final manage = tr('구독 관리', 'Manage subscription', '定期購入を管理');
              expect(find.text(manage), findsOneWidget);
              expect(find.textContaining('2099'), findsOneWidget);
              await openAccountSheet(tester);
              await _tap(tester, find.text(tr('계정 삭제', 'Delete account', 'アカウントを削除')));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(
                find.descendant(of: find.byType(AlertDialog), matching: find.text(manage)),
                findsOneWidget,
              );
            }
          },
        );
      }
    }
  }
}
