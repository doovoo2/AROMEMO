import 'models.dart';

/// 취향 카드에서 고르고, 캐릭터 화면에서 일기와 견주는 향의 계열 열두 가지.
/// 카탈로그의 계열 문구('플로럴 프루티 바닐라')에 나오는 낱말을 이 열두 가지로 묶습니다.
const kScentGroups = <String, List<String>>{
  '플로럴': ['플로럴', '로즈', '아이리스', '튜베로즈', '네롤리', '바이올렛'],
  '우디': ['우디', '우드', '오드', '샌달우드', '베티버', '패출리', '파출리', '시더', '편백'],
  '앰버': ['앰버', '오리엔탈', '레진', '인센스'],
  '시트러스': ['시트러스'],
  '프루티': ['프루티', '트로피컬', '체리', '베리', '무화과'],
  '구르망': ['구르망', '바닐라', '스위트', '허니', '커피', '아몬드', '밀키', '코코넛', '카라멜', '초콜릿', '너티'],
  '아로마틱': ['아로마틱', '푸제르', '라벤더', '허벌', '민트'],
  '머스크': ['머스크', '파우더리', '스킨센트', '클린', '비누', '코튼'],
  '스파이시': ['스파이시', '사프란'],
  '그린': ['그린', '티', '그린티'],
  '레더': ['레더', '스웨이드'],
  '아쿠아': ['아쿠아', '아쿠아틱', '마린', '솔티'],
};

final _groupOfWord = {
  for (final MapEntry(key: group, value: words) in kScentGroups.entries)
    for (final word in words) word: group,
};

final _cache = Expando<List<String>>('scentGroups');

/// [p]의 계열. 문구에 적힌 순서라 첫 번째가 대표 계열입니다. 묶을 낱말이 없으면 비어 있습니다.
List<String> scentGroupsOf(Perfume p) => _cache[p] ??= List.unmodifiable({
  for (final word in p.family.split(RegExp(r'[\s·/]+'))) ?_groupOfWord[word],
});
