import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';

void main() {
  Set<String> find(String q) => {
    for (final p in sampleCatalog)
      if (p.matches(q)) p.id,
  };

  test('브랜드·향수 이름은 띄어쓰기를 어떻게 해도 똑같이 검색된다', () {
    for (final p in sampleCatalog) {
      for (final name in [p.brandKo, p.nameKo, p.brand, p.name]) {
        expect(p.matches(name), isTrue, reason: '${p.id}: $name');
        expect(p.matches(name.replaceAll(' ', '')), isTrue, reason: '${p.id}: $name 붙여쓰기');
      }
      // 브랜드와 이름을 모두 붙여 써도, 순서를 바꿔 띄어 써도 찾습니다.
      expect(p.matches('${p.brandKo}${p.nameKo}'.replaceAll(' ', '')), isTrue, reason: p.id);
      expect(p.matches('${p.nameKo} ${p.brandKo}'), isTrue, reason: p.id);
    }
    expect(find('루이비통'), find('루이 비통'));
    expect(find('루이비통').toSet(), {
      for (final p in sampleCatalog)
        if (p.brand == 'Louis Vuitton') p.id,
    });
    final miuMiu = {
      for (final p in sampleCatalog)
        if (p.brand == 'Miu Miu') p.id,
    };
    expect(find('미우미우').toSet(), miuMiu);
    expect(find('미 우미우').toSet(), miuMiu);
  });

  test('작은따옴표·하이픈·악센트 없이도 검색된다', () {
    expect(find('attrape reves'), contains('lv_attrape_reves'));
    expect(find('attrapereves'), contains('lv_attrape_reves'));
    expect(find('limmensite'), contains('lv_limmensite'));
    expect(find("l’immensité"), contains('lv_limmensite'));
  });

  test('흔히 다르게 쓰는 브랜드 이름으로도 검색된다', () {
    for (final (alias, brand) in [
      ('딥디크', 'Diptyque'),
      ('카르티에', 'Cartier'),
      ('이브생로랑', 'Yves Saint Laurent'),
      ('ysl', 'Yves Saint Laurent'),
      ('mfk', 'Maison Francis Kurkdjian'),
      ('비디케이', 'BDK Parfums'),
    ]) {
      final all = sampleCatalog.where((p) => p.brand == brand).map((p) => p.id).toSet();
      expect(all, isNotEmpty, reason: brand);
      expect(find(alias), containsAll(all), reason: alias);
    }
  });

  test('비슷한 소리로 다르게 적어도 검색된다', () {
    for (final (q, id) in [
      ('소바주', 'dior_sauvage_edt'),
      ('샤넬 넘버5', 'chanel_no5_edp'),
      ('no.5', 'chanel_no5_edp'),
      ('샤넬5', 'chanel_no5_edp'),
    ]) {
      expect(find(q), contains(id), reason: q);
    }
    expect(find('바카라루즈'), find('바카라 루쥬'));
    expect(find('바카라루즈'), hasLength(2));
    expect(find('산탈33'), find('상탈 33'));
    expect(find('산탈33'), hasLength(1));
    expect(find('블랙오피엄'), find('블랙 오피움'));
    for (final (q, same) in [('클로에', '끌로에'), ('콤데가르송', '꼼데가르송'), ('테르 데르메스', '떼르 데르메스')]) {
      expect(find(q), find(same), reason: q);
      expect(find(q), isNotEmpty, reason: q);
    }
    for (final q in ['쟈스민', '재스민']) {
      expect(find(q), find('자스민'), reason: q);
    }
    // 뜻이 다른 낱말까지 합치지는 않습니다(배 → 베르가못).
    for (final p in sampleCatalog.where((p) => p.matches('배'))) {
      final all = [p.brandKo, p.nameKo, p.family, ...p.top, ...p.middle, ...p.base];
      expect(all.any((s) => s.contains('배')), isTrue, reason: p.id);
    }
  });

  test('부향률을 붙여 찾을 수 있고, 관계없는 향수는 나오지 않는다', () {
    for (final id in find('샤넬 edp')) {
      final p = sampleCatalog.firstWhere((p) => p.id == id);
      expect((p.brand, p.concentration.short), ('Chanel', 'EDP'));
    }
    expect(find('샤넬 edp'), isNotEmpty);
    expect(find('루이비통디올'), isEmpty);
    expect(find('없는향수이름'), isEmpty);
    expect(find('  '), hasLength(sampleCatalog.length));
    expect(find("'-"), isEmpty);
  });

  test('노트를 일본어로도 찾을 수 있다', () {
    expect(find('ローズ'), isNotEmpty);
  });
}
