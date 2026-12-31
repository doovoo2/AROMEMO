import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/store_age.dart';
import 'package:fragrance_diary/features/auth/login_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart' show Key;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/foldable.dart';
import 'support/screen_boot.dart';

/// 스토어가 알려 주는 나이대(미국 텍사스·캘리포니아 법). 근거: docs/briefs/2026-12-31-age-signal.md
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.fragrancediary/native');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  var asked = 0;

  void store(Object? Function() answer) {
    asked = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'storeAgeRange') return null;
      asked++;
      return answer();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  test('확실히 만 14세 미만인 나이대만 미만으로 본다', () {
    expect(storeUnder14(null, null), isNull, reason: '나이를 알리지 않음');
    for (final (lower, upper) in const [(0, 12), (null, 12), (null, 13), (0, 13)]) {
      expect(storeUnder14(lower, upper), isTrue, reason: '$lower~$upper');
    }
    // 13~15세 칸에는 14세와 15세도 있어, 지금처럼 로그인할 때 본인에게 묻습니다.
    for (final (lower, upper) in const [(13, 15), (14, 17), (16, 17), (18, null)]) {
      expect(storeUnder14(lower, upper), isFalse, reason: '$lower~$upper');
    }
  });

  test('법이 적용되지 않거나 오류가 나면 모름이다', () async {
    expect(await readStoreUnder14(), isNull, reason: '네이티브 연결 없음');
    store(() => null);
    expect(await readStoreUnder14(), isNull);
    store(() => throw PlatformException(code: 'store'));
    expect(await readStoreUnder14(), isNull);
    store(() => {'lower': 0, 'upper': 12});
    expect(await readStoreUnder14(), isTrue);
  });

  test('스토어가 알린 결과는 본인 답으로 풀리지 않고 나이대는 저장하지 않는다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ProviderContainer open() =>
        ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    var c = open();
    await c.read(under14Provider.notifier).setByStore(true);
    await c.read(under14Provider.notifier).set(false);
    expect(c.read(under14Provider), isTrue);
    expect(prefs.getKeys(), {Under14Controller.storeKey});
    expect(prefs.get(Under14Controller.storeKey), isTrue);
    c.dispose();

    expect(Under14Controller.saved(prefs), isTrue, reason: '오류 보고를 시작하기 전에도 앎');
    c = open();
    addTearDown(c.dispose);
    expect(c.read(under14Provider), isTrue);
    await c.read(under14Provider.notifier).set(true);
    await c.read(under14Provider.notifier).setByStore(false);
    expect(c.read(under14Provider), isTrue, reason: '본인이 미만이라고 한 답은 남음');
    await c.read(under14Provider.notifier).set(false);
    expect(c.read(under14Provider), isFalse);
    expect(prefs.getKeys(), isEmpty);
  });

  testWidgets('앱을 열면 한 번 확인해 만 14세 미만 처리에 잇는다', (tester) async {
    store(() => {'upper': 12});
    final c = await bootApp(tester, duoOuter);
    expect(asked, 1);
    expect(c.read(under14Provider), isTrue);
    await closeScreen(tester);
  });

  testWidgets('모름이면 지난번에 스토어가 알린 결과를 지킨다', (tester) async {
    store(() => null);
    final c = await bootApp(tester, duoOuter, saved: {Under14Controller.storeKey: true});
    expect(asked, 1);
    expect(c.read(under14Provider), isTrue);
    await closeScreen(tester);
  });

  testWidgets('스토어가 만 14세 미만이라고 알렸으면 묻지 않고 로그인을 막는다', (tester) async {
    final auth = FakeAuthBackend();
    final c = await bootScreen(tester, const LoginScreen(), auth: auth);
    // 전에 본인이 만 14세 이상이라고 답한 기기에서도 막습니다.
    await c.read(age14ConfirmedProvider.notifier).confirm();
    await c.read(under14Provider.notifier).setByStore(true);
    await tester.tap(find.byKey(const Key('login_btn_google')));
    await settle(tester, 3);
    expect(find.byKey(const Key('age14_dialog')), findsNothing);
    expect(shownText('Aromemo는 만 14세 이상만 이용할 수 있어요'), findsOneWidget);
    expect(auth.signIns, 0);
    await closeScreen(tester);
  });

  testWidgets('나이를 묻는 동안 스토어가 만 14세 미만이라고 알려도 로그인을 막는다', (tester) async {
    final auth = FakeAuthBackend();
    final c = await bootScreen(tester, const LoginScreen(), auth: auth);
    await tester.tap(find.byKey(const Key('login_btn_google')));
    await settle(tester, 3);
    await c.read(under14Provider.notifier).setByStore(true);
    await tester.tap(find.byKey(const Key('age14_btn_yes')));
    await settle(tester, 3);
    expect(auth.signIns, 0);
    expect(c.read(age14ConfirmedProvider), isFalse);
    await closeScreen(tester);
  });

  test('Android 쪽은 법이 적용되는 사람에게만 나이대를 요청한다', () {
    const folder = 'android/app/src/main/kotlin/com/aromemo/app';
    final kotlin = File('$folder/StoreAge.kt').readAsStringSync();
    final required = kotlin.indexOf('MANDATORY_SHARING in');
    expect(required, greaterThan(0));
    expect(required, lessThan(kotlin.indexOf('requestAgeSignalsAccess(')));
    // 부모 동의 철회용 설치 번호는 읽지도 모으지도 않습니다.
    expect(kotlin, isNot(contains('installId')));
    expect(
      File('$folder/MainActivity.kt').readAsStringSync(),
      contains('"storeAgeRange" -> StoreAge.read(this, result)'),
    );
  });

  test('iPhone 쪽은 법이 적용되는 사람에게만 나이대를 요청한다', () {
    final swift = File('ios/Runner/StoreAge.swift').readAsStringSync();
    final required = swift.indexOf('.declaredAgeRangeRequired');
    expect(required, greaterThan(0));
    expect(required, lessThan(swift.indexOf('requestAgeRange(')));
    expect(
      File('ios/Runner/AppDelegate.swift').readAsStringSync(),
      contains('case "storeAgeRange":'),
    );
    expect(
      File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync(),
      contains('/* StoreAge.swift in Sources */,'),
    );
  });
}
