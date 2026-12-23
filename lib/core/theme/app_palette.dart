import 'package:material_ui/material_ui.dart';

import '../i18n.dart';

/// 앱 컬러 프리셋. 이름은 향조(香調)에서 따왔습니다.
enum AppPreset {
  floral('플로럴', 'Floral', '파스텔 핑크 · 포근하고 사랑스러운', 'Pastel pink · cozy and sweet'),
  citrus('시트러스', 'Citrus', '블루 · 시원하고 산뜻한', 'Blue · cool and fresh'),
  woody('우디', 'Woody', '가을 · 차분하고 따뜻한', 'Autumn · calm and warm'),
  musk('머스크', 'Musk', '겨울 · 하얗고 깨끗한', 'Winter · white and clean');

  const AppPreset(this.labelKo, this.english, this.moodKo, this.moodEn);

  final String labelKo;
  String get label => tr(labelKo, english);
  final String english;
  final String moodKo;
  final String moodEn;
  String get mood => tr(moodKo, moodEn);

  static AppPreset fromName(String? name) => AppPreset.values.asNameMap()[name] ?? AppPreset.floral;

  AppPalette palette(Brightness brightness) =>
      brightness == Brightness.dark ? _darkPalettes[this]! : _lightPalettes[this]!;
}

/// 프리셋 한 벌의 색. ThemeExtension이라 프리셋을 바꾸면 화면 전체가 부드럽게 물듭니다.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.accent,
    required this.bgTop,
    required this.bgBottom,
    required this.blobs,
    required this.surface,
    required this.surfaceBorder,
    required this.paper,
    required this.paperLine,
    required this.ink,
    required this.inkSoft,
    required this.tapes,
  });

  /// 버튼·강조 색.
  final Color accent;

  /// 배경 그라데이션 위·아래.
  final Color bgTop;
  final Color bgBottom;

  /// 글래스가 굴절할 배경 번짐 4색. [0]은 최근 향수 색이 없을 때의 기본 번짐입니다.
  final List<Color> blobs;

  /// 읽는 카드 면과 테두리.
  final Color surface;
  final Color surfaceBorder;

  /// 다이어리 종이·줄·잉크.
  final Color paper;
  final Color paperLine;
  final Color ink;

  /// 덜 중요한 작은 글자. 종이 위에서 대비 4.5 이상을 지킵니다(`test/first_run_and_contrast_test.dart`).
  final Color inkSoft;

  /// 마스킹 테이프 색(3가지).
  final List<Color> tapes;

  /// 날씨 추천 순위(1·2·3위)의 배지와 작은 글자 색. 밝은 화면에선 진하게, 어두운 화면에선 밝게 둡니다.
  Color rankInk(int rank, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return switch (rank) {
      1 => Color.lerp(accent, ink, 0.3)!,
      2 => dark ? const Color(0xFFB9A8DE) : const Color(0xFF6B5C8A),
      _ => dark ? const Color(0xFF93BFA9) : const Color(0xFF4C685B),
    };
  }

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ??
      AppPreset.floral.palette(Theme.of(context).brightness);

  @override
  AppPalette copyWith({Color? accent, Color? paper, Color? ink}) => AppPalette(
    accent: accent ?? this.accent,
    bgTop: bgTop,
    bgBottom: bgBottom,
    blobs: blobs,
    surface: surface,
    surfaceBorder: surfaceBorder,
    paper: paper ?? this.paper,
    paperLine: paperLine,
    ink: ink ?? this.ink,
    inkSoft: inkSoft,
    tapes: tapes,
  );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    List<Color> l(List<Color> a, List<Color> b) => [
      for (var i = 0; i < a.length && i < b.length; i++) c(a[i], b[i]),
    ];
    return AppPalette(
      accent: c(accent, other.accent),
      bgTop: c(bgTop, other.bgTop),
      bgBottom: c(bgBottom, other.bgBottom),
      blobs: l(blobs, other.blobs),
      surface: c(surface, other.surface),
      surfaceBorder: c(surfaceBorder, other.surfaceBorder),
      paper: c(paper, other.paper),
      paperLine: c(paperLine, other.paperLine),
      ink: c(ink, other.ink),
      inkSoft: c(inkSoft, other.inkSoft),
      tapes: l(tapes, other.tapes),
    );
  }
}

const _lightPalettes = <AppPreset, AppPalette>{
  // 파스텔 핑크·라일락·피치: 여성스럽고 포근한 봄 꽃다발
  AppPreset.floral: AppPalette(
    accent: Color(0xFFC4577F),
    bgTop: Color(0xFFFFF5F7),
    bgBottom: Color(0xFFF6EAF6),
    blobs: [Color(0xFFF5AFC3), Color(0xFFDCC3F2), Color(0xFFFFD2BF), Color(0xFFC9EADC)],
    surface: Color(0xB8FFFBFC),
    surfaceBorder: Color(0xF2FFFFFF),
    paper: Color(0xFFFFFAF6),
    paperLine: Color(0xFFF2D8DF),
    ink: Color(0xFF5B3848),
    inkSoft: Color(0xFF8B6174),
    tapes: [Color(0xFFF6BFCF), Color(0xFFCDE7D9), Color(0xFFFBE2B4)],
  ),
  // 스카이·아쿠아·페리윙클 + 레몬 한 방울: 시원하고 산뜻한 여름 바람
  AppPreset.citrus: AppPalette(
    accent: Color(0xFF2E7BC0),
    bgTop: Color(0xFFF2F8FD),
    bgBottom: Color(0xFFE5EFFA),
    blobs: [Color(0xFF8ECBF2), Color(0xFFA5E2DB), Color(0xFFB7C4F6), Color(0xFFF4E99E)],
    surface: Color(0xB8FCFEFF),
    surfaceBorder: Color(0xF2FFFFFF),
    paper: Color(0xFFFAFDFF),
    paperLine: Color(0xFFD3E4F2),
    ink: Color(0xFF23446A),
    inkSoft: Color(0xFF527190),
    tapes: [Color(0xFFBEDFF7), Color(0xFFF5ECAE), Color(0xFFCBEEE7)],
  ),
  // 앰버·테라코타·세이지: 낙엽 진 숲처럼 중성적이고 따뜻한 가을
  AppPreset.woody: AppPalette(
    accent: Color(0xFF9A5A33),
    bgTop: Color(0xFFF8F1E7),
    bgBottom: Color(0xFFEEE2D2),
    blobs: [Color(0xFFE8AC74), Color(0xFFD78D6D), Color(0xFFB8BE8A), Color(0xFFD9B98E)],
    surface: Color(0xB8FFFCF7),
    surfaceBorder: Color(0xEFFFFFFF),
    paper: Color(0xFFFBF5EA),
    paperLine: Color(0xFFE7D7C0),
    ink: Color(0xFF4A3222),
    inkSoft: Color(0xFF7F6550),
    tapes: [Color(0xFFE8C298), Color(0xFFC8CEA0), Color(0xFFE8B39F)],
  ),
  // 아이스 블루·실버 라일락·펄: 첫눈처럼 하얗고 깨끗한 겨울
  AppPreset.musk: AppPalette(
    accent: Color(0xFF5B7095),
    bgTop: Color(0xFFFCFDFE),
    bgBottom: Color(0xFFEDF0F6),
    blobs: [Color(0xFFCFDDF2), Color(0xFFE0DAF3), Color(0xFFEDE6DD), Color(0xFFD8ECE7)],
    surface: Color(0xD0FFFFFF),
    surfaceBorder: Color(0xFFFFFFFF),
    paper: Color(0xFFFFFFFF),
    paperLine: Color(0xFFE2E7EF),
    ink: Color(0xFF3A4558),
    inkSoft: Color(0xFF667389),
    tapes: [Color(0xFFDAE5F2), Color(0xFFEBE4F5), Color(0xFFF0EAE2)],
  ),
};

const _darkPalettes = <AppPreset, AppPalette>{
  AppPreset.floral: AppPalette(
    accent: Color(0xFFF2A6C0),
    bgTop: Color(0xFF1C1218),
    bgBottom: Color(0xFF2A1826),
    blobs: [Color(0xFFE07A9B), Color(0xFF9C7CC9), Color(0xFFE29F80), Color(0xFF6FAE99)],
    surface: Color(0x14FFFFFF),
    surfaceBorder: Color(0x1CFFFFFF),
    paper: Color(0xFF2A2026),
    paperLine: Color(0xFF3E2D36),
    ink: Color(0xFFF4DEE7),
    inkSoft: Color(0xFFC0A3B0),
    tapes: [Color(0xFF9E5D74), Color(0xFF5E8A78), Color(0xFFA88B57)],
  ),
  AppPreset.citrus: AppPalette(
    accent: Color(0xFF86C5F2),
    bgTop: Color(0xFF0D1520),
    bgBottom: Color(0xFF112337),
    blobs: [Color(0xFF3D8ED0), Color(0xFF3AA79C), Color(0xFF5C6ED6), Color(0xFFB4A54E)],
    surface: Color(0x14FFFFFF),
    surfaceBorder: Color(0x1CFFFFFF),
    paper: Color(0xFF17222E),
    paperLine: Color(0xFF253546),
    ink: Color(0xFFDDEBF7),
    inkSoft: Color(0xFF93AEC6),
    tapes: [Color(0xFF3F6E92), Color(0xFF8C8448), Color(0xFF3F837A)],
  ),
  AppPreset.woody: AppPalette(
    accent: Color(0xFFE0B083),
    bgTop: Color(0xFF16110D),
    bgBottom: Color(0xFF251A12),
    blobs: [Color(0xFFC9874E), Color(0xFFB8674A), Color(0xFF7E8655), Color(0xFFA98457)],
    surface: Color(0x14FFFFFF),
    surfaceBorder: Color(0x1CFFFFFF),
    paper: Color(0xFF2A221B),
    paperLine: Color(0xFF3C3127),
    ink: Color(0xFFF1E2CF),
    inkSoft: Color(0xFFBFA88F),
    tapes: [Color(0xFF8E6A45), Color(0xFF6B7148), Color(0xFF8E5B49)],
  ),
  AppPreset.musk: AppPalette(
    accent: Color(0xFFBACAE6),
    bgTop: Color(0xFF121419),
    bgBottom: Color(0xFF1B1F28),
    blobs: [Color(0xFF5B6E8E), Color(0xFF6E648F), Color(0xFF8A8378), Color(0xFF5E8580)],
    surface: Color(0x16FFFFFF),
    surfaceBorder: Color(0x1FFFFFFF),
    paper: Color(0xFF1F232B),
    paperLine: Color(0xFF2E343F),
    ink: Color(0xFFE6EBF3),
    inkSoft: Color(0xFFA3ADBE),
    tapes: [Color(0xFF55657F), Color(0xFF675F80), Color(0xFF6F6A62)],
  ),
};
