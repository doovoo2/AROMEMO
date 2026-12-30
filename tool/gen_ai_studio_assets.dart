import 'dart:convert';
import 'dart:io';

/// Google AI Studio (Gemini Image / Nano Banana) 로컬 에셋 생성 CLI.
///
/// 사용 방법 (PowerShell):
///   $env:GEMINI_API_KEY = "..."
///   C:\Users\youni\dev\flutter\bin\dart.bat run tool/gen_ai_studio_assets.dart catalog17
Future<void> main(List<String> args) async {
  final apiKey = Platform.environment['GEMINI_API_KEY'] ?? Platform.environment['GOOGLE_API_KEY'];
  if (apiKey == null || apiKey.trim().isEmpty) {
    stderr.writeln('ERROR: GEMINI_API_KEY 환경 변수가 설정되어 있지 않습니다.');
    exitCode = 1;
    return;
  }
  final mode = args.isEmpty ? 'catalog17' : args.first.toLowerCase();
  if (mode == 'catalog17') {
    await _generateCatalog17(apiKey.trim());
  } else if (mode == 'hairs10') {
    await _generateHairs10(apiKey.trim());
  } else if (mode == 'slick25') {
    await _generateSlick25(apiKey.trim());
  } else if (mode == 'looks20') {
    await _generateLooks20(apiKey.trim());
  } else if (mode == 'notes36') {
    await _generateNotes36(apiKey.trim());
  } else if (mode == 'bottles34') {
    await _generateBottles34(apiKey.trim());
  } else if (mode == 'hairs3fix') {
    await _generateHairs3Fix(apiKey.trim());
  } else {
    stderr.writeln('지원 모드: catalog17 | hairs10 | slick25 | looks20 | notes36 | bottles34 | hairs3fix');
    exitCode = 2;
  }
}

const _styleAnchor =
    'Warm Final Fantasy Tactics / Akihiko Yoshida hand-painted watercolor illustration, '
    'delicate warm sepia ink outlines, soft luminous pastel watercolor washes, subtle textured paper, '
    'zero text, zero letters, zero watermark, zero UI borders.';

const _models = [
  'gemini-3.1-flash-image',
  'gemini-nano-banana-2.1',
  'gemini-2.5-flash-image',
];

Future<void> _generateCatalog17(String apiKey) async {
  final dir = Directory('assets/avatars/wc_raw_v2')..createSync(recursive: true);
  final refFront = base64Encode(File('assets/avatars/rose_front.png').readAsBytesSync());
  final refBack = base64Encode(File('assets/avatars/rose_back.png').readAsBytesSync());

  final specs = <(String id, String frontDesc, String backDesc)>[
    // ── 페미닌 (+1 -> 총 5 고유 실루엣) ──
    (
      'fem_floral',
      'a romantic pastel blush chiffon floral wrap midi dress with flutter sleeves, delicate waist tie, and cream slingback kitten heels, with soft long wavy chestnut hair',
      'the matching back view of a romantic pastel blush chiffon floral midi dress with flutter sleeves, waist ribbon, cream slingback heels, and long wavy chestnut hair',
    ),
    // ── 회사 출근 복장 / 오피스 (+4 -> blazer 포함 총 5 고유 실루엣) ──
    (
      'off_trench',
      'a polished classic beige tailored trench coat worn open over a crisp white shirt and charcoal straight office slacks, with sleek black loafers and a neat chestnut medium bob hairstyle',
      'the matching back view of a classic beige tailored trench coat with back belt, charcoal straight office slacks, black loafers, and a neat chestnut medium bob hairstyle',
    ),
    (
      'off_tweed',
      'an elegant ivory-and-gold cropped tweed office jacket over a cream blouse, tailored dusty-mauve pencil midi skirt, and nude pumps, with a polished half-up chestnut hairstyle',
      'the matching back view of an ivory cropped tweed office jacket, tailored dusty-mauve pencil midi skirt, nude pumps, and polished half-up chestnut hairstyle',
    ),
    (
      'off_silk',
      'a refined pale-blue silk tie-neck blouse tucked into high-waisted ivory wide-leg office trousers with slender brown belt and pointed flats, with sleek straight long chestnut hair',
      'the matching back view of a pale-blue silk blouse tucked into high-waisted ivory wide-leg office trousers, pointed flats, and sleek straight long chestnut hair',
    ),
    (
      'off_vest',
      'a smart-casual oatmeal knit vest layered over a crisp striped collared shirt, slim navy office ankle trousers, and brown leather loafers, with a tidy chestnut low ponytail',
      'the matching back view of an oatmeal knit vest over a collared shirt, slim navy office trousers, brown loafers, and tidy chestnut low ponytail',
    ),
    // ── 애슬레저룩 (5 고유 실루엣) ──
    (
      'ath_zipup',
      'a trendy pastel sage fitted cropped zip-up athletic jacket over a white sports top, charcoal high-waisted yoga leggings, crew socks, and clean white running sneakers, with a sporty high ponytail',
      'the matching back view of a pastel sage cropped zip-up athletic jacket, charcoal high-waisted leggings, white crew socks, white sneakers, and sporty high ponytail',
    ),
    (
      'ath_tennis',
      'a preppy pastel cream sleeveless polo knit top, crisp white pleated tennis mini skirt, striped crew socks, and white court sneakers, with a bouncy high ponytail and sporty hairband',
      'the matching back view of a pastel cream polo knit top, white pleated tennis mini skirt, crew socks, white sneakers, and bouncy high ponytail',
    ),
    (
      'ath_pilates',
      'a soft dusty-rose ballet-pilates wrap long-sleeve top, flared mocha-brown yoga pants, and light studio trainers, with a soft messy top bun updo hairstyle',
      'the matching back view of a dusty-rose pilates wrap long-sleeve top, flared mocha-brown yoga pants, light trainers, and soft top bun updo hairstyle',
    ),
    (
      'ath_hoodie',
      'a cozy oversized pastel-lavender cropped hoodie sweatshirt, sleek charcoal athletic biker shorts, white crew socks, and chunky cream sneakers, with playful medium wavy hair',
      'the matching back view of an oversized pastel-lavender hoodie with hood down, charcoal biker shorts, white crew socks, cream sneakers, and medium wavy hair',
    ),
    (
      'ath_jogger',
      'a stylish sky-blue pastel windbreaker track jacket over a white crop tee, relaxed cream cotton jogger sweatpants, and athletic sneakers, with a sleek medium layered cut',
      'the matching back view of a sky-blue windbreaker track jacket, relaxed cream jogger sweatpants, athletic sneakers, and medium layered hair',
    ),
    // ── 보이쉬 스타일 (+2 -> denim, masc_shirt, masc_trench 포함 총 5 고유 실루엣) ──
    (
      'boy_varsity',
      'a cool boyish forest-green and cream varsity bomber jacket over a white tee, relaxed wide-leg vintage denim jeans, and retro canvas sneakers, with a chic short boyish pixie wolf-cut hairstyle',
      'the matching back view of a forest-green and cream varsity bomber jacket, wide-leg vintage denim jeans, canvas sneakers, and chic short boyish pixie wolf-cut hairstyle',
    ),
    (
      'boy_cargo',
      'a relaxed boyish oversized striped oxford shirt layered over a white crewneck tee, olive-khaki wide cargo pants, and chunky brown loafers, with a neat tomboy short bob cut',
      'the matching back view of an oversized striped oxford shirt, olive-khaki wide cargo pants, brown loafers, and neat tomboy short bob cut',
    ),
    // ── 결혼식 하객 스타일 (5 고유 실루엣) ──
    (
      'gst_tweed',
      'a refined wedding-guest pastel-pink tweed A-line midi dress with pearl buttons and delicate ribbon belt, sheer tights, and champagne pearl-accent slingback heels, with elegant curled chestnut waves',
      'the matching back view of a pastel-pink tweed A-line midi wedding-guest dress, champagne slingback heels, and elegant curled chestnut waves',
    ),
    (
      'gst_satin',
      'a graceful champagne-beige satin bias-cut midi guest dress with soft draped neckline and subtle waist sash, gold strappy low heels, and a romantic low chignon updo hairstyle',
      'the matching back view of a champagne-beige satin midi dress with waist sash, gold strappy low heels, and romantic low chignon updo hairstyle',
    ),
    (
      'gst_cape',
      'an elegant wedding-guest ivory chiffon cape-sleeve blouse paired with a flowing dusty-blue pleated long skirt and pearl-buckle pumps, with glossy side-parted wavy hair',
      'the matching back view of an ivory chiffon cape-sleeve blouse, dusty-blue pleated long skirt, pumps, and glossy wavy hair',
    ),
    (
      'gst_navy',
      'a classic tailored deep-navy fit-and-flare midi guest dress with delicate ivory collar piping and slim belt, cream Mary Jane heels, and a refined half-up ribbon hairstyle',
      'the matching back view of a tailored deep-navy fit-and-flare midi guest dress with slim belt, cream heels, and refined half-up hairstyle',
    ),
    (
      'gst_lace',
      'a delicate dusty-lavender floral lace-overlay knee-length wedding-guest dress with sheer puff sleeves, satin waist ribbon, and soft nude heels, with romantic loose waves',
      'the matching back view of a dusty-lavender floral lace-overlay midi dress with satin waist ribbon, nude heels, and romantic loose waves',
    ),
  ];

  // Generate fronts in batches of 6, then backs in batches of 6
  for (var i = 0; i < specs.length; i += 6) {
    final batch = specs.skip(i).take(6);
    await Future.wait([
      for (final (id, frontDesc, _) in batch)
        _runJob(
          apiKey,
          label: '${id}_front',
          prompt:
              'Edit this reference character image. Keep the EXACT same cute 20s Korean woman face, sparkling eyes, rosy blush, head size, head position, slender 5.5-head body proportions, symmetric standing front pose, arm angle, feet position, and 100% pure solid flat white #FFFFFF background with ZERO ground shadow. ONLY change the outfit and hairstyle to: $frontDesc. $_styleAnchor',
          referenceBase64Png: refFront,
          aspectRatio: '9:16',
          outFile: File('${dir.path}/${id}_front.png'),
        ),
    ]);
  }

  for (var i = 0; i < specs.length; i += 6) {
    final batch = specs.skip(i).take(6);
    await Future.wait([
      for (final (id, _, backDesc) in batch)
        _runJob(
          apiKey,
          label: '${id}_back',
          prompt:
              'Edit this reference back-view character image. Keep the EXACT same head size, head position, slender 5.5-head body proportions, symmetric standing back pose, arm angle, feet position, and 100% pure solid flat white #FFFFFF background with ZERO ground shadow. ONLY change the outfit and hairstyle to: $backDesc. $_styleAnchor',
          referenceBase64Png: refBack,
          aspectRatio: '9:16',
          outFile: File('${dir.path}/${id}_back.png'),
        ),
    ]);
  }
}

/// 20~30대 여성 인기 헤어스타일 10종 (앞·뒤 페어, 동일 캔버스 규격) 생성.
Future<void> _generateHairs10(String apiKey) async {
  final dir = Directory('assets/avatars/hairs_raw')..createSync(recursive: true);
  final refFront = base64Encode(File('assets/avatars/wc/ballet_front.png').readAsBytesSync());
  final refBack = base64Encode(File('assets/avatars/wc/ballet_back.png').readAsBytesSync());

  const hairs = <(String id, String frontDesc, String backDesc)>[
    (
      'long_straight',
      'long silky straight chestnut-brown hair flowing smoothly down to the mid-chest with light airy Korean see-through bangs',
      'back view of long silky straight chestnut-brown hair cascading smoothly down the upper-mid back',
    ),
    (
      'long_scurl',
      'glamorous long voluminous S-curl goddess wavy chestnut-brown hair cascading down past the shoulders with soft face-framing side bangs',
      'back view of glamorous long voluminous S-curl wavy chestnut-brown hair cascading down the mid-back',
    ),
    (
      'layered_ccurl',
      'trendy Korean collarbone-length layered medium chestnut-brown haircut with soft inward C-curl ends and wispy see-through bangs',
      'back view of trendy Korean collarbone-length layered medium chestnut-brown haircut with feathered C-curl ends',
    ),
    (
      'short_straight',
      'chic Korean jawline-length sleek straight blunt tassel-cut bob haircut (짧은 생머리 태슬컷) in chestnut brown with clean straight ends and wispy side-swept bangs',
      'back view of chic jawline-length sleek straight blunt tassel-cut bob haircut in chestnut brown revealing the lower neck',
    ),
    (
      'ccurl_bob',
      'adorable voluminous chin-length C-curl bob haircut in chestnut brown curving softly inward around the cheeks with light airy bangs',
      'back view of voluminous chin-length C-curl bob haircut in chestnut brown curving neatly inward at the nape',
    ),
    (
      'hippie_perm',
      'playful fluffy Korean hippie-perm / jelly-perm dense soft ripple curls in chestnut brown from crown to chest-length with light curly wispy bangs',
      'back view of fluffy Korean hippie-perm / jelly-perm dense soft ripple curls in chestnut brown down the upper back',
    ),
    (
      'half_up',
      'elegant romantic half-up half-down wavy chestnut-brown hair tied at the crown with a small delicate cream silk ribbon and soft side tendrils',
      'back view of elegant half-up half-down wavy chestnut-brown hair secured with a delicate cream silk ribbon bow at the back of the crown',
    ),
    (
      'high_ponytail',
      'bouncy sporty high ponytail in chestnut brown gathered high at the crown with a curved lively ponytail tail and light wispy bangs',
      'back view of a bouncy high ponytail in chestnut brown tied high on the back of the head with a flowing tail cascading down the center back',
    ),
    (
      'low_bun',
      'refined graceful Korean low chignon bun updo in chestnut brown neatly twisted at the nape with soft delicate face-framing side strands',
      'back view of a refined graceful Korean low braided chignon bun updo in chestnut brown resting neatly at the nape of the neck',
    ),
    (
      'leaf_short',
      'stylish modern Korean leaf-cut short pixie haircut in chestnut brown with airy feathered layers around the ears and soft side-parted curtain bangs',
      'back view of a stylish modern Korean leaf-cut short pixie haircut in chestnut brown tapering neatly at the nape of the neck',
    ),
  ];

  for (var i = 0; i < hairs.length; i += 5) {
    final batch = hairs.skip(i).take(5);
    await Future.wait([
      for (final (id, frontDesc, _) in batch)
        _runJob(
          apiKey,
          label: 'hair_${id}_front',
          prompt:
              'Edit this reference character image. Keep the EXACT same head size, head position, face, eyes, eyebrows, nose, lips, ears, neck, slender 5.5-head body proportions, symmetric standing front pose, and 100% pure solid flat white #FFFFFF background. Replace the outfit with a very simple plain solid pale-gray sleeveless tank top and shorts (zero collar, zero ruffles, zero hairband) so the hairstyle is 100% unobstructed, and change ONLY the hairstyle to: $frontDesc. Hair color must be warm medium chestnut brown with soft watercolor shading and delicate sepia ink outlines. $_styleAnchor',
          referenceBase64Png: refFront,
          aspectRatio: '9:16',
          outFile: File('${dir.path}/${id}_front.png'),
        ),
    ]);
  }

  for (var i = 0; i < hairs.length; i += 5) {
    final batch = hairs.skip(i).take(5);
    await Future.wait([
      for (final (id, _, backDesc) in batch)
        _runJob(
          apiKey,
          label: 'hair_${id}_back',
          prompt:
              'Edit this reference back-view character image. Keep the EXACT same head size, head position, neck, slender 5.5-head body proportions, symmetric standing back pose, and 100% pure solid flat white #FFFFFF background. Replace the outfit with a very simple plain solid pale-gray sleeveless tank top and shorts (zero collar, zero ruffles) so the back hairstyle is 100% unobstructed, and change ONLY the hairstyle to: $backDesc. Hair color must be warm medium chestnut brown with soft watercolor shading and delicate sepia ink outlines. $_styleAnchor',
          referenceBase64Png: refBack,
          aspectRatio: '9:16',
          outFile: File('${dir.path}/${id}_back.png'),
        ),
    ]);
  }
}

/// 기존 25종 의상의 어깨·목선·이마에서 기존 머리카락만 깔끔히 뒤로 넘긴 베이스 생성(헤어 교체 시 잔상 0%).
Future<void> _generateSlick25(String apiKey) async {
  final dir = Directory('assets/avatars/wc_slick_raw')..createSync(recursive: true);
  const allIds = [
    'rose', 'lavender', 'knit', 'ballet', 'fem_floral',
    'blazer', 'off_trench', 'off_tweed', 'off_silk', 'off_vest',
    'ath_zipup', 'ath_tennis', 'ath_pilates', 'ath_hoodie', 'ath_jogger',
    'boy_varsity', 'boy_cargo', 'denim', 'masc_shirt', 'masc_trench',
    'gst_tweed', 'gst_satin', 'gst_cape', 'gst_navy', 'gst_lace',
  ];

  String basePath(String id, bool back) {
    final suffix = back ? 'back' : 'front';
    if (id == 'rose' || id == 'lavender') return 'assets/avatars/${id}_$suffix.png';
    return 'assets/avatars/wc/${id}_$suffix.png';
  }

  for (var i = 0; i < allIds.length; i += 5) {
    final batch = allIds.skip(i).take(5);
    await Future.wait([
      for (final id in batch)
        _runJob(
          apiKey,
          label: 'slick_${id}_front',
          prompt:
              'PIXEL-LOCKED edit of this exact character on a 100% pure solid white #FFFFFF background. Keep the EXACT same pose, proportions, face, eyes, eyebrows, nose, lips, skin tone, ears, and EVERY SINGLE detail of the outfit, neckline, sleeves, arms, hands, legs, and shoes completely unchanged in the exact same position. ONLY pull ALL hair tightly and smoothly back off the forehead, cheeks, neck, collar, and shoulders into a tiny flat invisible slicked-back style tightly hugging the skull — ZERO bangs on the forehead, ZERO hairband/ribbon, ZERO hair hanging behind the neck or over the shoulders or chest! Complete the clean fabric of the shoulders/collar where hair used to cover it. $_styleAnchor',
          referenceBase64Png: base64Encode(File(basePath(id, false)).readAsBytesSync()),
          aspectRatio: '9:16',
          outFile: File('${dir.path}/${id}_front.png'),
        ),
    ]);
  }

  for (var i = 0; i < allIds.length; i += 5) {
    final batch = allIds.skip(i).take(5);
    await Future.wait([
      for (final id in batch)
        _runJob(
          apiKey,
          label: 'slick_${id}_back',
          prompt:
              'PIXEL-LOCKED edit of this exact back-view character on a 100% pure solid white #FFFFFF background. Keep the EXACT same pose, proportions, head size, and EVERY SINGLE detail of the outfit, collar, sleeves, arms, hands, legs, and shoes completely unchanged in the exact same position. ONLY pull ALL hair tightly into a very tiny flat slicked-back bun tightly hugging the upper skull so the entire nape of the neck, back collar, and shoulders of the outfit are 100% clean and unobstructed with ZERO hanging hair strands and ZERO hairband/ribbon! Complete the clean back fabric of the outfit where hair used to cover it. $_styleAnchor',
          referenceBase64Png: base64Encode(File(basePath(id, true)).readAsBytesSync()),
          aspectRatio: '9:16',
          outFile: File('${dir.path}/${id}_back.png'),
        ),
    ]);
  }
}

/// 신규 20종 룩(카테고리별 +4종, 미니스커트·테니스 스커트·무릎 기장 치마 등 다양한 기장, 앞·뒤 40장).
/// 이마·귀·어깨가 깔끔한 슬릭 베이스로 생성해 10종 나노바나나 헤어와 즉시 잔상 0% 결합!
Future<void> _generateLooks20(String apiKey) async {
  final dir = Directory('assets/avatars/wc_looks20_raw')..createSync(recursive: true);
  final refFront = base64Encode(File('assets/avatars/wc/rose_slick_front.png').readAsBytesSync());
  final refBack = base64Encode(File('assets/avatars/wc/rose_slick_back.png').readAsBytesSync());

  const specs = <(String id, String frontDesc, String backDesc)>[
    // ── 1. 페미닌 (+4종) ──
    (
      'fem_mini_tweed',
      'a chic pastel-pink cropped tweed jacket over a white camisole, matching high-waisted pastel-pink A-line miniskirt well above the knees, bare legs, white ankle socks, and cute cream Mary Jane shoes',
      'matching back view of a pastel-pink cropped tweed jacket, high-waisted pastel-pink A-line miniskirt well above the knees, bare legs, white ankle socks, and cream Mary Jane shoes',
    ),
    (
      'fem_knee_pleats',
      'a soft butter-yellow cropped knit cardigan with pearl buttons, knee-length ivory pleated skirt showing the knees and calves, sheer ankle socks, and tan leather loafers',
      'matching back view of a butter-yellow cropped knit cardigan, knee-length ivory pleated skirt showing knees and calves, and tan leather loafers',
    ),
    (
      'fem_ribbon_mini',
      'a romantic ivory puff-sleeve blouse with delicate neck ribbon tie tucked into a dusty-rose flared miniskirt well above the knees, bare legs, and beige ribbon ballet flats',
      'matching back view of an ivory puff-sleeve blouse, dusty-rose flared miniskirt well above the knees, bare legs, and beige ballet flats',
    ),
    (
      'fem_shirt_dress',
      'a breezy sky-blue belted cotton shirt minidress hitting mid-thigh above the knees with cuffed sleeves, bare legs, and clean white canvas sneakers',
      'matching back view of a sky-blue belted shirt minidress hitting above the knees with back waist tie, bare legs, and white sneakers',
    ),
    // ── 2. 출근룩 (+4종) ──
    (
      'off_knee_pencil',
      'an elegant cream silk V-neck office blouse tucked into a tailored deep-navy knee-length pencil skirt showing the knees and calves, with classic beige pointed slingback heels',
      'matching back view of a cream silk blouse tucked into a deep-navy knee-length pencil skirt with neat back slit, bare calves, and beige slingback heels',
    ),
    (
      'off_mini_set',
      'a polished warm-beige cropped tailored office blazer over a white crewneck tee, matching warm-beige tailored A-line miniskirt above the knees, bare legs, and sleek black loafers',
      'matching back view of a warm-beige cropped tailored blazer, matching warm-beige A-line miniskirt above the knees, bare legs, and sleek black loafers',
    ),
    (
      'off_cardigan_knee',
      'a refined navy fine-knit cardigan with gold buttons paired with a cream knee-length A-line flare office skirt showing knees and calves, and caramel pointed flats',
      'matching back view of a navy fine-knit cardigan, cream knee-length A-line flare skirt showing knees and calves, and caramel pointed flats',
    ),
    (
      'off_shirt_wrap',
      'a crisp pale-blue vertical striped office button-down shirt tucked into a camel wrap knee-length skirt with side buckle showing knees and calves, and nude block heels',
      'matching back view of a pale-blue vertical striped office shirt tucked into a camel knee-length skirt, bare calves, and nude block heels',
    ),
    // ── 3. 애슬레저 (+4종) ──
    (
      'ath_tennis_pink',
      'a sporty white slim cropped athletic zip-up jacket with a bouncy blush-pink pleated tennis miniskirt well above the knees, bare legs, white crew socks, and clean white court sneakers',
      'matching back view of a white slim cropped athletic zip-up jacket, blush-pink pleated tennis miniskirt above the knees, white crew socks, and white court sneakers',
    ),
    (
      'ath_golf_mini',
      'a trendy pastel-mint short-sleeve knit polo collar top tucked into a crisp white A-line athletic golf miniskirt well above the knees, bare legs, striped knee-high sport socks, and white sneakers',
      'matching back view of a pastel-mint short-sleeve polo knit top, crisp white A-line golf miniskirt above the knees, sport socks, and white sneakers',
    ),
    (
      'ath_ballet_mini',
      'a dreamy sky-blue balletcore bolero shrug over a white ribbed tank top, paired with a pastel-gray sheer chiffon wrap ballet miniskirt above the knees, bare legs, leg warmers, and white studio sneakers',
      'matching back view of a sky-blue ballet bolero shrug, pastel-gray wrap ballet miniskirt above the knees, bare legs, white leg warmers, and studio sneakers',
    ),
    (
      'ath_sweat_mini',
      'a relaxed cream crewneck athletic sweatshirt layered over a crisp white collar, paired with a navy pleated tennis miniskirt well above the knees, bare legs, white crew socks, and retro running sneakers',
      'matching back view of a cream crewneck athletic sweatshirt, navy pleated tennis miniskirt above the knees, white crew socks, and retro running sneakers',
    ),
    // ── 4. 보이쉬 (+4종) ──
    (
      'boy_cargo_mini',
      'a cool charcoal cropped blouson bomber jacket over a white ribbed crop tee, olive-khaki utility cargo miniskirt with side pockets well above the knees, bare legs, white socks, and chunky black combat boots',
      'matching back view of a charcoal cropped blouson bomber jacket, olive-khaki cargo miniskirt above the knees, white socks, and chunky black boots',
    ),
    (
      'boy_denim_knee',
      'a boyish oversized cream-and-navy striped rugby polo shirt half-tucked into a dark-indigo raw denim knee-length A-line skirt showing knees and calves, white crew socks, and chunky brown loafers',
      'matching back view of an oversized cream-and-navy striped rugby polo shirt, dark-indigo denim knee-length skirt showing calves, white socks, and brown loafers',
    ),
    (
      'boy_preppy_mini',
      'a trendy boyish oversized navy blazer over a crisp white shirt with slim charcoal necktie, paired with a gray tartan pleated miniskirt well above the knees, bare legs, white crew socks, and black penny loafers',
      'matching back view of an oversized navy blazer, gray tartan pleated miniskirt above the knees, bare legs, white crew socks, and black penny loafers',
    ),
    (
      'boy_hoodie_mini',
      'a street-style heather-gray oversized zip hoodie worn open over a white graphic tee, paired with a light-wash vintage denim miniskirt above the knees, bare legs, and navy high-top canvas sneakers',
      'matching back view of a heather-gray oversized hoodie with hood resting neatly on back, light-wash denim miniskirt above the knees, bare legs, and navy high-top sneakers',
    ),
    // ── 5. 하객룩 (+4종) ──
    (
      'gst_knee_flare',
      'an elegant ivory short-sleeve tweed wedding-guest flare dress hitting just above the knee showing knees and calves, with delicate pearl waist trim and champagne slingback heels',
      'matching back view of an ivory short-sleeve tweed flare guest dress hitting just above the knee, bare calves, and champagne slingback heels',
    ),
    (
      'gst_mini_pearl',
      'a classy tailored black wedding-guest A-line minidress hitting above the knees with a dainty white scalloped lace Peter Pan collar and pearl buttons, bare legs, and black satin kitten heels',
      'matching back view of a tailored black A-line minidress above the knees with white lace collar trim, bare legs, and black kitten heels',
    ),
    (
      'gst_knee_wrap',
      'a graceful soft-lavender chiffon wrap wedding-guest dress with flutter sleeves and waist sash hitting right at the knees showing calves, with nude pearl-strap low heels',
      'matching back view of a soft-lavender chiffon wrap guest dress with flutter sleeves and waist bow hitting at the knees, bare calves, and nude low heels',
    ),
    (
      'gst_tweed_mini',
      'a refined pastel sky-blue cropped tweed wedding-guest jacket with pearl trim and matching sky-blue A-line miniskirt hitting above the knees, bare legs, and ivory pointed pumps',
      'matching back view of a pastel sky-blue cropped tweed jacket and matching sky-blue A-line miniskirt above the knees, bare legs, and ivory pointed pumps',
    ),
  ];

  for (var i = 0; i < specs.length; i += 5) {
    final batch = specs.skip(i).take(5);
    await Future.wait([
      for (final (id, frontDesc, _) in batch)
        _runJob(
          apiKey,
          label: 'look20_${id}_front',
          prompt:
              'Edit this reference character image. Keep the EXACT same cute 20s Korean woman face, sparkling eyes, rosy blush, head size, head position, tightly slicked-back hairless-shoulders head silhouette (ZERO bangs, ZERO hanging hair, ZERO headband), slender 5.5-head body proportions, symmetric standing front pose, arm angle, feet position, and 100% pure solid flat white #FFFFFF background with ZERO ground shadow. ONLY replace the outfit to: $frontDesc. $_styleAnchor',
          referenceBase64Png: refFront,
          aspectRatio: '9:16',
          outFile: File('${dir.path}/${id}_front.png'),
        ),
    ]);
  }

  for (var i = 0; i < specs.length; i += 5) {
    final batch = specs.skip(i).take(5);
    await Future.wait([
      for (final (id, _, backDesc) in batch)
        _runJob(
          apiKey,
          label: 'look20_${id}_back',
          prompt:
              'Edit this reference back-view character image. Keep the EXACT same head size, head position, tiny flat slicked-back hair silhouette (ZERO hanging hair, ZERO ribbon), slender 5.5-head body proportions, symmetric standing back pose, arm angle, feet position, and 100% pure solid flat white #FFFFFF background with ZERO ground shadow. ONLY replace the outfit to: $backDesc. $_styleAnchor',
          referenceBase64Png: refBack,
          aspectRatio: '9:16',
          outFile: File('${dir.path}/${id}_back.png'),
        ),
    ]);
  }
}

/// 노트 피라미드용 고퀄리티 나노바나나 보태니컬·향료 원료 일러스트 아이콘 36종.
Future<void> _generateNotes36(String apiKey) async {
  final dir = Directory('assets/notes_raw')..createSync(recursive: true);

  const notes = <(String id, String desc)>[
    ('bergamot', 'a whole fresh green-yellow Calabrian bergamot citrus fruit with one halved cross-section and glossy green leaf'),
    ('lemon', 'a bright sunny Sicilian yellow lemon with a juicy cut slice and tiny green leaf'),
    ('grapefruit', 'a ripe ruby-pink grapefruit cut in half showing glistening pink citrus segments'),
    ('fig', 'a fresh ripe purple fig fruit cut in half revealing luscious crimson-pink seeded interior and a green fig leaf'),
    ('pear', 'a ripe golden-green English pear with a tiny leaf and fresh water dewdrop'),
    ('pineapple', 'a golden ripe tropical pineapple with crisp crown leaves and a juicy yellow ring slice'),
    ('cherry', 'two glossy deep-red black cherries joined on slender stems with a fresh green leaf'),
    ('peach', 'a soft velvety blush-peach fruit with warm rosy glow and two green leaves'),
    ('blackcurrant', 'a cluster of glossy dark-purple blackcurrant berries on a slender botanical sprig with leaves'),
    ('rose', 'a lush romantic blooming dusty-pink Damask rose flower with layered petals and green sepal'),
    ('jasmine', 'a delicate cluster of pure white star-shaped jasmine blossoms on a slender green stem'),
    ('peony', 'a lush voluminous blush-pink blooming peony flower with soft ruffled petals'),
    ('freesia', 'an elegant botanical sprig of sunny cream-and-yellow freesia blossoms'),
    ('iris', 'a regal purple-violet iris flower with delicate velvety petals and graceful green blade'),
    ('lavender', 'a fragrant tied bouquet sprig of soft purple French lavender flowers'),
    ('orange_blossom', 'a luminous cluster of snowy-white orange blossom neroli flowers with golden stamens and green leaves'),
    ('lily_valley', 'an arched green stem of dainty white bell-shaped lily of the valley flowers'),
    ('vanilla_pod', 'two curled dark-brown glossy Madagascar vanilla bean pods beside a creamy white vanilla orchid blossom'),
    ('amber_resin', 'glowing translucent golden-honey amber resin crystals with warm sunlit inner luster'),
    ('sandalwood', 'smooth warm-cream carved sandalwood wood chips and curls with delicate botanical wood grain'),
    ('cedarwood', 'aromatic reddish-brown cedarwood bark slices paired with a fresh evergreen cedar needle sprig'),
    ('oud', 'dark luxurious resinous agarwood oud heartwood piece with warm golden resin veins'),
    ('birch', 'a crisp piece of white-and-charcoal silver birch bark with a soft wisp of aromatic smoke'),
    ('vetiver', 'a neat earthy bundle of golden-brown fragrant vetiver grass roots tied with twine'),
    ('patchouli', 'two velvety deep-green botanical patchouli leaves with fine serrated edges and gentle purple veining'),
    ('incense', 'golden frankincense resin tears beside a slender glowing incense stick with delicate curling smoke'),
    ('leather', 'a neat rolled swatch of supple warm cognac-brown luxury saddle leather with fine stitch texture'),
    ('musk_cotton', 'a soft fluffy cloud-like blooming white cotton boll with warm silky powdery glow'),
    ('tonka_bean', 'three glossy dark wrinkled tonka beans beside a warm golden blossom accent'),
    ('cardamom', 'fresh pale-green whole aromatic cardamom pods with tiny dark seeds spilling out'),
    ('pink_pepper', 'a bright botanical cluster of rosy-coral pink peppercorns on a dainty twig'),
    ('saffron', 'a vibrant bundle of crimson-red luxury saffron crocus threads beside a soft lilac saffron petal'),
    ('sea_salt', 'sparkling white flaky sea salt crystals resting next to a translucent pale-aqua ocean wave curl'),
    ('sage', 'a silvery-green botanical sprig of fresh velvety wood sage leaves'),
    ('almond', 'whole golden-brown roasted almonds and a cracked shell revealing a creamy almond kernel'),
    ('ambergris', 'a smooth luminous pearlescent silver-gold oceanic ambergris stone resting on a tiny sea shell'),
  ];

  for (var i = 0; i < notes.length; i += 6) {
    final batch = notes.skip(i).take(6);
    await Future.wait([
      for (final (id, desc) in batch)
        _runJob(
          apiKey,
          label: 'note_$id',
          prompt:
              'Luxury perfumery botanical encyclopedia watercolor icon illustration of $desc. Centered single subject with generous margin on a 100% pure solid flat white #FFFFFF background, ZERO shadow on background, ZERO frame, ZERO border, ZERO text or letters. Crisp immediately recognizable silhouette, rich luminous hand-painted gouache and watercolor shading with delicate fine sepia ink outlines, readable even at small 36px icon size.',
          aspectRatio: '1:1',
          outFile: File('${dir.path}/$id.png'),
        ),
    ]);
  }
}

/// 카탈로그 50종 확장을 위한 신규 인기 향수병 34종 투명 스튜디오 일러스트 생성.
Future<void> _generateBottles34(String apiKey) async {
  final dir = Directory('assets/bottles_raw_v2')..createSync(recursive: true);

  const bottles = <(String id, String desc)>[
    ('tamburins_chamo', 'sleek minimalist sculptural clear glass perfume bottle with curved dark-amber wooden-look cap and clean cream minimalist front label, soft golden chamomile juice inside'),
    ('tamburins_lale', 'minimalist architectural rectangular clear glass perfume bottle with glossy pebble-like black cap and minimal off-white label, crystal-clear pale blush juice'),
    ('nonfiction_santal', 'clean apothecary cylindrical clear glass perfume bottle with matte black cap and minimalist white typographic paper label, pale warm-amber liquid'),
    ('nonfiction_gentle_night', 'clean apothecary cylindrical clear glass perfume bottle with matte black cap and crisp cream minimalist paper label, pale silvery-beige liquid'),
    ('aesop_tacit', 'classic dark-amber apothecary medicine-style glass perfume bottle with glossy black cap and minimalist beige-and-black apothecary front label'),
    ('aesop_hwyl', 'classic dark-amber apothecary glass perfume bottle with matte black spray cap and vintage minimalist tan-and-forest apothecary front label'),
    ('smn_freesia', 'classic Florentine clear crystal rectangular apothecary perfume bottle with ornate gold spherical cap and embossed antique cream-and-gold crest label'),
    ('smn_melograno', 'classic Florentine clear crystal glass perfume bottle with gold spherical stopper and vintage cream-and-burgundy apothecary crest label, warm amber-rose juice'),
    ('diptyque_doson', 'iconic oval clear glass Parisian perfume bottle with glossy black oval cap and black-and-white engraved botanical oval front label'),
    ('diptyque_fleur_de_peau', 'iconic oval clear glass Parisian perfume bottle with black oval cap and monochrome artistic oval botanical label, luminous crystal liquid'),
    ('diptyque_orpheon', 'iconic oval clear glass Parisian perfume bottle with black oval cap and deep indigo-and-white artistic oval front label'),
    ('byredo_bal_dafrique', 'iconic minimalist cylindrical clear glass Swedish perfume bottle with smooth matte black magnetic dome cap and clean white minimalist label, warm golden liquid'),
    ('byredo_mojave_ghost', 'iconic minimalist cylindrical clear glass Swedish perfume bottle with smooth matte black dome cap and clean white minimalist label, clear soft-lilac tinted juice'),
    ('byredo_la_tulipe', 'iconic minimalist cylindrical clear glass Swedish perfume bottle with smooth matte black dome cap and clean white minimalist label, clear soft-pink juice'),
    ('lelabo_another13', 'iconic apothecary cylindrical clear glass laboratory perfume bottle with brushed silver metallic cap and distressed typewriter-style off-white paper label'),
    ('lelabo_the_noir29', 'iconic apothecary cylindrical clear glass laboratory perfume bottle with brushed silver cap and vintage minimalist paper label, warm tea-amber liquid'),
    ('lelabo_rose31', 'iconic apothecary cylindrical clear glass laboratory perfume bottle with brushed silver cap and vintage minimalist paper label, pale rosy-amber liquid'),
    ('jm_blackberry_bay', 'classic British rectangular clear glass cologne bottle with gleaming polished silver spherical cap and cream-bordered minimalist front label'),
    ('jm_peony_blush', 'classic British rectangular clear glass cologne bottle with gleaming silver cap and cream-bordered minimalist front label, subtle blush-champagne tint'),
    ('chanel_chance_tendre', 'iconic round circular crystal clear glass perfume bottle with silver metallic rim, frosted square cap, and delicate pastel-pink liquid inside'),
    ('chanel_no5_edp', 'iconic timeless geometric emerald-cut clear glass perfume bottle with faceted rectangular crystal stopper, minimalist white-and-black label, and luminous golden-amber liquid'),
    ('dior_jador_edp', 'iconic graceful amphora-shaped teardrop clear glass perfume bottle with elongated golden-ringed neck and crystal bead stopper, glowing golden liquid'),
    ('chloe_edp', 'iconic pleated vertical-ribbed square glass perfume bottle with curved silver collar, hand-tied dusty-beige grosgrain ribbon bow at the neck, and pale rose-champagne liquid'),
    ('mfk_aqua_universalis', 'refined Parisian square heavy crystal perfume bottle with gleaming silver square cap and crisp white-and-silver front label, crystal-clear luminous water liquid'),
    ('mfk_gentle_fluidity_gold', 'refined Parisian square heavy crystal perfume bottle with gleaming brushed-gold square cap and gold-accented minimalist label, luminous pale-gold liquid'),
    ('kilian_angels_share', 'opulent cut-crystal cognac-tumbler shaped heavy glass perfume bottle with vertical diamond facets, sleek gold plaque label, and rich amber cognac-colored liquid'),
    ('frederic_malle_portrait', 'chic architectural cylindrical clear glass perfume bottle with glossy black cap and bold scarlet-red and black minimalist band label, deep ruby-tinted liquid'),
    ('penhaligons_luna', 'classic British rounded apothecary clear glass perfume bottle with crystal spherical stopper tied with a delicate pale-silver satin bow and crescent-accented cream label'),
    ('hermes_un_jardin_nil', 'graceful tall lantern-shaped glass perfume bottle with soft pastel lime-green to clear ombre gradient glass and translucent dome cap'),
    ('guerlain_aqua_allegoria', 'luxurious rounded crystal perfume bottle crowned with an intricate golden honeycomb mesh dome around the shoulders and golden spherical cap, pale citrus-gold liquid'),
    ('loewe_001_woman', 'modern minimalist tall rectangular clear glass perfume bottle with warm natural light-wood block cap and crisp white minimal label, pale golden liquid'),
    ('prada_paradoxe', 'modern iconic triangular-prism tilted clear glass perfume bottle with glossy black triangular emblem and black square cap, luminous coral-pink liquid inside'),
    ('pdm_delina', 'romantic baroque opalescent opaque pastel-pink rounded porcelain-look perfume bottle with ornate silver sculpted cap and dusty-pink braided silk tassel around the neck'),
    ('creed_silver_mountain', 'iconic sculptural opaque snowy-white flask-shaped perfume bottle with curved shoulders, gleaming silver metallic cap, and silver crest emblem'),
  ];

  for (var i = 0; i < bottles.length; i += 6) {
    final batch = bottles.skip(i).take(6);
    await Future.wait([
      for (final (id, desc) in batch)
        _runJob(
          apiKey,
          label: 'bottle_$id',
          prompt:
              'Luxury studio product photography style hand-crafted illustration of a single upright front-facing perfume bottle: $desc. Centered with clean margin on a 100% pure solid flat white #FFFFFF background, ZERO background props, ZERO reflection shadow on floor, ZERO text letters or brand logos (use clean blank or abstract geometric label lines only). Crisp glass reflections, translucent luminous liquid, museum-grade clarity.',
          aspectRatio: '3:4',
          outFile: File('${dir.path}/$id.png'),
        ),
    ]);
  }
}

/// 헤어 3종(high_ponytail, long_scurl, half_up) 정밀 재생성:
/// rose_slick_front / rose_slick_back을 직접 참조해 얼굴·눈·귀 위치를 100% 일치시킵니다.
Future<void> _generateHairs3Fix(String apiKey) async {
  final dir = Directory('assets/avatars/hairs_fix_raw')..createSync(recursive: true);
  final refFront = base64Encode(File('assets/avatars/wc/rose_slick_front.png').readAsBytesSync());
  final refBack = base64Encode(File('assets/avatars/wc/rose_slick_back.png').readAsBytesSync());

  final specs = <(String id, String frontHair, String backHair)>[
    (
      'high_ponytail',
      'a fresh glossy high ponytail in warm chestnut brown hair with light wispy Korean see-through bangs strictly ABOVE the eyebrows so BOTH eyes and eyebrows are 100% clearly visible, and the ponytail tail curving gracefully behind the right shoulder (keep the crown sleek and medium height so the face position stays IDENTICAL to the reference image)',
      'the matching back view of a glossy chestnut brown high ponytail tied at the upper-back crown with the voluminous wavy ponytail cascading down the center back',
    ),
    (
      'long_scurl',
      'voluminous graceful long S-curl wavy chestnut brown hair with light see-through bangs strictly above the eyebrows, flowing smoothly down past the chest and waist cleanly inside the frame margins with ZERO cropped edges',
      'the matching back view of voluminous long S-curl wavy chestnut brown hair cascading gracefully down to the mid-back',
    ),
    (
      'half_up',
      'romantic half-up half-down wavy chestnut brown hair tied neatly at the crown with a small soft ivory satin ribbon, delicate curtain bangs framing the temples, NO earrings, ears cleanly visible, smooth glossy watercolor shading with NO white blotches',
      'the matching back view of romantic half-up half-down wavy chestnut brown hair with a neat soft ivory satin ribbon bow at the back crown',
    ),
  ];

  await Future.wait([
    for (final (id, fHair, _) in specs)
      _runJob(
        apiKey,
        label: 'hairfix_${id}_front',
        referenceBase64Png: refFront,
        prompt:
            'Using this EXACT character reference, keep the IDENTICAL head position, head scale, eyes, face, ears, neck, pose, and body proportions in the EXACT same pixel location! Replace ONLY the hairstyle with $fHair, and dress her in a plain light-gray sleeveless tank top and plain light-gray shorts so the hair cleanly separates from clothing. $_styleAnchor 100% pure solid flat white #FFFFFF background, zero shadow, zero earrings, zero necklace.',
        aspectRatio: '9:16',
        outFile: File('${dir.path}/${id}_front.png'),
      ),
  ]);

  await Future.wait([
    for (final (id, _, bHair) in specs)
      _runJob(
        apiKey,
        label: 'hairfix_${id}_back',
        referenceBase64Png: refBack,
        prompt:
            'Using this EXACT back-view character reference, keep the IDENTICAL head position, head scale, neck, shoulders, and body proportions in the EXACT same pixel location! Replace ONLY the hairstyle with $bHair, and dress her in a plain light-gray sleeveless tank top and plain light-gray shorts. $_styleAnchor 100% pure solid flat white #FFFFFF background, zero shadow.',
        aspectRatio: '9:16',
        outFile: File('${dir.path}/${id}_back.png'),
      ),
  ]);
}

Future<void> _runJob(
  String apiKey, {
  required String label,
  required String prompt,
  required String aspectRatio,
  required File outFile,
  String? referenceBase64Png,
}) async {
  if (outFile.existsSync() && outFile.lengthSync() > 20000) {
    stdout.writeln('[SKIP]  $label (already exists)');
    return;
  }
  stdout.writeln('[START] $label');
  for (final model in _models) {
    final ok = await _callGeminiImage(
      apiKey,
      model: model,
      prompt: prompt,
      aspectRatio: aspectRatio,
      referenceBase64Png: referenceBase64Png,
      outFile: outFile,
    );
    if (ok) {
      stdout.writeln('[OK]    $label ($model, ${outFile.lengthSync()} bytes)');
      return;
    }
  }
  stderr.writeln('[FAIL]  $label (all models failed)');
}

Future<bool> _callGeminiImage(
  String apiKey, {
  required String model,
  required String prompt,
  required String aspectRatio,
  required File outFile,
  String? referenceBase64Png,
}) async {
  final uri = Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
  );
  final parts = <Map<String, Object?>>[
    if (referenceBase64Png != null)
      {
        'inlineData': {'mimeType': 'image/png', 'data': referenceBase64Png},
      },
    {'text': prompt},
  ];
  final body = jsonEncode({
    'contents': [
      {'role': 'user', 'parts': parts},
    ],
    'generationConfig': {
      'responseModalities': ['IMAGE', 'TEXT'],
      'imageConfig': {'aspectRatio': aspectRatio},
    },
  });

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
  try {
    final req = await client.postUrl(uri);
    req.headers.contentType = ContentType.json;
    req.write(body);
    final res = await req.close().timeout(const Duration(seconds: 95));
    final text = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) {
      // 응답 본문에는 요청 정보가 섞일 수 있어 상태 번호만 남깁니다.
      stderr.writeln('  [$model HTTP ${res.statusCode}]');
      return false;
    }
    final json = jsonDecode(text) as Map<String, dynamic>;
    final candidates = (json['candidates'] as List?) ?? const [];
    for (final c in candidates) {
      final content = (c as Map)['content'] as Map?;
      final resParts = (content?['parts'] as List?) ?? const [];
      for (final p in resParts) {
        final inline = (p as Map)['inlineData'] as Map?;
        final data = inline?['data'] as String?;
        if (data != null && data.isNotEmpty) {
          outFile.writeAsBytesSync(base64Decode(data));
          return true;
        }
      }
    }
    return false;
  } catch (e) {
    // 예외 글에는 요청 주소(API 키 포함)가 들어갈 수 있어 종류만 남깁니다.
    stderr.writeln('  [$model] ${e.runtimeType}');
    return false;
  } finally {
    client.close();
  }
}
