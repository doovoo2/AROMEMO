# 카탈로그 추가분 250종 정확도 점검 (2026-12-05)

Phase 0 출시 점검(`docs/IOS_LAUNCH_AND_PHASE0_2026-12-05.md` 5절 1번)의 하나로, Gemini Antigravity 업데이트
(커밋 `033a136`)에서 새로 들어온 향수 250종을 표본 점검했습니다.

## 요약

- **대상**: `lib/data/catalog_expand_750_a.dart` 125종(니치·중동·K-니치·아시아) + `catalog_expand_750_b.dart`
  125종(디자이너). 영어 소개 글은 `catalog_en_750.dart`.
- **표본 69종**: 브랜드·계열이 고르게 섞이도록 고른 분산 표본 54종 + 오류가 몰려 나온 그랑핸드·페사드의 나머지
  15종(두 브랜드 18종 전수).
- **결과**

  | 묶음 | 종 수 | 정확 | 경미 | 틀림 | 정확 비율 |
  | --- | ---: | ---: | ---: | ---: | ---: |
  | 분산 표본 | 54 | 47 | 6 | 1 | 87% (큰 오류 없음 98%) |
  | 분산 표본 중 그랑핸드·페사드 제외 | 51 | 46 | 5 | 0 | 90% (큰 오류 없음 100%) |
  | 그랑핸드 10 + 페사드 8 (전수) | 18 | 6 | 5 | 7 | 33% |
  | 전체 69종 | 69 | 52 | 10 | 7 | 75% |

- **결론**: 디자이너·유명 니치·중동 브랜드는 정확합니다(연도·부향률·노트 대부분 일치, 차이는 출처끼리도 갈리는
  노트 층 배치 정도). 반면 웹 정보가 적은 국내 K-니치(그랑핸드·페사드)는 Gemini가 노트를 지어내거나 **존재하지 않는
  향수 3종**을 넣었습니다.
- **고친 것**: 14종(아래 표). **남긴 것**: 실존하지 않는 페사드 3종 등(아래 "확인 필요").

## 판정 기준과 출처

- 1순위 브랜드 공식 사이트(granhand.com, aesop.com, chanel.com, montaleparfums.com, dolcegabbana.com,
  givenchybeauty.com, yslbeauty.com, penhaligons.com, versace.com 등), 2순위 판매처·DB(Luckyscent, Sephora,
  Harrods, Selfridges, John Lewis, Scento, Now Smell This 등). 웹 검색으로 찾은 페이지를 읽어 대조했습니다.
- **Parfumo는 판정 근거에서 뺐습니다.** 자동 접속에 가짜 데이터(예: "Dwebnorplix", "Angular Anise" 같은 없는
  노트, 엉뚱한 출시 연도)를 섞어 보내는 것을 확인했습니다. 평점이 붙은 정상 페이지와 브랜드 목록(제품명·연도)만
  판매처와 교차 확인용으로 썼습니다.
- **정확**: 브랜드·이름·부향률·연도가 맞고, 노트가 출처와 대체로 일치(층 배치 차이는 출처끼리도 달라 허용).
  **경미**: 출처에 없는 노트 1~3개가 더해졌거나 빠짐, 한국어 표기 차이. **틀림**: 노트 대부분이 다름, 이름·연도
  오류, 실존하지 않음.
- **메인 어코드**: 앱은 어코드를 따로 저장하지 않고 `perfume_metadata.dart`가 노트·향 계열로 계산합니다. 노트를
  고치면 어코드도 따라 바뀌므로 따로 대조하지 않았습니다.

## 표본 결과

### 분산 표본 54종

| # | id | 향수 | 판정 | 메모 |
| ---: | --- | --- | --- | --- |
| 1 | mancera_cedrat_boise | Mancera Cedrat Boise | 정확 | 2011·EDP, 노트 일치 |
| 2 | mancera_red_tobacco | Mancera Red Tobacco | 정확 | 2017, 탑 화이트 페어·오드 위치는 출처마다 다름 |
| 3 | montale_intense_cafe | Montale Intense Cafe | 정확 | 2013 |
| 4 | montale_arabians_tonka | Montale Arabians Tonka | 정확 | 2019, 몽탈 공식 노트 일치 |
| 5 | roja_elysium_pc | Roja Elysium Parfum Cologne | 정확 | 2017. 'Parfum Cologne'은 앱 부향률에 없어 EDP 표기 |
| 6 | roja_diaghilev | Roja Diaghilev | 정확 | 공식 노트 일치, Parfum. 연도 2010은 재확인 못 함 |
| 7 | crivelli_hibiscus_mahajad | Maison Crivelli Hibiscus Mahajád | 정확 | 2021 Extrait, 층 배치만 차이 |
| 8 | vilhelm_dear_polly | Vilhelm Dear Polly | 정확 | 2015 |
| 9 | vilhelm_mango_skin | Vilhelm Mango Skin | 정확 | 2018 |
| 10 | miller_lumiere_doree | Miller Harris Lumière Dorée | 정확 | 2016 |
| 11 | pdm_greenley | Parfums de Marly Greenley | 정확 | 2020 |
| 12 | kilian_princess | Kilian Princess | 정확 | 2018 |
| 13 | fm_vetiver_extraordinaire | Frédéric Malle Vetiver Extraordinaire | 정확 | 2002, 정향·미르는 일부 판매처 목록, 층 배치 차이 |
| 14 | penhaligons_halfeti_leather | Penhaligon's Halfeti Leather | 정확 | 2020, 공식 키노트(자두·인센스·베르가못) 포함 |
| 15 | aesop_virere | Aesop Virēre | 경미 → 수정 | 공식 미들은 매스틱인데 무화과로 들어감 |
| 16 | aesop_aurner | Aesop Aurner | 정확 | 공식 노트 일치 |
| 17 | nishane_hsw_x | Nishane Hundred Silent Ways X | 정확 | 2023 Extrait |
| 18 | xerjoff_starlight | Xerjoff Starlight | 정확 | 2019 |
| 19 | kayali_vanilla_28 | Kayali Vanilla 28 | 정확 | 2018, 브라운 슈거 층만 차이 |
| 20 | kayali_yum_pistachio | Kayali Yum Pistachio Gelato 33 | 경미 → 수정 | 베르가못·복숭아·자스민·통카빈은 출처에 없음, 제라늄 빠짐 |
| 21 | armaf_cdnim_edt | Armaf Club de Nuit Intense Man | 정확 | 공개 피라미드와 일치(이번에 웹 재검색은 안 함) |
| 22 | armaf_cdn_untold | Armaf Club de Nuit Untold | 정확 | 2022 |
| 23 | rasasi_hawas | Rasasi Hawas for Him | 정확 | 2015 |
| 24 | granhand_susie_salmon | Granhand Susie Salmon | 정확 | 공식 노트 중 살구·앰버만 빠짐 |
| 25 | granhand_soie | Granhand Soie | **틀림 → 수정** | 노트 전부 다름, 연도 2020 → 2024 |
| 26 | pesade_mid_mountain | Pesade Mid Mountain | 경미 → 수정 | 블랙 페퍼·머스크는 출처에 없음 |
| 27 | issey_leau_dissey | Issey Miyake L'Eau d'Issey | 정확 | 1992 |
| 28 | kenzo_flower | Flower by Kenzo | 정확 | 2000 |
| 29 | versace_eros_edt | Versace Eros EDT | 정확 | 2012 |
| 30 | versace_dylan_turquoise | Versace Dylan Turquoise | 정확 | 2020, 베르사체 공식 노트 일치 |
| 31 | jpg_le_male_elixir | JPG Le Male Elixir | 정확 | 2023 Parfum |
| 32 | jpg_scandal_edp | JPG Scandal | 정확 | 2017, 공식은 꿀·가데니아·패출리만 공개 |
| 33 | ch_good_girl | Carolina Herrera Good Girl | 정확 | 2016 |
| 34 | ch_men_prive | CH Men Privé | 정확 | 2015 |
| 35 | rabanne_invictus | Rabanne Invictus | 정확 | 2013 |
| 36 | rabanne_fame | Rabanne Fame | 정확 | 2022 |
| 37 | mugler_alien_goddess | Mugler Alien Goddess | 정확 | 2021 |
| 38 | mugler_aura | Aura Mugler | 정확 | 2017 |
| 39 | givenchy_linterdit_rouge | Givenchy L'Interdit EDP Rouge | 경미 → 수정 | 공식 하트의 오렌지 블라썸 빠짐, 베이스 베티버는 공식에 없음 |
| 40 | givenchy_amarige | Givenchy Amarige | 정확 | 1991 EDT. 공식은 가데니아·미모사·우드만 공개 |
| 41 | dg_light_blue | D&G Light Blue | 정확 | 2001 |
| 42 | dg_devotion | D&G Devotion | 경미 → 수정 | 공식은 캔디 레몬·오렌지 블라썸·바닐라, 파나코타·럼 없음 |
| 43 | lancome_idole | Lancôme Idôle | 정확 | 2019 |
| 44 | lancome_oud_bouquet | Lancôme Oud Bouquet | 정확 | 노트 일치, 연도는 아래 "확인 필요" |
| 45 | mj_perfect | Marc Jacobs Perfect | 정확 | 2020 |
| 46 | vr_good_fortune | Viktor&Rolf Good Fortune | 정확 | 2022 |
| 47 | montblanc_explorer | Montblanc Explorer | 정확 | 2019 |
| 48 | ck_one | CK One | 정확 | 1994 |
| 49 | chanel_allure_sport_ee | Chanel Allure Homme Sport Eau Extrême | 정확 | 샤넬 공식 EDP, 2012 |
| 50 | dior_homme_2020 | Dior Homme 2020 | 정확 | 2020 |
| 51 | ysl_myslf_le_parfum | YSL MYSLF Le Parfum | 경미 → 수정 | 공식 베이스에 패출리 없음 |
| 52 | armani_si_passione | Armani Sì Passione | 정확 | 2017 |
| 53 | bvlgari_tygar | Bvlgari Le Gemme Tygar | 정확 | 2016 |
| 54 | narciso_all_of_me | Narciso Rodriguez All of Me | 정확 | 2023 |

### 그랑핸드·페사드 추가 점검 15종

그랑핸드 수아, 페사드 미드 마운틴에서 오류가 나와 두 브랜드의 나머지를 모두 확인했습니다. 그랑핸드는 공식
사이트 컬렉션 페이지, 페사드는 Luckyscent 상품 페이지(공식 영문몰은 상품 목록을 읽을 수 없었음)와 Parfumo 브랜드
목록으로 대조했습니다.

| # | id | 향수 | 판정 | 메모 |
| ---: | --- | --- | --- | --- |
| 55 | granhand_marine_orchid | 마린 오키드 | 정확 | 공식 노트 일치 |
| 56 | granhand_kyujang | 규장 | 정확 | 공식 노트 일치 |
| 57 | granhand_lucien_carr | 루시엔 카 | 정확 | 공식 노트 일치 |
| 58 | granhand_roland | 롤랑 | 정확 | 공식 노트 일치, 연도는 "확인 필요" |
| 59 | granhand_violette | 비올레뜨 | 정확 | 공식 노트 일치 |
| 60 | granhand_wegener | 베게너 | 경미 → 수정 | 버베나는 공식에 없음 |
| 61 | granhand_toit_vert | 트와 베르 | 경미 → 수정 | 한국어 이름 '투아 베르' → 공식 '트와 베르' |
| 62 | granhand_munak | 무나키 | **틀림 → 수정** | 이름 Munak/무낙 → Munaki/무나키, 노트 전부 다름 |
| 63 | pesade_in_hindsight | 인 하인드사이트 | 경미 → 수정 | 복숭아·제라늄·오키드·아이리스·샌달우드·가이악은 출처에 없음 |
| 64 | pesade_the_new_error | 더 뉴 에러 | 경미 → 수정 | 핵심(시트러스·블랙 티·럼·시더) 맞음, 참깨·장미·페퍼민트 등은 출처에 없음 |
| 65 | pesade_de_nude | 드 누드 | **틀림 → 수정** | 실제는 아이리스·일랑일랑·레더·벤조인·샌달우드 |
| 66 | pesade_an_unseen | 언 언신 | **틀림 → 수정** | 실제는 네롤리·페티그레인·캐시메란·풀잎·머스크·Cetalox |
| 67 | pesade_anamnesis | Anamnesis | **틀림(실존 안 함)** | 수정 안 함, 아래 "확인 필요" 1번 |
| 68 | pesade_oud_punk | Oud Punk | **틀림(실존 안 함)** | 수정 안 함 |
| 69 | pesade_chasing_rain | Chasing Rain | **틀림(실존 안 함)** | 수정 안 함 |

## 고친 것 (14종)

모두 기존 필드 형식 그대로, 한국어 소개는 `description`, 영어 소개는 `catalog_en_750.dart`에서 같이 고쳤습니다.
새 노트 이름은 만들지 않고 이미 영어 번역·노트 그림이 있는 노트만 썼습니다.

| id | 바꾼 내용 | 근거 |
| --- | --- | --- |
| aesop_virere | 미들 무화과 → 매스틱, 시그니처도 같이 | aesop.com 제품 페이지 |
| kayali_yum_pistachio | 탑 베르가못 뺌 / 미들 서양배·피오니·제라늄 / 베이스 통카빈 → 시더우드 | Sephora UK, Beauty Bay |
| granhand_wegener | 미들 버베나 뺌 | granhand.com |
| granhand_soie | 연도 2024, 노트 아니스·핑크 자몽·네롤리 / 장미·자스민·레몬그라스 / 오드·패출리, 계열·소개 글 | granhand.com(노트), Parfumo 브랜드 목록·판매처(연도) |
| granhand_toit_vert | 한국어 이름 트와 베르 | granhand.com |
| granhand_munak | 이름 Munaki/무나키, 노트 레몬·오렌지·코코넛 / 소나무·장미·은방울꽃·넛맥·타임·그린 노트 / 앰버·머스크·시더우드·샌달우드, 계열·소개 글 | granhand.com |
| pesade_mid_mountain | 탑 블랙 페퍼, 베이스 머스크 뺌 | Luckyscent |
| pesade_in_hindsight | 노트 라즈베리 / 장미·화이트 플라워 / 머스크·앰버, 계열·소개 글 | Luckyscent |
| pesade_the_new_error | 노트 시트러스 / 블랙 티 / 럼·시더우드, 소개 글(참깨 표현 삭제) | Luckyscent |
| pesade_de_nude | 노트 아이리스 / 일랑일랑 / 레더·벤조인·샌달우드, 계열·소개 글 | Luckyscent |
| pesade_an_unseen | 노트 네롤리·페티그레인 / 캐시메란·풀잎 / 머스크·암브록산(Cetalox는 암브록사이드), 계열·소개 글 | Luckyscent |
| givenchy_linterdit_rouge | 미들에 오렌지 블라썸 추가, 베이스 베티버 뺌 | givenchybeauty.com, Sephora |
| dg_devotion | 미들 파나코타·럼 뺌 | dolcegabbana.com |
| ysl_myslf_le_parfum | 베이스 패출리 뺌 | yslbeauty.com, Lookfantastic |

`catalog_en_750.dart`는 Gemini가 넣을 때 `dart format`이 안 된 상태여서, 포맷만 한 커밋을 따로 먼저 두었습니다.

## 확인 필요 (고치지 않고 남김)

1. **페사드 실존하지 않는 3종** → **2026-12-05 사용자 결정으로 삭제(카탈로그 747종)**: `pesade_anamnesis`, `pesade_oud_punk`, `pesade_chasing_rain`. Luckyscent 판매
   목록과 Parfumo 브랜드 목록(둘 다 12종) 어디에도 없습니다. 페사드의 실제 향수는 Mid Mountain, In Hindsight,
   The New Error(2022), De Nude, An Unseen, Oud Blond(2023), Veil Rose, Lay Figure, Blue Eyeshadow(2024),
   Orris Cocoon, Last Saffron, Oud Nights(2025)입니다. 삭제하거나 실제 제품으로 바꿔야 하는데, 750종 개수 테스트
   (`test/widget_test.dart`)와 영어 소개 글·병 그림 연결이 묶여 있어 결정을 받은 뒤 처리하는 게 맞다고 봤습니다.
2. **노트 층 배치(추정)**: 그랑핸드 수아는 공식이 층 구분 없는 목록만 줘서 공식 순서대로 탑·미들·베이스로
   나눴습니다. 페사드 5종도 Luckyscent 목록 순서로 나눴습니다.
3. **연도 불확실**
   - lancome_oud_bouquet 2016: 판매처는 2016, 2014년 Harrods 한정 출시 기사(Now Smell This)도 있음.
   - granhand_roland 2018: Parfumo 목록은 2019. 그랑핸드 공식 사이트는 연도를 공개하지 않아 나머지 그랑핸드 연도도
     공식 확인은 안 됨(수아만 2024로 고침).
   - roja_diaghilev 2010, aesop_aurner 2025: 이번에 출처로 재확인 못 함.
4. **부향률**: 로자 'Parfum Cologne'(엘리시움·에니그마)은 앱 부향률 목록에 없어 EDP로 둠. 그랑핸드 수지 살몬 등은
   지금 공식몰에서 '멀티 퍼퓸'으로만 팔고 있어 EDP 표기가 맞는지 확인 안 됨.
5. **givenchy_amarige**: 공식은 3개 노트만 공개. 데이터의 복숭아·자두·튜베로즈 등은 이번에 웹으로 재확인 못 함.
6. **표본 밖 181종 중 위험군**: 웹 정보가 적은 소규모 브랜드. 밀러 해리스 Secret Gardenia·Soufflot은 판매처에
   이름은 있으나 노트를 확인하지 못했습니다.
7. **기존 500종에 Gemini가 바꾼 값 5건**(이번 범위 밖, 웹 확인 안 함): Miss Dior Blooming Bouquet 연도 2023 → 2014,
   Le Labo Fleur d'Oranger 27 2009 → 2006, Aventus Cologne 2018 → 2019, Santa Maria Novella 'Acqua della Regina
   Fresia' → 'Fresia', Xerjoff Nio Parfum → EDP.
8. **성별 표시**(`perfume_metadata.dart`의 이름 기반 추정)는 점검 범위 밖입니다.

## 검증

- `dart format -l 100`: 바꾼 세 파일(`catalog_expand_750_a.dart`, `catalog_expand_750_b.dart`, `catalog_en_750.dart`).
- `flutter analyze`: No issues found.
- `flutter test`: 103개 통과, 2개 건너뜀(기존 skip), 실패 0.
