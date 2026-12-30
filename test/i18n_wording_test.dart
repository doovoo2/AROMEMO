import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/i18n_data_en.dart';
import 'package:fragrance_diary/core/i18n_data_ja.dart';
import 'package:fragrance_diary/core/i18n_ja.dart';
import 'package:fragrance_diary/core/i18n_outfits_en.dart';
import 'package:fragrance_diary/core/i18n_outfits_ja.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/catalog_en.dart';
import 'package:fragrance_diary/data/scent_stats.dart';

/// 12-23 영어·일본어 검수에서 고친 말이 다시 들어오지 않게 지키는 테스트.
void main() {
  tearDown(() => L.current = AppLang.ko);

  test('영어는 미국식 철자로 쓰고, 향을 낡거나 어색한 말로 부르지 않는다', () {
    final banned = RegExp(
      r'\b(colours?|coloured|cosy|centre|smouldering|panelled|chilli|liquorice|favourites?|'
      r'oriental|somalian|madagascan|litchi|steady seller|overwhelming|fatal)\b',
      caseSensitive: false,
    );
    final found = [
      for (final e in kDescriptionEn.entries)
        if (banned.hasMatch(e.value)) '${e.key}: ${e.value}',
      for (final e in {...kDataEn, ...kOutfitsEn}.entries)
        if (banned.hasMatch(e.value)) '${e.key}: ${e.value}',
    ];
    expect(found, isEmpty);
  });

  test('옷 이름의 영어는 다른 뜻으로 읽히지 않는다', () {
    // bikers = 오토바이 타는 사람, jumper = 스웨터, stadium jacket·H-line = 영어에 없는 말.
    final banned = RegExp(
      r'\b(bikers|jumper|stadium|H-line)\b|\boxford and\b',
      caseSensitive: false,
    );
    expect([
      for (final v in kOutfitsEn.values)
        if (banned.hasMatch(v)) v,
    ], isEmpty);
  });

  test('일본어는 다른 뜻으로 읽히는 말을 쓰지 않는다', () {
    // 着香 = 식품에 향을 입힘, 噴射 = 세차게 뿜음, 展示会 = 업계 전시회, 前向き·後ろ向き = 긍정적·부정적,
    // ブラッシュ = 솔(brush), ヶ月·か月을 섞지 않음, 방금 쓴 낱말이 두 번 이어지지 않음.
    final banned = RegExp('着香|噴射|展示会|前向き|後ろ向き|ブラッシュ|ヶ月|衣類|デニムデニム|フーディー');
    // 바이커 쇼츠 말고 ショーツ만 쓰면 일본에서는 속옷으로 읽힙니다.
    final underwear = RegExp('(?<!バイカー)ショーツ');
    L.current = AppLang.ja;
    final outfits = [for (final look in AvatarLook.all) look.label];
    expect(outfits.length, greaterThan(100));
    expect([
      for (final v in [
        ...kUiJa.values,
        ...kDataJa.values,
        ...kOutfitsJa.values,
        ...outfits, // 새 옷장은 이름을 코드에 바로 적어 둡니다.
      ])
        if (banned.hasMatch(v) || underwear.hasMatch(v)) v,
    ], isEmpty);
    // 이달의 향기 캐릭터와 스티커북은 세 언어를 한 줄에 적으므로 파일째로 봅니다.
    for (final path in ['lib/data/scent_character_text.dart', 'lib/data/sticker_text.dart']) {
      expect(
        [
          for (final line in File(path).readAsLinesSync())
            if (!line.trimLeft().startsWith('//') &&
                (banned.hasMatch(line) || underwear.hasMatch(line)))
              line.trim(),
        ],
        isEmpty,
        reason: path,
      );
    }
  });

  test('줄인 말이나 다른 뜻의 말로 되돌아가지 않는다(12-30)', () {
    L.current = AppLang.en;
    expect(
      [
        for (final look in AvatarLook.all)
          if (RegExp(r'\bsweat,', caseSensitive: false).hasMatch(look.label)) look.label,
      ],
      isEmpty,
      reason: '윗옷을 sweat이라고만 쓰면 땀으로 읽힙니다(sweat set·sweat shorts는 쓰는 말)',
    );
    final settings = File('lib/features/settings/settings_sheet.dart').readAsStringSync();
    expect(settings, isNot(contains('着せ替え')), reason: '설정의 꾸미기는 옷 갈아입히기만이 아닙니다');
  });

  test('통계의 이번 달은 달력의 달이므로 최근 한 달로 옮기지 않는다', () {
    L.current = AppLang.en;
    expect(StatsRange.thisMonth.label, 'This month');
    L.current = AppLang.ja;
    expect(StatsRange.thisMonth.label, '今月');
  });

  test('향수 탭의 향조 묶음 이름은 어느 언어에서도 겹치지 않는다', () {
    final keys = {for (final p in sampleCatalog) p.primaryFamily};
    for (final lang in AppLang.values) {
      L.current = lang;
      final labels = [for (final k in keys) trFamily(k)];
      expect(labels.toSet().length, labels.length, reason: '${lang.name}: ${labels..sort()}');
    }
  });
}
