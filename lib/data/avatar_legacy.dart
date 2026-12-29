/// 2026-12-28 이전(종이인형 v2) 아바타의 옷과 12-30에 옷장을 140벌로 바꾸며 뺀 옷 16벌 → 지금 옷.
/// 기록과 백업에 남은 옛 아바타를 비슷한 옷으로 보여 줍니다.
/// 값은 옛 옷 id를 빈칸으로 이은 것이고, 상의·하의 색은 저장된 번호를 그대로 씁니다.
const legacyLooks = <String, String>{
  'w_square_maxi':
      'w_navy_midi w_rose_puff rose fem_rose_orig fem_rose_sky fem_rose_butter gst_navy '
      'gst_navy_orig gst_navy_charcoal gst_satin gst_satin_orig gst_satin_blush '
      'gst_mini_pearl gst_mini_pearl_navy gst_cape gst_cape_orig gst_cape_lav',
  'w_big_shirt':
      'w_lav_blouse lavender fem_lav_orig fem_lav_sage ballet fem_ballet_orig '
      'fem_ballet_lav fem_ribbon_mini fem_ribbon_mini_lav',
  'w_drape_top': 'w_butter_pleats fem_knee_pleats fem_knee_pleats_rose',
  'w_gauze_dress':
      'w_sky_floral fem_floral fem_floral_orig fem_floral_sky fem_shirt_dress '
      'fem_shirt_dress_blush',
  'w_cable_skirt': 'knit fem_knit_orig fem_knit_sky',
  'w_beige_blazer':
      'blazer off_blazer_orig off_blazer_navy off_blazer_ivory off_mini_set '
      'off_mini_set_navy off_mini_set_charcoal',
  'w_trench': 'off_trench off_trench_orig off_trench_charcoal',
  'w_poplin_tuck':
      'w_stripe_shirt off_knee_pencil off_knee_pencil_charcoal off_shirt_wrap '
      'off_shirt_wrap_ivory off_tweed off_tweed_orig off_tweed_sky off_silk off_silk_orig '
      'off_silk_blush',
  'w_white_tank': 'off_vest off_vest_orig off_vest_charcoal',
  'w_camel_scarf': 'off_cardigan_knee off_cardigan_knee_camel',
  'w_zip_leggings':
      'w_lilac_zip ath_zipup ath_zipup_orig ath_zipup_lav ath_zipup_ivory ath_pilates '
      'ath_pilates_orig ath_pilates_sage',
  'w_tennis':
      'ath_tennis ath_tennis_orig ath_tennis_lav ath_tennis_pink ath_tennis_sky '
      'ath_golf_mini ath_golf_navy ath_golf_butter ath_ballet_mini ath_ballet_blush',
  'w_windbreaker': 'ath_jogger ath_jogger_orig ath_jogger_butter',
  'w_grey_sweats': 'ath_sweat_mini ath_sweat_sage',
  'w_lav_hoodie':
      'ath_hoodie ath_hoodie_orig ath_hoodie_blush boy_hoodie_mini boy_hoodie_navy '
      'boy_hoodie_butter',
  'w_varsity':
      'boy_varsity boy_varsity_orig boy_varsity_navy boy_varsity_charcoal boy_cargo '
      'boy_cargo_orig boy_cargo_sky boy_cargo_camel boy_cargo_mini boy_cargo_charcoal '
      'boy_cargo_navy',
  'w_cardigan_jeans':
      'denim boy_denim_orig boy_denim_charcoal boy_denim_ivory boy_tee_jeans '
      'boy_tee_jeans_white boy_tee_jeans_butter',
  'w_denim_set': 'w_overalls boy_denim_knee boy_denim_sage',
  'w_navy_vneck': 'boy_preppy_mini boy_preppy_camel boy_preppy_sage',
  'w_tweed_mini':
      'w_pink_tweed fem_mini_tweed fem_mini_tweed_ivory fem_mini_tweed_navy gst_tweed '
      'gst_tweed_orig gst_tweed_lav gst_tweed_navy gst_knee_flare gst_knee_flare_blush '
      'gst_knee_flare_sage gst_tweed_mini gst_tweed_mini_ivory',
  'w_beige_satin':
      'date_offshoulder date_offshoulder_orig date_offshoulder_lav '
      'date_offshoulder_charcoal gst_lace gst_lace_orig gst_lace_sky gst_knee_wrap '
      'gst_knee_wrap_blush',
  'w_mini_boots':
      'w_burgundy_dress date_puff_flare date_puff_flare_orig date_puff_flare_rose '
      'date_puff_flare_sage date_bolero_slip date_bolero_slip_orig date_bolero_champagne '
      'date_bolero_lav date_burgundy_tweed date_burgundy_tweed_orig date_burgundy_navy',
  'w_peplum':
      'w_lace_denim date_blue_lace date_blue_lace_orig date_blue_lace_ivory '
      'date_trench_mini date_trench_mini_orig date_trench_mini_ivory',
  'w_twin_knit':
      'w_pink_cardigan date_chiffon_mini date_chiffon_mini_orig date_chiffon_sky date_chiffon_butter '
      'date_tweed_pleats date_tweed_pleats_orig date_tweed_pleats_blush',
  'm_sky_shirt': 'masc_shirt male_biz_sky male_biz_ivory male_biz_charcoal',
  'm_grey_blazer': 'masc_blazer male_biz_blazer_navy male_biz_blazer_camel',
  'm_camp_shirt': 'm_knit_polo masc_knit_polo male_biz_polo_beige male_biz_polo_sage',
  'm_mac_coat': 'masc_trench male_dan_camel male_dan_navy male_dan_charcoal',
  'm_white_tee': 'masc_oxford_shorts male_cas_oxford_sage male_cas_oxford_navy',
  'm_big_tee': 'm_stripe_tee masc_cargo male_cas_cargo male_cas_sky male_cas_camel',
  'm_grey_hoodie': 'masc_hoodie male_cas_hoodie_sky male_cas_hoodie_lilac',
  'm_track':
      'masc_windbreaker male_spt_wind_ivory male_spt_wind_sky masc_varsity male_spt_navy '
      'male_spt_green male_spt_charcoal',
  'm_varsity': 'masc_varsity_jeans male_spt_varsity_navy male_spt_varsity_rose',
  'm_camel_coat': 'masc_coat male_dan_coat_camel male_dan_coat_navy',
  'm_navy_suit': 'masc_suit_vest male_dan_vest_charcoal male_dan_vest_rose',
  'm_black_suit': 'm_navy_blazer',
  'm_half_zip': 'm_cable_knit',
};

final Map<String, String> _newLookOf = {
  for (final MapEntry(key: id, value: old) in legacyLooks.entries)
    for (final o in old.split(' ')) o: id,
};

/// 옛 옷 [id]에 해당하는 지금 옷. 옛 id가 아니면 null.
String? lookIdFromLegacy(String? id) => _newLookOf[id];
