import '../core/i18n.dart';
import 'models.dart';

class ExternalLink {
  const ExternalLink({required this.name, required this.uri, required this.caption});

  final String name;
  final Uri uri;
  final String caption;
}

/// 리뷰·평점 사이트에 등록된 이름이 카탈로그의 브랜드 이름과 다른 경우의 검색어.
/// 사이트에는 'Kilian'(Fragrantica는 'By Kilian')으로 있어 'Kilian Paris'로는 결과가 없습니다(12-17 확인).
const _reviewSiteBrands = <String, String>{'kilian paris': 'Kilian'};

/// 리뷰·평점 사이트에서는 빼고 찾아야 하는 낱말(브랜드 → 낱말). 예: '1872 Masculine' → '1872'(12-17 사용자 확인).
const _reviewSiteDrops = <String, String>{'clive christian': ' Masculine'};

/// 외부 평점·리뷰 사이트로 바로 연결합니다(구글 경유 없이 해당 사이트 내 직접 검색/열기).
List<ExternalLink> ratingLinksFor(Perfume p) {
  final key = p.brand.trim().toLowerCase();
  final brand = _reviewSiteBrands[key] ?? p.brand;
  final drop = _reviewSiteDrops[key];
  final name = drop == null ? p.name : p.name.replaceAll(drop, '');
  final en = '$brand $name'.trim();
  final q = en.isNotEmpty ? en : p.koQuery;
  return [
    ExternalLink(
      name: 'Fragrantica',
      uri: Uri.https('www.fragrantica.com', '/search/', {'query': q}),
      caption: tr('Fragrantica에서 바로 평점·리뷰 보기', 'View ratings & reviews directly on Fragrantica'),
    ),
    ExternalLink(
      name: 'Parfumo',
      // s_perfumes.php는 이 주소로 넘기면서 작은따옴표를 깨뜨려 "Angels' Share" 등을 찾지 못합니다.
      uri: Uri.https('www.parfumo.com', '/s_perfumes_x.php', {'filter': q}),
      caption: tr('Parfumo에서 바로 평점·노트 보기', 'View ratings & notes directly on Parfumo'),
    ),
    ExternalLink(
      name: 'Basenotes',
      uri: Uri.https('basenotes.com', '/search/', {'q': q}),
      caption: tr('Basenotes 커뮤니티 리뷰 보기', 'Read community reviews on Basenotes'),
    ),
  ];
}

/// 브랜드별 공식 홈페이지. 카탈로그의 모든 브랜드가 있어야 합니다(growth_features_test가 지킴).
const _officialBrandHosts = <String, String>{
  'acqua di parma': 'https://www.acquadiparma.com',
  'aesop': 'https://www.aesop.com',
  'afnan': 'https://www.afnan.com',
  'amouage': 'https://amouage.com',
  'armaf': 'https://armaf.com',
  'bdk parfums': 'https://bdkparfums.com',
  'borntostandout': 'https://borntostandout.com',
  'burberry': 'https://www.burberry.com',
  'bvlgari': 'https://www.bulgari.com',
  'byredo': 'https://www.byredo.com',
  'calvin klein': 'https://www.calvinklein.com',
  'carolina herrera': 'https://www.carolinaherrera.com',
  'chanel': 'https://www.chanel.com',
  'chloé': 'https://www.chloe.com',
  'chloe': 'https://www.chloe.com',
  'creed': 'https://www.creedboutique.com',
  'd.s. & durga': 'https://www.dsanddurga.com',
  'dior': 'https://www.dior.com',
  'diptyque': 'https://www.diptyqueparis.com',
  'dolce & gabbana': 'https://www.dolcegabbana.com',
  'emporio armani': 'https://www.armanibeauty.com',
  'ex nihilo': 'https://www.ex-nihilo-paris.com',
  'frédéric malle': 'https://www.fredericmalle.com',
  'frederic malle': 'https://www.fredericmalle.com',
  'giorgio armani': 'https://www.armanibeauty.com',
  'givenchy': 'https://www.givenchybeauty.com',
  'goutal paris': 'https://www.goutalparis.com',
  'granhand': 'https://granhand.com',
  'gucci': 'https://www.gucci.com',
  'guerlain': 'https://www.guerlain.com',
  'hermès': 'https://www.hermes.com',
  'hermes': 'https://www.hermes.com',
  'initio parfums privés': 'https://initioparfums.com',
  'initio parfums prives': 'https://initioparfums.com',
  'issey miyake': 'https://www.isseymiyakeparfums.com',
  'jean paul gaultier': 'https://www.jeanpaulgaultier.com',
  'jo malone london': 'https://www.jomalone.com',
  'juliette has a gun': 'https://www.juliettehasagun.com',
  'kayali': 'https://hudabeauty.com',
  'kenzo': 'https://www.kenzoparfums.com',
  'kilian paris': 'https://www.bykilian.com',
  'lancôme': 'https://www.lancome.com',
  'lancome': 'https://www.lancome.com',
  'lattafa': 'https://lattafa.com',
  'le labo': 'https://www.lelabofragrances.com',
  'loewe': 'https://www.perfumesloewe.com',
  'maison crivelli': 'https://maisoncrivelli.com',
  'maison francis kurkdjian': 'https://www.franciskurkdjian.com',
  'maison margiela': 'https://www.maisonmargiela-fragrances.us',
  'mancera': 'https://manceraparfums.com',
  'marc jacobs': 'https://www.marcjacobs.com',
  'memo paris': 'https://www.memoparis.com',
  'miller harris': 'https://www.millerharris.com',
  'montale': 'https://montaleparfums.com',
  'montblanc': 'https://www.montblanc.com',
  'mugler': 'https://www.mugler.com',
  'narciso rodriguez': 'https://www.narcisorodriguez.com',
  'nishane': 'https://nishane.com',
  'nonfiction': 'https://nonfiction.com',
  'officine universelle buly': 'https://buly1803.com',
  'parfums de marly': 'https://parfums-de-marly.com',
  'penhaligon\'s': 'https://www.penhaligons.com',
  'pesade': 'https://pesade.kr',
  'prada': 'https://www.prada.com',
  'rabanne': 'https://www.rabanne.com',
  'rasasi': 'https://www.rasasi.com',
  'rayhaan': 'https://rayhaanperfumes.me',
  'roja parfums': 'https://www.rojaparfums.com',
  'santa maria novella': 'https://www.smnovella.com',
  'serge lutens': 'https://www.sergelutens.com',
  'shiro': 'https://shiro-shiro.jp',
  'tamburins': 'https://www.tamburins.com',
  'tom ford': 'https://www.tomfordbeauty.com',
  'trudon': 'https://trudon.com',
  'valentino': 'https://www.valentino-beauty.com',
  'versace': 'https://www.versace.com',
  'viktor & rolf': 'https://www.viktor-rolf.com',
  'vilhelm parfumerie': 'https://vilhelmparfumerie.com',
  'xerjoff': 'https://xerjoff.com',
  'yves saint laurent': 'https://www.yslbeauty.com',
  'orto parisi': 'https://www.ortoparisi.com',
  'nasomatto': 'https://www.nasomatto.com',
  'essential parfums': 'https://www.essentialparfums.com',
  'matiere premiere': 'https://matiere-premiere.com',
  'giardini di toscana': 'https://www.giardiniditoscana.com',
  'goldfield & banks': 'https://www.goldfieldandbanks.com',
  'ormonde jayne': 'https://ormondejayne.com',
  'l\'artisan parfumeur': 'https://www.artisanparfumeur.com',
  'clive christian': 'https://www.clivechristian.com',
  'liquides imaginaires': 'https://liquidesimaginaires.com',
  'imaginary authors': 'https://imaginaryauthors.com',
  'zoologist': 'https://www.zoologistperfumes.com',
  'sospiro': 'https://www.sospirointernational.com',
  'floris london': 'https://www.florislondon.com',
  'atkinsons': 'https://www.atkinsons1799.com',
  'azzaro': 'https://www.azzaro.com',
  'hugo boss': 'https://www.hugoboss.com',
  'ralph lauren': 'https://www.ralphlauren.com',
  'coach': 'https://www.coach.com',
  'swiss arabian': 'https://swissarabian.com',
  'al haramain': 'https://shop.alharamainperfumes.com',
  'sw19': 'https://sw19official.com',
  'youssoful': 'https://youssoful.com',
  'arabiyat prestige': 'https://arabiyatprestige.com',
  'french avenue': 'https://frenchavenue.com',
  'louis vuitton': 'https://www.louisvuitton.com',
  'celine': 'https://www.celine.com',
  'cartier': 'https://www.cartier.com',
  'van cleef & arpels': 'https://www.vancleefarpels.com',
  'salvatore ferragamo': 'https://www.ferragamo.com',
  'lanvin': 'https://www.lanvin.com',
  'jimmy choo': 'https://www.jimmychoo.com',
  'davidoff': 'https://www.zinodavidoff.com',
  'estée lauder': 'https://www.esteelauder.com',
  'elizabeth arden': 'https://www.elizabetharden.com',
  'miu miu': 'https://www.miumiu.com',
  'moschino': 'https://www.moschino.com',
  'escentric molecules': 'https://www.escentric.com',
  'comme des garçons': 'https://comme-des-garcons-parfum.com',
  'marc-antoine barrois': 'https://marcantoinebarrois.com',
  'etat libre d\'orange': 'https://www.etatlibredorange.com',
  'bond no. 9': 'https://www.bondno9.com',
  'tiziana terenzi': 'https://tizianaterenzi.com',
  'phlur': 'https://phlur.com',
  'clean': 'https://www.cleanbeauty.com',
  'akro': 'https://akrofragrances.com',
  'ariana grande': 'https://arianagrandefragrances.com',
  'britney spears': 'https://britneyspearsfragrances.com',
  'carner barcelona': 'https://carnerbarcelona.com',
  'elie saab': 'https://www.eliesaab.com',
  'fragrance du bois': 'https://fragrancedubois.com',
  // 2027-01-01 추가
  'fueguia 1833': 'https://fueguia.com',
  'stéphane humbert lucas': 'https://stephanehumbertlucas.com',
  'insenf': 'https://www.insenf.com',
  'd\'annam': 'https://dannam.co',
  'dedcool': 'https://dedcool.com',
  'maison asrar': 'https://maisonasrar.com',
  'paris corner': 'https://www.pariscornerperfumes.com',
  'histoires de parfums': 'https://www.histoiresdeparfums.com',
  'juicy couture': 'https://juicycouture.com',
  'lacoste': 'https://www.lacoste.com',
  'lalique': 'https://www.lalique.com',
  'nautica': 'https://www.nautica.com',
  'nicolai parfumeur créateur': 'https://pnicolai.com',
  'nicolai parfumeur createur': 'https://pnicolai.com',
  'nobile 1942': 'https://www.nobile1942.it',
};

/// 향수 브랜드의 공식 홈페이지(직접 등록한 브랜드처럼 목록에 없으면 null).
Uri? officialWebsiteFor(Perfume p) {
  final url = _officialBrandHosts[p.brand.trim().toLowerCase()];
  return url == null ? null : Uri.parse(url);
}
