import 'package:material_ui/material_ui.dart';

/// 디자인 토큰: 간격·모서리·모션 값을 한곳에서 관리합니다.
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

  /// 화면 좌우 여백
  static const double screen = 20;
}

abstract final class AppMotion {
  static const medium = Duration(milliseconds: 320);
  static const Curve enter = Curves.easeOutCubic;
}

/// 바탕색만 있고 선은 없는 입력칸 테두리.
OutlineInputBorder softInputBorder(double radius) =>
    OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide.none);
