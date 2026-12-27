import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/auth/auth_backend.dart';
import 'package:fragrance_diary/core/billing/subscription_links.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/features/settings/usage_setting.dart';
import 'package:fragrance_diary/widgets/paywall_sheet.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';
import 'support/screen_boot.dart';
import 'support/settings_harness.dart';

const _free = ProState();
const _refundKey = ValueKey('paywall-legal-apple-refund');

String _allText(WidgetTester tester) => plain(
  tester.widgetList<RichText>(find.byType(RichText)).map((w) => w.text.toPlainText()).join('\n'),
);

/// App Store 지침 2.3.10: iPhone 앱 화면에 다른 모바일 플랫폼 이름을 적지 않습니다.
void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    L.current = AppLang.ko;
  });

  test('스토어 이름은 산 곳을 알면 그곳, 모르면 지금 기기의 것 하나만 쓴다', () {
    String name(BillingStore store, TargetPlatform platform) =>
        subscriptionStoreName(ProState(store: store), platform: platform);
    expect(name(BillingStore.unknown, TargetPlatform.iOS), 'App Store');
    expect(name(BillingStore.unknown, TargetPlatform.android), 'Google Play');
    expect(name(BillingStore.other, TargetPlatform.iOS), 'App Store');
    expect(name(BillingStore.playStore, TargetPlatform.iOS), 'Google Play');
    expect(name(BillingStore.appStore, TargetPlatform.android), 'App Store');
  });

  for (final lang in AppLang.values) {
    test('사용 숫자 안내는 OS 이름을 적지 않는다 (${lang.name})', () {
      L.current = lang;
      for (final text in [usageSummary(), usageDetails()]) {
        expect(text, isNot(matches(RegExp('Android|iOS'))));
      }
    });

    for (final (platform, own, other) in const [
      (TargetPlatform.iOS, 'App Store', 'Google Play'),
      (TargetPlatform.android, 'Google Play', 'App Store'),
    ]) {
      testWidgets('PRO 안내와 탈퇴 창에 이 기기의 스토어만 나온다 (${lang.name}, ${platform.name})', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        await bootScreen(
          tester,
          opener((ctx) => showPaywallSheet(ctx)),
          lang: lang,
          billing: FakeBilling(),
          pro: _free,
          size: const Size(320, 568),
        );
        await tester.tap(find.text('open'));
        await settle(tester, 5);
        expect(_allText(tester), allOf(contains(own), isNot(contains(other))));
        // iPhone에서만 환불을 신청하는 곳을 덧붙인다. 환불해 드리는 조건 문장은 그대로 둔다.
        expect(find.byKey(const ValueKey('paywall-legal-exceptions')), findsOneWidget);
        expect(
          find.byKey(_refundKey),
          platform == TargetPlatform.iOS ? findsOneWidget : findsNothing,
        );
        if (platform == TargetPlatform.iOS) {
          expect(
            tester.widget<Text>(find.byKey(_refundKey)).data,
            contains('reportaproblem.apple.com'),
          );
        }
        expect(tester.takeException(), isNull);
        await closeScreen(tester);

        await bootScreen(
          tester,
          opener(showSettingsSheet),
          lang: lang,
          auth: FakeAuthBackend(
            current: const AuthAccount(provider: SocialProvider.google, uid: 'u1'),
          ),
        );
        await tester.tap(find.text('open'));
        await settle(tester, 5);
        await openAccountSheet(tester);
        await tester.tap(find.text(tr('계정 삭제', 'Delete account', 'アカウントを削除')));
        await settle(tester, 4);
        expect(find.byType(AlertDialog), findsOneWidget);
        final dialog = plain(
          tester
              .widgetList<RichText>(
                find.descendant(of: find.byType(AlertDialog), matching: find.byType(RichText)),
              )
              .map((w) => w.text.toPlainText())
              .join('\n'),
        );
        expect(dialog, allOf(contains(own), isNot(contains(other))));
        expect(tester.takeException(), isNull);
        await closeScreen(tester);
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
}
