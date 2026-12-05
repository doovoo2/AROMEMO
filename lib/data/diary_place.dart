import '../core/i18n.dart';
import 'models.dart';
import 'record_tags.dart';

/// 다이어리 장면의 장소. 장소 해시태그로 정하고, 없으면 뿌린 시점(언제?)에 어울리는 곳입니다.
enum DiaryPlace {
  myRoom('내 방', 'My room', true, ['집', '내방', '내 방', '홈', '자취', '기숙사']),
  cafe('카페', 'Cafe', true, ['카페', '커피', '라떼', '브런치', '디저트', '베이커리', 'cafe', 'coffee']),
  park('공원', 'Park', false, ['공원', '산책', '숲', '피크닉', '등산', '정원', 'park']),
  stadium('야구장', 'Ballpark', false, ['야구', '경기장', '축구', '스타디움', '직관', '페스티벌']),
  office('회사·학교', 'Office · School', true, [
    '회사',
    '학교',
    '사무실',
    '오피스',
    '출근',
    '학원',
    '강의',
    '수업',
    '캠퍼스',
    '회의',
  ]),
  gallery('전시회', 'Exhibition', true, ['전시', '미술관', '갤러리', '박물관', '팝업']),
  restaurant('레스토랑', 'Restaurant', true, ['레스토랑', '식당', '맛집', '디너', '다이닝', '파스타', '와인', '오마카세']),
  mall('쇼핑몰', 'Mall', true, ['쇼핑', '백화점', '아울렛', '마트', '편집숍']),
  sea('바다', 'Beach', false, ['바다', '해변', '바닷가', '해수욕장', '비치', '오션', '서핑', '제주']),
  bookstore('도서관·서점', 'Library · Bookstore', true, ['도서관', '서점', '북카페', '책방', '독서', '스터디']),
  blossom('벚꽃길', 'Cherry blossom path', false, ['벚꽃', '꽃길', '꽃구경', '봄나들이', '수목원']),
  hanRiver('한강·야경', 'Riverside at night', false, ['한강', '야경', '강변', '루프탑', '전망대', '남산', '밤산책']),
  hotel('호텔·라운지', 'Hotel lounge', true, ['호텔', '라운지', '호캉스', '리조트', '라운지바', '칵테일바', '애프터눈티']),
  travel('여행·거리', 'Trip · Streets', false, ['여행', '공항', '유럽', '휴가', '관광', '거리', '골목']),
  theater('공연장·극장', 'Concert · Theater', true, ['공연장', '극장', '영화관', '뮤지컬', '오페라', '콘서트', '연극']),
  bedroom('침실', 'Bedroom', true, ['침실', '침대', '숙면', '잠옷']),
  bathroom('욕실', 'Bathroom', true, ['욕실', '샤워', '목욕', '반신욕', '화장실']),
  gym('헬스장', 'Gym', true, ['헬스', '운동', '필라테스', '요가', '크로스핏', 'gym']),
  entrance('현관', 'Entrance', true, ['현관']),
  dressRoom('드레스룸', 'Dressing room', true, ['드레스룸', '옷방']),
  vanity('화장대', 'Vanity', true, ['화장대', '메이크업']);

  const DiaryPlace(this.labelKo, this.labelEn, this.indoor, this.keywords);

  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final bool indoor;
  final List<String> keywords;

  // '바다'처럼 다른 낱말을 품은 태그가 엉뚱한 곳으로 가지 않게 확인 순서를 정해 둡니다.
  static const _order = [
    sea,
    bookstore,
    blossom,
    hanRiver,
    hotel,
    travel,
    theater,
    cafe,
    park,
    stadium,
    office,
    gallery,
    restaurant,
    mall,
    bathroom,
    gym,
    bedroom,
    dressRoom,
    vanity,
    entrance,
    myRoom,
  ];

  /// 장소 프리셋 태그나 직접 입력한 태그만 봅니다(기분·목적 프리셋은 장소가 아님).
  static DiaryPlace fromTags(Iterable<String> tags, {Occasion? occasion}) {
    for (final raw in tags) {
      final tag = normalizeRecordTag(raw);
      final category = categoryOfRecordTag(tag);
      if (category != null && category != RecordTagCategory.place) continue;
      final lower = tag.toLowerCase();
      for (final p in _order) {
        if (p.keywords.any(lower.contains)) return p;
      }
    }
    return occasion == null ? myRoom : forOccasion(occasion);
  }

  /// 장소 태그가 없을 때: 뿌린 시점에 어울리는 곳.
  static DiaryPlace forOccasion(Occasion o) => switch (o) {
    Occasion.beforeWork => entrance,
    Occasion.goingOut => dressRoom,
    Occasion.afterShower => bathroom,
    Occasion.afterWorkout => gym,
    Occasion.beforeDate => vanity,
    Occasion.bedtime => bedroom,
    Occasion.custom => myRoom,
  };
}

/// 뿌린 시각에 따른 하늘: 아침 5–9시, 낮 10–16시, 저녁 노을 17–19시, 그 밖은 밤.
enum DayPhase {
  morning,
  day,
  evening,
  night;

  static DayPhase of(DateTime t) {
    final h = t.hour;
    if (h >= 5 && h < 10) return morning;
    if (h >= 10 && h < 17) return day;
    if (h >= 17 && h < 20) return evening;
    return night;
  }
}

/// 계절(공원 나무 색). 메모·태그에 계절 낱말이 있으면 그것을 먼저 따릅니다.
enum Season {
  spring,
  summer,
  autumn,
  winter;

  static Season of(DateTime t, {String hint = ''}) {
    if (hint.contains('벚꽃') || hint.contains('봄')) return spring;
    if (hint.contains('낙엽') || hint.contains('단풍') || hint.contains('가을')) return autumn;
    if (hint.contains('첫눈') || hint.contains('눈사람') || hint.contains('겨울')) return winter;
    if (hint.contains('여름') || hint.contains('수영')) return summer;
    return switch (t.month) {
      3 || 4 || 5 => spring,
      6 || 7 || 8 => summer,
      9 || 10 || 11 => autumn,
      _ => winter,
    };
  }
}
