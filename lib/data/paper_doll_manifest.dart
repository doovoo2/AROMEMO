// 아바타 v2 작업 폴더의 tools/v2_export_app.py가 만든 파일입니다. 직접 고치지 마세요.

/// 계절(날씨 추천에 씁니다).
enum DollSeason { spring, summer, fall, winter }

/// 종이인형 의상 한 장(앞 또는 뒤)에 딸린 레이어와 색 바꾸기 기준 밝기.
class DollGarmentView {
  const DollGarmentView({this.topMid, this.bottomMid, this.hide = false});

  /// 상의(원피스면 옷 전체) 색 바꾸기 레이어의 기준 밝기(없으면 null).
  final double? topMid;

  /// 하의 색 바꾸기 레이어의 기준 밝기(원피스면 null).
  final double? bottomMid;

  /// 베이스에서 지울 자리(신발 옆 발, 소매 위 어깨 윤곽) 마스크가 있는지.
  final bool hide;

  bool get top => topMid != null;
  bool get bottom => bottomMid != null;
}

class DollGarment {
  const DollGarment({
    required this.male,
    required this.seasons,
    required this.front,
    required this.back,
  });
  final bool male;
  final Set<DollSeason> seasons;
  final DollGarmentView front;
  final DollGarmentView back;
}

const dollGarments = <String, DollGarment>{
  'ath_ballet_mini': DollGarment(
    male: false,
    seasons: {DollSeason.fall, DollSeason.winter},
    front: DollGarmentView(topMid: 0.6193, bottomMid: 0.6429, hide: true),
    back: DollGarmentView(topMid: 0.6215, bottomMid: 0.6447, hide: true),
  ),
  'ath_golf_mini': DollGarment(
    male: false,
    seasons: {DollSeason.summer},
    front: DollGarmentView(topMid: 0.6235, bottomMid: 0.6443, hide: true),
    back: DollGarmentView(topMid: 0.6282, bottomMid: 0.6482, hide: true),
  ),
  'ath_hoodie': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6204, bottomMid: 0.6457, hide: true),
    back: DollGarmentView(topMid: 0.6243, bottomMid: 0.6494, hide: true),
  ),
  'ath_jogger': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6165, bottomMid: 0.6466, hide: true),
    back: DollGarmentView(topMid: 0.6165, bottomMid: 0.6473, hide: true),
  ),
  'ath_pilates': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6193, bottomMid: 0.6427, hide: true),
    back: DollGarmentView(topMid: 0.6204, bottomMid: 0.6466, hide: true),
  ),
  'ath_sweat_mini': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6153, bottomMid: 0.6463, hide: true),
    back: DollGarmentView(topMid: 0.6164, bottomMid: 0.6436, hide: true),
  ),
  'ath_tennis': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.6184, bottomMid: 0.6453),
    back: DollGarmentView(topMid: 0.6193, bottomMid: 0.6431, hide: true),
  ),
  'ath_tennis_pink': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6125, bottomMid: 0.64, hide: true),
    back: DollGarmentView(topMid: 0.6125, bottomMid: 0.6396, hide: true),
  ),
  'ath_zipup': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6204, bottomMid: 0.6496, hide: true),
    back: DollGarmentView(topMid: 0.6224, bottomMid: 0.6497, hide: true),
  ),
  'ballet': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6153, bottomMid: 0.6466, hide: true),
    back: DollGarmentView(topMid: 0.6165, bottomMid: 0.6455, hide: true),
  ),
  'blazer': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6114, bottomMid: 0.6379, hide: true),
    back: DollGarmentView(topMid: 0.6103, bottomMid: 0.6352, hide: true),
  ),
  'boy_cargo': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6142, bottomMid: 0.6387, hide: true),
    back: DollGarmentView(topMid: 0.6086, bottomMid: 0.6396, hide: true),
  ),
  'boy_cargo_mini': DollGarment(
    male: false,
    seasons: {DollSeason.fall, DollSeason.winter},
    front: DollGarmentView(topMid: 0.6114, bottomMid: 0.6458, hide: true),
    back: DollGarmentView(topMid: 0.6114, bottomMid: 0.6461, hide: true),
  ),
  'boy_denim_knee': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6115, bottomMid: 0.6466, hide: true),
    back: DollGarmentView(topMid: 0.6165, bottomMid: 0.6466, hide: true),
  ),
  'boy_hoodie_mini': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6165, bottomMid: 0.6373, hide: true),
    back: DollGarmentView(topMid: 0.6204, bottomMid: 0.6427, hide: true),
  ),
  'boy_preppy_mini': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6081, bottomMid: 0.625, hide: true),
    back: DollGarmentView(topMid: 0.609, bottomMid: 0.6065, hide: true),
  ),
  'boy_tee_jeans': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6165, bottomMid: 0.6427, hide: true),
    back: DollGarmentView(topMid: 0.6204, bottomMid: 0.6418, hide: true),
  ),
  'boy_varsity': DollGarment(
    male: false,
    seasons: {DollSeason.fall, DollSeason.winter},
    front: DollGarmentView(topMid: 0.6114, bottomMid: 0.6418, hide: true),
    back: DollGarmentView(topMid: 0.6105, bottomMid: 0.6387, hide: true),
  ),
  'date_blue_lace': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.6129, hide: true),
    back: DollGarmentView(topMid: 0.6236, hide: true),
  ),
  'date_bolero_slip': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6153, bottomMid: 0.6477, hide: true),
    back: DollGarmentView(topMid: 0.6165, bottomMid: 0.6505, hide: true),
  ),
  'date_burgundy_tweed': DollGarment(
    male: false,
    seasons: {DollSeason.fall, DollSeason.winter},
    front: DollGarmentView(topMid: 0.6244, hide: true),
    back: DollGarmentView(topMid: 0.6262, hide: true),
  ),
  'date_chiffon_mini': DollGarment(
    male: false,
    seasons: {DollSeason.summer},
    front: DollGarmentView(topMid: 0.6211),
    back: DollGarmentView(topMid: 0.6275, hide: true),
  ),
  'date_offshoulder': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6193, bottomMid: 0.645, hide: true),
    back: DollGarmentView(topMid: 0.6204, bottomMid: 0.6445, hide: true),
  ),
  'date_puff_flare': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.6243, bottomMid: 0.6477, hide: true),
    back: DollGarmentView(topMid: 0.6322, bottomMid: 0.6491, hide: true),
  ),
  'date_trench_mini': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6118, bottomMid: 0.6376),
    back: DollGarmentView(topMid: 0.6158, bottomMid: 0.6395, hide: true),
  ),
  'date_tweed_pleats': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6165, bottomMid: 0.6422),
    back: DollGarmentView(topMid: 0.6181, bottomMid: 0.6427, hide: true),
  ),
  'denim': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6153, bottomMid: 0.6391),
    back: DollGarmentView(topMid: 0.6164, bottomMid: 0.6422, hide: true),
  ),
  'fem_floral': DollGarment(
    male: false,
    seasons: {DollSeason.summer},
    front: DollGarmentView(topMid: 0.6204),
    back: DollGarmentView(topMid: 0.6275, hide: true),
  ),
  'fem_knee_pleats': DollGarment(
    male: false,
    seasons: {DollSeason.fall, DollSeason.winter},
    front: DollGarmentView(topMid: 0.62, bottomMid: 0.6457, hide: true),
    back: DollGarmentView(topMid: 0.6185, bottomMid: 0.6422, hide: true),
  ),
  'fem_mini_tweed': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6193, bottomMid: 0.6457, hide: true),
    back: DollGarmentView(topMid: 0.6232, bottomMid: 0.6469, hide: true),
  ),
  'fem_ribbon_mini': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.6243, bottomMid: 0.6505, hide: true),
    back: DollGarmentView(topMid: 0.6263, bottomMid: 0.6488, hide: true),
  ),
  'fem_shirt_dress': DollGarment(
    male: false,
    seasons: {DollSeason.summer},
    front: DollGarmentView(topMid: 0.6125, hide: true),
    back: DollGarmentView(topMid: 0.6125, hide: true),
  ),
  'gst_cape': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.6125, hide: true),
    back: DollGarmentView(topMid: 0.6164, hide: true),
  ),
  'gst_knee_flare': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.6325, bottomMid: 0.6458, hide: true),
    back: DollGarmentView(topMid: 0.6353, bottomMid: 0.6469, hide: true),
  ),
  'gst_knee_wrap': DollGarment(
    male: false,
    seasons: {DollSeason.summer},
    front: DollGarmentView(topMid: 0.6193, hide: true),
    back: DollGarmentView(topMid: 0.6227, hide: true),
  ),
  'gst_lace': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.5988, hide: true),
    back: DollGarmentView(topMid: 0.6052, hide: true),
  ),
  'gst_mini_pearl': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall, DollSeason.winter},
    front: DollGarmentView(topMid: 0.6075, hide: true),
    back: DollGarmentView(topMid: 0.6114, hide: true),
  ),
  'gst_navy': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.6086, hide: true),
    back: DollGarmentView(topMid: 0.6114, hide: true),
  ),
  'gst_satin': DollGarment(
    male: false,
    seasons: {DollSeason.summer},
    front: DollGarmentView(topMid: 0.6086, hide: true),
    back: DollGarmentView(topMid: 0.6125, hide: true),
  ),
  'gst_tweed': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.6145, hide: true),
    back: DollGarmentView(topMid: 0.6207, hide: true),
  ),
  'gst_tweed_mini': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.631, bottomMid: 0.6501, hide: true),
    back: DollGarmentView(topMid: 0.6354, bottomMid: 0.6505),
  ),
  'knit': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6193, bottomMid: 0.6438, hide: true),
    back: DollGarmentView(topMid: 0.6188, bottomMid: 0.6387, hide: true),
  ),
  'lavender': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6208, bottomMid: 0.6412, hide: true),
    back: DollGarmentView(topMid: 0.6243, bottomMid: 0.6416, hide: true),
  ),
  'masc_blazer': DollGarment(
    male: true,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6048, bottomMid: 0.63, hide: true),
    back: DollGarmentView(topMid: 0.6036, bottomMid: 0.6262, hide: true),
  ),
  'masc_cargo': DollGarment(
    male: true,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6086, bottomMid: 0.6363, hide: true),
    back: DollGarmentView(topMid: 0.6086, bottomMid: 0.6379, hide: true),
  ),
  'masc_coat': DollGarment(
    male: true,
    seasons: {DollSeason.winter},
    front: DollGarmentView(topMid: 0.5992, bottomMid: 0.6273, hide: true),
    back: DollGarmentView(topMid: 0.5957, bottomMid: 0.6273, hide: true),
  ),
  'masc_hoodie': DollGarment(
    male: true,
    seasons: {DollSeason.spring, DollSeason.fall, DollSeason.winter},
    front: DollGarmentView(topMid: 0.6125, bottomMid: 0.636, hide: true),
    back: DollGarmentView(topMid: 0.6125, bottomMid: 0.6348, hide: true),
  ),
  'masc_knit_polo': DollGarment(
    male: true,
    seasons: {DollSeason.summer},
    front: DollGarmentView(topMid: 0.6125, bottomMid: 0.634, hide: true),
    back: DollGarmentView(topMid: 0.6154, bottomMid: 0.634, hide: true),
  ),
  'masc_oxford_shorts': DollGarment(
    male: true,
    seasons: {DollSeason.summer},
    front: DollGarmentView(topMid: 0.6125, bottomMid: 0.6387, hide: true),
    back: DollGarmentView(topMid: 0.6165, bottomMid: 0.6418, hide: true),
  ),
  'masc_shirt': DollGarment(
    male: true,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6153, bottomMid: 0.6313, hide: true),
    back: DollGarmentView(topMid: 0.6181, bottomMid: 0.6313, hide: true),
  ),
  'masc_suit_vest': DollGarment(
    male: true,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.5957, bottomMid: 0.6308, hide: true),
    back: DollGarmentView(topMid: 0.5918, bottomMid: 0.6273, hide: true),
  ),
  'masc_trench': DollGarment(
    male: true,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6036, bottomMid: 0.6301, hide: true),
    back: DollGarmentView(topMid: 0.6047, bottomMid: 0.6273, hide: true),
  ),
  'masc_varsity': DollGarment(
    male: true,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6125, bottomMid: 0.6388, hide: true),
    back: DollGarmentView(topMid: 0.6125, bottomMid: 0.6416, hide: true),
  ),
  'masc_varsity_jeans': DollGarment(
    male: true,
    seasons: {DollSeason.fall, DollSeason.winter},
    front: DollGarmentView(topMid: 0.6047, bottomMid: 0.6348, hide: true),
    back: DollGarmentView(topMid: 0.6075, bottomMid: 0.6379, hide: true),
  ),
  'masc_windbreaker': DollGarment(
    male: true,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6109, bottomMid: 0.6408, hide: true),
    back: DollGarmentView(topMid: 0.6107, bottomMid: 0.6387, hide: true),
  ),
  'off_cardigan_knee': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6204, bottomMid: 0.6457, hide: true),
    back: DollGarmentView(topMid: 0.6243, bottomMid: 0.6462, hide: true),
  ),
  'off_knee_pencil': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6193, bottomMid: 0.6466, hide: true),
    back: DollGarmentView(topMid: 0.6243, bottomMid: 0.6496, hide: true),
  ),
  'off_mini_set': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6165, bottomMid: 0.6387, hide: true),
    back: DollGarmentView(topMid: 0.6192, bottomMid: 0.6457, hide: true),
  ),
  'off_shirt_wrap': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6142, bottomMid: 0.6466, hide: true),
    back: DollGarmentView(topMid: 0.6086, bottomMid: 0.6494, hide: true),
  ),
  'off_silk': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6165, bottomMid: 0.6424, hide: true),
    back: DollGarmentView(topMid: 0.6204, bottomMid: 0.6379, hide: true),
  ),
  'off_trench': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall},
    front: DollGarmentView(topMid: 0.6114, bottomMid: 0.6379, hide: true),
    back: DollGarmentView(topMid: 0.6125, bottomMid: 0.6309, hide: true),
  ),
  'off_tweed': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.fall, DollSeason.winter},
    front: DollGarmentView(topMid: 0.6236, bottomMid: 0.6455, hide: true),
    back: DollGarmentView(topMid: 0.6259, bottomMid: 0.6457, hide: true),
  ),
  'off_vest': DollGarment(
    male: false,
    seasons: {DollSeason.fall, DollSeason.winter},
    front: DollGarmentView(topMid: 0.6118, bottomMid: 0.6379, hide: true),
    back: DollGarmentView(topMid: 0.6158, bottomMid: 0.6379, hide: true),
  ),
  'rose': DollGarment(
    male: false,
    seasons: {DollSeason.spring, DollSeason.summer},
    front: DollGarmentView(topMid: 0.6181, hide: true),
    back: DollGarmentView(topMid: 0.6204, hide: true),
  ),
};

/// 헤어 레이어별 색 바꾸기 기준 밝기(앞모습 몸 뒤로 흐르는 머리가 없으면 behindMid가 null).
class DollHair {
  const DollHair({required this.overMid, this.behindMid, required this.backMid});
  final double overMid;
  final double? behindMid;
  final double backMid;
}

const dollHairsFemale = <String, DollHair>{
  'high_ponytail': DollHair(overMid: 0.5321, behindMid: 0.4915, backMid: 0.5262),
  'high_bun': DollHair(overMid: 0.5356, behindMid: 0.5168, backMid: 0.5227),
  'twin_braids': DollHair(overMid: 0.5373, behindMid: 0.5271, backMid: 0.537),
  'hippie_perm': DollHair(overMid: 0.518, behindMid: 0.4966, backMid: 0.518),
  'long_straight': DollHair(overMid: 0.5412, behindMid: 0.5334, backMid: 0.5178),
  'half_up': DollHair(overMid: 0.5373, behindMid: 0.511, backMid: 0.5373),
  'french_bob': DollHair(overMid: 0.5298, behindMid: 0.5255, backMid: 0.5297),
  'long_scurl': DollHair(overMid: 0.5451, behindMid: 0.5325, backMid: 0.5373),
  'ccurl_bob': DollHair(overMid: 0.5255, behindMid: 0.5216, backMid: 0.5247),
  'hush_medium': DollHair(overMid: 0.5419, behindMid: 0.5333, backMid: 0.5364),
  'layered_ccurl': DollHair(overMid: 0.5267, behindMid: 0.5216, backMid: 0.5227),
  'low_bun': DollHair(overMid: 0.5269, behindMid: 0.5223, backMid: 0.5336),
  'short_straight': DollHair(overMid: 0.5295, behindMid: 0.5255, backMid: 0.5258),
  'side_braid': DollHair(overMid: 0.5373, behindMid: 0.5255, backMid: 0.5312),
  'leaf_short': DollHair(overMid: 0.5331, behindMid: 0.5278, backMid: 0.522),
  'afro': DollHair(overMid: 0.4709, behindMid: 0.4737, backMid: 0.4787),
  'box_braids': DollHair(overMid: 0.4524, behindMid: 0.4118, backMid: 0.4296),
  'pixie': DollHair(overMid: 0.5216, behindMid: 0.5193, backMid: 0.5216),
  'locs': DollHair(overMid: 0.4816, behindMid: 0.4228, backMid: 0.4462),
  'hijab': DollHair(overMid: 0.5569, backMid: 0.5572),
};

const dollHairsMale = <String, DollHair>{
  'wolf': DollHair(overMid: 0.5227, behindMid: 0.5232, backMid: 0.5149),
  'short_crop': DollHair(overMid: 0.5031, behindMid: 0.5059, backMid: 0.514),
  'dandy_short': DollHair(overMid: 0.5227, behindMid: 0.5227, backMid: 0.5271),
  'two_block': DollHair(overMid: 0.5052, behindMid: 0.5031, backMid: 0.4953),
  'comma': DollHair(overMid: 0.5208, behindMid: 0.5213, backMid: 0.5216),
  'soft_perm': DollHair(overMid: 0.511, behindMid: 0.514, backMid: 0.5071),
  'slick_back': DollHair(overMid: 0.4266, behindMid: 0.4428, backMid: 0.4715),
  'buzz': DollHair(overMid: 0.5188, behindMid: 0.5137, backMid: 0.514),
  'medium_layered': DollHair(overMid: 0.5227, behindMid: 0.5149, backMid: 0.5265),
  'man_bun': DollHair(overMid: 0.502, behindMid: 0.4892, backMid: 0.4907),
  'high_top': DollHair(overMid: 0.362, behindMid: 0.4199, backMid: 0.4574),
  'taper_coils': DollHair(overMid: 0.417, behindMid: 0.4394, backMid: 0.418),
  'twists': DollHair(overMid: 0.454, behindMid: 0.4562, backMid: 0.4287),
  'locs_short': DollHair(overMid: 0.4478, behindMid: 0.427, backMid: 0.3981),
};

/// 얼굴(이목구비) 기본 입술색(밝은 피부 기준).
const dollFacesFemale = <String, int>{
  'classic': 0xFFD08F84,
  'chic': 0xFFCF8D82,
  'soft': 0xFFD4958A,
  'mature': 0xFFCF8F85,
  'cute': 0xFFD39086,
  'forties': 0xFFCD8D81,
  'monolid': 0xFFCC8C82,
};

const dollFacesMale = <String, int>{
  'clean': 0xFFD6A592,
  'soft': 0xFFD09F8F,
  'sharp': 0xFFD6A593,
  'forties': 0xFFD39F8D,
  'monolid': 0xFFD6A494,
};

/// 안경(앞모습만, 색 그대로). 그림은 `glasses/<성별>/<id>.webp`.
const dollGlasses = <String>['round_metal', 'square_acetate'];

/// 베이스 그림의 피부색(앱이 고른 피부톤으로 옮길 때 기준).
const dollBaseSkin = <String, int>{
  'female_front': 0xFFF4DDCA,
  'female_back': 0xFFF4DDCA,
  'male_front': 0xFFF4DCCA,
  'male_back': 0xFFF6DECB,
};

/// 의상별 기본 헤어.
const dollDefaultHairs = <String, String>{
  'ath_hoodie': 'hush_medium',
  'ath_jogger': 'hush_medium',
  'ath_pilates': 'high_bun',
  'ath_tennis': 'high_ponytail',
  'ath_zipup': 'high_ponytail',
  'ballet': 'high_bun',
  'blazer': 'low_bun',
  'boy_cargo': 'short_straight',
  'boy_tee_jeans': 'short_straight',
  'boy_varsity': 'leaf_short',
  'denim': 'long_scurl',
  'fem_floral': 'long_scurl',
  'gst_cape': 'french_bob',
  'gst_lace': 'long_scurl',
  'gst_navy': 'half_up',
  'gst_satin': 'low_bun',
  'gst_tweed': 'long_scurl',
  'knit': 'layered_ccurl',
  'lavender': 'half_up',
  'masc_blazer': 'slick_back',
  'masc_cargo': 'dandy_short',
  'masc_coat': 'medium_layered',
  'masc_hoodie': 'comma',
  'masc_knit_polo': 'two_block',
  'masc_oxford_shorts': 'soft_perm',
  'masc_shirt': 'dandy_short',
  'masc_suit_vest': 'slick_back',
  'masc_trench': 'dandy_short',
  'masc_varsity': 'dandy_short',
  'masc_varsity_jeans': 'wolf',
  'masc_windbreaker': 'short_crop',
  'off_silk': 'long_straight',
  'off_trench': 'layered_ccurl',
  'off_tweed': 'long_scurl',
  'off_vest': 'low_bun',
  'rose': 'long_scurl',
};
