import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n_data_en.dart';
import 'package:fragrance_diary/core/i18n_data_ja.dart';
import 'package:fragrance_diary/data/catalog_en.dart';
import 'package:fragrance_diary/data/perfume_metadata.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';

/// 2027-01-01 사용자 요청 18종과, 그때 이미 있던 2종.
void main() {
  Iterable<String> ids(String query) =>
      sampleCatalog.where((p) => p.matches(query)).map((p) => p.id);

  test('18종 모두 병 그림·영어 소개·성별이 있고, 같은 병을 쓰는 것은 더 테이블 컬렉션 5종뿐이다', () {
    expect(catalog202701, hasLength(18));
    for (final p in catalog202701) {
      expect(kDescriptionEn, contains(p.id));
      final asset = bottleAssetPathFor(p);
      expect(asset, isNotNull, reason: p.id);
      expect(File(asset!).existsSync(), isTrue, reason: asset);
    }
    final table = catalog202701.where((p) => p.bottleKey == 'b30_in_table');
    expect(table, hasLength(5));
    expect(catalog202701.map((p) => p.bottleKey).toSet(), hasLength(14));
    expect(
      {
        for (final p in catalog202701)
          if (genderOfPerfume(p) != PerfumeGender.unisex) p.id: genderOfPerfume(p),
      },
      {
        'bvlgari_omnia_amethyste_edp': PerfumeGender.women,
        'armani_power_of_you_edp': PerfumeGender.women,
      },
    );
  });

  test('사용자가 적은 이름 그대로 찾으면 나온다', () {
    for (final (query, id) in [
      ('디올 쟈도르 오 드 퍼퓸', 'dior_jador_edp'),
      ('아무아쥬 가이던스 오 드 퍼퓸', 'amouage_guidance'),
      ('푸에기아 1833 플로르 데 후에소', 'fueguia_flor_de_hueso_edp'),
      ('바이레도 나이트 베일스 카사블랑카 릴리', 'byredo_casablanca_lily_extrait'),
      ('불가리 옴니아 아메시스트 오 드 퍼퓸', 'bvlgari_omnia_amethyste_edp'),
      ('스테판 움베르 루카 솔레이 드 제다 망고 키스', 'slh_soleil_de_jeddah_mango_kiss_edp'),
      ('아르마니 파워 오브 유 오 드 퍼퓸', 'armani_power_of_you_edp'),
      ('메모 파리 마두라이', 'memo_paris_madurai_edp'),
      ('Stephane Humbert Lucas', 'slh_soleil_de_jeddah_mango_kiss_edp'),
      ('フエギア', 'fueguia_flor_de_hueso_edp'),
      ('カサブランカ リリー', 'byredo_casablanca_lily_extrait'),
      ('マドゥライ', 'memo_paris_madurai_edp'),
      ('インセンフ リーフ', 'insenf_leaf_crush_edp'),
    ]) {
      expect(ids(query), contains(id), reason: query);
    }
  });

  test('인센프는 12종이고 두 모음 이름으로도 나뉘어 나온다', () {
    for (final query in ['인센프', 'insenf', 'INSENF', 'インセンフ']) {
      expect(ids(query), hasLength(12), reason: query);
    }
    expect(ids('insenf the closet collection'), hasLength(7));
    expect(ids('인센프 더 테이블 컬렉션'), hasLength(5));
    expect(ids('나이트 베일스'), hasLength(4));
  });

  test('새로 넣은 노트 이름은 영어·일본어로도 나온다', () {
    for (final note in ['삼부카', '숯', '김부각']) {
      expect(ids(note), isNotEmpty, reason: note);
      expect(kDataEn[note], isNotNull, reason: note);
      expect(kDataJa[note], isNotNull, reason: note);
    }
  });
}
