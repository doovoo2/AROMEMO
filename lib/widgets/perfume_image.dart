import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../data/models.dart';
import '../data/sample_catalog.dart';
import '../state/providers.dart';
import 'bottle_art.dart';

/// 앱에 기본 탑재된 나노바나나 스튜디오 향수병 투명 PNG 에셋 목록.
/// 모든 이미지는 브랜드 상표·공식 사진을 무단 복제하지 않은 자체 제작 스튜디오 일러스트입니다.
const bundledBottleIds = <String>{
  // ── 기존 나노바나나 전용 보틀 34종 ──
  'aesop_hwyl',
  'aesop_tacit',
  'byredo_bal_dafrique',
  'byredo_la_tulipe',
  'byredo_mojave_ghost',
  'chanel_chance_tendre',
  'chanel_no5_edp',
  'chloe_edp',
  'creed_silver_mountain',
  'dior_jador_edp',
  'diptyque_doson',
  'diptyque_fleur_de_peau',
  'diptyque_orpheon',
  'frederic_malle_portrait',
  'guerlain_aqua_allegoria',
  'hermes_un_jardin_nil',
  'jm_blackberry_bay',
  'jm_peony_blush',
  'kilian_angels_share',
  'lelabo_another13',
  'lelabo_rose31',
  'lelabo_the_noir29',
  'loewe_001_woman',
  'mfk_aqua_universalis',
  'mfk_gentle_fluidity_gold',
  'nonfiction_gentle_night',
  'nonfiction_santal',
  'pdm_delina',
  'penhaligons_luna',
  'prada_paradoxe',
  'smn_freesia',
  'smn_melograno',
  'tamburins_chamo',
  'tamburins_lale',
  // ── 신규 35개 브랜드 라인별 나노바나나 스튜디오 보틀 80종 ──
  'b1_aesop_amber',
  'b1_byredo_amber',
  'b1_byredo_rose',
  'b1_creed_black',
  'b1_creed_blue',
  'b1_creed_gold',
  'b1_diptyque_edp',
  'b1_diptyque_edt',
  'b1_jm_intense',
  'b1_lelabo_clear',
  'b1_mfk_amber',
  'b1_mfk_clear',
  'b1_mfk_midnight',
  'b1_penhaligons_bow',
  'b1_penhaligons_stag',
  'b1_smn_blush',
  'b2_adp_blue',
  'b2_adp_yellow',
  'b2_fm_red',
  'b2_kilian_blue',
  'b2_kilian_cognac',
  'b2_kilian_white',
  'b2_mm_amber',
  'b2_mm_rose',
  'b2_pdm_brown',
  'b2_pdm_navy',
  'b2_pdm_white',
  'b2_tf_black',
  'b2_tf_blue',
  'b2_tf_ivory',
  'b2_tf_peach',
  'b2_tf_rose',
  'b3_allure_slate',
  'b3_buly_green',
  'b3_buly_white',
  'b3_chanel_fraiche',
  'b3_coco_mademoiselle',
  'b3_dior_sauvage',
  'b3_exnihilo_blue',
  'b3_exnihilo_pink',
  'b3_goutal_gold',
  'b3_goutal_pink',
  'b3_gris_dior',
  'b3_memo_green',
  'b3_memo_navy',
  'b3_miss_dior',
  'b3_sl_amber',
  'b3_sl_crimson',
  'b5_burberry_goddess',
  'b5_burberry_her',
  'b5_burberry_hero',
  'b5_gucci_bloom',
  'b5_gucci_flora_mint',
  'b5_gucci_flora_pink',
  'b5_gucci_flora_purple',
  'b5_gucci_guilty',
  'b5_loewe_blue',
  'b5_loewe_green',
  'b5_loewe_ibiza',
  'b5_loewe_pink',
  'b5_loewe_purple',
  'b5_tamburins_black',
  'b5_tamburins_egg',
  'b5_tamburins_pink',
  'b6_amouage_amber',
  'b6_amouage_blue',
  'b6_amouage_crimson',
  'b6_amouage_pink',
  'b6_amouage_white',
  'b6_amouage_yellow',
  'b6_lattafa_asad',
  'b6_lattafa_eclaire',
  'b6_lattafa_fakhar',
  'b6_lattafa_khamrah',
  'b6_lattafa_nebras',
  'b6_lattafa_yara_candy',
  'b6_lattafa_yara_mango',
  'b6_lattafa_yara_pink',
  'b6_shiro_clear',
  'b6_shiro_tea',
  // ── 500종 확장 신규 니치 브랜드 고해상도(360×480) 나노바나나 보틀 9종 ──
  'b7_bdk_gris',
  'b7_dsdurga_clear',
  'b7_initio_black',
  'b7_initio_white',
  'b7_jhag_white',
  'b7_nishane_gold',
  'b7_trudon_green',
  'b7_xerjoff_gold',
  'b7_xerjoff_teal',
  // ── 500종 확장 신규 디자이너·K-니치·중동 고해상도(360×480) 나노바나나 보틀 9종 ──
  'b8_afnan_navy',
  'b8_armani_myway',
  'b8_armani_yulong',
  'b8_btso_moonjar',
  'b8_bvlgari_homme',
  'b8_bvlgari_omnia',
  'b8_narciso_pink',
  'b8_valentino_donna',
  'b8_valentino_uomo',
  // ── 750종 확장 신규 디자이너·니치·중동·K-니치 고해상도(360×480) 나노바나나 보틀 18종 ──
  'b9_ch_goodgirl',
  'b9_dg_lightblue',
  'b9_givenchy_interdit',
  'b9_jpg_lemale',
  'b9_lancome_lveb',
  'b9_mj_daisy',
  'b9_mugler_alien',
  'b9_rabanne_million',
  'b9_versace_eros',
  'b10_armaf_cdnim',
  'b10_crivelli_hibiscus',
  'b10_granhand_susie',
  'b10_kayali_vanilla',
  'b10_mancera_cedrat',
  'b10_miller_tea',
  'b10_montale_cafe',
  'b10_roja_elysium',
  'b10_vilhelm_polly',
  // ── 1000종 고품격 실물 유사도 업그레이드 보틀 18종 ──
  'b11_creed_aventus',
  'b11_fa_liquid_brun',
  'b11_fa_vulcan_feu',
  'b11_fa_spectre',
  'b11_fa_aether',
  'b11_arabiyat_marwa',
  'b11_arabiyat_nyla',
  'b11_arabiyat_uhud',
  'b11_azzaro_wanted',
  'b12_chanel_coco_noir',
  'b12_chanel_allure_blanche',
  'b12_boss_bottled',
  'b12_narciso_rouge',
  'b12_ysl_libre',
  'b12_ysl_black_opium',
  'b12_dior_homme_intense',
  'b12_tomford_lost_cherry',
  'b12_byredo_blanche',
  // ── 12-17: 새 브랜드 20개와, 다른 브랜드 병을 빌려 쓰던 28개 브랜드의 병 72종 ──
  'b13_alharamain_amber',
  'b13_arden_green',
  'b13_arden_red',
  'b13_artisan_seven',
  'b13_atkinsons_stone',
  'b13_bond_floral',
  'b13_bond_white',
  'b13_cartier_amber',
  'b13_cartier_steel',
  'b13_cdg_clear',
  'b13_cdg_pebble',
  'b13_celine_fluted',
  'b13_ck_frost',
  'b13_ck_violet',
  'b13_clean_blue',
  'b13_clean_white',
  'b13_clive_gold',
  'b13_clive_green',
  'b13_coach_blue',
  'b13_coach_blush',
  'b13_davidoff_aqua',
  'b13_davidoff_blue',
  'b13_eldo_clear',
  'b13_escentric_mono',
  'b13_essential_clear',
  'b13_estee_gold',
  'b13_estee_silver',
  'b13_ferragamo_blush',
  'b13_ferragamo_gold',
  'b13_floris_blue',
  'b13_gdt_white',
  'b13_goldfield_bronze',
  'b13_imaginary_paper',
  'b13_issey_frost',
  'b13_issey_steel',
  'b13_jimmychoo_mauve',
  'b13_jimmychoo_slate',
  'b13_kenzo_red',
  'b13_kenzo_wave',
  'b13_lanvin_black',
  'b13_lanvin_lilac',
  'b13_liquides_black',
  'b13_lv_black',
  'b13_lv_rose',
  'b13_lv_sea',
  'b13_mab_red',
  'b13_matiere_clear',
  'b13_miumiu_blue',
  'b13_miumiu_rose',
  'b13_montblanc_black',
  'b13_moschino_black',
  'b13_moschino_clear',
  'b13_nasomatto_wood',
  'b13_ormonde_orange',
  'b13_ortoparisi_iron',
  'b13_pesade_stone',
  'b13_phlur_cream',
  'b13_phlur_nude',
  'b13_ralph_blue',
  'b13_ralph_green',
  'b13_rasasi_navy',
  'b13_sospiro_purple',
  'b13_sw19_mist',
  'b13_swissarabian_gold',
  'b13_terenzi_gold',
  'b13_terenzi_plum',
  'b13_vca_ivory',
  'b13_vca_night',
  'b13_viktor_pink',
  'b13_viktor_smoke',
  'b13_youssoful_soft',
  'b13_zoologist_label',
};

final Map<String, String> _bottleKeyByPerfumeId = {
  for (final p in sampleCatalog) p.id: p.bottleKey ?? p.id,
};

String? bottleAssetPathFor(String perfumeId, {String? bottleKey}) {
  final key = bottleKey ?? _bottleKeyByPerfumeId[perfumeId] ?? perfumeId;
  return bundledBottleIds.contains(key) ? 'assets/bottles/$key.webp' : null;
}

/// 향수 병 이미지:
/// 1) 사용자가 직접 등록한 '내 병 사진'이 있으면 우선 표시
/// 2) 기본 탑재된 나노바나나 스튜디오 향수병 투명 PNG 표시
/// 3) 사용자가 새로 등록한 커스텀 향수는 병 일러스트([BottleArt])로 표시
class PerfumeImage extends ConsumerWidget {
  const PerfumeImage({super.key, required this.perfume, this.size = 96});

  final Perfume perfume;

  /// 그림의 높이(px). 너비는 높이의 0.72배.
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(perfumePhotoBytesProvider(perfume.id));
    final width = size * 0.72;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    // 1) 사용자가 직접 올린 내 병 사진
    if (bytes != null) {
      final border = size < 60 ? 1.0 : 2.0;
      return Container(
        width: width,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.75), width: border),
          boxShadow: [
            BoxShadow(
              color: perfume.color.withValues(alpha: 0.32),
              blurRadius: size * 0.14,
              offset: Offset(0, size * 0.05),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.16 - border),
          // cacheWidth를 두지 않습니다: 세로로 긴 상자를 cover로 채우므로 정사각·가로 사진은
          // 상자 너비로 줄여 풀면 세로가 모자라 1.4~2.5배 확대되며 흐려집니다.
          // 사진은 고를 때 900px 이하로 줄여 저장하고, 원본 한 장을 모든 크기가 함께 씁니다.
          child: Image.memory(
            bytes,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            semanticLabel: tr(
              '${perfume.name} 내 병 사진',
              'Photo of my ${perfume.name} bottle',
              '${perfume.name} のマイボトル写真',
            ),
            errorBuilder: (_, _, _) => BottleArt(perfume: perfume, size: size),
          ),
        ),
      );
    }

    // 2) 나노바나나 스튜디오 향수병 투명 이미지
    final asset = bottleAssetPathFor(perfume.id, bottleKey: perfume.bottleKey);
    if (asset != null) {
      return SizedBox(
        width: width,
        height: size,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            // 병 아래 은은한 바닥 그림자
            Positioned(
              bottom: 0,
              child: Container(
                width: width * 0.72,
                height: size * 0.08,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: perfume.color.withValues(alpha: 0.24),
                      blurRadius: size * 0.10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: Image.asset(
                asset,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                cacheWidth: (width * dpr * 1.25).ceil().clamp(96, 512),
                semanticLabel: tr(
                  '${perfume.brandKo} ${perfume.nameKo} 향수병',
                  '${perfume.brand} ${perfume.name} perfume bottle',
                  '${perfume.brand} ${perfume.name} の香水ボトル',
                ),
                errorBuilder: (_, _, _) => BottleArt(perfume: perfume, size: size),
              ),
            ),
          ],
        ),
      );
    }

    // 3) 직접 등록한 커스텀 향수 기본 일러스트
    return BottleArt(perfume: perfume, size: size);
  }
}
