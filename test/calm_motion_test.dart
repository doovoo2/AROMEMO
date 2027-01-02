import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// iPhone의 '동작 줄이기'는 reduceMotion으로만 옵니다. 앱의 화면들은 disableAnimations를 봅니다.
void main() {
  for (final on in [true, false]) {
    testWidgets('iPhone의 동작 줄이기 ${on ? '켬' : '끔'}이 화면까지 전해진다', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        reduceMotion: on,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'ko'});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const FragranceDiaryApp(),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final screen = tester.element(find.byType(Navigator).first);
      expect(MediaQuery.disableAnimationsOf(screen), on);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
