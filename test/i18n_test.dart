import 'dart:ui' show Size;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/i18n_data_en.dart';
import 'package:fragrance_diary/data/catalog_en.dart';
import 'package:fragrance_diary/data/day_phrase.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/record_tags.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart' show MaterialLocalizations;
import 'package:shared_preferences/shared_preferences.dart';

final _hangul = RegExp(r'[가-힣]');

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 5, 1, 9));
}

void main() {
  tearDown(() => L.current = AppLang.ko);

  // iOS 시뮬레이터 점검(12-22): 영어 화면에 '1 logs', '1 sprays'가 보였습니다.
  test('영어 개수 표현은 1이면 단수로 쓴다', () {
    expect(enCount(1, 'log'), '1 log');
    expect(enCount(0, 'log'), '0 logs');
    expect(enCount(3, 'spray'), '3 sprays');
    expect(enCount(1, 'malformed item'), '1 malformed item');
  });

  group('언어 선택(한국어/English)', () {
    test('tr·trData·trFamily는 고른 언어로 보여 주고, 저장값은 한국어 그대로 둔다', () {
      L.current = AppLang.ko;
      expect(tr('오늘', 'Today'), '오늘');
      expect(trData('장미'), '장미');
      expect(Occasion.beforeWork.label, '출근 전');

      L.current = AppLang.en;
      expect(tr('오늘', 'Today'), 'Today');
      expect(trData('장미'), 'rose');
      expect(trData('설레임'), 'Excited');
      expect(trData('직접 입력한 태그'), '직접 입력한 태그'); // 사전에 없으면 원문
      expect(trFamily('우디 스모키 히노끼'), 'woody smoky hinoki');
      expect(Occasion.beforeWork.label, 'Before work');
      expect(BodyPart.wristL.label, 'Left wrist');
      expect(Concentration.edp.label, 'Eau de Parfum');
      expect(Occasion.beforeWork.code, 'before_work'); // 저장 코드는 그대로
    });

    test('카탈로그의 모든 노트·향 계열·기록 태그에 영어 이름이 있다', () {
      final missingNotes = <String>{};
      final hangulFamilies = <String>{};
      L.current = AppLang.en;
      for (final p in sampleCatalog) {
        for (final n in [...p.top, ...p.middle, ...p.base, ...p.signature]) {
          if (!kDataEn.containsKey(n)) missingNotes.add(n);
        }
        if (_hangul.hasMatch(p.familyLocal)) hangulFamilies.add(p.family);
        expect(_hangul.hasMatch(p.nameLocal), isFalse, reason: p.id);
        expect(_hangul.hasMatch(p.brandLocal), isFalse, reason: p.id);
        expect(_hangul.hasMatch(p.descriptionLocal), isFalse, reason: p.id);
      }
      expect(missingNotes, isEmpty);
      expect(hangulFamilies, isEmpty);
      for (final c in RecordTagCategory.values) {
        for (final tag in c.presets) {
          expect(kDataEn.containsKey(tag), isTrue, reason: tag);
        }
      }
    });

    test('일본어 카탈로그의 제품명·소개·향 계열·노트에 한글이 남지 않는다', () {
      L.current = AppLang.ja;
      for (final p in sampleCatalog) {
        final labels = [
          p.displayName,
          p.descriptionLocal,
          p.familyLocal,
          ...[...p.top, ...p.middle, ...p.base, ...p.signature].map(trData),
        ];
        expect(labels.where(_hangul.hasMatch), isEmpty, reason: p.id);
      }
    });

    test('카탈로그의 모든 향수에 영어 소개 글이 있고, 영어 화면에서 그 번역을 보여 준다', () {
      final ids = {for (final p in sampleCatalog) p.id};
      final missing = ids.where((id) => !kDescriptionEn.containsKey(id)).toList();
      final unknown = kDescriptionEn.keys.where((id) => !ids.contains(id)).toList();
      expect(missing, isEmpty, reason: '영어 소개 글이 없는 향수');
      expect(unknown, isEmpty, reason: '카탈로그에 없는 id');
      for (final entry in kDescriptionEn.entries) {
        expect(entry.value.trim(), isNotEmpty, reason: entry.key);
        expect(_hangul.hasMatch(entry.value), isFalse, reason: entry.key);
      }

      final perfume = perfumeById('chanel_no5_edp')!;
      L.current = AppLang.en;
      expect(perfume.descriptionLocal, kDescriptionEn[perfume.id]);
      L.current = AppLang.ko;
      expect(perfume.descriptionLocal, perfume.description); // 한국어 원문은 그대로
    });

    test('영어 화면의 그날의 한 줄은 영어 문장이고 노트도 영어다', () {
      L.current = AppLang.en;
      final perfume = perfumeById('chanel_no5_edp')!;
      final phrase = dayPhraseFor([
        SprayLog(
          id: 'a',
          perfumeId: perfume.id,
          sprayedAt: DateTime(2026, 12, 5, 9),
          occasion: Occasion.beforeWork,
          points: const {BodyPart.wristL: 2},
          tags: const ['설레임'],
        ),
      ], perfumeById)!;
      expect(_hangul.hasMatch(phrase.text), isFalse, reason: phrase.text);
      expect(phrase.text, startsWith('A fluttery day'));
      expect(phrase.note, isNotEmpty); // 그림 찾기용 노트 이름은 한국어 그대로
    });

    testWidgets('설정에서 언어를 바꾸면 열린 화면이 그 자리에서 새 언어로 바뀌고 기기에 저장된다', (tester) async {
      SharedPreferences.setMockInitialValues({AppLangController.storageKey: 'en'});
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          weatherProvider.overrideWith(_StaticWeather.new),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const FragranceDiaryApp()),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Today'), findsWidgets);
      expect(find.text('오늘'), findsNothing);
      // Flutter 기본 문구(라이선스 화면 제목 등)도 앱에서 고른 언어를 따릅니다(iOS 점검 12-22).
      String licenses() =>
          MaterialLocalizations.of(tester.element(find.byType(AppShell))).licensesPageTitle;
      expect(licenses(), 'Licenses');

      container.read(appLangProvider.notifier).select(AppLang.ko);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('오늘'), findsWidgets);
      expect(find.text('Today'), findsNothing);
      expect(prefs.getString(AppLangController.storageKey), 'ko');
      expect(licenses(), '라이선스');

      container.read(appLangProvider.notifier).select(AppLang.ja);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(licenses(), 'ライセンス');
    });
  });
}
