/// 향기 캐릭터의 "향수병 속 한 달" 그림과 치수입니다.
///
/// 그림 원본과 자르는 법은 `D:\ComfyUI_dl\scent_globe\cut_app.py`에 있습니다. 그림을 바꾸면 아래 숫자도 같이 바꿉니다.
library;

import 'package:flutter/widgets.dart';

const _dir = 'assets/character';

/// 기분 언덕 한 줄. [edge]는 그림 위에서 언덕 윗선까지의 높이(폭 [kHillWidth] 기준)이고, 그 위는 비어 있습니다.
/// [fill]은 언덕 아래로 이어지는 색이면서 달력과 이름표에서 그 기분을 나타내는 색입니다.
typedef HillArt = ({String asset, double height, double edge, Color fill});

const double kHillWidth = 640;

/// 기분 태그마다 언덕 하나. 태그 아홉 개가 모두 있어야 합니다(`test/scent_globe_art_test.dart`).
const Map<String, HillArt> kMoodHills = {
  '설레임': (asset: '$_dir/hill_excited.webp', height: 89, edge: 34.8, fill: Color(0xFFEBA4A9)),
  '행복함': (asset: '$_dir/hill_happy.webp', height: 98, edge: 30.3, fill: Color(0xFFE0B968)),
  '차분함': (asset: '$_dir/hill_calm.webp', height: 102, edge: 37.1, fill: Color(0xFFA2BDC9)),
  '상쾌함': (asset: '$_dir/hill_fresh.webp', height: 96, edge: 33.0, fill: Color(0xFFA1BC7B)),
  '자신감': (asset: '$_dir/hill_confident.webp', height: 98, edge: 39.1, fill: Color(0xFFE29974)),
  '힐링': (asset: '$_dir/hill_healing.webp', height: 112, edge: 51.1, fill: Color(0xFF88A888)),
  '우울함': (asset: '$_dir/hill_gloomy.webp', height: 116, edge: 45.4, fill: Color(0xFF8A9AB2)),
  '외로움': (asset: '$_dir/hill_lonely.webp', height: 112, edge: 52.8, fill: Color(0xFFAD929F)),
  '피곤함': (asset: '$_dir/hill_tired.webp', height: 99, edge: 30.4, fill: Color(0xFFD7D4D9)),
};

/// 기분 색([HillArt.fill]) 위에 얹는 글자색. 아홉 색 모두에서 또렷합니다.
const Color kMoodInk = Color(0xFF3E291C);

/// 달에 맞는 하늘. 봄 3~5월, 여름 6~8월, 가을 9~11월, 겨울 12~2월.
String globeSky(int month) => switch (month) {
  >= 3 && <= 5 => '$_dir/sky_spring.webp',
  >= 6 && <= 8 => '$_dir/sky_summer.webp',
  >= 9 && <= 11 => '$_dir/sky_autumn.webp',
  _ => '$_dir/sky_winter.webp',
};

/// 병 그림(정사각형 [kFlaconSize]). 가운데 둥근 창은 뚫려 있고, 펌프는 따로 움직이게 [kBulbAsset]으로 떼어 두었습니다.
const kFlaconAsset = '$_dir/flacon.webp';
const kBulbAsset = '$_dir/bulb.webp';
const double kFlaconSize = 1024;
const Offset kFlaconWindowCenter = Offset(433.7, 572.2);
const double kFlaconWindowRadius = 292.1;
const Rect kFlaconBulb = Rect.fromLTRB(728, 173, 925, 398);
