import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';

/// 뿌리기 기록 해시태그 분류(기분·목적·장소).
enum RecordTagCategory {
  mood('기분', 'Mood', Icons.auto_awesome_rounded, Color(0xFFD96D8E), [
    '설레임',
    '행복함',
    '차분함',
    '상쾌함',
    '자신감',
    '힐링',
    '우울함',
    '외로움',
    '피곤함',
  ]),
  purpose('목적', 'Purpose', Icons.favorite_outline_rounded, Color(0xFF8C74CC), [
    '데이트',
    '친구들 모임',
    '가족 모임',
    '동아리',
    '출근·업무',
    '소개팅',
    '혼자 시간',
    '여행',
    '기념일',
  ]),
  place('장소', 'Place', Icons.place_outlined, Color(0xFF569D90), [
    '카페',
    '공원',
    '야구장',
    '회사·학교',
    '전시회',
    '레스토랑',
    '쇼핑몰',
    '집',
    '바다',
    '도서관·서점',
    '벚꽃길',
    '한강·야경',
    '호텔·라운지',
    '여행·거리',
    '공연장·극장',
  ]);

  const RecordTagCategory(this.labelKo, this.labelEn, this.icon, this.color, this.presets);

  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final IconData icon;
  final Color color;
  final List<String> presets;
}

/// 해시태그 문자열 정리: 앞쪽 '#'과 불필요한 공백을 제거합니다.
String normalizeRecordTag(String raw) {
  final stripped = raw.trim().replaceFirst(RegExp(r'^#+'), '').trim();
  return stripped.replaceAll(RegExp(r'\s+'), ' ');
}

/// 프리셋에 속한 태그라면 그 분류를 돌려줍니다(직접 입력한 태그는 null).
RecordTagCategory? categoryOfRecordTag(String tag) {
  final normalized = normalizeRecordTag(tag);
  for (final cat in RecordTagCategory.values) {
    if (cat.presets.contains(normalized)) return cat;
  }
  return null;
}
