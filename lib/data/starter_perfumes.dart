import '../core/i18n.dart';
import 'models.dart';

/// 시작 화면 세 칸 그림판에 띄울 인기 향수 24종.
///
/// 세 언어 모두 같은 24종을 쓰되 언어별 인기도에 맞춰 순서만 다르게 둡니다.
/// 첫 아홉 칸에는 같은 브랜드가 두 번 나오지 않습니다.
const starterPerfumeIds = <AppLang, List<String>>{
  AppLang.ko: [
    // 1~9: 9개 서로 다른 브랜드
    'diptyque_philosykos',
    'byredo_blanche',
    'chanel_chance_tendre',
    'lelabo_santal33',
    'jm_pear_freesia',
    'pdm_delina',
    'dior_miss_dior_parfum',
    'ysl_libre_edp',
    'tf_lost_cherry',
    // 10~24
    'tamburins_chamo',
    'mm_lazy_sunday',
    'mfk_br540_edp',
    'creed_aventus',
    'aesop_hwyl',
    'chloe_edp',
    'diptyque_fleur_de_peau',
    'lelabo_another13',
    'jm_wood_sage',
    'dior_sauvage_edt',
    'chanel_bleu_edp',
    'hermes_un_jardin_nil',
    'prada_paradoxe',
    'kilian_angels_share',
    'shiro_savon',
  ],
  AppLang.en: [
    // 1~9: 9 distinct brands
    'dior_sauvage_edt',
    'ysl_libre_edp',
    'lelabo_santal33',
    'mfk_br540_edp',
    'creed_aventus',
    'pdm_delina',
    'chanel_bleu_edp',
    'tf_lost_cherry',
    'prada_paradoxe',
    // 10~24
    'kilian_angels_share',
    'jm_wood_sage',
    'diptyque_philosykos',
    'byredo_blanche',
    'mm_lazy_sunday',
    'dior_miss_dior_parfum',
    'chanel_chance_tendre',
    'chloe_edp',
    'jm_pear_freesia',
    'lelabo_another13',
    'hermes_un_jardin_nil',
    'aesop_hwyl',
    'diptyque_fleur_de_peau',
    'tamburins_chamo',
    'shiro_savon',
  ],
  AppLang.ja: [
    // 1~9: 9 distinct brands
    'shiro_savon',
    'mm_lazy_sunday',
    'jm_pear_freesia',
    'diptyque_fleur_de_peau',
    'chanel_chance_tendre',
    'chloe_edp',
    'dior_miss_dior_parfum',
    'lelabo_another13',
    'aesop_hwyl',
    // 10~24
    'byredo_blanche',
    'hermes_un_jardin_nil',
    'ysl_libre_edp',
    'diptyque_philosykos',
    'lelabo_santal33',
    'jm_wood_sage',
    'tamburins_chamo',
    'prada_paradoxe',
    'dior_sauvage_edt',
    'chanel_bleu_edp',
    'pdm_delina',
    'tf_lost_cherry',
    'mfk_br540_edp',
    'creed_aventus',
    'kilian_angels_share',
  ],
};

/// [lang] 순서대로 [catalog]에서 시작 화면 인기 향수를 꺼냅니다.
List<Perfume> starterPerfumesFor(AppLang lang, List<Perfume> catalog) {
  final byId = {for (final p in catalog) p.id: p};
  final ids = starterPerfumeIds[lang] ?? starterPerfumeIds[AppLang.en]!;
  return [for (final id in ids) ?byId[id]];
}
