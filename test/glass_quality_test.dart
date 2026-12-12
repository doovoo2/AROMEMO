import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<ProviderContainer> open(Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    return c;
  }

  test('글래스 품질은 고르지 않았으면(예전 자동 포함) 표준이다', () async {
    final c = await open({});
    expect(c.read(glassQualityProvider), GlassQuality.standard);
  });

  test('고른 글래스 품질은 저장되고, 예전에 저장한 값도 그대로 읽는다', () async {
    final c = await open({GlassQualityController.storageKey: 'premium'});
    expect(c.read(glassQualityProvider), GlassQuality.premium);
    c.read(glassQualityProvider.notifier).select(GlassQuality.minimal);
    c.invalidate(glassQualityProvider);
    expect(c.read(glassQualityProvider), GlassQuality.minimal);
  });
}
