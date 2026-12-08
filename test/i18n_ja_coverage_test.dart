import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n_data_en.dart';
import 'package:fragrance_diary/core/i18n_data_ja.dart';
import 'package:fragrance_diary/core/i18n_ja.dart';
import 'package:fragrance_diary/core/i18n_outfits_en.dart';
import 'package:fragrance_diary/core/i18n_outfits_ja.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/notes.dart';
import 'package:fragrance_diary/data/perfume_metadata.dart';
import 'package:fragrance_diary/data/record_tags.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/data/weather_cities.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';

/// 일본어 화면에 영어·한국어가 섞여 나오지 않게 지키는 테스트.
void main() {
  test('아바타 옷차림·헤어 이름은 일본어가 있고 한글이 남아 있지 않다', () {
    final missing = [
      for (final ko in kOutfitsEn.keys)
        if (!kOutfitsJa.containsKey(ko)) ko,
    ];
    expect(missing, isEmpty, reason: 'i18n_outfits_ja.dart에 없는 이름: ${missing.take(20).join(', ')}');
    final hangul = RegExp('[가-힣]');
    final leftover = [
      for (final ja in kOutfitsJa.values)
        if (hangul.hasMatch(ja)) ja,
    ];
    expect(leftover, isEmpty);
  });

  test('영어 이름이 있는 노트·태그·계열은 일본어 이름도 있다', () {
    final missing = [
      for (final ko in kDataEn.keys)
        if (!kDataJa.containsKey(ko)) ko,
    ];
    expect(missing, isEmpty, reason: 'i18n_data_ja.dart에 없는 낱말: ${missing.take(20).join(', ')}');
  });

  test('선택 항목 이름(부위·장소·정렬·아바타·도시 등)은 일본어가 있다', () {
    final missing = <String>[];
    void check(String ko, String en) {
      if (kUiJa[ko] == null && kUiJa[en] == null) missing.add(ko);
    }

    for (final v in AppPreset.values) {
      check(v.labelKo, v.english);
      check(v.moodKo, v.moodEn);
    }
    for (final v in AvatarStyle.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in AvatarSilhouette.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in AvatarBuild.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in AccessorySlot.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in AvatarAccessory.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in AvatarOutfit.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in HairStyle.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in CatalogSort.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in DiaryPlace.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in BrandTier.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in Occasion.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in BodyPart.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in NoteKind.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in PerfumeGender.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in RecordTagCategory.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in StatsRange.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in WeatherKind.values) {
      check(v.labelKo, v.labelEn);
    }
    for (final v in WeatherCity.all) {
      check(v.nameKo, v.nameEn);
      check(v.regionKo, v.regionEn);
    }
    expect(missing, isEmpty, reason: 'i18n_ja.dart에 없는 이름: ${missing.take(20).join(', ')}');
  });
}
