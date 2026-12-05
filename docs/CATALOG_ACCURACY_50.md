# 향수 카탈로그 정확도 점검: 50종 (2026-12-05)

Phase 0 관문 "공식 노트 대비 정확도 90% 이상"을 확인하려고, 카탈로그에서 50종을 무작위로 뽑아 브랜드 공식 페이지와 믿을 만한 판매처·데이터베이스 정보와 맞춰 봤습니다.

## 결과 요약

| 판정 | 개수 | 뜻 |
| --- | --- | --- |
| PASS | 38 | 브랜드·이름·농도·연도가 맞고, 앱 노트의 70% 이상이 공식·신뢰 출처에 있음 |
| MINOR | 9 | 대체로 맞음. 노트 1~3개가 출처에 없거나, 연도가 출처마다 다름 |
| FAIL | 3 | 이름이 틀렸거나, 앱 노트의 70% 미만만 확인됨 |

- **정확도 94% (47/50)**: PASS와 MINOR를 정확으로 셉니다. **90% 관문 통과.**
- 엄격 기준(PASS만)으로는 76% (38/50)입니다.
- 확실한 오류 3건은 바로 고쳤습니다. 아래 "고친 것"을 보세요.

## 방법

- **표본:** 카탈로그 500종에서 시드 20261205로 50종을 뽑았습니다. 목록은 `docs/audit/catalog_sample50.txt`에 있습니다.
- **출처 우선순위:** 브랜드 공식 페이지 → 백화점·공식 판매처(Harrods, Selfridges, John Lewis, Sephora 등) → 데이터베이스·전문 블로그(Parfumo, Scento, Now Smell This).
- **판정 기준:**
  - **PASS:** 브랜드·이름·농도가 맞고, 연도 차이가 ±1년 이내이고, 앱 노트의 70% 이상이 출처에 있으며, 크게 틀린 노트가 없음.
  - **MINOR (정확으로 셈):** 연도가 출처마다 다르거나, 노트의 층(탑/미들/베이스)이 다르거나, 출처에 없는 노트가 조금 있음.
  - **FAIL:** 이름·농도가 틀렸거나, 연도가 2년 이상 틀렸거나, 앱 노트의 70% 미만만 확인됨.
- 많은 브랜드가 공식 페이지에 핵심 노트 3~4개만 적습니다. 그래서 공식 핵심 노트가 모두 들어 있고 나머지가 판매처의 피라미드와 맞으면 PASS로 봤습니다.
- 항목별 근거는 `docs/audit/catalog_check_results.txt`에 한 줄씩 적었습니다.

## 고친 것 (확실한 것만)

| # | 향수 | 문제 | 고친 내용 |
| --- | --- | --- | --- |
| 22 | Buly 오 트리플 | "Verveine des Indes"라는 불리 제품이 없음 | 이름을 공식 제품명 **Eau Triple Verveine des Andes et Basilic d'Ulu**(안데스 버베나 & 울루 바질)로 바꿈. 노트(버베나·바질·민트·시더·화이트 머스크)는 이 제품과 맞음 |
| 39 | Hermès 켈리 깔레쉬 EDP | 2007년 EDT의 노트(튜베로즈, 은방울꽃)가 섞였고, 수선화는 어느 출처에도 없음 | 공식·출시 당시 자료대로: 자몽 / 장미·미모사·바이올렛·아이리스 / 가죽·바닐라·벤조인 |
| 15 | Aesop 휠 | 베이스의 오크모스가 공식 목록에 없음(공식은 시더) | 베이스를 베티버·프랑킨센스·시더우드로 바꾸고, 대표 노트의 오크모스를 베티버로 바꿈 |

- `id`는 그대로라서 이미 남긴 기록에는 영향이 없습니다.

## 남은 확인 거리 (고치지 않음)

- **#45 탬버린즈 카모 (FAIL):** 확인된 노트는 카모마일·클라리 세이지(공식 탑)와 블론드 우드·머스크, 그리고 공식 설명의 이끼입니다. 앱의 '워터', '사이프러스', '앰버'는 어느 출처에서도 찾지 못했습니다. 공식 페이지가 점검 중 열리지 않아(렌더링 오류) 확정하지 못했습니다. 공식 사이트에서 노트를 확인해 바꾸는 것을 권합니다.
- **#22 불리:** 오 트리플은 알코올 없는 물 베이스 향수라 'EDP'와 다릅니다. 앱의 농도 종류에 맞는 값이 없어 그대로 뒀습니다. 출시 연도(2023)도 확인하지 못했습니다.
- **MINOR 9종:** 출처에 없는 노트가 조금 있는 정도라 그대로 뒀습니다.
  - #4 PdM 발라야: 알데하이드·바닐라는 공식 목록에 없음.
  - #8 딥티크 도손 EDP: 공식 핵심 노트의 자스민이 없음.
  - #9 MFK 아쿠아 셀레스티아: 네롤리·그린·장미가 공식 핵심 노트 밖.
  - #12 딥티크 탐다오 EDP: 공식은 샌달우드·시더·사이프러스·코리앤더. 장미·앰버·로즈우드는 공식 밖.
  - #19 펜할리곤스 엠프레사: 블랙베리·브라운 슈가는 출처에 비슷한 노트(듀베리·말톨)만 있음.
  - #27 딥티크 릴리페아: 생강은 공식 목록에 없음.
  - #36 나르시소 포 허 EDP: 샌달우드는 출처에 없음. EDP 출시 연도가 출처마다 2004·2005·2006으로 다름.
  - #42 로에베 파울라스 이비자: 공식은 '샌드 릴리', 앱은 '나르시스'.
- **연도:** 이솝·딥티크처럼 공식 페이지에 출시 연도를 적지 않는 브랜드가 많아, 연도는 판매처·데이터베이스로 확인했습니다.

## 항목별 결과

| # | 향수 | 판정 | 메모 |
| --- | --- | --- | --- |
| 1 | MFK Oud Satin Mood | PASS | 2015, 노트 일치 |
| 2 | Nishane Fan Your Flames | PASS | 2016 Extrait, 일치 |
| 3 | Kilian Roses on Ice | PASS | 2020, 일치 |
| 4 | PdM Valaya | MINOR | 8/11 |
| 5 | Margiela Lazy Sunday Morning | PASS | 2013, 일치 |
| 6 | Aesop Erémia | PASS | 공식과 완전히 일치 |
| 7 | Creed Millésime Impérial | PASS | 1995, 일치 |
| 8 | Diptyque Do Son EDP | MINOR | 자스민 없음 |
| 9 | MFK Aqua Celestia | MINOR | 공식 5개는 모두 있음, 3개 추가 |
| 10 | Tom Ford Café Rose | PASS | 2023 시그니처 재출시 기준 |
| 11 | Kilian Rolling in Love | PASS | 일치 |
| 12 | Diptyque Tam Dao EDP | MINOR | 공식 4개 중 3개 |
| 13 | Xerjoff Torino21 | PASS | 일치 |
| 14 | Le Labo Baie 19 | PASS | 일치 |
| 15 | Aesop Hwyl | MINOR → 고침 | 오크모스 → 시더 |
| 16 | PdM Layton | PASS | 10/12 |
| 17 | Diptyque Philosykos | PASS | 1996, 일치 |
| 18 | JHAG Musc Invisible | PASS | 일치 |
| 19 | Penhaligon's Empressa | MINOR | 2018 EDP |
| 20 | MFK APOM | PASS | 2024 통합판 |
| 21 | Le Labo Lys 41 | PASS | 2013, 일치 |
| 22 | Buly Eau Triple | FAIL → 고침 | 제품명 오류 |
| 23 | Serge Lutens La Vierge de Fer | PASS | 2013, 일치 |
| 24 | Aesop Tacit | PASS | 노트 7개 모두 공식에 있음 |
| 25 | Xerjoff Lira | PASS | 2011, 일치 |
| 26 | MFK Petit Matin | PASS | 일치 |
| 27 | Diptyque Lilyphéa | MINOR | 생강 없음 |
| 28 | Trudon Médie | PASS | 2019, 일치 |
| 29 | Diptyque Ilio | PASS | 2021, 일치 |
| 30 | Chanel Allure Homme Sport | PASS | 2004, 공식 핵심 노트 포함 |
| 31 | Chloé Rosa Damascena | PASS | 2019 확인 |
| 32 | Loewe 7 Cobalt | PASS | 2021, 일치 |
| 33 | Guerlain Pera Granita | PASS | 2016, 일치 |
| 34 | YSL Y EDP | PASS | 2018, 일치 |
| 35 | YSL Babycat | PASS | 2022 EDP, 일치 |
| 36 | Narciso Rodriguez For Her EDP | MINOR | 연도 출처마다 다름 |
| 37 | L'Homme Prada | PASS | 2016, 일치 |
| 38 | Chanel Sycomore | PASS | 2016 EDP |
| 39 | Hermès Kelly Calèche EDP | FAIL → 고침 | EDT 노트가 섞임 |
| 40 | Burberry Her EDP | PASS | 10/12 |
| 41 | Valentino Coral Fantasy | PASS | 2022, 일치 |
| 42 | Loewe Paula's Ibiza | MINOR | 샌드 릴리 → 나르시스 |
| 43 | Prada Paradoxe Intense | PASS | 2023, 일치 |
| 44 | Gucci Bloom | PASS | 2017, 일치 |
| 45 | Tamburins Chamo | FAIL | 노트 4/7만 확인, 공식 재확인 필요 |
| 46 | Nonfiction Gaiac Flower | PASS | 2019, 일치 |
| 47 | SHIRO Kinmokusei | PASS | 2020 한정 EDP |
| 48 | BORNTOSTANDOUT Drunk Saffron | PASS | EDP 확인(엑스트레 아님) |
| 49 | Amouage Love Tuberose | PASS | 2018, 공식과 일치 |
| 50 | Amouage Sunshine Woman | PASS | 2014, 공식과 일치(케이드 = 주니퍼의 한 종류) |

## 주요 출처

- #1~#4, #6은 첫 묶음에서 Harrods·John Lewis·Scento·Kilian·Parfums de Marly·Aesop 공식 페이지로 확인했습니다(링크는 기록하지 않았음).
- MFK: [Aqua Celestia (NST)](https://nstperfume.com/2016/11/22/maison-francis-kurkdjian-aqua-celestia-new-fragrance/), [APOM (Wallpaper)](https://wallpaper.com/fashion-beauty/maison-francis-kurkdjian-new-perfume-apom), [Petit Matin (Harrods)](https://www.harrods.com/en-gb/p/maison-francis-kurkdjian-petit-matin-eau-de-parfum-70ml-000000000005424777)
- Aesop 공식: [Hwyl](https://www.aesop.com/uk/p/fragrance/hwyl/hwyl-eau-de-parfum), [Tacit](https://www.aesop.com/ca/en/p/fragrance/tacit/tacit-eau-de-parfum)
- Diptyque 공식: [Do Son](https://diptyqueparis.com/en-fr/products/do-son-eau-de-parfum-10ml), [Tam Dao](https://diptyqueparis.com/en-fr/products/eau-de-parfum-tam-dao-tamdaop75cv1), [Lilyphéa](https://diptyqueparis.com/en-fr/products/eau-de-parfum-lilyphea-lilyphea100), [Ilio](https://uk.diptyqueparis.com/en-uk/products/eau-de-toilette-ilio-ilio100v4), [Philosykos EDT](https://ams.diptyqueparis.com/products/eau-de-toilette-philosykos-philo100v2)
- Buly 공식: [Eau Triple Verveine des Andes et Basilic d'Ulu](https://buly1803.com/en/products/eau-triple-verveine-des-andes-et-basilic-d-ulu), [Mecca](https://www.mecca.com/en-au/officine-universelle-buly/eau-triple-verveine-basilic-perfume-I-063283/)
- Hermès: [Kelly Calèche EDP 공식](https://www.hermes.com/us/en/product/kelly-caleche-eau-de-parfum-V24593/), [NST 2009](https://nstperfume.com/2009/1/21/hermes-kelly-caleche-eau-de-parfum-new-fragrance/)
- Tamburins: [공식 CHAMO](https://www.tamburins.com/en/item/1697616952/), [Harper's Bazaar Korea](https://www.harpersbazaar.co.kr/article/1860271), [MAQUIA](https://maquia.hpplus.jp/cosme/176331/)
- Kilian: [Rolling in Love](https://m.bykilian.com/rolling-in-love), [Parfumo](https://www.parfumo.com/Perfumes/Kilian/rolling-in-love)
- PdM: [Layton 공식](https://uk.parfums-de-marly.com/products/layton)
- Le Labo: [Baie 19 (Hypebeast)](https://hypebeast.com/2019/9/le-labo-baie-19-release), [Lys 41 (Parfumo)](https://www.parfumo.com/Perfumes/Le_Labo/Lys_41_Eau_de_Parfum)
- Chanel 공식: [Allure Homme Sport](https://www.chanel.com/ca-en/fragrance/p/123630/allure-homme-sport-eau-de-toilette-spray/), [Sycomore](https://www.chanel.com/us/fragrance/p/122300/sycomore-les-exclusifs-de-chanel-eau-de-parfum/)
- Prada 공식: [Paradoxe Intense](https://www.prada.com/us/en/p/paradoxe-intense-edp-50ml/1A1352_2HEC_F0Z99_P_ML050); [L'Homme (FragranceNet)](https://www.fragrancenet.com/cologne/prada/prada-lhomme/edt)
- YSL 공식: [Y EDP](https://www.yslbeauty.com/us/fragrance/mens-fragrance/y/y-eau-de-parfum/WW-50194YSL.html), [Babycat](https://www.yslbeauty.com/int/fragrance/unisex-fragrances/le-vestiaire-des-parfums/babycat---le-vestiaire-des-parfums/WW-50920YSL.html)
- Amouage 공식: [Love Tuberose](https://amouage.com/products/love-tuberose), [Sunshine Woman](https://amouage.com/products/sunshine-woman)
- Loewe 공식: [Paula's Ibiza](https://www.loewe.com/eur/en/cp/P616011X02-0.html); [7 Cobalt (Harrods)](https://www.harrods.com/en-gb/p/loewe-perfume-7-cobalt-eau-de-parfum-100ml-000000000006935611)
- 그 밖: [Burberry Her (NST)](https://nstperfume.com/2018/09/03/burberry-her-new-fragrance/), [Gucci Bloom (NST)](https://nstperfume.com/2017/08/16/gucci-bloom-fragrance-review/), [Chloé Atelier des Fleurs (NST)](https://nstperfume.com/2019/08/27/chloe-atelier-des-fleurs-new-fragrances/), [Guerlain Pera Granita (NST)](https://nstperfume.com/2016/02/05/guerlain-pera-granita-new-fragrance), [Trudon Médie (Numéro)](https://numero.com/beaute/trudon-devoile-deux-nouveaux-parfums-de-peau/), [Drunk Saffron (Bloom)](https://bloomperfume.co.uk/products/drunk-saffron), [SHIRO Kinmokusei](https://www.fashion-headline.com/article/44026), [Nonfiction Gaiac Flower (Parfumo)](https://www.parfumo.com/Perfumes/nonfiction/gaiac-flower), [Valentino Coral Fantasy (Parfumo)](https://www.parfumo.com/Perfumes/Valentino/valentino-uomo-born-in-roma-coral-fantasy), [Narciso For Her EDP (Parfumo)](https://www.parfumo.com/Perfumes/Narciso_Rodriguez/For_Her_Eau_de_Parfum), [Penhaligon's Empressa (Parfumo)](https://www.parfumo.com/Perfumes/Penhaligons/empressa-eau-de-parfum), [Xerjoff Lira 공식](https://xerjoff.com/casamorati/377-lira-eau-de-parfum-100ml.html), [Serge Lutens La Vierge de Fer (NST)](https://nstperfume.com/2013/10/07/serge-lutens-la-vierge-de-fer-fragrance-review), [Juliette Has a Gun 공식](https://us.juliettehasagun.com/collections/all-products/products/musc-invisible-1)
