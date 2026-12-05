import 'package:material_ui/material_ui.dart';

/// 디자인 토큰: 색·간격·모서리·모션 값을 한곳에서 관리합니다.
abstract final class AppColors {
  static const accentLight = Color(0xFFA8703F);
  static const accentDark = Color(0xFFE4B887);

  static const bgLightTop = Color(0xFFF7F2EC);
  static const bgLightBottom = Color(0xFFEDE6F3);
  static const bgDarkTop = Color(0xFF14121C);
  static const bgDarkBottom = Color(0xFF221A30);

  // 글래스가 굴절할 배경 번짐 색
  static const blobWarm = Color(0xFFF2B880);
  static const blobRose = Color(0xFFE79AB0);
  static const blobLilac = Color(0xFFA996E0);
  static const blobMint = Color(0xFF8FCFC0);
}

abstract final class AppRadii {
  static const double card = 24;
  static const double tile = 18;
  static const double chip = 999;
}

abstract final class AppSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double huge = 32;

  /// 화면 좌우 여백
  static const double screen = 20;
}

abstract final class AppMotion {
  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 520);
  static const Curve enter = Curves.easeOutCubic;
  static const Curve pop = Curves.easeOutBack;
}
