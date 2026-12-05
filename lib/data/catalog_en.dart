import 'catalog_en_750.dart';

/// 카탈로그 향수 소개 글의 영어 번역(향수 id → 영어). 없는 향수는 계열·대표 노트로
/// 짧게 소개합니다(`Perfume.descriptionLocal`).
///
/// 순서는 `sampleCatalog`와 같습니다(니치 A → 니치 B → 디자이너 → 중동·아시아 → 확장 상위 → 확장 신규 → 750 확장).
const Map<String, String> kDescriptionEn = {
  // catalog_niche_a.dart
  'diptyque_philosykos': 'A verdant green woody, like fig leaves crushed between your fingers.',
  'diptyque_doson': 'Deep, elegant tuberose and orange blossom drifting on the sea breeze — a captivating white floral.',
  'diptyque_fleur_de_peau':
      'Iris, ambrette and pink pepper seep into warm skin — the signature skin musk from Diptyque.',
  'diptyque_orpheon': 'Warm cedarwood from a Paris jazz bar, powdery tonka bean and crisp juniper berry cross paths in a refined scent.',
  'diptyque_lombre_dans_leau': 'Dewy blackcurrant leaves and fresh roses from a riverside garden bloom cool and dreamy — a green rose.',
  'diptyque_tam_dao': 'Creamy, quiet Mysore sandalwood and cedarwood from a sacred Vietnamese forest calm the mind — a woody masterpiece.',
  'diptyque_eau_rose': 'Sweet lychee, two fresh roses and chamomile spread clear and lovely — a romantic fresh-cut rose.',
  'diptyque_eau_capitale': 'An ode to Paris: lavish rose with spicy pink pepper and patchouli completes an elegant chypre.',
  'diptyque_ilio': 'Prickly pear, bergamot and iris sparkle playfully under the Mediterranean midsummer sun — a summer limited edition.',
  'diptyque_leau_papier': 'The nutty steam of freshly cooked rice with ink and mimosa spreading on white paper — a cozy musk.',
  'byredo_blanche':
      'A clean, pure white musk, like white linen just dried in the sun and cozy soap suds.',
  'byredo_gypsy_water': 'The crispness of pine needles and lemon gives way to a cozy base of vanilla and sandalwood — an aromatic woody.',
  'byredo_bal_dafrique': 'Lively citrus and marigold give way to soft vetiver and musk that radiate brilliantly — a bestseller.',
  'byredo_mojave_ghost': 'Mysterious and soft like a ghost flower blooming in the desert, with a gentle trail of sapodilla, magnolia and sandalwood.',
  'byredo_la_tulipe': 'A fresh bouquet of tulips and freesia announcing the start of spring — an innocent, fresh green floral.',
  'byredo_rose_of_no_mans_land':
      'Spicy pink pepper and noble Turkish rose bloom over dry, refined papyrus.',
  'byredo_super_cedar': 'Clean, refined Virginia cedarwood like pencil shavings with a drop of rose — a modern minimal woody.',
  'byredo_young_rose':
      'Zingy Sichuan pepper and vivacious Damask rose give off youthful energy — a hip rose.',
  'byredo_inflorescence': 'Freesia, lily of the valley and jasmine at the moment a wild garden bursts into bloom, captured sheer.',
  'byredo_bibliotheque': 'The leather bindings of old books with sweet peach, plum and vanilla — the alluring scent of a library.',
  'jm_wood_sage': 'A fresh aromatic with a salty touch, as if brushed by sea breeze and sage.',
  'jm_pear_freesia': 'Ripe pear meets freesia in the clear, sweet scent of an autumn orchard.',
  'jm_blackberry_bay':
      'Freshly picked tangy blackberry juice and fresh bay leaves in a clear, lively scent.',
  'jm_peony_blush':
      'Crisp red apple and peony in full bloom, softly layered with suede — a floral.',
  'jm_lime_basil': 'Zingy lime with spicy basil and white thyme paints a classic British mood — the Jo Malone signature.',
  'jm_nectarine_blossom':
      'Juicy, sweet nectarine with acacia honey in a lovely blend — a peach bestseller.',
  'jm_wild_bluebell': 'Blue bluebells in the shade of the woods and dewy lily of the valley — a sheer, clear scent like a watercolor.',
  'jm_myrrh_tonka': 'Precious myrrh from the Namibian dunes with sweet tonka bean and almond wraps you deep and alluring — the No. 1 Intense.',
  'jm_oud_bergamot': 'Crisp bergamot with smoky oud and cedarwood in a clean, refined balance — a classic oud for beginners.',
  'jm_cypress_grapevine':
      'Fresh cypress with damp moss and amber spreads with depth, like the hanging gardens of old.',
  'lelabo_santal33': 'A gender-neutral woody where leather and iris layer over creamy sandalwood.',
  'lelabo_another13': 'Sheer Ambroxan, pear and ambrette seep in softly like your own skin — an addictive skin scent.',
  'lelabo_the_noir29': 'Dark black tea leaves, sweet fig and smoky vetiver leave a deep trail — a captivating tea scent.',
  'lelabo_rose31': 'Sensual Grasse rose with cumin, cedarwood and incense, styled gender-neutral and refined — a woody rose.',
  'lelabo_bergamote22': 'Dazzlingly clear bergamot and grapefruit settle on clean vetiver and cedarwood — a luxury citrus.',
  'lelabo_gaiac10': 'The Tokyo City Exclusive: soft smoky guaiac wood and four musks seep in clearly — a legendary scent.',
  'lelabo_the_matcha26': 'Calm matcha leaves with soft, creamy fig and cedarwood bring inner peace — a meditative scent.',
  'lelabo_lys41': 'Lush lily, tuberose and jasmine meet warm vanilla and leave an enchanting presence — a white floral.',
  'lelabo_tonka25': 'Tonka bean that could be only sweet, held back by dark, warm cedarwood and resins — a chic amber woody.',
  'lelabo_lavande31':
      'Classic lavender with clear neroli, dirty musk and tonka — a cool, modern take on lavender.',
  'creed_aventus': 'The brightness of pineapple meets smoky birch in a confident fruity chypre.',
  'creed_silver_mountain': 'Crisp green tea, blackcurrant and clear musk like a cold stream from the snowy Alps — a signature scent.',
  'creed_millesime_imperial':
      'Salty watermelon, sea salt and sunny citrus in a golden bottle — a luxury resort scent.',
  'creed_green_irish_tweed': 'Lemon verbena, violet leaf and ambergris with gentlemanly class, like a walk across green Irish fields.',
  'creed_aventus_for_her': 'The confident chypre woody signature of Creed unfolds over green apple, peach and rose — Aventus for women.',
  'creed_love_in_white': "Noble magnolia, iris and jasmine like a pure white wedding dress — the signature women's scent from Creed.",
  'creed_virgin_island_water': 'Emerald Caribbean waves and a cool lime-coconut cocktail in a bottle — a summer paradise scent.',
  'creed_spring_flower': 'A tribute to Audrey Hepburn: bright peach, apricot and spring flowers with a lovely, elegant charm.',
  'creed_royal_oud': 'Noble cedarwood with pink pepper and oud, like the timber of a lavish Persian palace — a luxury woody.',
  'creed_absolu_aventus': 'The original Aventus with zesty grapefruit and cinnamon-cardamom spice added — a rich limited-edition masterpiece.',
  'mfk_br540_extrait':
      'Bitter almond and saffron melt into ambergris and cedarwood — a dense, glossy amber floral.',
  'mfk_aqua_universalis': 'Dazzlingly clear, sheer lemon, lily of the valley and white musk, like a white shirt lit by sunshine.',
  'mfk_gentle_fluidity_gold': 'Warm vanilla with golden amber and musk flows as smooth as silk — a luxurious golden vanilla.',
  'mfk_gentle_fluidity_silver': 'Icy, zingy gin-and-tonic juniper berry and metallic amber wood shine chic — a summer niche classic.',
  'mfk_724':
      'Bright aldehydes, jasmine and white musk, like the crisp morning air of New York 24/7.',
  'mfk_a_la_rose':
      '400 fresh roses in a single bottle, blooming clear and noble — the ultimate fresh rose.',
  'mfk_grand_soir': 'Deep, brilliant golden amber with vanilla and tonka, like the dazzling lights of a Paris night — the height of amber.',
  'mfk_oud_satin_mood': 'Sweet rose and vanilla wrap you as smoothly as satin, with an enchanting trail of fine Laotian oud.',
  'mfk_aqua_celestia':
      'Cool lime, mint and blackcurrant spread crisply, like the horizon where sky meets sea.',
  'mfk_petit_matin': 'Clear lemon, orange blossom and lavender, like walking the streets of Paris at early dawn — a fresh morning scent.',
  'smn_freesia':
      'Freesia, iris and white musk as clear and cozy as clean soap suds — a classic bestseller.',
  'smn_melograno': 'Fine soap from an old Florentine monastery with warm pomegranate and oakmoss — a powdery chypre.',
  'smn_angeli_di_firenze': "Sweet peach with fresh marine notes and vanilla spreads as lovely as an angel's smile — a popular pick.",
  'smn_acqua_della_regina': "The water of the queen, created for Catherine de' Medici 500 years ago — the noblest classic citrus.",
  'smn_rosa_novella': 'Fresh roses from a Florentine garden in May with zesty lemon and patchouli in elegant harmony.',
  'smn_tabacco_toscano':
      'Smoky Tuscan tobacco leaves with warm vanilla and birch paint a refined autumn mood.',
  'smn_pot_pourri': 'Dried herbs, lavender and rosemary from the Tuscan hills, aged in a traditional jar — an iconic aromatic.',
  'smn_iris': 'Made from iris root, the symbol of Florence, aged for six years — the very first eau de parfum from Santa Maria Novella.',
  'smn_rosa_gardenia': 'Creamy gardenia, velvety rose and vanilla wrap you elegantly and romantically — a best-loved floral.',
  'smn_bizzarria': 'The lively spark of bizzarria, a rare citrus from the Medici gardens, shines over cedarwood — a citrus EDP.',
  'aesop_tacit': 'Fresh yuzu, green basil and vetiver carry the clear breeze of the Mediterranean coast — a citrus green.',
  'aesop_hwyl': 'A mossy old hinoki forest in Japan and soft incense smoke lead to quiet reflection — a smoky woody.',
  'aesop_marrakech': 'Cardamom and clove from the spice markets of Marrakech with exotic sandalwood captivate intensely.',
  'aesop_rozu': 'An intellectual, gender-neutral rose that keeps the thorns of the stem, shiso leaf and smoky guaiac wood.',
  'aesop_karst': 'Mineral salt from sea cliffs carved by waves, with herbs and vetiver, wraps you cool and dreamy.',
  'aesop_eidesis': 'Black pepper, frankincense and sandalwood, as mysterious as the world inside a mirror — a soft spicy woody.',
  'aesop_gloam':
      'Warm mimosa and saffron with powdery iris seep in quietly, like the dreamy light of dusk.',
  'aesop_miraceti': 'The whisky oak barrels of an old wooden ship sailing rough seas with warm labdanum and myrrh — a deep story.',
  'aesop_eremia': 'Wild moss sprouting from cracks in the concrete after rain with yuzu and iris — a fresh, sheer green scent.',
  'aesop_ouranon': 'Frankincense, hay, myrrh and tonka capture the stillness of a night as the campfire embers fade — a meditative woody.',
  'penhaligons_luna': 'Lemon and rose glowing clear in the moonlight with crisp juniper berry wrap you mysteriously — a romantic scent.',
  'penhaligons_halfeti': "Turkish black rose with saffron, oud and leather unfolds lavish and mysterious — the global No. 1 from Penhaligon's.",
  'penhaligons_lord_george': 'The Portraits classic known for its golden stag-head cap: fine brandy with warm tonka and amber, full of class.',
  'penhaligons_duchess_rose': 'Dewy fresh rose with clear musk and woods in a bottle crowned with a golden fox — a refined fox rose.',
  'penhaligons_endymion': 'Like the shepherd loved by the moon goddess, soft lavender, coffee and suede wrap you romantically.',
  'penhaligons_juniper_sling': 'Lively, crisp juniper berry with black pepper and vetiver like a London dry gin cocktail — a witty scent.',
  'penhaligons_artemisia':
      'Sweet nectarine with silky violet and vanilla leaves a cozy, powdery skin scent.',
  'penhaligons_empressa': 'Lavish blood orange, rose and patchouli like a sailing ship laden with silk and pearls — a noble chypre.',
  'penhaligons_blenheim_bouquet': 'A classic citrus of the British aristocracy born in 1902: fresh lemon and lime with pine and pepper, neat and tidy.',
  'penhaligons_constance': 'Sweet-salty salted butter caramel with spicy cardamom and vanilla — a captivating winter gourmand favorite.',
  'frederic_malle_portrait': '400 Turkish roses combined with deep patchouli and incense for overwhelming elegance — a niche masterpiece.',
  'fm_musc_ravageur':
      'Sensual spices with creamy vanilla and musk melt alluringly on the skin — a legendary musk.',
  'fm_carnal_flower': 'The most realistic, sensual green tuberose and coconut in existence — an overwhelming floral masterpiece.',
  'fm_leau_dhiver': 'The water of winter by Jean-Claude Ellena: clear as sheer ice, yet cozy with iris and heliotrope.',
  'fm_en_passant': 'Damp white lilac carried on the wind as you pass through a spring alley, captured as sheer as a watercolor.',
  'fm_iris_poudre':
      'The essence of classic French iris powder, as elegant as a soft cashmere sweater.',
  'fm_bigarade_concentree':
      'The vivid tang of freshly peeled bitter orange settles neatly over cedarwood.',
  'fm_rose_tonnerre': 'A dark rose that exudes overwhelming sensuality with the earthy depth of red wine and black truffle.',
  'fm_lipstick_rose': 'A cult scent that glamorously recreates the charming rose and violet powder of vintage lipstick.',
  'fm_french_lover': 'Angelica from a damp forest with galbanum and cedarwood completes a chic, sensual French style.',
  // catalog_niche_b.dart
  'kilian_angels_share': 'Oak-aged golden cognac with warm cinnamon and sweet praline and vanilla — an intoxicating winter gourmand.',
  'kilian_love_dont_be_shy': "Fluffy marshmallow with orange blossom and caramel wraps you sweet and alluring — the signature women's scent from Kilian.",
  'kilian_good_girl_gone_bad': 'Pure apricot-hued osmanthus with sensual tuberose and jasmine offers a surprising twist — the white-bottle masterpiece.',
  'kilian_moonlight_in_heaven': 'Sweet mango sticky rice savored under the moon with zesty grapefruit and tonka — the dreamy blue bottle.',
  'kilian_rolling_in_love':
      'Soft almond milk with iris and vanilla melts cozily on the skin — the sensual red bottle.',
  'kilian_straight_to_heaven':
      'Rich dark rum with dry cedarwood and patchouli exudes a sexy, fatal charisma.',
  'kilian_black_phantom': 'Rum, dark chocolate, espresso and almond wrap you deep and sweet like the lure of a pirate ship — a dark gourmand.',
  'kilian_vodka_on_the_rocks': 'Cool and zingy like cold vodka poured over ice: aldehydes, cardamom and lily of the valley in a chilled scent.',
  'kilian_roses_on_ice': 'Cool and refined, like rose petals floating in a gin of crisp cucumber, lime and juniper berry — from the Liquors collection.',
  'kilian_apple_brandy': 'Crisp green apple, symbol of the New York night, with oak-aged brandy and vanilla in an alluring blend.',
  'pdm_delina': 'Turkish rose and peony bloom lavishly over bright lychee and rhubarb — the height of the modern rose.',
  'pdm_delina_exclusif': 'The original Delina with creamy vanilla and mysterious incense added — a more sensual, deeper rose.',
  'pdm_delina_la_rosee': 'Sheer pear holding the morning dew and clear Turkish rose — a Delina that glows lightly even in spring and summer.',
  'pdm_valaya': 'Clean white peach, orange blossom and musk, like a white cotton shirt against the skin — a refined skin scent.',
  'pdm_layton': 'Bright apple with cardamom and vanilla in perfect balance draws compliments — the best signature from PDM.',
  'pdm_althair': 'Noble Bourbon vanilla with warm cinnamon and praline melts in luxuriously — a recent bestseller.',
  'pdm_oriana': 'Sweet raspberry marshmallow with whipped cream and orange blossom spreads soft and fluffy — a lovable gourmand.',
  'pdm_herod': 'Sweet tobacco leaf with a cherry glow and warm cinnamon and vanilla — a masterpiece made for winter nights.',
  'pdm_pegasus':
      'Creamy bitter almond with refined metallic lavender and vanilla shapes a unique charisma.',
  'pdm_sedley': 'Mint as crisp as sparkling water with lemon and grapefruit, then refined woods following cleanly — a summer classic.',
  'tf_oud_wood': 'Smoothly polished oud with cardamom and vanilla — a warm, calm woody scent.',
  'tf_lost_cherry': 'Rich cherry liqueur, almond and warm tonka bean melt together in a sweet, sensual cherry scent.',
  'tf_white_suede': 'Soft white suede with cozy musk and lily of the valley — the No. 1 textbook example of a refined skin scent.',
  'tf_soleil_blanc': 'Nutty pistachio, creamy coconut and ylang-ylang glow under the dazzling sun of a private island.',
  'tf_fabulous': 'Nutty bitter almond with smooth leather, lavender and tonka radiates a bold, provocative charm.',
  'tf_bitter_peach': 'Ripe peach bursting with juice, dressed in rum, patchouli and vanilla — a peach reborn as sensual.',
  'tf_neroli_portofino': 'The emerald sea of the Italian Riviera with zesty neroli and citrus — a symbol of summer luxury.',
  'tf_tobacco_vanille': "Warm tobacco leaf from a London gentlemen's club with creamy vanilla and cacao — an immortal winter classic.",
  'tf_rose_prick': 'A lush bouquet of three rare roses with the sharp thorns of Sichuan pepper and patchouli — the matte pink bottle.',
  'tf_black_orchid':
      'Black truffle, rare black orchid and dark chocolate in a fatal, dramatic signature.',
  'adp_colonia':
      'Sunlit Sicilian lemon and herbs that fade away cleanly — the authentic classic cologne.',
  'adp_fico_di_amalfi': 'Dazzling grapefruit and bergamot from the Amalfi coast with sweet fig nectar — the No. 1 crisp summer scent.',
  'adp_arancia_di_capri':
      'The zest of sweet Capri oranges squeezed whole with soft caramel musk — a healing scent.',
  'adp_mirto_di_panarea': 'The fresh sea breeze of Panarea with aromatic myrtle, basil and lemon brings clear, crisp freshness.',
  'adp_bergamotto': 'The essence of Calabrian bergamot shaped cleanly with ginger and cedarwood — a clear citrus.',
  'adp_mandorlo': 'Sicilian green almond with Bourbon vanilla and white peach wraps you like a cozy cream soda.',
  'adp_osmanthus': 'The sweetness of dazzling osmanthus with fresh green mandarin and peony in a refined balance — a signature EDP.',
  'adp_magnolia_nobile': 'Noble magnolia from an Italian aristocratic garden with citrus and sandalwood completes an elegant grace.',
  'adp_oud': 'The bright Italian citrus that Acqua di Parma is known for meets deep, rich agarwood in a classy pairing.',
  'adp_yuzu': 'Golden yuzu from the East and Italian bergamot blend in a dazzling glow — a signature citrus.',
  'mm_lazy_sunday': 'A soft, cozy white musk, like freshly washed white linen sheets.',
  'mm_by_the_fireplace': 'The coziness of sweet roasted chestnuts, crackling firewood and vanilla by the fireplace on a snowy winter night.',
  'mm_jazz_club': 'The leather sofas of a Brooklyn jazz bar, sweet rum cocktails and vanilla tobacco spread sensually.',
  'mm_bubble_bath': 'A warm tub full of rich soap bubbles with soft coconut and lavender — a clean scent that gives you a rest.',
  'mm_beach_walk':
      'Sun-warmed beach sand, salty sea air and coconut milk bring a summer vacation to mind.',
  'mm_springtime_park': 'Sweet pear and lily of the valley bloom freshly along a park path on a spring day in full flower.',
  'mm_autumn_vibes':
      'Dry cedarwood, cardamom and moss from a walk on crunchy autumn leaves — an emotive woody.',
  'mm_coffee_break':
      'The ease of soft milk latte foam in a Stockholm café with relaxing lavender and vanilla.',
  'mm_matcha_meditation': 'The bittersweet taste of a warm, frothy matcha latte with sweet white chocolate brings calm.',
  'mm_when_the_rain_stops': 'The clear after-rain scent rising from wet grass, roses and pine when a shower stops and the sun comes out.',
  'goutal_petite_cherie':
      'Crisp pear, sweet peach and soft vanilla evoke a lovely girlish charm — the timeless No. 1.',
  'goutal_eau_dhadrien': 'Ripe Sicilian lemon and cypress sparkle under the sun of the Tuscan hills — a citrus classic.',
  'goutal_rose_pompon': 'Raspberry and blackcurrant pop like champagne with a lovely pink rose — a romantic sparkling rose.',
  'goutal_tenue_de_soiree': 'Elegant iris and patchouli with sweet caramel, like a glamorous Paris party dress — a chic chypre.',
  'goutal_chat_perche': 'Lemon blossom from a childhood garden, sweet pea and white musk bloom pure and clear — an everyday scent.',
  'goutal_etoile_dune_nuit': 'Iris as elegant as starlight in the night sky with raspberry and rose leaves an alluring, powdery velvet trail.',
  'goutal_nuit_et_confidences': 'Cozy, sensual vanilla, tonka and incense like the whispers of a secret night — a refined gourmand.',
  'goutal_chevrefeuille':
      'Dewy honeysuckle and young lemon leaves spread as freshly as an early summer morning.',
  'goutal_songes': "Sweet, enchanting frangipani, jasmine and Bourbon vanilla like a midsummer night's dream — a romantic floral.",
  'goutal_temps_des_reves':
      'Soft, clear neroli and orange blossom holding warm memories of the orange groves of Grasse.',
  'exnihilo_fleur_narcotique': 'Addictive lychee and peach with sheer peony and woody musk — the classic often named the first niche scent to try.',
  'exnihilo_blue_talisman': 'Jewel-bright pear and ginger with modern woody musk boast explosive projection — a recent hit.',
  'exnihilo_lust_in_paradise': 'White peony, lychee and cedarwood glow elegantly under the sensual sunshine of the French Riviera.',
  'exnihilo_speed_legends': 'Zingy bergamot and clary sage like a rush of adrenaline, with refined blackcurrant and vetiver.',
  'exnihilo_santal_calling': 'Milky sandalwood as soft as warm milk foam with iris and vanilla wraps you cozily — a woody.',
  'exnihilo_vesper_glitz': 'Mimosa, jasmine and vanilla sparkling like the glamorous evening lights of Paris — a glamorous floral.',
  'exnihilo_outcast_blue': 'Rebellious saffron and pepper with smoky cedarwood and vetiver complete a bold personality — a deep woody.',
  'exnihilo_iris_porcelana':
      'Elegant, delicate iris powder like smooth white porcelain, with soft musk and sandalwood.',
  'exnihilo_the_hedonist': 'Zesty ginger and bergamot with modern akigalawood and vetiver bring pleasant energy — a woody fresh scent.',
  'exnihilo_cologne_352': 'The sunlight of 352 rue Saint-Honoré in Paris — the cleanest, most refined lemon and orange blossom cologne.',
  'memo_inle': 'The quiet morning of Inle Lake in Myanmar: clear jasmine tea with osmanthus and mint — a bestseller.',
  'memo_marfa': 'Creamy tuberose, orange blossom and vanilla inspired by Marfa, an art town in the Texas desert.',
  'memo_irish_leather': 'Crisp juniper berry and maté from frost-covered Irish fields with refined green leather — the signature leather.',
  'memo_french_leather':
      "Rose and zesty lime seeping chicly from a Parisienne's suede handbag — a soft rose leather.",
  'memo_winter_palace': "Warm red tea and vanilla like a dragon's flame cross paths with cold orange citrus — a winter classic.",
  'memo_sintra': 'Green petitgrain from the Sintra palace in Portugal and sweet orange blossom marshmallow — a fairy-tale scent.',
  'memo_african_leather': 'Intense cardamom and saffron like the hot savanna wind with a luxurious spicy leather — an overwhelming masterpiece.',
  'memo_lalibela': 'Sacred rose with soft coconut, vanilla and incense creates an elegant grace.',
  'memo_tamarindo': 'Sweet pineapple, coconut and vanilla from a tropical paradise in Costa Rica unfold lavishly — a holiday scent.',
  'memo_ilha_do_mel': 'True to its name, the island of honey, sweet acacia honey with jasmine and gardenia flows golden.',
  'sl_fille_de_berlin': 'A blood-red rose blooming in the snow with spicy pepper and honey leaves an intense charisma — the undisputed No. 1.',
  'sl_lorpheline': 'Quiet, cool incense like a gray mist with clear musk creates a one-of-a-kind mood — a masterpiece.',
  'sl_nuit_de_cellophane': 'Clear, sweet osmanthus with jasmine and almond, as if wrapped in sheer cellophane — a bestseller for beginners.',
  'sl_santal_majuscule':
      'Soft sandalwood with bittersweet dark cacao and rose paints a cozy winter warmth.',
  'sl_ambre_sultan': 'Precious herbs and hot golden amber resin praised by perfumers around the world — a living legend.',
  'sl_chergui': 'Sweet honey with hay, tobacco and incense like the hot wind of the Moroccan desert — a masterpiece.',
  'sl_feminite_du_bois': 'Atlas cedarwood with sweet plum and cinnamon — the masterpiece that opened a new chapter for woody scents for women.',
  'sl_five_oclock_gingembre': "Five o'clock afternoon tea time: the bittersweet charm of fragrant black tea and ginger cookies.",
  'sl_la_vierge_de_fer':
      'Cold, metallic lily with sweet pear and incense forms a strange yet beautiful contrast.',
  'sl_fleurs_doranger': 'Orange blossom and jasmine soaked in Mediterranean sun with the sensual warmth of cumin — a floral masterpiece.',
  'buly_lichen_decosse': 'An alcohol-free water base quietly captures damp Scottish moss and the sound of rain in the forest.',
  'buly_heliotrope': 'Soft heliotrope flowers with sweet almond and tonka leave a cozy, powdery skin scent — the No. 1.',
  'buly_berkeley': 'Sheer and warm, as if pure orange blossom from Berkane in Morocco were steeped straight in water.',
  'buly_tubereuse': 'Creamy Mexican tuberose and vanilla that wrap you elegantly and easily, thanks to a soft water formula.',
  'buly_rose_de_damas': 'A just-cut Damask rose with ginger and vetiver, finishing clear and elegant — a fresh-cut rose.',
  'buly_st_joseph': 'Inspired by a painting in the Louvre: warm cedar wood shavings and pink pepper in the scent of a quiet woodshop.',
  'buly_miel_dangleterre': 'Warm natural English wildflower honey with soft cedarwood and musk wraps you cozily — a honey scent.',
  'buly_myrrhe_derythree': 'Mysterious Eritrean myrrh with elegant jasmine and rose conveys the quiet warmth of a cathedral.',
  'buly_iris_de_malte': 'Elegant iris from the Mediterranean island of Malta blends clearly with fresh lemongrass and patchouli.',
  'buly_verveine': 'Fresh verbena leaves with basil and mint spread dewy and bright on the skin — a green garden scent.',
  // catalog_designer.dart
  'chanel_bleu_edp':
      'Crisp grapefruit balanced by deep woods and incense — a clean, everyday aromatic.',
  'chanel_no5_edp': 'Sparkling aldehydes, lush jasmine and rose, and soft vanilla — the timeless icon of femininity.',
  'chanel_chance_tendre': 'Zesty grapefruit and quince give way to rose, jasmine and a cozy white musk that spreads with sweet romance.',
  'chanel_coco_mademoiselle':
      'Lively orange meets confident rose and patchouli in a polished, magnetic bestseller.',
  'chanel_gabrielle': 'Four sunlit white flowers bloom brilliantly and leave an elegant radiance.',
  'chanel_chance_fraiche':
      'Zingy citron, sheer jasmine and refined teak wood bring perfect freshness for summer.',
  'chanel_allure_sport':
      'Cool sea air, sparkling orange and a soft tonka-musk blend into sporty chic.',
  'chanel_no19_poudre':
      'Cool green galbanum with soft powdery iris and white musk creates an intellectual air.',
  'chanel_paris_deauville': 'Fresh basil and orange zest from the Normandy coast drift past as lightly as a breeze — a standout of Les Eaux de Chanel.',
  'chanel_1957': 'Eight white musks wrap the skin like a silk veil — one of the most loved scents in Les Exclusifs.',
  'dior_miss_dior_parfum':
      'Juicy jasmine, wild strawberry and warm amber wood in a modern, lovable couture perfume.',
  'dior_sauvage_edt': 'Zesty bergamot and Ambroxan project boldly in a crisp, spicy fresh scent.',
  'dior_jador_edp': 'Lush jasmine, rose and pear in a golden amphora bottle — a radiant signature floral bouquet.',
  'dior_blooming_bouquet': 'A fresh bouquet of peonies and roses cradled in soft white musk — a perennial favorite of women in their 20s and 30s in Korea.',
  'dior_gris_dior': "Dior's iconic gray turned into scent: a refined chypre of dreamy rose, oakmoss and patchouli.",
  'dior_lucky': 'Brimming with lily of the valley, the flower of luck — a dewy, clear bestseller from La Collection Privée.',
  'dior_sakura': 'A romantic floral that captures the delicate, tender beauty of pale pink cherry petals drifting on a spring breeze.',
  'dior_homme_intense':
      'Luxurious powdery iris with sweet ambrette and cedarwood — a fall and winter legend.',
  'dior_addict_edp': 'Rich Bourbon vanilla and sensual sambac jasmine complete an iconic vanilla of nighttime allure.',
  'dior_hypnotic_poison':
      'Sweet bitter almond and creamy vanilla draw you in like a spell — a bewitching gourmand.',
  'chloe_edp': 'Fresh peony and lychee, then elegant rose and soapy cedar settle softly — a go-to floral for people in their 20s and 30s.',
  'chloe_nomade_edp': 'Sweet mirabelle plum with free-spirited oakmoss and freesia paints a confident femininity in a modern chypre.',
  'chloe_roses_de_chloe':
      'A sheer, innocent fresh rose bouquet, like rose petals still holding the morning dew.',
  'chloe_love_story': 'Inspired by the love locks on the Pont des Arts in Paris: radiant orange blossom and neroli.',
  'chloe_atelier_cedrus': 'Soft, cozy cedarwood and vetiver leave a gentle warmth — the undisputed No. 1 of the Atelier des Fleurs line.',
  'chloe_atelier_magnolia_alba': 'The creamy, innocent scent of white magnolia freshly opened on a sunny spring day, captured in its purest form.',
  'chloe_atelier_rosa_damascena':
      'The clear scent of fresh Damask rose, alive right down to its stems and leaves.',
  'chloe_atelier_jasminum':
      'Only dawn-dewed jasmine petals, gently steeped into a clear, elegant, sheer white floral.',
  'chloe_naturelle': 'A natural rose made with 100% naturally derived ingredients: bright citron with organic rose and neroli.',
  'chloe_nomade_jasmin':
      'Exotic jasmine with sweet dates and vanilla melts in warmly, like the desert at dusk.',
  'hermes_un_jardin_nil': 'Green mango, clear lotus and fresh grapefruit flow sheer through a garden on the Nile — a signature green scent.',
  'hermes_terre_dhermes': 'Earthy minerals with bittersweet orange and vetiver in perfect poise — the height of modern classics.',
  'hermes_twilly': 'Zesty ginger, elegant tuberose and sandalwood tied with a silk Twilly ribbon — a playful Parisienne scent.',
  'hermes_jardin_toit': 'Fresh pear trees, apples and grass from the rooftop garden of the Hermès Paris headquarters spread brightly.',
  'hermes_jardin_cythere': 'A warm garden on the Greek island of Kythira, where nutty pistachio and olive trees meet under golden sunlight.',
  'hermes_eau_merveilles': 'A masterpiece with no flowers at all — just salty orange and glittering amber and woods conjuring starlight magic.',
  'hermes_jardin_lagune': 'Magnolia and sea mist drift dreamily through a secret garden on a Venetian lagoon in this emotive floral.',
  'hermes_h24_edp':
      'Fresh clary sage, damp oakmoss and a metallic warmth sketch a modern, urban mood.',
  'hermes_barenia': 'The first chypre for women from Hermès, with soft oak wood, patchouli and lily in graceful harmony.',
  'hermes_rose_ikebana': 'Crisp rhubarb and dew-kissed rose bloom gracefully and sheer, like a Japanese flower arrangement.',
  'guerlain_aqua_allegoria':
      'A bright golden citrus that bottles the dazzling bergamot orchards of Calabria, Italy.',
  'guerlain_mon_guerlain': 'Carla lavender from Provence with soft Tahitian vanilla and sandalwood offers elegant comfort.',
  'guerlain_shalimar': 'Loved for over a century: bergamot, smoky vanilla and incense in an enchanting oriental amber legend.',
  'guerlain_pera_granita': 'Cool pear sorbet with pink grapefruit and orange blossom popping playfully — a lovable summer everyday scent.',
  'guerlain_mandarine_basilic':
      'Juicy mandarin orange and fresh basil brighten even your mood in this bestseller.',
  'guerlain_rose_cherie': "Soft green almond and pastel-pink rose evoke a macaron — a favorite from L'Art & La Matière.",
  'guerlain_angelique_noire': 'Bittersweet, dreamy green angelica crosses paths with the finest Guerlain vanilla in a high-end masterpiece.',
  'guerlain_double_vanille':
      'Oak-aged rum, smoky incense and vanilla bean spread deep and lavish — the ultimate vanilla.',
  'guerlain_petite_robe_noire': 'Sweet black cherry, almond and black tea come together as chic and alluring as a little black dress.',
  'guerlain_lhomme_ideal': 'Sweet cherry, roasted almond and leather leave a soft, sexy trail — a fall and winter staple.',
  'ysl_libre_edp': 'Cool lavender and warm orange blossom and vanilla cross paths with confidence.',
  'ysl_black_opium': 'The thrilling adrenaline of espresso with sweet vanilla and white flowers lights up the night — a bestseller.',
  'ysl_mon_paris': 'Sweet berries, bright peony and white musk spread like the flutter of first love in a romantic chypre.',
  'ysl_libre_intense': 'The original Libre with rich Madagascar vanilla, tonka bean and orchid for maximum sensuality.',
  'ysl_y_edp': 'Crisp green apple, sage and amber wood create a polished, clean and likable mood — a popular pick.',
  'ysl_myslf': 'Fresh bergamot, bright orange blossom and modern woods — the new-generation signature from YSL.',
  'ysl_la_nuit_de_lhomme':
      'Alluring cardamom and lavender bring a soft charisma that is perfect for an evening date.',
  'ysl_libre_le_parfum':
      'Lavish saffron, warm honey and Bourbon vanilla make this the deepest, most seductive Libre.',
  'ysl_tuxedo':
      'Spicy patchouli with vanilla and ambergris, as sharp as a perfectly tailored black tuxedo.',
  'ysl_babycat': 'Spicy pepper, saffron and smoky suede vanilla — the private-collection scent that sold out around the world.',
  'prada_paradoxe': 'Bright pear and neroli give way to sensual amber and vanilla in a modern, bold white floral.',
  'prada_infusion_diris': 'Neat and clear as a freshly pressed linen shirt — the textbook clean scent of iris and neroli.',
  'prada_paradoxe_intense': 'The sweet jasmine and vanilla of the original Paradoxe, deepened with dark moss and amber for an intense allure.',
  'prada_candy':
      'Sweet caramel with warm benzoin and vanilla musk melts in lovably — an iconic gourmand.',
  'prada_paradoxe_virtual': 'A perfumer and AI worked together to amplify the airy sheerness of fresh jasmine — a bright, clear floral musk.',
  'prada_lhomme':
      'Called the textbook office scent: a clean, upscale blend of soapy iris and neroli.',
  'prada_luna_rossa_black': 'Soft powdery tonka with amber and musk wraps you sleekly like the city at night — a popular pick.',
  'prada_luna_rossa_carbon': 'Cool lavender with mineral carbon and Ambroxan spreads clean and modern — an everyday fresh scent.',
  'prada_infusion_damande': 'Cozy, elegant almond milk with heliotrope and tonka melts into the skin — a soft powdery scent.',
  'prada_infusion_de_rose':
      'A sheer, easygoing rose infusion, like garden roses steeped in clear water.',
  'loewe_001_woman': 'Linen touched by morning sun, warm sandalwood and soft vanilla wrap you cozily in an emotive woody scent.',
  'loewe_001_man':
      "Soft cardamom, cedarwood and violet in a cozy woody musk loved as a couple's scent.",
  'loewe_aire_sutileza': 'Clear pear and lily of the valley brush past like a light breeze — a scent hugely popular with women in Korea.',
  'loewe_agua_ella':
      'Fresh as clear water, lemon, water lily and white musk keep you bright all summer long.',
  'loewe_esencia_edp': 'Smoky red pepper, vetiver and leather capture the life force of a dense forest in a bold, upscale woody.',
  'loewe_solo_ella':
      'A bright contrast of red apple, peach and green tea completes a lively, polished mood.',
  'loewe_7_cobalt': 'Polished as its deep cobalt-blue bottle: an elegant spicy woody of incense, blackcurrant and sage.',
  'loewe_earth':
      'Earthy truffle with purple violet and mimosa in a mysterious, sensual modern floral.',
  'loewe_paulas_ibiza': 'The carefree summer of an Ibiza beach: fresh coconut water, ambergris and vanilla — a holiday scent.',
  'loewe_aire_anthesis': 'Juicy pear and peony with the signature Loewe Spanish rockrose accord, for a floral with depth.',
  'gucci_bloom': 'Rich, true tuberose and jasmine, like standing in the middle of a garden of white flowers in full bloom — a masterpiece.',
  'gucci_flora_gardenia': 'Sweet pear blossom, white gardenia and brown sugar spread lovely and lighthearted — the pink Flora.',
  'gucci_flora_jasmine':
      'Clear, crisp mandarin and lush jasmine glow serenely over soft sandalwood.',
  'gucci_flora_magnolia': 'Sweet dewberry with elegant magnolia and patchouli instills alluring confidence — the lavender Flora.',
  'gucci_guilty_femme':
      'Sparkling pink pepper with graceful lilac and amber completes a polished, urban mood.',
  'gucci_memoire': 'Roman chamomile, almond and sandalwood seep in quietly and dreamily like an old memory — a genderless scent.',
  'gucci_guilty_homme': 'A daring pairing of rose and pepper, joined by lavender and cedarwood, shows off a captivating personality.',
  'gucci_bloom_intense': 'Night jasmine blooming under the moon with patchouli and moss leaves a deeper, more mysterious trail.',
  'gucci_rush':
      'Peach, patchouli and vanilla radiate retro-chic charisma — an iconic cult classic.',
  'gucci_alchemist_rose': "A jewel of the Alchemist's Garden collection: an ode to the purest Bulgarian rose and sweet musk.",
  'burberry_her_edp': 'Composed by Francis Kurkdjian: an addictive pink signature of sweet strawberry and berries with cozy vanilla musk.',
  'burberry_goddess': 'A rich layering of three vanillas with fresh lavender — the golden vanilla that took the world by storm.',
  'burberry_her_elixir': 'A bold elixir of berries, vanilla and sandalwood, richer and smoother like strawberry cream.',
  'burberry_brit_sheer': 'Zesty yuzu, lychee and delicate pink peony — an innocent scent perfect for everyday wear by students and young professionals.',
  'burberry_my_burberry_blush': 'Tangy pomegranate and rose petals burst to life in a London garden touched by the light of dawn.',
  'burberry_weekend': 'Sweet peach, honey and iris wrap you warmly like a sunny weekend afternoon — a steady seller.',
  'burberry_hero_edp':
      'Three cedarwoods with warm benzoin and incense build a weighty, deep woody aura.',
  'burberry_london': 'Elegant jasmine, honeysuckle and sandalwood capture the classic mood of London after the rain.',
  'burberry_her_london_dream': 'Bright lemon and ginger give way to rose and peony spreading romantically — an everyday floral.',
  'burberry_touch_men':
      'Violet leaf and white musk with a cozy, clean fabric-softener feel — a long-loved classic.',
  // catalog_me_asia.dart
  'tamburins_chamo': 'Chamomile as rich and sweet as honey with bitter clary sage and soft musk — the Tamburins signature.',
  'tamburins_lale': 'Dewy green apple and the purity of white tulips, with sandalwood and white leather seeping in — a sensual green floral.',
  'tamburins_berga_sandal': 'Crisp bergamot and lime soaked in Mediterranean sun give way to weighty, quiet sandalwood — a citrus woody.',
  'tamburins_evening_glow':
      'Roses tinted by the sunset glow and bright raspberry melt into soft musk — a romantic rose.',
  'tamburins_pumkini': 'The sweetness of white pumpkin, the spicy green of perilla leaf and creamy coconut milk in a unique scent.',
  'tamburins_wood_salt_beach': 'Salty sea salt on an emerald sea breeze with cozy rosewood and cedarwood recalls a summer getaway.',
  'tamburins_holy_metal': 'The cool metallic air inside a quiet temple with sacred incense and thuja wood — a mysterious woody scent.',
  'tamburins_suede_pear': 'Cool, juicy pear layered with soft suede and a mellow whisky trail — a charming fruity scent.',
  'tamburins_bottari': 'The damp forest air of mushroom spores bursting, deep moss and ambergris build in layers — a dreamy woody.',
  'tamburins_blue_hinoki': 'Fresh hinoki wood carried across the blue sea and pine oil spread crisply in a modern woody.',
  'nonfiction_santal': 'Soft sandalwood and vetiver with sweet fig and cardamom melting in — a calm, cozy skin woody.',
  'nonfiction_gentle_night':
      'Sweet suede and calm cedarwood with vanilla and musk bring the cozy warmth of night.',
  'nonfiction_gaiac_flower': 'The sensual sweetness of wildflowers and vanilla blooms over smoky guaiac wood — an oriental floral.',
  'nonfiction_forget_me_not':
      'The spicy green of zesty basil and pink pepper with warm amber — a dreamy spicy green.',
  'nonfiction_in_the_shower': 'Bitter orange and deep patchouli seep in sensually like a rain shower in the forest — a citrus woody.',
  'nonfiction_for_rest': 'Quiet and meditative, like catching your breath in a hinoki forest misted with hot-spring steam — an aromatic woody.',
  'nonfiction_simple_garden':
      'Lime and sage freshly picked from a sunlit garden spread brightly in a neat citrus green.',
  'nonfiction_open_arms': 'Soft neroli and petitgrain, like being held gently in the shade of an orange tree at midday.',
  'nonfiction_neroli_dream': 'Pure white neroli and lily of the valley meet clean musk and shine sheer and clear — a white floral.',
  'nonfiction_the_beige': 'The understated elegance of orris and white musk, wrapping you softly like cashmere against bare skin.',
  'shiro_savon': 'Bright citrus and cozy soap suds spread pleasantly, as if just out of the shower — the undisputed No. 1 from Shiro.',
  'shiro_white_lily': 'Innocent lily and jasmine bloom sheer in a clear white floral that is easy to wear every day.',
  'shiro_white_tea':
      'Bright grapefruit and calm white tea settle the mind in a clean, simple tea scent.',
  'shiro_earl_grey': 'A sweet, refined tea scent that bottles a warm cup of Earl Grey steeped with fragrant bergamot.',
  'shiro_kinmokusei': 'Sweet osmanthus drifting on the autumn wind with cozy apricot and peach — a popular seasonal scent.',
  'shiro_freesia_mist': 'Freesia from a bright flower market with sweet apple and peach spreads radiantly — a bestseller of the Shiro Perfume line.',
  'shiro_parisian_shirt': 'Crisp mint, citrus and marine notes, like a white shirt just dried in the sea breeze — a clean genderless scent.',
  'shiro_spice_of_life': 'Elegant rose and incense deepen over the lively spice of ginger and black pepper — a modern spicy rose.',
  'shiro_fig':
      'The sweet flesh of ripe fig and soft woody notes blend gently in an emotive fig scent.',
  'shiro_introduction': 'Soft cardamom and clear white flowers wrap you like cozy sheets — a calm introduction scent.',
  'amouage_reflection_man': 'White flowers and sandalwood paint an ultra-refined elegance — the timeless Amouage signature.',
  'amouage_guidance': 'Sweet pear and hazelnut, seductive saffron and rose, and creamy sandalwood leave an explosive trail — a global sensation.',
  'amouage_interlude_man': 'Grand Omani incense, nicknamed the blue beast, with smoky oud and amber — overwhelming charisma.',
  'amouage_jubilation_25': 'Lush blackberry and honey like a royal celebration with rare myrrh and olibanum glowing gold — a masterpiece.',
  'amouage_honour_woman': 'Pure white gardenia, jasmine and lily of the valley bloom gracefully over noble frankincense — a white floral.',
  'amouage_lyric_woman':
      'The dramatic, mysterious story of a red velvet rose burning amid dark spices and incense.',
  'amouage_sunshine_woman':
      'Almond, osmanthus and vanilla like warm sunshine, with white tobacco adding refined depth.',
  'amouage_love_tuberose': 'Sweet whipped cream and vanilla melt softly over elegant tuberose petals — a romantic creamy floral.',
  'amouage_enclave': 'A striking contrast of cool mint and cardamom with hot amber and leather — the scent of Omani fjords.',
  'amouage_royal_tobacco': 'Omani frankincense with royal Cuban tobacco and vanilla in a grand, high-end amber masterpiece.',
  'lattafa_yara': 'Soft, sweet powdery vanilla and musk like a strawberry milkshake — a bestseller that swept social media worldwide.',
  'lattafa_khamrah': 'Warm cinnamon with sweet dates, praline and vanilla in a crystal bottle — the ultimate winter gourmand.',
  'lattafa_eclaire': 'Melting caramel and warm milk and vanilla cream wrap you sweetly — a lovable dessert gourmand.',
  'lattafa_asad': 'Intense black pepper with vanilla and amber shows a weighty, polished presence — a classic Middle Eastern spicy amber.',
  'lattafa_yara_tous': 'Ripe mango and creamy coconut with jasmine and vanilla — a sun-filled tropical fruity scent.',
  'lattafa_yara_candy': 'Tangy strawberry fizz candy and blackcurrant lead into sweet vanilla syrup — a playful sweet scent.',
  'lattafa_nebras': 'Bright red berries give way to rich cacao, vanilla and tonka that wrap you cozily — a popular winter gourmand.',
  'lattafa_angham': 'Elegant lavender with warm ginger and vanilla resonates in harmony — a refined aromatic vanilla.',
  'lattafa_fakhar_rose': 'A lavish white floral bouquet with sweet pomegranate and vanilla creates an elegant aura — a rose-gold floral.',
  'lattafa_khamrah_qahwa': 'The sweet cinnamon and vanilla of the original Khamrah with bittersweet roasted Arabica coffee — an addictive scent.',
  // catalog_expand_top.dart
  'diptyque_eau_duelle': 'Not just sweet: a refined, grown-up vanilla wrapped in smoky spices.',
  'diptyque_tempo':
      'Three patchouli essences topped with violet leaf in a weighty, intellectual woody aromatic.',
  'diptyque_oyedo':
      'Zesty yuzu and mandarin burst with a tang while herbs keep it clean — a summer citrus.',
  'diptyque_eau_des_sens': 'The flowers, leaves and peel of the bitter orange tree in one bottle — fresh and clear as soap.',
  'diptyque_lilyphea':
      'Inspired by the water lily pond of Monet: dewy green leaves in harmony with soft vanilla.',
  'byredo_mojave_ghost_absolu': 'An extrait that takes the dreamy woody floral of Mojave Ghost deeper and darker, with more staying power.',
  'byredo_blanche_absolu': 'A concentrated version that leaves the scent of freshly washed white cotton soap lingering with creamy musk.',
  'byredo_sunday_cologne':
      'A clean, neat citrus and vetiver cologne, like a crisp shirt on a Sunday morning.',
  'byredo_mixed_emotions':
      'Tart blackcurrant and smoky black tea cross paths in a characterful modern tea scent.',
  'byredo_eyes_closed':
      'Warm cinnamon and cozy iris powder come together in a scent made for winter knits.',
  'jm_english_oak_hazelnut': 'Nutty green hazelnut and charred oak wood in a woody cologne that feels like an autumn forest path.',
  'jm_earl_grey_cucumber':
      'Fragrant bergamot Earl Grey tea with cool cucumber — a fresh afternoon tea scent.',
  'jm_velvet_rose_oud':
      'Dark Damask rose wrapped in smoky oud and sweet praline — an intense bestseller.',
  'jm_mimosa_cardamom':
      'Cozy golden mimosa pollen and creamy tonka bean spread softly in a bohemian scent.',
  'jm_orange_blossom': 'The pure, clear scent of orange flowers just opened in a sunlit garden.',
  'lelabo_vetiver46': 'Dry, smoky vetiver and incense settle in with depth — a woody masterpiece.',
  'lelabo_neroli36': 'Sun-dried white flowers and warm musk seep in as softly as skin — a neroli.',
  'lelabo_baie19':
      'The damp scent of earth rising right after a shower that ends a long drought (petrichor).',
  'lelabo_fleur_doranger27':
      'Bright citrus peel and lush orange blossom petals bloom radiantly in a spring scent.',
  'lelabo_cedrat37':
      'The flagship Berlin City Exclusive: crisp cédrat and spicy ginger with a trail of musk.',
  'creed_aventus_cologne': 'The charisma of Aventus with crisp mandarin and ginger added — perfect for everyday wear in any season.',
  'creed_himalaya':
      'A clean, metallic citrus woody that recalls the clear, cold air of the snowy Himalayas.',
  'creed_carmina': 'Sensual black cherry and velvety May rose unfold lavishly in a new scent for women from Creed.',
  'creed_queen_of_silk': 'Silky-smooth osmanthus with vanilla and amber wraps around you elegantly in a luxury floral.',
  'creed_original_vetiver': 'Captures not only the roots of vetiver but its green leaves too — a soapy-fresh, refined green scent.',
  'mfk_br540_edp': 'The legendary cotton-candy amber woody original, lighter and sheerer than the extrait as it floats in the air.',
  'mfk_amyris_femme': 'Radiant iris and soft amyris wood in a polished Parisienne everyday scent.',
  'mfk_amyris_homme': 'Bright mandarin and warm tonka bean convey a clean, gentle masculine charm.',
  'mfk_aqua_vitae':
      'Citrus and tonka bean glow sensually on sun-warmed skin — the summer Aqua line.',
  'mfk_apom': 'The freshness of lavender and the coziness of orange blossom and vanilla blend naturally for anyone — a new release.',
  'tf_ombre_leather': 'A soft black leather jacket dressed in the gentle floral scent of sambac jasmine — a refined leather scent.',
  'tf_cherry_smoke': 'The dark cherry of Lost Cherry with campfire-like smoky woods and leather — an alluring scent.',
  'tf_electric_cherry':
      'Zesty morello cherry, ginger and bright jasmine sparkle playfully in a sparkling cherry.',
  'tf_vanilla_sex':
      'Nutty bitter almond and creamy vanilla tincture wrap you densely in a sensual gourmand.',
  'tf_cafe_rose':
      'A bewitching scent, like a drop of freshly brewed dark espresso on deep rose petals.',
  'smn_muschio_oro':
      'Cozy, elegant golden musk settles softly on the skin — a classic Florentine musk.',
  'smn_patchouli': 'Pure, refined patchouli of old wood and earth that leaves a calm trail.',
  'smn_gelsomino':
      'A bright EDP that reimagines the mysterious jasmine of the Medici gardens for today.',
  'smn_magnolia':
      'A botanical EDP rich with the creamy, elegant scent of white magnolia in full spring bloom.',
  'smn_lavanda_imperiale': 'Lavender and herbs from the high Alps clear and settle the mind — a traditional aromatic cologne.',
  'mm_under_the_lemon': 'Like a zesty lime green tea sipped in the shade of a Sicilian lemon tree — a summer bestseller.',
  'mm_sailing_day':
      'Crisp and cool as setting sail on the blue Mediterranean — a sea-breeze aquatic scent.',
  'mm_afternoon_delight': 'A new release capturing a sweet, cozy afternoon of warm vanilla madeleines fresh from a Paris café.',
  'mm_from_the_garden': 'Tomato leaves just picked from a sunny kitchen garden and zesty green mandarin spread freshly.',
  'mm_whispers_library': 'Old wooden bookshelves and paper from an aged Oxford library with soft vanilla — a masterpiece.',
  'chanel_chance_eau_vive':
      'Lively blood orange and grapefruit pop with upbeat energy — from the Chance line.',
  'chanel_sycomore': 'Grand old trees of an autumn forest and dry vetiver show overwhelming class — from the high-end line.',
  'chanel_coromandel': 'Deep patchouli with creamy white chocolate and benzoin — the crowning amber masterpiece from Chanel.',
  'chanel_paris_venise': 'Bright neroli gives way to cozy vanilla and iris that wrap gently — from Les Eaux de Chanel.',
  'chanel_no5_leau': 'The classic N°5 reimagined for today like clear, sheer citrus soap bubbles — the everyday N°5.',
  'dior_sauvage_elixir': 'The signature freshness of Sauvage concentrated with intense spices and deep woods — an elixir with the strongest staying power.',
  'dior_bois_dargent': 'Powdery iris with soft honey and incense seeps in as luxuriously as skin — from La Collection Privée.',
  'dior_ambre_nuit':
      'Velvety rose and warm ambergris dance elegantly — the signature bestseller of Dior Privé.',
  'dior_jasmin_des_anges':
      'Ripe apricot and peach juice in a late-summer jasmine field in Grasse — a sweet floral.',
  'dior_jador_lor': 'The essence of golden flowers, reborn by Francis Kurkdjian — a rich, dazzling floral bouquet.',
  'hermes_jardin_mediterranee': 'The fig trees and cypress shade of a Mediterranean garden — where the elegant Jardin series began.',
  'hermes_eau_rhubarbe':
      'The zesty tang of bright red rhubarb juice with cozy white musk in a cologne.',
  'hermes_kelly_caleche':
      'Soft calfskin from the Hermès leather workshop meets delicate rose in an iconic perfume.',
  'hermes_terre_eau_givree':
      "Icy, sharp citron and spicy juniper — a take on Terre d'Hermès that is perfect for summer.",
  'hermes_osmante_yunnan': 'The soft smokiness of Yunnan black tea and apricot-hued osmanthus bloom sheer — a Hermessence masterpiece.',
  'guerlain_rosa_rossa':
      'Sweet lychee and fresh rose come together — the most loved rose of Aqua Allegoria in Korea.',
  'guerlain_nerolia_vetiver':
      'Sunlit neroli topped freshly with sweet fig and vetiver — a Mediterranean scent.',
  'guerlain_cuir_beluga': "A soft, cozy vanilla-powder leather like white suede gloves — a masterpiece from L'Art & La Matière.",
  'guerlain_musc_outreblanc':
      'An elegant, cozy, refined white musk and iris, like a pure white marble sculpture.',
  'guerlain_herbes_troublantes':
      'Fresh wild herbs covered in morning dew and fluffy white musk blend clearly.',
  'tamburins_white_darjeeling':
      'Elegant white champagne bubbles and soft Darjeeling tea with a creamy musk trail.',
  'tamburins_fey9': 'Bitter fig leaf and soft ambrette seed in an emotive Tamburins woody.',
  'tamburins_haystacks':
      'Sun-dried haystacks with mellow rum and oak wood fill the air with autumn.',
  'tamburins_bold_citrus':
      'Zesty citrus juice balanced by the nutty warmth of carrot seed and a woody trail.',
  'tamburins_late_autumn':
      'A cool late-autumn wind through sugarcane fields, with soft musk lingering.',
  // catalog_expand_new.dart
  'nishane_hacivat': 'Crisp pineapple and deep oakmoss with outstanding projection and longevity — the Nishane signature.',
  'nishane_ani': 'Opens with zesty ginger citrus, then melts into a creamy, blissful vanilla — a vanilla masterpiece.',
  'nishane_wulong_cha': 'A cult favorite among tea-scent fans in Korea: bright citrus and fine oolong tea carry on endlessly clear in this extrait.',
  'nishane_hundred_silent':
      'Sweet peach, white flowers and soft vanilla wrap you lovingly — a crowd-pleasing favorite.',
  'nishane_wulong_cha_x': 'The original Wulong Cha with an elegant magnolia bloom added — a softer, brighter renewed edition.',
  'nishane_fan_your_flames': 'Sweet coconut rum and mellow tobacco bring the warmth of a bar on a winter night — an addictive boozy scent.',
  'nishane_ani_x': 'The rich vanilla of Ani lifted with a bright citrus glow like lemon meringue pie — a version for all seasons.',
  'nishane_ege': 'Blue Aegean waves with fresh basil, mint and yuzu — a crisp summer resort scent.',
  'xerjoff_naxos':
      'Golden Sicilian honey, lavender and soft tobacco leaf — the undisputed No. 1 from Xerjoff.',
  'xerjoff_erba_pura':
      'Sweet, lush tropical fruit juice and dense white musk make an overwhelming presence.',
  'xerjoff_torino21': 'Zingy and refined like a lemon-mint mojito in an icy glass — a top-tier summer fresh niche scent.',
  'xerjoff_lira':
      'A gourmand masterpiece, like a freshly baked orange vanilla cake topped with sweet caramel.',
  'xerjoff_alexandria2': 'Creamy rosewood and lavender with precious Laotian oud unfold grandly in a high-end oriental.',
  'xerjoff_dama_bianca': 'Delicate iris powder and cozy vanilla wrap around you like an angel, as if wearing a white dress.',
  'xerjoff_renaissance': 'Brilliant sunshine over an Italian orchard and fresh citrus and mint lift your mood in an instant.',
  'xerjoff_nio':
      'Vivid green citrus, like freshly peeled bergamot rind, in perfect harmony with fine woods.',
  'bdk_gris_charnel': 'A top-tier niche favorite in Korea: creamy fig, black tea and sandalwood paint a gray Paris afternoon.',
  'bdk_gris_charnel_extrait': 'Gris Charnel with deep vanilla and woody patchouli added — an extrait that heightens its nighttime allure.',
  'bdk_rouge_smoking':
      'Dark cherry as tempting as cherry cola meets powdery vanilla in a Parisian evening scent.',
  'bdk_pas_ce_soir':
      'Sweet pear and quince juice with sensual jasmine and patchouli make a polished date scent.',
  'bdk_bouquet_hongrie':
      'A fresh pear and rose bouquet with sheer musk glows innocently — an everyday floral.',
  'bdk_sel_dargent':
      'The salt of the Corsican sea and sun-warmed skin musk blend sheer in a summer scent.',
  'initio_side_effect':
      'Sweet, dense rum, cinnamon, tobacco and vanilla exude a fatal charm — the Initio signature.',
  'initio_oud_for_greatness': 'Noble natural oud with saffron and lavender creates an overwhelming aura — the black-and-gold signature.',
  'initio_musk_therapy':
      'Bright citrus with cozy white musk and sandalwood — a healing scent that soothes the mind.',
  'initio_rehab':
      'Soft lavender and creamy sandalwood wrap you like cozy cashmere in a refined fougère.',
  'initio_paragon':
      'Spiritual palo santo wood, sweet plum and white sage blend into a meditative woody scent.',
  'initio_atomic_rose':
      'Explosive fresh rose, pink pepper and sweet vanilla bloom lavishly in a sensual rose.',
  'dsdurga_debaser':
      'One of the big three fig scents: an addictive mix of green fig stems and soft coconut milk.',
  'dsdurga_idkw': 'An enhancer skin scent that adds a sheer glow to the skin, worn alone or layered with other perfumes.',
  'dsdurga_radio_bombay':
      'Warm sandalwood with creamy coconut and peach spreads cozily like a vintage radio.',
  'dsdurga_jazmin_yucatan':
      'The dewy, vibrant scent of fresh jasmine blooming in a tropical jungle after rain.',
  'dsdurga_rose_atlantic':
      'A crisp, clean seaside rose carrying the Atlantic breeze and salty sea spray.',
  'dsdurga_pistachio':
      'Toasty roasted pistachio with cardamom and vanilla cream in a witty, hip gourmand.',
  'jhag_not_a_perfume': 'Made only of the single molecule Cetalox, so it blooms into a unique skin scent on each wearer — a signature.',
  'jhag_musc_invisible':
      'Fluffy cotton and clean white musk wrap you like a cozy blanket — an everyday scent.',
  'jhag_pear_inc': 'The crisp juice of a pear bitten into and a clean, shampoo-like musk leave a pleasant trail.',
  'jhag_vanilla_vibes':
      'Salty sea salt meets sweet vanilla — a salty vanilla light enough to enjoy even in summer.',
  'jhag_superdose': 'The clean skin-scent woody musk of the original Not a Perfume, amplified to be far stronger and sharper.',
  'jhag_juliette': 'Alluring dark cherry, pink pepper and soft Cashmeran convey a confident charm — a new release.',
  'trudon_medie':
      'Fresh grapefruit with calm cypress and vetiver — a masterpiece from a French royal house.',
  'trudon_aphelie': 'A mysterious mix of green ivy on the mossy wall of a secret garden and dew-kissed fresh roses.',
  'trudon_mortel': 'Sacred frankincense from an ancient cathedral with warm black pepper and myrrh resonates deeply in an incense scent.',
  'trudon_deux':
      'Clear pine and juniper from a deep conifer forest spread as fresh as a walk in the woods.',
  'trudon_isla': 'A clear, elegant bergamot and rosemary citrus soaked in the warm sun of a Mediterranean island.',
  'armani_the_yulong': 'The undisputed tea bestseller in Korean department stores: a perfect balance of fresh green tea and mellow black tea.',
  'armani_pivoine_suzhou': 'Elegant peony from a classical garden in Suzhou and bright raspberry glow sheer in a floral.',
  'armani_acqua_di_gio': 'The eternal classic of aquatic scents for men worldwide — crisp and clean like a Mediterranean sea breeze.',
  'armani_acqua_di_gio_parfum': 'Cool marine notes with weighty incense and herbs — a parfum with grown-up depth and lasting power.',
  'armani_my_way':
      'Sweet, bright orange blossom and tuberose with soft vanilla — a lovable signature.',
  'armani_si_edp':
      'Deep blackcurrant juice, rose and warm vanilla complete a confident, elegant femininity.',
  'armani_stronger_with_you':
      'Sweet toffee, cinnamon and vanilla — a gourmand for men that is a huge hit on winter dates.',
  'valentino_donna_bir': 'As hip as its studded bottle: sweet blackcurrant, jasmine and Bourbon vanilla in a trendy bestseller.',
  'valentino_donna_bir_intense': 'Dense Bourbon vanilla and benzoin, like an enchanting night in Rome, in a sensual amber floral.',
  'valentino_donna_green':
      'Smoky black tea, bright jasmine and soft vanilla blend freshly in the green edition.',
  'valentino_uomo_bir': "Cool mineral salt with refined sage and vetiver creates an urban mood — a popular men's scent.",
  'valentino_uomo_bir_intense': 'Sweet vanilla, cool lavender and smoky vetiver in a fantastic balance — a scent for the night.',
  'valentino_uomo_coral':
      "Sweet-tart red apple and soft tobacco, as charming as a Roman sunset — a men's date scent.",
  'bvlgari_omnia_crystalline': 'Clear bamboo, pear and lotus shine as sheer as crystal — a steady everyday favorite of women in Korea.',
  'bvlgari_omnia_amethyste':
      'Amethyst-hued iris and soft powder create a graceful, innocent mood — a bestseller.',
  'bvlgari_pour_homme':
      'Clean Darjeeling tea and cozy musk, loved for its likable white-shirt image — a classic.',
  'bvlgari_au_the_blanc':
      'A calm, refined white tea and white musk cologne that recalls the spa of a luxury hotel.',
  'bvlgari_au_the_vert': 'The origin of modern green tea scents: clear, graceful green tea and citrus linger freshly in every season.',
  'bvlgari_rose_goldea': 'Jewel-bright Damask rose, pomegranate and cozy musk in a romantic rose.',
  'narciso_for_her_edt':
      'The textbook modern skin musk: osmanthus and sensual musk wrap smoothly — the black bottle.',
  'narciso_for_her_edp':
      'Velvety rose and peach meet the signature musk — the elegant, soft pink bottle.',
  'narciso_pure_musc':
      'The top pick of musk lovers in Korea: pure, clean white musk with cozy Cashmeran.',
  'narciso_fleur_musc':
      'Zesty pink pepper with lush rose and peony blooms vividly in a bright rose musk.',
  'narciso_poudree': 'Soft and cozy as a dab of velvet powder — the height of skin musk.',
  'narciso_bleu_noir': "A minimal, refined dark woody musk with nothing extra — a men's scent perfect with a suit or coat.",
  'btso_dirty_rice': 'The signature of the Hannam-dong flagship: nutty rice and milk with sensual sandalwood musk for a surprising charm.',
  'btso_not_vanilla': 'Refusing predictable sweetness, it pairs cool juniper and woods with vanilla in a sensual K-niche scent.',
  'btso_hinoki_shower': 'Fresh and calm, as if just out of a cypress hot spring in a forest after the rain — a woody scent with a Korean mood.',
  'btso_mud':
      'Rich milk chocolate, nutty almond and soft sandalwood wrap you cozily in a gourmand.',
  'btso_drunk_saffron':
      'Sweet plum cognac with spicy saffron and coffee in a bold evening niche scent.',
  'afnan_9pm': 'A sweet blend of apple, cinnamon and vanilla — a Middle Eastern bestseller named the best value both worldwide and in Korea.',
  'afnan_turathi_blue': 'Bursting grapefruit citrus with refined amber woods — a masterpiece praised as a summer everyday scent.',
  'afnan_supremacy_noi':
      'The weighty masculinity of blackcurrant and oakmoss lasts all day — a popular extrait.',
  'afnan_modest_une': 'Clean, spicy pepper, lavender and amber suit every season and every taste — an everyday scent.',
  'afnan_rare_carbon':
      'Soft black leather topped with violet leaf completes a chic, polished leather mood.',
  ...kDescriptionEn750,
};
